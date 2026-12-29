// Functional coverage for actual CAN RX stimulus and observed outcomes.
// Classical CAN DLC values 9..15 are reserved/implementation-specific, so they
// are excluded from the normal functional coverage goal.
class can_coverage;
  bit        c_ide;
  bit        c_rtr;
  bit [3:0]  c_dlc;
  bit        c_accepted;
  bit        c_crc_ok;
  bit        c_ack_seen;

  covergroup can_frame_cg;
    option.per_instance = 1;
    option.goal = 100;

    cp_ide: coverpoint c_ide {
      bins standard = {1'b0};
      bins extended = {1'b1};
    }

    cp_rtr: coverpoint c_rtr {
      bins data_frame   = {1'b0};
      bins remote_frame = {1'b1};
    }

    cp_dlc: coverpoint c_dlc {
      bins zero          = {0};
      bins one           = {1};
      bins two_to_four   = {[2:4]};
      bins five_to_seven = {[5:7]};
      bins eight         = {8};
      ignore_bins reserved = {[9:15]};
    }

    cp_filter: coverpoint c_accepted {
      bins rejected = {1'b0};
      bins accepted = {1'b1};
    }

    cp_crc: coverpoint c_crc_ok {
      bins bad  = {1'b0};
      bins good = {1'b1};
    }

    cp_ack: coverpoint c_ack_seen {
      bins no_ack = {1'b0};
      bins ack    = {1'b1};
    }

    format_x_filter: cross cp_ide, cp_filter;
    type_x_dlc: cross cp_rtr, cp_dlc;
    crc_x_filter: cross cp_crc, cp_filter;
  endgroup

  function new();
    can_frame_cg = new();
  endfunction

  // accepted means the identifier/type matches the applicable can_top
  // acceptance policy. crc_ok describes the generated frame's CRC validity.
  // ack_seen is measured from the sampled bus during the ACK slot.
  function void sample_frame(
    input bit ide,
    input bit rtr,
    input bit [3:0] dlc,
    input bit accepted,
    input bit crc_ok,
    input bit ack_seen
  );
    c_ide      = ide;
    c_rtr      = rtr;
    c_dlc      = dlc;
    c_accepted = accepted;
    c_crc_ok   = crc_ok;
    c_ack_seen = ack_seen;
    can_frame_cg.sample();
  endfunction

  function real get_coverage();
    return can_frame_cg.get_coverage();
  endfunction

  function void report();
    $display("CAN FUNCTIONAL COVERAGE: %0.2f%%", get_coverage());
  endfunction
endclass
