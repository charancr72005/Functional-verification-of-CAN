

interface can_user_if(input logic clk);
  logic rstn;
  logic tx_valid;
  logic tx_ready;
  logic [31:0]tx_data;
  
  logic rx_valid;
  logic rx_last;
  logic [7:0]rx_data;
  logic [28:0] rx_id;
  logic rx_ide;
  
  
  modport MONITOR(input clk,rstn,tx_valid,tx_ready,tx_data,rx_valid,rx_last,rx_data,rx_id,rx_ide);
  modport DUT(input clk,rstn,tx_valid,tx_data,output tx_ready,rx_valid,rx_last,rx_data,rx_id,rx_ide);
  modport DRIVER(input tx_ready,clk,rstn ,output tx_valid,tx_data);
endinterface
  
  
  