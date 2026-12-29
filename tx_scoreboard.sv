class tx_scoreboard;

  can_transaction expected_trans;
  can_transaction actual_trans;

  can_frame_decoder can_decoder;

  bit frame_bits[$];

  int pass_count = 0;
  int fail_count = 0;

  function new();
    can_decoder = new();
  endfunction

  task check_tx(
    input can_transaction expected_trans,
    input bit frame_bits[$]
  );

    // Decode the observed bus frame
    if (!can_decoder.decode_frame(frame_bits)) begin
      $error("TX SCOREBOARD: Frame decoding failed");
      fail_count++;
      return;
    end

    actual_trans = can_decoder.can_trans;

    // Compare identifier
    if (actual_trans.id != expected_trans.id) begin
      $error("TX SCOREBOARD: ID mismatch");
      fail_count++;
      return;
    end

    // Compare IDE
    if (actual_trans.ide != expected_trans.ide) begin
      $error("TX SCOREBOARD: IDE mismatch");
      fail_count++;
      return;
    end

    // Compare payload
    if (actual_trans.data[31:0] != expected_trans.data[31:0]) begin
      $error("TX SCOREBOARD: DATA mismatch");
      fail_count++;
      return;
    end

    pass_count++;

    $display("TX SCOREBOARD: PASS");

  endtask

  function void report();
    $display("========== TX SCOREBOARD ==========");
    $display("PASS COUNT : %0d", pass_count);
    $display("FAIL COUNT : %0d", fail_count);
    $display("===================================");
  endfunction

endclass