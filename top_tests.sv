// Top-level CAN controller tests.
// These tests target the application TX FIFO in can_top.
// The CAN bus is left recessive in this phase, so transmitted frames receive
// no ACK. The packet controller must exercise its retry/abort path naturally.
class top_tests;
  virtual can_user_if.DRIVER txif;
  virtual can_bus_if.PEER peerif;
  can_bus_driver bus_driver;

  int accepted_count;
  int fail_count;
  bit full_seen;
  bit first_pop_seen;
  bit second_pop_seen;

  localparam int FIFO_DEPTH = 1024;
  localparam int POP_TIMEOUT_CYCLES = 150000;

 function new(
    virtual can_user_if.DRIVER txif,
    virtual can_bus_if.PEER peerif
);
    this.txif = txif;
    this.peerif = peerif;

    bus_driver = new(peerif);

    accepted_count = 0;
    fail_count = 0;
    full_seen = 0;
    first_pop_seen = 0;
    second_pop_seen = 0;
endfunction
  task send_word_with_ack(input logic [31:0] data_word);

    fork
        bus_driver.respond_to_one_ack();
        send_word(data_word);
    join

endtask

  // Drive one word using the ready/valid handshake. Data is driven on negedge
  // and held until a rising edge accepts it.
  task send_word(input logic [31:0] data_word);
    bit accepted;
    accepted = 0;

    @(negedge txif.clk);
    txif.tx_data  = data_word;
    txif.tx_valid = 1'b1;

    while (!accepted) begin
      @(posedge txif.clk);
      if (txif.tx_valid && txif.tx_ready)
        accepted = 1;
    end

    @(negedge txif.clk);
    txif.tx_valid = 1'b0;
    accepted_count++;
    $display("TOP TEST: accepted 0x%08h", data_word);
  endtask

  // Fill all 1024 FIFO entries. The packet engine is intentionally not given
  // an ACK in this phase; the FIFO should become full before the first packet
  // transmission completes.
  task fill_fifo_to_full();
    int guard;
    logic [31:0] next_data;

    guard = 0;
    next_data = 32'hF000_0000;
    full_seen = 0;

    @(negedge txif.clk);
    txif.tx_valid = 1'b1;
    txif.tx_data  = next_data;

    while (!full_seen && guard < FIFO_DEPTH + 100) begin
      @(posedge txif.clk);
      if (txif.tx_valid && txif.tx_ready)
        accepted_count++;

      @(negedge txif.clk);
      if (txif.tx_ready === 1'b0) begin
        full_seen = 1;
      end else begin
        next_data = next_data + 32'd1;
        txif.tx_data = next_data;
      end
      guard++;
    end

    if (!full_seen) begin
      fail_count++;
      $error("TOP TEST FAIL: FIFO did not reach full state; guard=%0d", guard);
      txif.tx_valid = 1'b0;
      return;
    end

    $display("TOP TEST PASS: FIFO full after %0d fill cycles", guard);

    // Exercise the full-write rejection branch. Keep valid/data stable while
    // ready is low, as required by ready/valid protocol.
    repeat (5) @(posedge txif.clk);
    if (txif.tx_ready !== 1'b0) begin
      fail_count++;
      $error("TOP TEST FAIL: tx_ready did not remain low while FIFO was full");
    end else begin
      $display("TOP TEST PASS: backpressure held while FIFO was full");
    end

    // A packet dequeue eventually creates one free FIFO slot. Keep the same
    // word asserted until it is accepted. This write occurs after the 10-bit
    // memory address has wrapped, exercising buffer[0] reuse.
    first_pop_seen = 0;
    for (int i = 0; i < POP_TIMEOUT_CYCLES; i++) begin
      @(negedge txif.clk);
      if (txif.tx_ready === 1'b1) begin
        first_pop_seen = 1;
        break;
      end
    end

    if (!first_pop_seen) begin
      fail_count++;
      $error("TOP TEST FAIL: FIFO did not release a slot; no downstream pop observed");
      txif.tx_valid = 1'b0;
      return;
    end

    @(posedge txif.clk);
    if (txif.tx_valid && txif.tx_ready)
      accepted_count++;
    else begin
      fail_count++;
      $error("TOP TEST FAIL: expected wraparound write was not accepted");
    end

    @(negedge txif.clk);
    txif.tx_valid = 1'b0;
    $display("TOP TEST PASS: FIFO accepted a write after full (memory address wrap)");

    // Wait for another dequeue. The first transmission has no ACK, so this
    // also exercises packet retry and retry-limit completion in the DUT.
    second_pop_seen = 0;
    for (int j = 0; j < POP_TIMEOUT_CYCLES; j++) begin
      @(negedge txif.clk);
      if (txif.tx_ready === 1'b1) begin
        second_pop_seen = 1;
        break;
      end
    end

    if (!second_pop_seen) begin
      fail_count++;
      $error("TOP TEST FAIL: second FIFO dequeue was not observed");
    end else begin
      $display("TOP TEST PASS: subsequent FIFO dequeue observed");
    end
  endtask

task run();
    wait (txif.rstn === 1'b1);
    repeat (5) @(negedge txif.clk);

    if (txif.tx_ready !== 1'b1) begin
        fail_count++;
        $error("TOP TEST FAIL: tx_ready is not high after reset");
        return;
    end

    // NEW: Successful TX ACK test
    $display("\n--- Successful TX ACK test ---");

    send_word_with_ack(32'h1234_5678);

    repeat (100) @(negedge txif.clk);

    // EXISTING tests continue
    send_word(32'h0000_0000);
    send_word(32'hFFFF_FFFF);
    send_word(32'hAAAA_AAAA);
    send_word(32'h5555_5555);
    send_word(32'h1234_5678);
    send_word(32'hDEAD_BEEF);

    fill_fifo_to_full();

    $display("TOP TEST SUMMARY: ACCEPTED=%0d FAIL=%0d FULL=%0b POP1=%0b POP2=%0b",
             accepted_count, fail_count, full_seen, first_pop_seen, second_pop_seen);
endtask
endclass
