class tx_driver;

  can_transaction can_trans;
  virtual can_user_if.DRIVER txif;

  function new(virtual can_user_if.DRIVER txif);
    this.txif = txif;
  endfunction

  task main();

    can_trans = new();

    // Randomize transaction
    if (!can_trans.randomize()) begin
      $fatal(1, "Transaction randomization failed");
    end

    // Wait for reset release
    wait(txif.rstn == 1'b1);

    // Drive data before asserting valid
    @(negedge txif.clk);
    txif.tx_data = can_trans.data[31:0];
    txif.tx_valid = 1'b1;

    // Wait for valid-ready handshake
    do begin
      @(posedge txif.clk);
    end while (txif.tx_ready !== 1'b1);

    // Deassert valid after handshake
    @(negedge txif.clk);
    txif.tx_valid = 1'b0;

  endtask

endclass