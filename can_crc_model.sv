class can_crc_model;
  
  bit [14:0] crc = 15'd0;
  bit feedback;

  function bit [14:0] crc_calculate(input bit frame[$]);

    crc = 15'd0;

    for (int i = 0; i < frame.size(); i++) begin
      feedback = crc[14] ^ frame[i];
      crc = crc << 1;

      if (feedback == 1) begin
        crc = crc ^ 15'h4599;
      end
    end

    return crc;
  endfunction

 

 function bit crc_check(input bit frame[$]);
  crc = 15'd0;

  for (int i = 0; i < frame.size(); i++) begin
    feedback = crc[14] ^ frame[i];
    crc = crc << 1;

    if (feedback == 1) begin
      crc = crc ^ 15'h4599;
    end
  end

  if (crc == 15'd0)
    return 1'b1;
  else
    return 1'b0;
endfunction
  function void crc_append(ref bit frame[$]);

  // Calculate CRC using the frame bits
  crc_calculate(frame);

  // Append 15 CRC bits, MSB first
  for (int i = 14; i >= 0; i--) begin
    frame.push_back(crc[i]);
  end

endfunction
endclass