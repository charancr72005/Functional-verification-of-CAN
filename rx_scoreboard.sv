// RX scoreboard for can_top's byte-wide application interface.
// Expected payload convention: data[63:56] is DATA[0], the first byte on CAN.
class rx_scoreboard;
  int pass_count;
  int fail_count;

  function new();
    pass_count = 0;
    fail_count = 0;
  endfunction

  task check_expected(
    input bit [28:0] expected_id,
    input bit        expected_ide,
    input bit [3:0]  expected_dlc,
    input bit [63:0] expected_data,
    input int        timeout_cycles,
    virtual can_user_if.MONITOR monif,
    output bit       passed
  );
    byte unsigned actual_bytes[$];
    bit got_last;
    bit metadata_ok;
    int cycles;

    passed      = 1'b0;
    got_last    = 1'b0;
    metadata_ok = 1'b1;

    for (cycles = 0; cycles < timeout_cycles; cycles++) begin
      @(negedge monif.clk);
      if (monif.rx_valid === 1'b1) begin
        actual_bytes.push_back(monif.rx_data);

        if (monif.rx_id !== expected_id || monif.rx_ide !== expected_ide)
          metadata_ok = 1'b0;

        if (monif.rx_last === 1'b1) begin
          got_last = 1'b1;
          break;
        end
      end
    end

    if (!got_last) begin
      fail_count++;
      $error("RX SCOREBOARD: timeout waiting for rx_last (ID=0x%0h)", expected_id);
    end else if (!metadata_ok) begin
      fail_count++;
      $error("RX SCOREBOARD: ID/IDE mismatch. Expected ID=0x%0h IDE=%0b; observed ID=0x%0h IDE=%0b",
             expected_id, expected_ide, monif.rx_id, monif.rx_ide);
    end else if (actual_bytes.size() != expected_dlc) begin
      fail_count++;
      $error("RX SCOREBOARD: byte count mismatch. Expected %0d, observed %0d",
             expected_dlc, actual_bytes.size());
    end else begin
      passed = 1'b1;
      for (int i = 0; i < expected_dlc; i++) begin
        if (actual_bytes[i] !== expected_data[63-(8*i) -: 8]) begin
          passed = 1'b0;
          $error("RX SCOREBOARD: byte[%0d] mismatch. Expected 0x%02h, observed 0x%02h",
                 i, expected_data[63-(8*i) -: 8], actual_bytes[i]);
        end
      end

      if (passed) begin
        pass_count++;
        $display("RX SCOREBOARD PASS: ID=0x%0h IDE=%0b DLC=%0d DATA=0x%016h",
                 expected_id, expected_ide, expected_dlc, expected_data);
      end else begin
        fail_count++;
      end
    end
  endtask

  // Used for a syntactically valid frame that must be rejected by can_top's ID filter.
  task check_no_packet(
    input int timeout_cycles,
    virtual can_user_if.MONITOR monif,
    output bit passed
  );
    passed = 1'b1;
    repeat (timeout_cycles) begin
      @(negedge monif.clk);
      if (monif.rx_valid === 1'b1) begin
        passed = 1'b0;
        fail_count++;
        $error("RX SCOREBOARD: unexpected application byte 0x%02h, ID=0x%0h",
               monif.rx_data, monif.rx_id);
        break;
      end
    end

    if (passed) begin
      pass_count++;
      $display("RX SCOREBOARD PASS: no application packet observed for rejected frame");
    end
  endtask

  function void report();
    $display("RX SCOREBOARD SUMMARY: PASS=%0d FAIL=%0d", pass_count, fail_count);
  endfunction
endclass
