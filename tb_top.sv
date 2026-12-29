`timescale 1ns/1ps

module tb_top;
  logic clk;
  wire can_rx;
  wire can_tx;

  can_user_if userif(clk);
  can_bus_if  busif(clk);

  can_top dut (
    .rstn      (userif.rstn),
    .clk       (userif.clk),
    .can_rx    (can_rx),
    .can_tx    (can_tx),
    .tx_valid  (userif.tx_valid),
    .tx_ready  (userif.tx_ready),
    .tx_data   (userif.tx_data),
    .rx_valid  (userif.rx_valid),
    .rx_last   (userif.rx_last),
    .rx_data   (userif.rx_data),
    .rx_id     (userif.rx_id),
    .rx_ide    (userif.rx_ide)
  );

  // Digital wired-dominant bus: dominant=0, recessive=1.
  assign can_rx       = busif.can_bus;
  assign busif.dut_tx = can_tx;
  assign busif.ack_slot =
    (dut.u_can_level_packet.stat == 4'd6);

  // Internal observation points for the bit and packet layer checkers.
  always_comb begin
    busif.req  = dut.u_can_level_packet.bit_req;
    busif.rbit = dut.u_can_level_packet.bit_rx;
  end

  bit_checker u_bit_checker (
    .clk     (clk),
    .rstn    (userif.rstn),
    .can_bus (busif.can_bus),
    .can_tx  (can_tx),
    .req     (dut.u_can_level_packet.u_can_level_bit.req),
    .rbit    (dut.u_can_level_packet.u_can_level_bit.rbit)
  );

  packet_checker u_packet_checker (
    .clk      (clk),
    .rstn     (userif.rstn),
    .bit_req  (dut.u_can_level_packet.bit_req),
    .tx_done  (dut.u_can_level_packet.tx_done),
    .tx_acked (dut.u_can_level_packet.tx_acked),
    .rx_valid (dut.u_can_level_packet.rx_valid),
    .stat(dut.u_can_level_packet.stat)
  );

  top_checker u_top_checker (
    .clk          (clk),
    .rstn         (userif.rstn),
    .tx_valid     (userif.tx_valid),
    .tx_ready     (userif.tx_ready),
    .tx_data      (userif.tx_data),
    .rx_valid     (userif.rx_valid),
    .rx_last      (userif.rx_last),
    .rx_data      (userif.rx_data),
    .rx_id        (userif.rx_id),
    .rx_ide       (userif.rx_ide),

    .full         (dut.full),
    .empty        (dut.empty),
    .rdready      (dut.rdready),
    .buff_valid   (dut.buff_valid),
    .buff_ready   (dut.buff_ready),
    .rdack        (dut.rdack),
    .wptr         (dut.wptr),
    .rptr         (dut.rptr),
    .buff_data    (dut.buff_data),
    .pkt_tx_data  (dut.pkt_tx_data),

    .pkt_rx_valid (dut.pkt_rx_valid),
    .pkt_rx_id    (dut.pkt_rx_id),
    .pkt_rx_ide   (dut.pkt_rx_ide),
    .pkt_rx_rtr   (dut.pkt_rx_rtr),
    .pkt_rx_ack   (dut.pkt_rx_ack),
    .r_rtr_req    (dut.r_rtr_req),
    .t_rtr_req    (dut.t_rtr_req),
    .r_cnt        (dut.r_cnt),
    .r_len        (dut.r_len),

    .pkt_txing    (dut.pkt_txing),
    .pkt_tx_done  (dut.pkt_tx_done),
    .pkt_tx_acked (dut.pkt_tx_acked),
    .t_retry_cnt  (dut.t_retry_cnt)
  );

  always #5 clk = ~clk;

  initial begin
    bit_tests       bit_test;
    packet_tests    packet_test;
    top_tests       top_test;
    rx_scoreboard   rx_sb;
    can_coverage    cov;

    clk = 1'b0;
    userif.rstn = 1'b0;
    busif.rstn  = 1'b0;
    userif.tx_valid = 1'b0;
    userif.tx_data  = 32'd0;
    busif.peer_tx   = 1'b1;

    bit_test    = new(busif, busif);
    packet_test = new(busif);
    top_test = new(userif, busif);
    rx_sb       = new();
    cov         = new();

    repeat (10) @(negedge clk);
    userif.rstn = 1'b1;
    busif.rstn  = 1'b1;

    $display("\n========== CAN BIT-LAYER TEST ==========");
    bit_test.run();

    $display("\n========== CAN PACKET-LAYER RX TESTS ==========");
    packet_test.run(userif, busif, rx_sb, cov);

    // The matching remote-frame test intentionally requests a response while
    // there is no queued user data. Reset between RX and FIFO stress phases so
    // its pending TX request cannot interfere with the independent FIFO test.
    @(negedge clk);
    userif.rstn = 1'b0;
    busif.rstn  = 1'b0;
    userif.tx_valid = 1'b0;
    busif.peer_tx = 1'b1;
    repeat (5) @(negedge clk);
    userif.rstn = 1'b1;
    busif.rstn  = 1'b1;
    repeat (5) @(negedge clk);

    $display("\n========== CAN TOP-LEVEL TX FIFO TEST ==========");
    top_test.run();

    // The top-level FIFO stress test deasserts tx_valid after its wraparound
    // write has been accepted. Reset clears the remaining queued test data.
    @(negedge clk);
    userif.rstn = 1'b0;
    busif.rstn  = 1'b0;
    userif.tx_valid = 1'b0;
    busif.peer_tx = 1'b1;
    repeat (3) @(negedge clk);

    $display("\n========== FINAL VERIFICATION SUMMARY ==========");
    rx_sb.report();
    cov.report();
    $display("BIT TESTS: PASS=%0d FAIL=%0d", bit_test.pass_count, bit_test.fail_count);
    $display("PACKET TESTS: PASS=%0d FAIL=%0d", packet_test.pass_count, packet_test.fail_count);
    $display("TOP TESTS: ACCEPTED=%0d FAIL=%0d", top_test.accepted_count, top_test.fail_count);
    $display("================================================\n");
    $finish;
  end
endmodule
