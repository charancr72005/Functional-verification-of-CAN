class can_bus_driver;
  localparam PTS=34;
  localparam PBS1=5;
  localparam PBS2=10;
  localparam Total = 1+PTS+PBS1+PBS2;
  virtual can_bus_if.PEER peerif;
  function new(virtual can_bus_if.PEER peerif);
    this.peerif = peerif;
    endfunction 
  task drive_bit(input bit data);
    @(negedge peerif.clk);
    peerif.peer_tx = data;
    repeat(Total)
      @(negedge peerif.clk);
  endtask 
  
  task drive_frame(input bit frame[$]);
    for(int i=0;i<frame.size();i++)begin 
      drive_bit(frame[i]);
    end 
    peerif.peer_tx=1'b1;
  endtask
  task respond_to_one_ack(input int timeout_cycles = 1000000);

    bit found;

    found = 1'b0;
    peerif.peer_tx = 1'b1;

    // Wait until the DUT enters its actual TX_ACK state.
    for (int i = 0; i < timeout_cycles; i++) begin

        @(negedge peerif.clk);

        if (peerif.ack_slot === 1'b1) begin
            found = 1'b1;
            break;
        end

    end

    if (!found) begin
        $error("ACK DRIVER: TX_ACK state was not observed");
    end
    else begin

        // Dominant bit: acknowledge the DUT's transmission.
        peerif.peer_tx = 1'b0;

        // Wait for the actual bit-layer sampling event.
        @(posedge peerif.req);

        $display("ACK DRIVER: Dominant ACK driven and sampled");

        // Release the bus after the ACK sample.
        @(negedge peerif.clk);
        peerif.peer_tx = 1'b1;

    end

endtask
endclass
      