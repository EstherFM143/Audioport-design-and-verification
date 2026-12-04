// assertion_tb.sv: Simple testbench for debugging assertions 
//
// Usage:
//      1. Create a scenario where an assertion a_X based on property X should
//         PASS and FAIL in the initial proceudre below
//      2. Run the script to verify that the waveforms look OK
//         vsim -do scripts/assertion_tb.tcl
//      3. Declare the property and assertions below the initial process
//      4. Run the script again. The script puts all assertions in the Wave window.
//         Expand an assertion (+) and its ActiveCount (+) to view evaluation details
//      5. To get a detailed view of assertion evaluation, do the following:
//         a) Activate the Assertions tab
//         b) Select an assertion
//         c) Using the right button, execure View ATV.. and select a specific
//            passing or failure of the assertion (ATV = assertion thread view)
//         d) You can now follow the evaluation of property expressions in time
// 

import audioport_pkg::*;
module assertion_tb;

    // Clock and reset
    logic clk = 0, rst_n = 0;
    always #10ns clk = ~clk;
    initial begin
        rst_n = 0;
        #20ns rst_n = 1;  // Active after two clock edges to ensure clean reset
    end

    logic        PSEL;
   logic        PENABLE;
   logic        PWRITE;
   logic [31:0] PADDR;
   logic [31:0] PWDATA;
   logic 	    PREADY;
   logic [31:0] cfg_reg_out;
   logic        play_out;

   logic        req_in;
   logic        PSLVERR;
   logic [31:0] PRDATA;
   logic        clr_out;
   logic        apbw_OK;
   logic        cfg_out;
   logic        tick_out;
   logic    	irq_out;
   logic [31:0] level_reg_out;
   logic [DSP_REGISTERS*32-1:0] dsp_regs_out;
   logic [23:0] audio0_out;
   logic [23:0] audio1_out;
   int 			fifo_ctr;
   
    parameter int AUDIO_FIFO_SIZE = 8;
    parameter LEFT_FIFO_ADDRESS = 32'h1000;
    parameter RIGHT_FIFO_ADDRESS = 32'h1004;
    parameter CMD_REG_ADDRESS = 32'h1008;
    parameter CMD_IRQACK = 32'hAAAA;

    ///////////////////////////////////////////////////////////////////
    // Test data generation process
    ///////////////////////////////////////////////////////////////////

    initial begin
      
        // Resetting signals
        play_out = 0;
        tick_out = 0;
        irq_out = 0;
        PSEL = 0;
        PENABLE = 0;
        PWRITE = 0;
        PREADY = 0;
        PADDR = 0;
        PWDATA = 0;
        @(posedge rst_n);
        @(negedge clk);

        // Case: PASS
        // Rising edge on play_out and tick_out pulse AUDIO_FIFO_SIZE times
        // without invalid PADDR or PWDATA settings
        $info("Testing f_irq_out_rise_first - PASS case");
        play_out = 1;
        repeat (AUDIO_FIFO_SIZE) begin
            tick_out = 1;
            @(negedge clk);
            tick_out = 0;
            @(negedge clk);
        end
        irq_out = 1; // irq_out should be asserted here
        @(negedge clk);

        // Case: FAIL
        // Introduce error by writing to LEFT_FIFO_ADDRESS with CMD_IRQACK
        $info("Testing f_irq_out_rise_first - FAIL case");
        play_out = 1; PSEL = 1; PENABLE = 1; PWRITE = 1; PREADY = 1;
        PADDR = LEFT_FIFO_ADDRESS; PWDATA = CMD_IRQACK;
        repeat (AUDIO_FIFO_SIZE) begin
            tick_out = 1;
            @(negedge clk);
            tick_out = 0;
            @(negedge clk);
        end
        irq_out = 0; // irq_out should not be asserted
        @(negedge clk);

        $finish;
    end

    ///////////////////////////////////////////////////////////////////
    // Properties and assertions
    ///////////////////////////////////////////////////////////////////


   // req_in_pulse : f_req_in_pulse
   property f_req_in_pulse;
   @(posedge clk ) disable iff (rst_n == '0)
     $rose(req_in) |=> $fell(req_in);
endproperty

   mf_req_in_pulse: assume property(f_req_in_pulse) else $error("mf_req_in_pulse");



   // Black box (functional assertions)
   

   // req_in_first : f_req_in_first

   property f_req_in_first;
      @(posedge clk ) disable iff (rst_n == '0)
	$rose(play_out) |=> !req_in[*2];
   endproperty

   mf_req_in_first: assume property(f_req_in_first) else $error("mf_req_in_first");


   // apb_ports : f_pready_on

   property f_pready_on;
      @(posedge clk ) disable iff (rst_n == '0)
	PREADY;
   endproperty

   af_pready_on: assert property(f_pready_on) else $error("af_pready_on");
   cf_pready_on: cover property(f_pready_on);

   // apb_ports : f_pslverr_off

   property f_pslverr_off;
      @(posedge clk ) disable iff (rst_n == '0)
	PSLVERR == 0;
   endproperty

   af_pslverr_off: assert property(f_pslverr_off) else $error("af_pslverr_off");
   cf_pslverr_off: cover property(f_pslverr_off);

   // prdata_driving : f_prdata_off

   property f_prdata_off;
      @(posedge clk ) disable iff (rst_n == '0)
	(!PSEL) |-> (PRDATA == 32'b0);
   endproperty

   af_prdata_off: assert property(f_prdata_off) else $error("af_prdata_off");
   cf_prdata_off: cover property(f_prdata_off);

   //  f_clr_out_pulse

   property f_clr_out_pulse;
      @(posedge clk ) disable iff (rst_n == '0)
	1;
	
   endproperty

   af_clr_out_pulse: assert property(f_clr_out_pulse) else $error("af_clr_out_pulse");
   cf_clr_out_pulse: cover property(f_clr_out_pulse);

   // f_clr_out_valid_high

   property f_clr_out_valid_high;
      @(posedge clk ) disable iff (rst_n == '0)
	1;
   endproperty

   af_clr_out_valid_high: assert property(f_clr_out_valid_high) else $error("af_clr_out_valid_high");
   cf_clr_out_valid_high: cover property(f_clr_out_valid_high);

   // f_cfg_out_pulse

   property f_cfg_out_pulse;
      @(posedge clk ) disable iff (rst_n == '0)
        1; 
   endproperty

   af_cfg_out_pulse: assert property(f_cfg_out_pulse) else $error("af_cfg_out_pulse");
   cf_cfg_out_pulse: cover property(f_cfg_out_pulse);

   // f_cfg_out_valid_high

   property f_cfg_out_valid_high;
      @(posedge clk ) disable iff (rst_n == '0)
         1;
   endproperty

   af_cfg_out_valid_high: assert property(f_cfg_out_valid_high) else $error("af_cfg_out_valid_high");
   cf_cfg_out_valid_high: cover property(f_cfg_out_valid_high);

   // f_start_play

   property f_start_play;
      @(posedge clk ) disable iff (rst_n == '0)
	1;
   endproperty

   af_start_play: assert property(f_start_play) else $error("af_start_play");
   cf_start_play: cover property(f_start_play);

   // f_valid_start_play

   property f_valid_start_play;
      @(posedge clk ) disable iff (rst_n == '0)
	1;
   endproperty

   af_valid_start_play: assert property(f_valid_start_play) else $error("af_valid_start_play");
   cf_valid_start_play: cover property(f_valid_start_play);

   // f_stop_play

   property f_stop_play;
      @(posedge clk ) disable iff (rst_n == '0)
	(apbw_OK && PADDR == CMD_REG_ADDRESS && PWDATA == CMD_STOP) |=> !play_out;
   endproperty

   af_stop_play: assert property(f_stop_play) else $error("af_stop_play");
   cf_stop_play: cover property(f_stop_play);

   // f_valid_stop_play

   property f_valid_stop_play;
      @(posedge clk ) disable iff (rst_n == '0)
	$fell(play_out) |-> $past(PADDR == CMD_REG_ADDRESS && PWDATA == CMD_STOP && apbw_OK);
   endproperty

   af_valid_stop_play: assert property(f_valid_stop_play) else $error("af_valid_stop_play");
   cf_valid_stop_play: cover property(f_valid_stop_play);

   // f_level_out_pulse

   property f_level_out_pulse;
      @(posedge clk ) disable iff (rst_n == '0)
	1;
   endproperty

   af_level_out_pulse: assert property(f_level_out_pulse) else $error("af_level_out_pulse");
   cf_level_out_pulse: cover property(f_level_out_pulse);

   // f_level_out_valid_high

   property f_level_out_valid_high;
      @(posedge clk ) disable iff (rst_n == '0)
	1;
   endproperty

   af_level_out_valid_high: assert property(f_level_out_valid_high) else $error("af_level_out_valid_high");
   cf_level_out_valid_high: cover property(f_level_out_valid_high);

   // f_tick_standby

   property f_tick_standby;
      @(posedge clk ) disable iff (rst_n == '0)
	(!play_out) |-> (!tick_out);
   endproperty

   af_tick_standby: assert property(f_tick_standby) else $error("af_tick_standby");
   cf_tick_standby: cover property(f_tick_standby);

   // f_tick_out_high

   property f_tick_out_high;
      @(posedge clk ) disable iff (rst_n == '0)
	(play_out && req_in) ##1 play_out |-> tick_out;
   endproperty

   af_tick_out_high: assert property(f_tick_out_high) else $error("af_tick_out_high");
   cf_tick_out_high: cover property(f_tick_out_high);
    
   // f_tick_out_low

   property f_tick_out_low;
      @(posedge clk ) disable iff (rst_n == '0)
	(!play_out || !$past(play_out) || !$past(req_in)) |-> (tick_out == 0);
   endproperty

   af_tick_out_low: assert property(f_tick_out_low) else $error("af_tick_out_low");
   cf_tick_out_low: cover property(f_tick_out_low);

`ifndef RTL_VERIF
   
   // fifo_reading : f_fifo_drain
property f_fifo_drain;
      @(posedge clk ) disable iff (rst_n == '0)
	   $rose(tick_out) ##1 !(PWRITE && (PADDR == LEFT_FIFO_ADDRESS || PADDR == RIGHT_FIFO_ADDRESS)) throughout tick_out[-> (AUDIO_FIFO_SIZE -1)] |=>
      audio0_out == 0 && audio1_out == 0;
   endproperty
   

   af_fifo_drain: assert property(f_fifo_drain) else $error("af_fifo_drain");
   cf_fifo_drain: cover property(f_fifo_drain);

   // f_irq_out_rise_first

   property f_irq_out_rise_first;
    @(posedge clk) disable iff (rst_n == '0)
       1;
endproperty

   af_irq_out_rise_first: assert property(f_irq_out_rise_first) else $error("af_irq_out_rise_first");
   cf_irq_out_rise_first: cover property(f_irq_out_rise_first);

`endif //  `ifndef RTL_VERIF
   
   // f_irq_out_high

   property f_irq_out_high;
      @(posedge clk ) disable iff (rst_n == '0)
        1;
   endproperty

   af_irq_out_high: assert property(f_irq_out_high) else $error("af_irq_out_high");
   cf_irq_out_high: cover property(f_irq_out_high);

   // f_irq_out_standby

   property f_irq_out_standby;
      @(posedge clk ) disable iff (rst_n == '0)
	(!play_out) |-> (irq_out == 0);
   endproperty

   af_irq_out_standby: assert property(f_irq_out_standby) else $error("af_irq_out_standby");
   cf_irq_out_standby: cover property(f_irq_out_standby);

   // f_irq_out_down

  property f_irq_out_down;
      @(posedge clk ) disable iff (rst_n == '0)
	(apbw_OK && PADDR == CMD_REG_ADDRESS && (PWDATA == CMD_IRQACK || PWDATA == CMD_STOP)) |=>
      !irq_out;
   endproperty

   af_irq_out_down: assert property(f_irq_out_down) else $error("af_irq_out_down");
   cf_irq_out_down: cover property(f_irq_out_down);

   // f_cfg_reg_drv

   property f_cfg_reg_drv;
      @(posedge clk ) disable iff (rst_n == '0)
	PSEL && PENABLE && PREADY && PWRITE && (PADDR == CFG_REG_ADDRESS) |=> cfg_reg_out == $past(PWDATA);
   endproperty

   af_cfg_reg_drv: assert property(f_cfg_reg_drv) else $error("af_cfg_reg_drv");
   cf_cfg_reg_drv: cover property(f_cfg_reg_drv);

   // f_level_reg_drv

   property f_level_reg_drv;
      @(posedge clk ) disable iff (rst_n == '0)
	PSEL && PENABLE && PREADY && PWRITE && (PADDR == LEVEL_REG_ADDRESS) |=> level_reg_out == $past(PWDATA);
   endproperty

   af_level_reg_drv: assert property(f_level_reg_drv) else $error("af_level_reg_drv");
   cf_level_reg_drv: cover property(f_level_reg_drv);

   // f_dsp_regs_drv

property f_dsp_regs_drv;
  @(posedge clk) disable iff (rst_n == '0)
    (PWRITE && PSEL && PENABLE && PREADY &&
     (PADDR >= DSP_REGS_START_ADDRESS) && (PADDR < DSP_REGS_END_ADDRESS) &&
     ((PADDR - DSP_REGS_START_ADDRESS) % 4 == 0))
     |=>
    (dsp_regs_out[((($past(PADDR) - DSP_REGS_START_ADDRESS) >> 2) * 32) +: 32] == $past(PWDATA));
endproperty;


   af_dsp_regs_drv: assert property(f_dsp_regs_drv) else $error("af_dsp_regs_drv");
   cf_dsp_regs_drv: cover property(f_dsp_regs_drv);

endmodule
