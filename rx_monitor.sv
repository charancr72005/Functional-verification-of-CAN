class rx_monitor;

  virtual can_user_if.MONITOR rxif;

  bit [7:0] rx_payload[$];
  bit [28:0] rx_id;
  bit rx_ide;
  bit rx_last;

  function new(virtual can_user_if.MONITOR rxif);
    this.rxif = rxif;
  endfunction

  task monitor_rx();

    rx_payload.delete();
    rx_id = '0;
    rx_ide = 1'b0;

    wait(rxif.rstn == 1'b1);

    forever begin

      @(posedge rxif.clk);

      if (rxif.rx_valid) begin

        // Capture CAN identifier and frame format
        rx_id = rxif.rx_id;
        rx_ide = rxif.rx_ide;

        // Capture received payload byte
        rx_payload.push_back(rxif.rx_data);

        // Check for final byte
        if (rxif.rx_last) begin

          $display("========== RX MONITOR ==========");
          $display("RX ID      : %h", rx_id);
          $display("RX IDE     : %b", rx_ide);
          $display("RX PAYLOAD : %p", rx_payload);
          $display("RX LENGTH  : %0d bytes", rx_payload.size());
          $display("================================");

          break;

        end

      end

    end

  endtask

endclass