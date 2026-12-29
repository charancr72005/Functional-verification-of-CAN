`include "can_user_if.sv"
`include "can_bus_if.sv"

`include "can_transaction.sv"
`include "can_crc_model.sv"
`include "can_frame_generator.sv"
`include "can_frame_decoder.sv"

`include "can_bus_driver.sv"
`include "can_bus_monitor.sv"
`include "tx_driver.sv"
`include "rx_monitor.sv"

`include "rx_scoreboard.sv"
`include "tx_scoreboard.sv"

`include "can_coverage.sv"

`include "bit_checker.sv"
`include "packet_checker.sv"
`include "top_checker.sv"

`include "bit_tests.sv"
`include "packet_tests.sv"
`include "top_tests.sv"

`include "tb_top.sv"