
class can_frame_generator;

  // Queue to store generated CAN frame bits
  bit frame_bits[$];

  // Append one bit to the frame
  function void append_bit(input bit b);
    frame_bits.push_back(b);
  endfunction


  // Generate CAN frame fields
  function void generate_frame(input can_transaction tr);

    int i;

    // Clear previous frame
    frame_bits.delete();

    // ---------------- SOF ----------------
    append_bit(1'b0);


    // ------------ ARBITRATION FIELD ------------

    if (tr.ide == 1'b0) begin

      // Standard CAN: 11-bit identifier
      for (i = 0; i < 11; i++)
        append_bit(tr.id[i]);

      // RTR
      append_bit(tr.rtr);

      // IDE = 0
      append_bit(1'b0);

      // Reserved bit r0
      append_bit(1'b0);

    end

    else begin

      // Extended CAN: first 11 identifier bits
      for (i = 0; i < 11; i++)
        append_bit(tr.id[i]);

      // SRR = 1
      append_bit(1'b1);

      // IDE = 1
      append_bit(1'b1);

      // Remaining 18 identifier bits
      for (i = 11; i < 29; i++)
        append_bit(tr.id[i]);

      // RTR
      append_bit(tr.rtr);

      // Reserved bits r1 and r0
      append_bit(1'b0);
      append_bit(1'b0);

    end


    // ------------ CONTROL FIELD ------------

    // DLC, MSB first
    for (i = 3; i >= 0; i--)
      append_bit(tr.dlc[i]);


    // ------------ DATA FIELD ------------

    // Remote frames do not contain a data field
    if (tr.rtr == 1'b0) begin

      // First data byte is data[63:56]
      for (i = 0; i < tr.dlc * 8; i++)
        append_bit(tr.data[63-i]);

    end

  endfunction


  // Display generated frame
  function void display_frame();

    $display("\n========== GENERATED CAN FRAME ==========");

    $write("FRAME: ");

    foreach (frame_bits[i])
      $write("%0b", frame_bits[i]);

    $display("");
    $display("Total bits: %0d", frame_bits.size());

    $display("=========================================");

  endfunction

endclass
