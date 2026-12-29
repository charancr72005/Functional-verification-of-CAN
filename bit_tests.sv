// Small bit-layer timing/sampling smoke test using the nominal 50-clock bit time.
// PTS=34, PBS1=5, PBS2=10; the RTL comment defines 1+34+5+10 = 50 clocks.
class bit_tests;
  localparam int BIT_CYCLES = 50;

  virtual can_bus_if.PEER    peerif;
  virtual can_bus_if.MONITOR monif;
  int pass_count;
  int fail_count;

  function new(virtual can_bus_if.PEER peerif,
               virtual can_bus_if.MONITOR monif);
    this.peerif = peerif;
    this.monif = monif;
    pass_count = 0;
    fail_count = 0;
  endfunction

  task drive_and_check_sample(input bit value);
    bit seen_req;
    seen_req = 1'b0;

    @(negedge peerif.clk);
    peerif.peer_tx = value;

    fork
      begin
        @(posedge monif.req);
        #1;
        seen_req = 1'b1;
        if (monif.rbit !== value) begin
          fail_count++;
          $error("BIT TEST FAIL: expected sampled bit %0b, got %0b", value, monif.rbit);
        end else begin
          pass_count++;
          $display("BIT TEST PASS: sampled %0b", value);
        end
      end
      begin
        repeat (BIT_CYCLES) @(negedge peerif.clk);
      end
    join

    if (!seen_req) begin
      fail_count++;
      $error("BIT TEST FAIL: no req pulse during nominal bit interval");
    end
  endtask

  task run();
    peerif.peer_tx = 1'b1;
    repeat (10) @(negedge peerif.clk);

    // A dominant edge starts the bit timing engine; then check a recessive sample.
    drive_and_check_sample(1'b0);
    drive_and_check_sample(1'b1);

    // Leave enough recessive time for the receiver's end-of-frame/idle qualification.
    peerif.peer_tx = 1'b1;
    repeat (15 * BIT_CYCLES) @(negedge peerif.clk);

    $display("BIT TEST SUMMARY: PASS=%0d FAIL=%0d", pass_count, fail_count);
  endtask
endclass
