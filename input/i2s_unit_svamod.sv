////////////////////////////////////////////////////////////////////////////////////////////
//
// SystemVerilog assertion module file for control_unit
//
//    Contents:
//    1. X-Checks
//    2. Assumptions fro formal verification
//    3. Blackbox assertions
//    4. Whitebox assertions
//    5. Covergroups
//
////////////////////////////////////////////////////////////////////////////////////////////

`include "audioport.svh"

import audioport_pkg::*;
import audioport_util_pkg::*;

module i2s_unit_svamod
  (
   input logic 	      clk,
   input logic 	      rst_n,
   input logic 	      play_in,
   input logic [23:0] audio0_in,
   input logic [23:0] audio1_in,
   input logic 	      tick_in,
   input logic 	      req_out,
   input logic 	      sck_out,
   input logic 	      ws_out,
   input logic 	      sdo_out
`ifndef SYSTEMC_DUT,
   // mode_control
   input logic 	      play_mode,
   input logic 	      stop_pending,

   // sck_wave
   input logic [8:0]  cnt,
   input logic [2:0]  sck_phase,
   input logic [5:0]  sck_index,
   input logic 	      sck_int,
   input logic 	      sck_fall,

   // ws_wave
   input logic 	      ws_reg,
   input logic 	      ws_toggle,

   // audio_interface
   input logic [47:0] in_reg,

   // serial_data
   input logic [47:0] sh_reg,
   input logic 	      shift_pulse,

   // data_request / mode_control
   input logic 	      load_pulse,
   input logic 	      end_frame,
   input logic 	      req_pulse
`endif
   );

   default clocking cb @(posedge clk);
endclocking // cb
   
   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   // 1. X-checks
   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

   `xcheck(play_in);
   `xcheck(audio0_in);
   `xcheck(audio1_in);
   `xcheck(tick_in);
   `xcheck(req_out);
   `xcheck(sck_out);
   `xcheck(ws_out);
   `xcheck(sdo_out);

`ifndef SYSTEMC_DUT
   `xcheck(play_mode);
   `xcheck(stop_pending);

   `xcheck(cnt);
   `xcheck(sck_phase);
   `xcheck(sck_index);
   `xcheck(sck_int);
   `xcheck(sck_fall);

   `xcheck(ws_reg);
   `xcheck(ws_toggle);

   `xcheck(in_reg);

   `xcheck(sh_reg);
   `xcheck(shift_pulse);

   `xcheck(load_pulse);
   `xcheck(end_frame);
   `xcheck(req_pulse);
`endif

   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   // 2. Blackbox (functional) assumptions and assertions
   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

