interface can_bus_if(input logic clk);
    logic rstn;
    logic peer_tx;
    logic dut_tx;
    logic req;
    logic rbit;

    // Indicates that the packet controller is in TX_ACK.
    logic ack_slot;

    wire can_bus = peer_tx & dut_tx;

    modport MONITOR(
        input clk, rstn, peer_tx, dut_tx,
        can_bus, req, rbit, ack_slot
    );

    modport PEER(
        input can_bus, clk, rstn, dut_tx,
        req, ack_slot,
        output peer_tx
    );
endinterface