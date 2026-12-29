// Bit-layer checker. Connect to can_level_bit.req/rbit and the resolved CAN bus.
module bit_checker (
  input logic clk,
  input logic rstn,
  input logic can_bus,
  input logic can_tx,
  input logic req,
  input logic rbit
);
  logic req_d;

  always_ff @(posedge clk or negedge rstn) begin
    if (!rstn) begin
      req_d <= 1'b0;
    end else begin
      // req is generated as a one-clock pulse by can_level_bit.
      if (req_d && req)
        $error("BIT CHECKER: req remained high for more than one clock");

      // The sampled bit must be a known binary value whenever req is asserted.
      if (req && (rbit !== 1'b0) && (rbit !== 1'b1))
        $error("BIT CHECKER: rbit is X/Z when req is asserted");

      if ((can_bus !== 1'b0) && (can_bus !== 1'b1))
        $error("BIT CHECKER: resolved CAN bus is X/Z");

      if ((can_tx !== 1'b0) && (can_tx !== 1'b1))
        $error("BIT CHECKER: DUT CAN TX is X/Z");

      req_d <= req;
    end
  end
endmodule
