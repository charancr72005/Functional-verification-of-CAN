// Assertions and assertion-based coverage for can_top.
// Internal signals are connected from tb_top using hierarchical references.
module top_checker (
  input logic clk,
  input logic rstn,

  input logic tx_valid,
  input logic tx_ready,
  input logic [31:0] tx_data,
  input logic rx_valid,
  input logic rx_last,
  input logic [7:0] rx_data,
  input logic [28:0] rx_id,
  input logic rx_ide,

  input logic full,
  input logic empty,
  input logic rdready,
  input logic buff_valid,
  input logic buff_ready,
  input logic rdack,
  input logic [10:0] wptr,
  input logic [10:0] rptr,
  input logic [31:0] buff_data,
  input logic [31:0] pkt_tx_data,

  input logic pkt_rx_valid,
  input logic [28:0] pkt_rx_id,
  input logic pkt_rx_ide,
  input logic pkt_rx_rtr,
  input logic pkt_rx_ack,
  input logic r_rtr_req,
  input logic t_rtr_req,
  input logic [3:0] r_cnt,
  input logic [3:0] r_len,

  input logic pkt_txing,
  input logic pkt_tx_done,
  input logic pkt_tx_acked,
  input logic [1:0] t_retry_cnt
);
  localparam logic [10:0] LOCAL_ID = 11'h456;
  localparam logic [10:0] SHORT_FILTER = 11'h123;
  localparam logic [10:0] SHORT_MASK = 11'h7ff;
  localparam logic [28:0] LONG_FILTER = 29'h12345678;
  localparam logic [28:0] LONG_MASK = 29'h1fffffff;

  logic burst_active;
  logic [29:0] burst_metadata;

  // ------------------------------------------------------------------------
  // FIFO ready/valid and pointer assertions
  // ------------------------------------------------------------------------
  a_ready_is_not_full: assert property (
    @(posedge clk) disable iff (!rstn)
    tx_ready == !full
  ) else $error("TOP ASSERT: tx_ready must be the inverse of full");

  a_wptr_increments_on_handshake: assert property (
    @(posedge clk) disable iff (!rstn)
    ($past(rstn) && $past(tx_valid && tx_ready)) |->
      (wptr == ($past(wptr) + 11'd1))
  ) else $error("TOP ASSERT: wptr did not increment after accepted write");

  a_wptr_holds_without_handshake: assert property (
    @(posedge clk) disable iff (!rstn)
    ($past(rstn) && $past(!(tx_valid && tx_ready))) |-> $stable(wptr)
  ) else $error("TOP ASSERT: wptr changed without accepted write");

  a_no_write_when_full: assert property (
    @(posedge clk) disable iff (!rstn)
    (tx_valid && full) |=> $stable(wptr)
  ) else $error("TOP ASSERT: FIFO wrote while full");

  a_tx_stable_during_backpressure: assert property (
    @(posedge clk) disable iff (!rstn)
    (tx_valid && !tx_ready) |=> (tx_valid && $stable(tx_data))
  ) else $error("TOP ASSERT: producer changed valid/data while stalled");

  a_rptr_increments_on_fifo_pop: assert property (
    @(posedge clk) disable iff (!rstn)
    ($past(rstn) && $past(!empty && rdready)) |->
      (rptr == ($past(rptr) + 11'd1))
  ) else $error("TOP ASSERT: rptr did not increment after FIFO pop");

  a_rptr_holds_without_pop: assert property (
    @(posedge clk) disable iff (!rstn)
    ($past(rstn) && $past(empty || !rdready)) |-> $stable(rptr)
  ) else $error("TOP ASSERT: rptr changed without FIFO pop");

  a_buff_valid_pipeline: assert property (
    @(posedge clk) disable iff (!rstn)
    $past(rstn) |->
      (buff_valid == $past((!empty) || (!rdready)))
  ) else $error("TOP ASSERT: buff_valid pipeline mismatch");

  a_rdack_pipeline: assert property (
    @(posedge clk) disable iff (!rstn)
    $past(rstn) |-> (rdack == $past(!empty && rdready))
  ) else $error("TOP ASSERT: rdack pipeline mismatch");

  // ------------------------------------------------------------------------
  // TX packet control assertions
  // ------------------------------------------------------------------------
  a_ack_requires_done: assert property (
    @(posedge clk) disable iff (!rstn)
    pkt_tx_acked |-> pkt_tx_done
  ) else $error("TOP ASSERT: pkt_tx_acked without pkt_tx_done");

  a_tx_done_is_pulse: assert property (
    @(posedge clk) disable iff (!rstn)
    pkt_tx_done |=> !pkt_tx_done
  ) else $error("TOP ASSERT: pkt_tx_done lasted more than one cycle");

  a_buff_ready_is_pulse: assert property (
    @(posedge clk) disable iff (!rstn)
    buff_ready |=> !buff_ready
  ) else $error("TOP ASSERT: buff_ready lasted more than one cycle");

  a_pkt_tx_starts_on_request_or_data: assert property (
    @(posedge clk) disable iff (!rstn)
    ($past(rstn) && $past(!pkt_txing && (t_rtr_req || buff_valid))) |-> pkt_txing
  ) else $error("TOP ASSERT: packet TX did not start on request/data");

  a_pkt_tx_stops_after_ack_or_retry_limit: assert property (
    @(posedge clk) disable iff (!rstn)
    ($past(rstn) && $past(pkt_tx_done &&
      (pkt_tx_acked || (t_retry_cnt == 2'd3)))) |-> !pkt_txing
  ) else $error("TOP ASSERT: packet TX did not stop after ACK/retry limit");

  a_retry_count_increments: assert property (
    @(posedge clk) disable iff (!rstn)
    ($past(rstn) && $past(pkt_tx_done && !pkt_tx_acked &&
      (t_retry_cnt < 2'd3))) |->
      (t_retry_cnt == ($past(t_retry_cnt) + 2'd1))
  ) else $error("TOP ASSERT: retry counter did not increment");

  a_retry_count_resets_when_idle: assert property (
    @(posedge clk) disable iff (!rstn)
    ($past(rstn) && $past(!pkt_txing)) |-> (t_retry_cnt == 2'd0)
  ) else $error("TOP ASSERT: retry counter did not reset while TX idle");

  a_tx_data_loads_from_fifo: assert property (
    @(posedge clk) disable iff (!rstn)
    ($past(rstn) && $past(!pkt_txing && (t_rtr_req || buff_valid) && buff_valid)) |->
      (pkt_tx_data == $past(buff_data))
  ) else $error("TOP ASSERT: pkt_tx_data did not load FIFO data");

  // ------------------------------------------------------------------------
  // RX filter / response / application-output assertions
  // ------------------------------------------------------------------------
  a_rx_ack_only_for_accepted_frame: assert property (
    @(posedge clk) disable iff (!rstn)
    pkt_rx_ack |-> $past(
      pkt_rx_valid &&
      ((pkt_rx_rtr && !pkt_rx_ide && (pkt_rx_id[10:0] == LOCAL_ID)) ||
       (!pkt_rx_rtr && !pkt_rx_ide &&
        ((pkt_rx_id[10:0] & SHORT_MASK) == (SHORT_FILTER & SHORT_MASK))) ||
       (!pkt_rx_rtr && pkt_rx_ide &&
        ((pkt_rx_id & LONG_MASK) == (LONG_FILTER & LONG_MASK)))
      )
    )
  ) else $error("TOP ASSERT: ACK requested for a frame that should be filtered");

  a_remote_request_only_for_local_id: assert property (
    @(posedge clk) disable iff (!rstn)
    r_rtr_req |-> $past(pkt_rx_valid && pkt_rx_rtr && !pkt_rx_ide &&
                        (pkt_rx_id[10:0] == LOCAL_ID))
  ) else $error("TOP ASSERT: remote response request from nonmatching frame");

  a_rx_last_requires_valid: assert property (
    @(posedge clk) disable iff (!rstn)
    rx_last |-> rx_valid
  ) else $error("TOP ASSERT: rx_last asserted without rx_valid");

  a_rx_data_known: assert property (
    @(posedge clk) disable iff (!rstn)
    rx_valid |-> !$isunknown({rx_data, rx_id, rx_ide})
  ) else $error("TOP ASSERT: RX data/metadata contains X or Z while valid");

  a_rx_valid_matches_previous_count: assert property (
    @(posedge clk) disable iff (!rstn)
    rx_valid |-> ($past(r_cnt) != 4'd0 && $past(r_cnt) <= $past(r_len))
  ) else $error("TOP ASSERT: rx_valid inconsistent with previous byte counter");

  // Metadata must remain constant during one byte stream.
  always_ff @(posedge clk or negedge rstn) begin
    if (!rstn) begin
      burst_active    <= 1'b0;
      burst_metadata <= '0;
    end else if (rx_valid) begin
      if (!burst_active) begin
        burst_active    <= 1'b1;
        burst_metadata <= {rx_id, rx_ide};
      end else if ({rx_id, rx_ide} !== burst_metadata) begin
        $error("TOP ASSERT: RX ID/IDE changed within one packet");
      end

      if (rx_last)
        burst_active <= 1'b0;
    end
  end

  // ------------------------------------------------------------------------
  // Assertion coverage: these bins show whether the scenarios occurred.
  // ------------------------------------------------------------------------
  c_fifo_empty:        cover property (@(posedge clk) disable iff (!rstn) empty);
  c_fifo_nonempty:     cover property (@(posedge clk) disable iff (!rstn) !empty);
  c_fifo_full:         cover property (@(posedge clk) disable iff (!rstn) full);
  c_write_accept:      cover property (@(posedge clk) disable iff (!rstn) tx_valid && tx_ready);
  c_write_blocked:     cover property (@(posedge clk) disable iff (!rstn) tx_valid && full);
  c_fifo_pop:          cover property (@(posedge clk) disable iff (!rstn) !empty && rdready);
  c_fifo_read_blocked: cover property (@(posedge clk) disable iff (!rstn) !empty && !rdready);
  c_buff_valid:        cover property (@(posedge clk) disable iff (!rstn) buff_valid);
  c_buff_ready:        cover property (@(posedge clk) disable iff (!rstn) buff_ready);
  c_rdack:             cover property (@(posedge clk) disable iff (!rstn) rdack);
  c_wrap_write:        cover property (@(posedge clk) disable iff (!rstn)
                          tx_valid && tx_ready && (wptr[9:0] == 10'd0));

  c_std_data_accept: cover property (@(posedge clk) disable iff (!rstn)
    pkt_rx_valid && !pkt_rx_rtr && !pkt_rx_ide &&
    ((pkt_rx_id[10:0] & SHORT_MASK) == (SHORT_FILTER & SHORT_MASK)));
  c_std_data_reject: cover property (@(posedge clk) disable iff (!rstn)
    pkt_rx_valid && !pkt_rx_rtr && !pkt_rx_ide &&
    ((pkt_rx_id[10:0] & SHORT_MASK) != (SHORT_FILTER & SHORT_MASK)));
  c_ext_data_accept: cover property (@(posedge clk) disable iff (!rstn)
    pkt_rx_valid && !pkt_rx_rtr && pkt_rx_ide &&
    ((pkt_rx_id & LONG_MASK) == (LONG_FILTER & LONG_MASK)));
  c_ext_data_reject: cover property (@(posedge clk) disable iff (!rstn)
    pkt_rx_valid && !pkt_rx_rtr && pkt_rx_ide &&
    ((pkt_rx_id & LONG_MASK) != (LONG_FILTER & LONG_MASK)));
  c_remote_local: cover property (@(posedge clk) disable iff (!rstn)
    pkt_rx_valid && pkt_rx_rtr && !pkt_rx_ide && pkt_rx_id[10:0] == LOCAL_ID);
  c_remote_nonlocal: cover property (@(posedge clk) disable iff (!rstn)
    pkt_rx_valid && pkt_rx_rtr && !pkt_rx_ide && pkt_rx_id[10:0] != LOCAL_ID);
  c_rx_byte: cover property (@(posedge clk) disable iff (!rstn) rx_valid);
  c_rx_last: cover property (@(posedge clk) disable iff (!rstn) rx_valid && rx_last);

  c_pkt_tx_busy: cover property (@(posedge clk) disable iff (!rstn) pkt_txing);
  c_pkt_tx_done: cover property (@(posedge clk) disable iff (!rstn) pkt_tx_done);
  c_pkt_tx_acked: cover property (@(posedge clk) disable iff (!rstn)
                                   pkt_tx_done && pkt_tx_acked);
  c_retry_increment: cover property (@(posedge clk) disable iff (!rstn)
                                     pkt_tx_done && !pkt_tx_acked && t_retry_cnt < 3);
  c_retry_limit: cover property (@(posedge clk) disable iff (!rstn)
                                 pkt_tx_done && !pkt_tx_acked && t_retry_cnt == 3);
  c_remote_response: cover property (@(posedge clk) disable iff (!rstn) r_rtr_req);

  // ------------------------------------------------------------------------
  // Functional covergroup for top-level FIFO and packet control behaviour.
  // ------------------------------------------------------------------------
  covergroup top_fifo_cg @(posedge clk);
    option.per_instance = 1;
    cp_full:       coverpoint full       iff (rstn) { bins no = {0}; bins yes = {1}; }
    cp_empty:      coverpoint empty      iff (rstn) { bins no = {0}; bins yes = {1}; }
    cp_rdready:    coverpoint rdready    iff (rstn) { bins no = {0}; bins yes = {1}; }
    cp_buff_valid: coverpoint buff_valid iff (rstn) { bins no = {0}; bins yes = {1}; }
    cp_buff_ready: coverpoint buff_ready iff (rstn) { bins no = {0}; bins yes = {1}; }
    cp_pkt_txing:  coverpoint pkt_txing  iff (rstn) { bins no = {0}; bins yes = {1}; }
    cp_retry:      coverpoint t_retry_cnt iff (rstn) {
      bins retry0 = {0}; bins retry1 = {1}; bins retry2 = {2}; bins retry3 = {3};
    }
    cp_rx_count: coverpoint r_cnt iff (rstn) {
      bins idle = {0}; bins active = {[1:8]};
    }
    cross_full_ready: cross cp_full, cp_rdready;
    cross_tx_retry: cross cp_pkt_txing, cp_retry;
  endgroup

  top_fifo_cg top_cg = new();
endmodule
