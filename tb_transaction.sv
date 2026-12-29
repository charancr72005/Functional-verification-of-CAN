
`include "can_transaction.sv"

module tb_transaction;

  can_transaction tr;

  initial begin

    tr = new();

    $display("\n========== CAN TRANSACTION TEST ==========");

    // Run 100 randomized transactions
    repeat (100) begin

      if (!tr.randomize())
        $fatal(1, "Randomization failed");

      // Check ID length
      if (tr.ide == 0 && tr.id.size() != 11)
        $fatal(1, "Standard ID must contain 11 bits");

      if (tr.ide == 1 && tr.id.size() != 29)
        $fatal(1, "Extended ID must contain 29 bits");

      // Check DLC
      if (tr.dlc > 8)
        $fatal(1, "DLC out of range");

      // Check remote frame
      if (tr.rtr == 1 && tr.data != 0)
        $fatal(1, "Remote frame contains data");

      tr.display();

    end

    $display("\n========== ALL 100 TESTS PASSED ==========");

    $finish;

  end

endmodule