`ifdef design_top_is_i2s_unit

   property f_play_in_stable;
   @(posedge clk ) disable iff (rst_n == '0)
     !$stable(play_in) |=> $stable(play_in) [* 384];
   endproperty

   mf_play_in_stable: assume property(f_play_in_stable) else assert_error("mf_play_in_stable");
   cf_play_in_stable: cover property(f_play_in_stable);

   property f_tick_in_pulse;
      @(posedge clk ) disable iff (rst_n == '0)
	$rose(tick_in) |=> $fell(tick_in);
   endproperty

   mf_tick_in_pulse: assume property(f_tick_in_pulse) else assert_error("mf_tick_in_pulse");
   cf_tick_in_pulse: cover property(f_tick_in_pulse);

   property f_tick_in_play_only;
      @(posedge clk ) disable iff (rst_n == '0)
	!play_in |-> !tick_in;
   endproperty

   mf_tick_in_play_only: assume property(f_tick_in_play_only) else assert_error("mf_tick_in_play_only");
   cf_tick_in_play_only: cover property(f_tick_in_play_only);

`endif

   property f_req_out_pulse;
      @(posedge clk ) disable iff (rst_n == '0)
	$rose(req_out) |=> $fell(req_out);
   endproperty

   af_req_out_pulse: assert property(f_req_out_pulse) else assert_error("af_req_out_pulse");
   cf_req_out_pulse: cover property(f_req_out_pulse);

   property f_sck_start;
      @(posedge clk ) disable iff (rst_n == '0)
	$rose(play_in) |=> $rose(sck_out);
   endproperty

   af_sck_start: assert property(f_sck_start) else assert_error("af_sck_start");
   cf_sck_start: cover property(f_sck_start);

   property f_req_sck_align;
      @(posedge clk ) disable iff (rst_n == '0)
	$fell(req_out) |-> $fell(sck_out);
   endproperty

   af_req_sck_align: assert property(f_req_sck_align) else assert_error("af_req_sck_align");
   cf_req_sck_align: cover property(f_req_sck_align);

   property f_req_out_seen;
      @(posedge clk ) disable iff (rst_n == '0)
	($rose(play_in) || (play_in && $fell(ws_out))) ##1
	(play_in throughout ($fell(sck_out) [-> 1])) |-> $past(req_out);
   endproperty

   af_req_out_seen: assert property(f_req_out_seen) else assert_error("af_req_out_seen");
   cf_req_out_seen: cover property(f_req_out_seen);

   property f_sck_wave;
      @(posedge clk ) disable iff (rst_n == '0)
	$rose(sck_out) |=> (sck_out [*3] ##1 !sck_out[*4]) or
			   (sck_out [*1] ##1 !sck_out[*2]) or
			   $fell(sck_out);
   endproperty

   af_sck_wave: assert property(f_sck_wave) else assert_error("af_sck_wave");
   cf_sck_wave: cover property(f_sck_wave);

   property f_ws_change;
      @(posedge clk ) disable iff (rst_n == '0)
	!$stable(ws_out) |-> $fell(sck_out);
   endproperty

   af_ws_change: assert property(f_ws_change) else assert_error("af_ws_change");
   cf_ws_change: cover property(f_ws_change);

   property f_ws_wave;
      @(posedge clk ) disable iff (rst_n == '0)
	!ws_out throughout $rose(sck_out) [-> 24] |=> $rose(ws_out) [-> 1] ##1
	(ws_out throughout $rose(sck_out) [-> 24]);
   endproperty

   af_ws_wave: assert property(f_ws_wave) else assert_error("af_ws_wave");
   cf_ws_wave: cover property(f_ws_wave);

   property f_sdo_change;
      @(posedge clk ) disable iff (rst_n == '0)
	!$stable(sdo_out) && play_in |-> $fell(sck_out);
   endproperty

   af_sdo_change: assert property(f_sdo_change) else assert_error("af_sdo_change");
   cf_sdo_change: cover property(f_sdo_change);

   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   // 3. Whitebox (RTL) assertions
   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

`ifndef SYSTEMC_DUT

   property r_sck_phase_decode;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (sck_phase == cnt[2:0]);
   endproperty
   ar_sck_phase_decode: assert property(r_sck_phase_decode) else assert_error("ar_sck_phase_decode");

   property r_sck_index_decode;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (sck_index == cnt[8:3]);
   endproperty
   ar_sck_index_decode: assert property(r_sck_index_decode) else assert_error("ar_sck_index_decode");

   property r_sck_int_decode;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (sck_int == (sck_phase < 3'd4));
   endproperty
   ar_sck_int_decode: assert property(r_sck_int_decode) else assert_error("ar_sck_int_decode");

   property r_sck_fall_decode;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (sck_fall == (play_mode && (sck_phase == 3'd3)));
   endproperty
   ar_sck_fall_decode: assert property(r_sck_fall_decode) else assert_error("ar_sck_fall_decode");

   property r_load_pulse_decode;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (load_pulse == (sck_fall && (cnt == 9'd3)));
   endproperty
   ar_load_pulse_decode: assert property(r_load_pulse_decode) else assert_error("ar_load_pulse_decode");

   property r_shift_pulse_decode;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (shift_pulse == (sck_fall && !load_pulse));
   endproperty
   ar_shift_pulse_decode: assert property(r_shift_pulse_decode) else assert_error("ar_shift_pulse_decode");

   property r_end_frame_decode;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (end_frame == (sck_fall && (cnt == 9'd379)));
   endproperty
   ar_end_frame_decode: assert property(r_end_frame_decode) else assert_error("ar_end_frame_decode");

   property r_ws_toggle_decode;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (ws_toggle == (sck_fall && ((cnt == 9'd187) || (cnt == 9'd379))));
   endproperty
   ar_ws_toggle_decode: assert property(r_ws_toggle_decode) else assert_error("ar_ws_toggle_decode");

   property r_req_pulse_decode;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (req_pulse == (sck_fall && (cnt == 9'd379) && play_in));
   endproperty
   ar_req_pulse_decode: assert property(r_req_pulse_decode) else assert_error("ar_req_pulse_decode");

   property r_sck_out_conn;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (sck_out == (play_mode && sck_int));
   endproperty
   ar_sck_out_conn: assert property(r_sck_out_conn) else assert_error("ar_sck_out_conn");

   property r_ws_out_conn;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (ws_out == (play_mode && ws_reg));
   endproperty
   ar_ws_out_conn: assert property(r_ws_out_conn) else assert_error("ar_ws_out_conn");

   property r_req_out_conn;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (req_out == req_pulse);
   endproperty
   ar_req_out_conn: assert property(r_req_out_conn) else assert_error("ar_req_out_conn");

   property r_sdo_out_conn;
      @(posedge clk) disable iff (rst_n == '0)
        1'b1 |-> (sdo_out == sh_reg[47]);
   endproperty
   ar_sdo_out_conn: assert property(r_sdo_out_conn) else assert_error("ar_sdo_out_conn");

   property r_cnt_hold_in_standby;
      @(posedge clk) disable iff (rst_n == '0)
        (!play_mode) |-> (cnt == 9'd0) && $stable(cnt);
   endproperty
   ar_cnt_hold_in_standby: assert property(r_cnt_hold_in_standby) else assert_error("ar_cnt_hold_in_standby");

   property r_cnt_increments_in_play;
      @(posedge clk) disable iff (rst_n == '0)
        (play_mode && (cnt != 9'd383)) |=> (cnt == ($past(cnt) + 9'd1));
   endproperty
   ar_cnt_increments_in_play: assert property(r_cnt_increments_in_play) else assert_error("ar_cnt_increments_in_play");

   property r_cnt_wraps_at_383;
      @(posedge clk) disable iff (rst_n == '0)
        (play_mode && (cnt == 9'd383)) |=> (cnt == 9'd0);
   endproperty
   ar_cnt_wraps_at_383: assert property(r_cnt_wraps_at_383) else assert_error("ar_cnt_wraps_at_383");

   property r_in_reg_capture;
      @(posedge clk) disable iff (rst_n == '0)
        (play_mode && tick_in) |=> (in_reg == {$past(audio0_in), $past(audio1_in)});
   endproperty
   ar_in_reg_capture: assert property(r_in_reg_capture) else assert_error("ar_in_reg_capture");

   property r_in_reg_clears_in_standby;
      @(posedge clk) disable iff (rst_n == '0)
        (!play_mode) |-> (in_reg == 48'd0);
   endproperty
   ar_in_reg_clears_in_standby: assert property(r_in_reg_clears_in_standby) else assert_error("ar_in_reg_clears_in_standby");

   property r_sh_reg_loads_on_load_pulse;
      @(posedge clk) disable iff (rst_n == '0)
        (play_mode && load_pulse) |=> (sh_reg == $past(in_reg));
   endproperty
   ar_sh_reg_loads_on_load_pulse: assert property(r_sh_reg_loads_on_load_pulse) else assert_error("ar_sh_reg_loads_on_load_pulse");

   property r_sh_reg_shifts_on_shift_pulse;
      @(posedge clk) disable iff (rst_n == '0)
        (play_mode && shift_pulse) |=> (sh_reg == {$past(sh_reg[46:0]), 1'b0});
   endproperty
   ar_sh_reg_shifts_on_shift_pulse: assert property(r_sh_reg_shifts_on_shift_pulse) else assert_error("ar_sh_reg_shifts_on_shift_pulse");

   property r_sh_reg_clears_in_standby;
      @(posedge clk) disable iff (rst_n == '0)
        (!play_mode) |-> (sh_reg == 48'd0);
   endproperty
   ar_sh_reg_clears_in_standby: assert property(r_sh_reg_clears_in_standby) else assert_error("ar_sh_reg_clears_in_standby");

`endif

   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   // 4. Covergroups
   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

endmodule

bind i2s_unit i2s_unit_svamod CHECKER_MODULE (
   .clk(clk),
   .rst_n(rst_n),
   .play_in(play_in),
   .audio0_in(audio0_in),
   .audio1_in(audio1_in),
   .tick_in(tick_in),
   .req_out(req_out),
   .sck_out(sck_out),
   .ws_out(ws_out),
   .sdo_out(sdo_out),

   .play_mode(play_mode),
   .stop_pending(stop_pending),

   .cnt(cnt),
   .sck_phase(sck_phase),
   .sck_index(cnt[8:3]),
   .sck_int(sck_int),
   .sck_fall(sck_fall),

   .ws_reg(ws_reg),
   .ws_toggle(ws_toggle),

   .in_reg(in_reg),

   .sh_reg(sh_reg),
   .shift_pulse(shift_pulse),

   .load_pulse(load_pulse),
   .end_frame(end_frame),
   .req_pulse(req_pulse)
);
