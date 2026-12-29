// Packet-layer RX tests for standard/extended data and standard remote frames.
// Frames are generated independently, CRC-15 is appended, and stuff bits are
// inserted before driving the external peer side of the resolved CAN bus.
class packet_tests;
  localparam int BIT_CYCLES = 50;
  localparam int FRAME_TIMEOUT_MARGIN = 1000;

  virtual can_bus_if.PEER    peerif;
  int pass_count;
  int fail_count;

  function new(virtual can_bus_if.PEER peerif);
    this.peerif = peerif;
    pass_count = 0;
    fail_count = 0;
  endfunction

  function automatic bit [14:0] calculate_crc15(input bit bits[$]);
    bit [14:0] crc;
    bit feedback;
    crc = 15'd0;
    foreach (bits[i]) begin
      feedback = crc[14] ^ bits[i];
      crc = {crc[13:0], 1'b0};
      if (feedback)
        crc = crc ^ 15'h4599;
    end
    return crc;
  endfunction

  function automatic void append_value_bits(
    ref bit q[$], input logic [63:0] value, input int width
  );
    for (int i = width-1; i >= 0; i--)
      q.push_back(value[i]);
  endfunction

  function automatic void build_frame(
    input bit [28:0] id,
    input bit        ide,
    input bit        rtr,
    input bit [3:0]  dlc,
    input bit [63:0] payload,
    input bit        corrupt_crc,
    ref bit frame[$]
  );
    bit raw_bits[$];
    bit [14:0] crc;
    bit last_bit;
    bit current_bit;
    int run_length;

    raw_bits.delete();
    frame.delete();

    // SOF.
    raw_bits.push_back(1'b0);

    if (!ide) begin
      // Standard: 11-bit ID, RTR, IDE=0, r0=0.
      append_value_bits(raw_bits, id[10:0], 11);
      raw_bits.push_back(rtr);
      raw_bits.push_back(1'b0);
      raw_bits.push_back(1'b0);
    end else begin
      // Extended: base ID, SRR=1, IDE=1, extension, RTR, r1=0, r0=0.
      append_value_bits(raw_bits, id[28:18], 11);
      raw_bits.push_back(1'b1); // SRR
      raw_bits.push_back(1'b1); // IDE
      append_value_bits(raw_bits, id[17:0], 18);
      raw_bits.push_back(rtr);
      raw_bits.push_back(1'b0); // r1
      raw_bits.push_back(1'b0); // r0
    end

    append_value_bits(raw_bits, dlc, 4);

    // DATA[0] is payload[63:56], and is transmitted first.
    if (!rtr) begin
      for (int byte_index = 0; byte_index < int'(dlc); byte_index++)
        append_value_bits(raw_bits, payload[63-(byte_index*8) -: 8], 8);
    end

    crc = calculate_crc15(raw_bits);
    if (corrupt_crc)
      crc[0] = ~crc[0];
    append_value_bits(raw_bits, crc, 15);

    // CAN bit stuffing: SOF through the final CRC sequence bit.
    run_length = 0;
    last_bit = 1'b1;
    foreach (raw_bits[i]) begin
      current_bit = raw_bits[i];
      frame.push_back(current_bit);
      if ((i == 0) || (current_bit != last_bit))
        run_length = 1;
      else
        run_length++;

      last_bit = current_bit;
      if (run_length == 5) begin
        frame.push_back(~current_bit);
        last_bit = ~current_bit;
        run_length = 1;
      end
    end

    // CRC delimiter, ACK slot, ACK delimiter, 7-bit EOF, 3-bit intermission.
    frame.push_back(1'b1);
    frame.push_back(1'b1);
    frame.push_back(1'b1);
    repeat (7) frame.push_back(1'b1);
    repeat (3) frame.push_back(1'b1);
  endfunction

  task drive_frame(
    input bit frame[$],
    virtual can_bus_if.MONITOR monif,
    output bit ack_seen
  );
    int ack_index;
    ack_seen = 1'b0;
    // The final 13 bits are CRC delimiter + ACK slot + ACK delimiter + EOF + intermission.
    // Therefore the ACK slot is 12 positions before the final queue element.
    ack_index = int'(frame.size()) - 12;

    for (int i = 0; i < frame.size(); i++) begin
      @(negedge peerif.clk);
      peerif.peer_tx = frame[i];

      if (i == ack_index) begin
        fork
          begin : ACK_SAMPLE
            bit req_found;
            req_found = 1'b0;
            for (int sample_cycle = 0; sample_cycle < BIT_CYCLES; sample_cycle++) begin
              @(posedge monif.clk);
              if (monif.req === 1'b1) begin
                #1;
                ack_seen = (monif.rbit === 1'b0);
                req_found = 1'b1;
                break;
              end
            end
            if (!req_found)
              $warning("PACKET TEST: no bit-layer sample pulse observed in ACK slot");
          end
          begin
            repeat (BIT_CYCLES) @(negedge peerif.clk);
          end
        join
      end else begin
        repeat (BIT_CYCLES) @(negedge peerif.clk);
      end
    end

    peerif.peer_tx = 1'b1;
  endtask

  task run_data_case(
    input bit [28:0] id,
    input bit [3:0] dlc,
    input bit [63:0] payload,
    input bit expected_filter_accept,
    input bit corrupt_crc,
    virtual can_user_if.MONITOR monif,
    virtual can_bus_if.MONITOR busmonif,
    rx_scoreboard scoreboard,
    can_coverage coverage
  );
    bit frame[$];
    bit passed;
    bit ack_seen;
    int timeout_cycles;

    build_frame(id, 1'b0, 1'b0, dlc, payload, corrupt_crc, frame);
    timeout_cycles = int'(frame.size()) * BIT_CYCLES + FRAME_TIMEOUT_MARGIN;
    passed = 1'b0;

    fork
      drive_frame(frame, busmonif, ack_seen);
      begin
        if (expected_filter_accept && !corrupt_crc && (dlc != 0))
          scoreboard.check_expected(id, 1'b0, dlc, payload,
                                    timeout_cycles, monif, passed);
        else
          scoreboard.check_no_packet(timeout_cycles, monif, passed);
      end
    join

    if (passed) begin
      pass_count++;
    end else begin
      fail_count++;
    end

    coverage.sample_frame(1'b0, 1'b0, dlc, expected_filter_accept,
                          !corrupt_crc, ack_seen);
    repeat (15 * BIT_CYCLES) @(negedge peerif.clk);
  endtask

  task run_remote_case(
    input bit [10:0] remote_id,
    input bit expected_local_match,
    input bit [3:0] dlc,
    virtual can_user_if.MONITOR monif,
    virtual can_bus_if.MONITOR busmonif,
    rx_scoreboard scoreboard,
    can_coverage coverage
);
    bit frame[$];
    bit passed;
    bit ack_seen;
    int timeout_cycles;

    build_frame(
        {18'd0, remote_id},
        1'b0,
        1'b1,
        dlc,
        64'd0,
        1'b0,
        frame
    );

    timeout_cycles =
        int'(frame.size()) * BIT_CYCLES + FRAME_TIMEOUT_MARGIN;

    passed = 1'b0;

    fork
        drive_frame(frame, busmonif, ack_seen);
        scoreboard.check_no_packet(
            timeout_cycles,
            monif,
            passed
        );
    join

    if (passed)
        pass_count++;
    else
        fail_count++;

    coverage.sample_frame(
        1'b0,
        1'b1,
        dlc,
        expected_local_match,
        1'b1,
        ack_seen
    );

    repeat (15 * BIT_CYCLES) @(negedge peerif.clk);
endtask

  task run_extended_reject_case(
    virtual can_user_if.MONITOR monif,
    virtual can_bus_if.MONITOR busmonif,
    rx_scoreboard scoreboard,
    can_coverage coverage
  );
    bit frame[$];
    bit passed;
    bit ack_seen;
    int timeout_cycles;

    // Deliberately use an extended ID that does not match 0x12345678.
    build_frame(29'h12345679, 1'b1, 1'b0, 4'd8,
                64'h1020_3040_5060_7080, 1'b0, frame);
    timeout_cycles = int'(frame.size()) * BIT_CYCLES + FRAME_TIMEOUT_MARGIN;
    passed = 1'b0;

    fork
      drive_frame(frame, busmonif, ack_seen);
      scoreboard.check_no_packet(timeout_cycles, monif, passed);
    join

    if (passed) pass_count++;
    else        fail_count++;

    coverage.sample_frame(1'b1, 1'b0, 4'd8, 1'b0, 1'b1, ack_seen);
    repeat (15 * BIT_CYCLES) @(negedge peerif.clk);
  endtask

  task run(
    virtual can_user_if.MONITOR monif,
    virtual can_bus_if.MONITOR busmonif,
    rx_scoreboard scoreboard,
    can_coverage coverage
  );
    bit [63:0] payload;
    payload = 64'h1122_3344_5566_7788;

    peerif.peer_tx = 1'b1;
    repeat (25 * BIT_CYCLES) @(negedge peerif.clk);

    $display("\n--- Standard data frames: accepted IDs, DLC coverage ---");
    run_data_case(29'h00000123, 4'd0, payload, 1'b1, 1'b0,
                  monif, busmonif, scoreboard, coverage);
    run_data_case(29'h00000123, 4'd1, payload, 1'b1, 1'b0,
                  monif, busmonif, scoreboard, coverage);
    run_data_case(29'h00000123, 4'd2, payload, 1'b1, 1'b0,
                  monif, busmonif, scoreboard, coverage);
    run_data_case(29'h00000123, 4'd4, payload, 1'b1, 1'b0,
                  monif, busmonif, scoreboard, coverage);
    run_data_case(29'h00000123, 4'd5, payload, 1'b1, 1'b0,
                  monif, busmonif, scoreboard, coverage);
    run_data_case(29'h00000123, 4'd8, payload, 1'b1, 1'b0,
                  monif, busmonif, scoreboard, coverage);

    $display("\n--- Rejected standard data frame ---");
    run_data_case(29'h00000124, 4'd8, payload, 1'b0, 1'b0,
                  monif, busmonif, scoreboard, coverage);

    $display("\n--- CRC error injection: accepted and rejected IDs ---");
    run_data_case(29'h00000123, 4'd4, payload, 1'b1, 1'b1,
                  monif, busmonif, scoreboard, coverage);
    run_data_case(29'h00000124, 4'd4, payload, 1'b0, 1'b1,
                  monif, busmonif, scoreboard, coverage);

   $display("\n--- Nonmatching remote frame ---");

run_remote_case(
    11'h123, 1'b0, 4'd4,
    monif, busmonif, scoreboard, coverage
);

$display("\n--- Matching remote frame: LOCAL_ID ---");

run_remote_case(
    11'h456, 1'b1, 4'd4,
    monif, busmonif, scoreboard, coverage
);

    $display("\n--- Extended frame: nonmatching filter ID ---");
    run_extended_reject_case(monif, busmonif, scoreboard, coverage);

    peerif.peer_tx = 1'b1;
    repeat (20 * BIT_CYCLES) @(negedge peerif.clk);
    $display("PACKET TEST SUMMARY: PASS=%0d FAIL=%0d", pass_count, fail_count);
  endtask
endclass
