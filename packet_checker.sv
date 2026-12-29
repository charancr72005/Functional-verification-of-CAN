// Packet-layer checker. Signals are observed hierarchically from can_level_packet.
module packet_checker (
  input logic clk,
  input logic rstn,
  input logic bit_req,
  input logic tx_done,
  input logic tx_acked,
  input logic rx_valid,
  input logic [3:0] stat

);
  logic bit_req_d;
  logic tx_done_d;
  logic rx_valid_d;
  

  always_ff @(posedge clk or negedge rstn) begin
    if (!rstn) begin
      bit_req_d  <= 1'b0;
      tx_done_d  <= 1'b0;
      rx_valid_d <= 1'b0;
    end else begin
      if (bit_req_d && bit_req)
        $error("PACKET CHECKER: bit_req is wider than one clock");

      // tx_acked is meaningful only in the cycle that tx_done is asserted.
      if (tx_acked && !tx_done)
        $error("PACKET CHECKER: tx_acked asserted without tx_done");

      if (tx_done_d && tx_done)
        $error("PACKET CHECKER: tx_done was not a one-cycle pulse");

      if (rx_valid_d && rx_valid)
        $error("PACKET CHECKER: packet-level rx_valid was not a one-cycle pulse");

      bit_req_d  <= bit_req;
      tx_done_d  <= tx_done;
      rx_valid_d <= rx_valid;
    end
  end
  // ============================================================
// PACKET LEVEL ASSERTIONS
// ============================================================

// 1. FSM state must not change without a bit request
property p_state_stable_without_req;
    @(posedge clk) disable iff (!rstn)
    !bit_req |=> $stable(stat);
endproperty

a_state_stable_without_req:
    assert property (p_state_stable_without_req)
    else $error("PACKET ASSERTION: FSM changed without bit_req");


// 2. TX acknowledgement must imply TX completion
property p_ack_requires_done;
    @(posedge clk) disable iff (!rstn)
    tx_acked |-> tx_done;
endproperty

a_ack_requires_done:
    assert property (p_ack_requires_done)
    else $error("PACKET ASSERTION: tx_acked without tx_done");


// 3. TX completion must occur in TX_EOF
property p_tx_done_state;
    @(posedge clk) disable iff (!rstn)
    tx_done |-> (stat == 4'd7);
endproperty

a_tx_done_state:
    assert property (p_tx_done_state)
    else $error("PACKET ASSERTION: tx_done outside TX_EOF");


// 4. TX completion must be a one-cycle pulse
property p_tx_done_pulse;
    @(posedge clk) disable iff (!rstn)
    tx_done |=> !tx_done;
endproperty

a_tx_done_pulse:
    assert property (p_tx_done_pulse)
    else $error("PACKET ASSERTION: tx_done wider than one cycle");


// 5. TX ACK must be a one-cycle pulse
property p_tx_acked_pulse;
    @(posedge clk) disable iff (!rstn)
    tx_acked |=> !tx_acked;
endproperty

a_tx_acked_pulse:
    assert property (p_tx_acked_pulse)
    else $error("PACKET ASSERTION: tx_acked wider than one cycle");


// 6. RX valid must be a one-cycle pulse
property p_rx_valid_pulse;
    @(posedge clk) disable iff (!rstn)
    rx_valid |=> !rx_valid;
endproperty

a_rx_valid_pulse:
    assert property (p_rx_valid_pulse)
    else $error("PACKET ASSERTION: rx_valid wider than one cycle");


// 7. TX_ACK must transition to TX_EOF
property p_tx_ack_transition;
    @(posedge clk) disable iff (!rstn)
    (stat == 4'd6 && bit_req) |=> (stat == 4'd7);
endproperty

a_tx_ack_transition:
    assert property (p_tx_ack_transition)
    else $error("PACKET ASSERTION: TX_ACK did not transition to TX_EOF");


// 8. TX_ACK_DEL must leave the delimiter state
property p_tx_ack_del_transition;
    @(posedge clk) disable iff (!rstn)
    (stat == 4'd5 && bit_req) |=> 
        ((stat == 4'd6) || (stat == 4'd7));
endproperty

a_tx_ack_del_transition:
    assert property (p_tx_ack_del_transition)
    else $error("PACKET ASSERTION: Invalid TX_ACK_DEL transition");


// 9. RX_DATA must not transition directly to IDLE
property p_rx_data_transition;
    @(posedge clk) disable iff (!rstn)
    (stat == 4'd12 && bit_req) |=> 
        (stat == 4'd12 || stat == 4'd13 || stat == 4'd15);
endproperty

a_rx_data_transition:
    assert property (p_rx_data_transition)
    else $error("PACKET ASSERTION: Unexpected RX_DATA transition");


// 10. RX CRC processing must eventually reach RX_ACK
property p_rx_crc_transition;
    @(posedge clk) disable iff (!rstn)
    (stat == 4'd13 && bit_req) |=> 
        (stat == 4'd13 || stat == 4'd14 || stat == 4'd1 || stat == 4'd15);
endproperty

a_rx_crc_transition:
    assert property (p_rx_crc_transition)
    else $error("PACKET ASSERTION: Unexpected RX_CRC transition");
endmodule
