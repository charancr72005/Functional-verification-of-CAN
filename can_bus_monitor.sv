class can_bus_monitor;

  virtual can_bus_if.MONITOR monif;

  bit frame_bits[$];
  bit data;

  function new(virtual can_bus_if.MONITOR monif);
    this.monif = monif;
  endfunction

  // Capture one sampled CAN bit
  task monitor_bit(output bit data);

    @(posedge monif.clk);

    while (monif.req !== 1'b1)
      @(posedge monif.clk);

    data = monif.rbit;

  endtask

  // Capture a complete CAN frame
  task monitor_frame();

    frame_bits.delete();

    // Wait for dominant SOF
    wait(monif.can_bus === 1'b0);

    // Capture SOF and subsequent sampled bits
    do begin
      monitor_bit(data);
      frame_bits.push_back(data);
    end while (data !== 1'b1);

  endtask

endclass