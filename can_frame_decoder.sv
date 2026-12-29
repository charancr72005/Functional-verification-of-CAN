class can_frame_decoder;

  can_transaction can_trans;
  bit frame_bits[$];

  int index;
  int data_bytes;

  function new();
    can_trans = new();
  endfunction

  function bit decode_frame(input bit frame[$]);

    index = 0;
    can_trans = new();

    // Check minimum frame length
    if (frame.size() < 19) begin
      $error("Invalid CAN frame: Frame too short");
      return 1'b0;
    end

    // Skip SOF
    if (frame[index] != 1'b0) begin
      $error("Invalid SOF");
      return 1'b0;
    end
    index++;

    // Extract first 11 identifier bits
    if (!can_trans.id.size())
      can_trans.id = new[11];

    for (int i = 0; i < 11; i++) begin
      can_trans.id[i] = frame[index++];
    end

    // Read RTR / SRR
    can_trans.rtr = frame[index++];

    // Read IDE
    can_trans.ide = frame[index++];

    if (can_trans.ide == 1'b1) begin

      // Extended frame: first bit was SRR, not RTR
      can_trans.rtr = frame[index - 2];

      // Extract remaining 18 identifier bits
      can_trans.id = new[29](can_trans.id);

      for (int i = 11; i < 29; i++) begin
        can_trans.id[i] = frame[index++];
      end

      // Actual RTR bit
      can_trans.rtr = frame[index++];

      // Skip reserved bits
      index += 2;

    end
    else begin

      // Standard frame: skip r0
      index++;

    end

    // Extract DLC
    can_trans.dlc = 4'd0;

    for (int i = 3; i >= 0; i--) begin
      can_trans.dlc[i] = frame[index++];
    end

    if (can_trans.dlc > 8) begin
      $error("Invalid DLC");
      return 1'b0;
    end

    // Extract payload
    can_trans.data = 64'd0;

    if (can_trans.rtr == 0) begin

      data_bytes = can_trans.dlc;

      if (frame.size() < index + (data_bytes * 8)) begin
        $error("Incomplete CAN payload");
        return 1'b0;
      end

      for (int i = 0; i < data_bytes; i++) begin
        for (int j = 7; j >= 0; j--) begin
          can_trans.data[(i * 8) + j] = frame[index++];
        end
      end

    end

    return 1'b1;

  endfunction

endclass