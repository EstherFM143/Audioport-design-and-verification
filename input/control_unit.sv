`include "audioport.svh"

import audioport_pkg::*;

module control_unit
  (
   input logic 			       clk,
   input logic 			       rst_n,
   input logic 			       PSEL,
   input logic 			       PENABLE,
   input logic 			       PWRITE,
   input logic [31:0] 		       PADDR,
   input logic [31:0] 		       PWDATA,
   input logic 			       req_in,
   output logic [31:0] 		       PRDATA,
   output logic 		       PSLVERR,
   output logic 		       PREADY,
   output logic 		       irq_out,
   output logic [31:0] 		       cfg_reg_out,
   output logic [31:0] 		       level_reg_out,
   output logic [DSP_REGISTERS*32-1:0] dsp_regs_out,
   output logic 		       cfg_out,
   output logic 		       clr_out,
   output logic 		       level_out,
   output logic 		       tick_out,
   output logic [23:0] 		       audio0_out,
   output logic [23:0] 		       audio1_out,
   output logic 		       play_out
   );

  //internal signals 
  logic                                     apbwrite; 
  logic                                     apbread;
  logic [AUDIOPORT_REGISTERS-1:0][31:0]     rbank_r;
  logic [AUDIOPORT_REGISTERS-1:0][31:0]     rbank_ns; 
  logic [$clog2(AUDIOPORT_REGISTERS+2)-1:0] rindex; 
  logic [AUDIO_FIFO_SIZE-1:0][23:0]         ldata_r;
  logic [$clog2(AUDIO_FIFO_SIZE)-1:0]       lhead_r;
  logic                                     llooped_r;
  logic [$clog2(AUDIO_FIFO_SIZE)-1:0]       ltail_r;
  logic                                     lempty;
  logic                                     lfull;
  logic [23:0]                              lfifo;
  logic [AUDIO_FIFO_SIZE-1:0][23:0]         rdata_r;
  logic [$clog2(AUDIO_FIFO_SIZE)-1:0]       rhead_r;
  logic                                     rlooped_r;
  logic [$clog2(AUDIO_FIFO_SIZE)-1:0]       rtail_r;
  logic                                     rempty;
  logic                                     rfull;
  logic [23:0]                              rfifo;
  logic                                     clr;
  logic                                     start;
  logic                                     stop;
  logic                                     irqack;
  logic                                     play_r;
  logic                                     req_r;
  logic                                     irq_r; 
  logic                                     apbw_OK;           // apb write access 
  logic                                     apbr_OK;           // apb read  access  
  logic 				    tick_out_i;
   
  always@(PREADY, PSEL, PENABLE, PWRITE)
    apbw_OK = PREADY && PSEL && PENABLE && PWRITE;

  always@(PREADY, PSEL, PENABLE, PWRITE)
    apbr_OK = PREADY && PSEL && PENABLE && !PWRITE;

  // PREADY, PSLVERR, PRDATA, irq_r [A = 7]

  always_comb begin : apb_driver
    if(PSEL == '1 && rindex < AUDIOPORT_REGISTERS)
      PRDATA = rbank_r[rindex];
    else if(PSEL == '1 && rindex == LEFT_FIFO_INDEX)
      PRDATA = lfifo;
    else if(PSEL == '1 && rindex == RIGHT_FIFO_INDEX)
      PRDATA = rfifo;
    else 
      PRDATA = '0;
  end : apb_driver

  always_ff@(posedge clk or negedge rst_n) begin : irq
    if(!rst_n)
     irq_r <= '0;
    else begin
      if(!play_r)
        irq_r <= '0;
      else if(play_r && (stop || irqack))
        irq_r <= '0;
      else if(play_r && lempty && rempty)  
        irq_r <= '1;    
    end  
  end : irq

  // B = 4, C = 8

  //left fifo... style 1 (1 always_ff)
  always_ff @(posedge clk or negedge rst_n) begin : left_fifo
  logic [$clog2(AUDIO_FIFO_SIZE)-1:0] lhead_n;
  logic [$clog2(AUDIO_FIFO_SIZE)-1:0] ltail_n;
  logic                               llooped_n;

  if (!rst_n) begin
    ldata_r   <= '0;
    lhead_r   <= '0;
    ltail_r   <= '0;
    llooped_r <= '0;
  end
  else begin
    // hold by default
    lhead_n   = lhead_r;
    ltail_n   = ltail_r;
    llooped_n = llooped_r;

    if (apbwrite && (rindex == LEFT_FIFO_INDEX) && !lfull)
      ldata_r[lhead_r] <= PWDATA[23:0];
    else if (clr)
      ldata_r <= '0;

    // lhead next-state
    if (apbwrite && (rindex == LEFT_FIFO_INDEX) && !lfull) begin
      if (lhead_r != (AUDIO_FIFO_SIZE-1))
        lhead_n = lhead_r + '1;
      else
        lhead_n = '0;
    end
    else if (clr)
      lhead_n = '0;

    // ltail next-state
    if (apbread && (rindex == LEFT_FIFO_INDEX) && !lempty) begin
      if (ltail_r != (AUDIO_FIFO_SIZE-1))
        ltail_n = ltail_r + '1;
      else
        ltail_n = '0;
    end
    else if (play_r && req_r && !lempty) 
    begin
      if (ltail_r != (AUDIO_FIFO_SIZE-1))
        ltail_n = ltail_r + '1;
      else
        ltail_n = '0;
    end
    else if (clr)
      ltail_n = '0;

    // llooped next-state (priority per funcspec)
    if (clr)
      llooped_n = '0;
    else if (apbread && (rindex == LEFT_FIFO_INDEX) && !lempty && (ltail_r == (AUDIO_FIFO_SIZE-1)))
      llooped_n = '0;
    else if (play_r && req_r && !lempty && (ltail_r == (AUDIO_FIFO_SIZE-1)))
      llooped_n = '0;
    else if (apbwrite && (rindex == LEFT_FIFO_INDEX) && !lfull && (lhead_r == (AUDIO_FIFO_SIZE-1)))
      llooped_n = '1;

    lhead_r   <= lhead_n;
    ltail_r   <= ltail_n;
    llooped_r <= llooped_n;
  end
end : left_fifo


  //register bank... style 2

  always_ff @(posedge clk or negedge rst_n) begin : register_bank
  if (!rst_n)
    rbank_r <= '0;
  else
    rbank_r <= rbank_ns;
  end : register_bank
  
   
  always_comb begin : rbank_next  //next state
  rbank_ns = rbank_r;

  if (start)  // cmd_start / cmd_stop effect on STATUS_PLAY
    rbank_ns[STATUS_REG_INDEX][STATUS_PLAY] = 1;

  if (stop)
    rbank_ns[STATUS_REG_INDEX][STATUS_PLAY] = 0;
  end : rbank_next

  // remaining signals
  always_comb begin : lfifo_decoder
    if(lhead_r == ltail_r && !llooped_r)
      lempty = '1;
    else
      lempty = '0;   
    if(lhead_r == ltail_r && llooped_r)
      lfull = '1;
    else 
      lfull = '0;       
    if(!lempty)
      lfifo = ldata_r[ltail_r];
    else
      lfifo = '0;    
  end : lfifo_decoder

  always_ff @(posedge clk or negedge rst_n) begin : right_fifo
  logic [$clog2(AUDIO_FIFO_SIZE)-1:0] rhead_n;
  logic [$clog2(AUDIO_FIFO_SIZE)-1:0] rtail_n;
  logic                               rlooped_n;

  if (!rst_n) begin
    rdata_r   <= '0;
    rhead_r   <= '0;
    rtail_r   <= '0;
    rlooped_r <= 1'b0;
  end
  else begin
    rhead_n   = rhead_r;
    rtail_n   = rtail_r;
    rlooped_n = rlooped_r;

    if (apbwrite && (rindex == RIGHT_FIFO_INDEX) && !rfull)
      rdata_r[rhead_r] <= PWDATA[23:0];
    else if (clr)
      rdata_r <= '0;

    // rhead
    if (apbwrite && (rindex == RIGHT_FIFO_INDEX) && !rfull) begin
      if (rhead_r != (AUDIO_FIFO_SIZE-1))
        rhead_n = rhead_r + '1;
      else
        rhead_n = '0;
    end
    else if (clr)
      rhead_n = '0;

    // rtail
    if (apbread && (rindex == RIGHT_FIFO_INDEX) && !rempty) begin
      if (rtail_r != (AUDIO_FIFO_SIZE-1))
        rtail_n = rtail_r + '1;
      else
        rtail_n = '0;
    end
    else if (play_r && req_r && !rempty) begin
      if (rtail_r != (AUDIO_FIFO_SIZE-1))
        rtail_n = rtail_r + '1;
      else
        rtail_n = '0;
    end
    else if (clr)
      rtail_n = '0;

    // rlooped
    if (clr)
      rlooped_n = '0;
    else if (apbread && (rindex == RIGHT_FIFO_INDEX) && !rempty && (rtail_r == (AUDIO_FIFO_SIZE-1)))
      rlooped_n = '0;
    else if (play_r && req_r && !rempty && (rtail_r == (AUDIO_FIFO_SIZE-1)))
      rlooped_n = '0;
    else if (apbwrite && (rindex == RIGHT_FIFO_INDEX) && !rfull && (rhead_r == (AUDIO_FIFO_SIZE-1)))
      rlooped_n = 1;

    rhead_r   <= rhead_n;
    rtail_r   <= rtail_n;
    rlooped_r <= rlooped_n;
  end
  end : right_fifo

  
  always_comb begin : rfifo_decoder
    if(rhead_r == rtail_r && !rlooped_r)
      rempty = '1;
    else
      rempty = '0;   
    if(rhead_r == rtail_r && rlooped_r)
      rfull = '1;
    else 
      rfull = '0;       
    if(!rempty)
      rfifo = rdata_r[rtail_r];
    else
      rfifo = '0;    
  end : rfifo_decoder

  always_comb begin : rbank_read
    cfg_reg_out   = rbank_r[CFG_REG_INDEX];
    level_reg_out = rbank_r[LEVEL_REG_INDEX];
    dsp_regs_out  = rbank_r[DSP_REGS_END_INDEX:DSP_REGS_START_INDEX];
  end : rbank_read

  always_comb begin : cmd_decoder
    if(apbwrite && !play_r && rindex == CMD_REG_INDEX && PWDATA == CMD_CLR) 
      clr = '1;
    else
      clr = '0;  
    if(apbwrite && rindex == CMD_REG_INDEX && PWDATA == CMD_CFG) 
      cfg_out = '1;  
    else
      cfg_out = '0; 
    if(apbwrite && rindex == CMD_REG_INDEX && PWDATA == CMD_START)
      start = '1;    
    else
      start = '0;     
    if(apbwrite && rindex == CMD_REG_INDEX && PWDATA == CMD_STOP)
      stop = '1;
    else
      stop = '0;
    if(apbwrite && rindex == CMD_REG_INDEX && PWDATA == CMD_LEVEL)
      level_out = '1; 
    else
      level_out = '0;      
    if(apbwrite && rindex == CMD_REG_INDEX && PWDATA == CMD_IRQACK)
      irqack = '1;
    else
      irqack = '0;  
  end : cmd_decoder

  always_comb begin : apb_decoder
    if(PSEL == '1 && PADDR % 4 == 0)
      rindex = (PADDR - AUDIOPORT_START_ADDRESS)/4;
    else
      rindex = '0; 
    if(apbw_OK)
      apbwrite = '1;
    else
      apbwrite = '0;  
    if(apbr_OK)
      apbread = '1;
    else
      apbread = '0;     
  end : apb_decoder

  always_ff@(posedge clk or negedge rst_n) begin : play_control
    if(!rst_n) begin 
      req_r  <= '0;
      play_r <= '0;
    end
    else begin
      if(play_r)
        req_r <= req_in;
      else 
        req_r <= '0;
      if(start)
        play_r <= '1;
      else if(stop)
        play_r <= '0;      
    end     
  end : play_control

  always_comb begin : tick_out_logic
    if(play_r)
      tick_out_i = req_r;
    else
      tick_out_i = '0;  
  end : tick_out_logic

  assign PREADY  = '1;
  assign PSLVERR = '0;
  assign tick_out = tick_out_i;  
  assign audio0_out = lfifo;
  assign audio1_out = rfifo;
  assign play_out = play_r;
  assign irq_out = irq_r;
  assign clr_out = clr;   
 
endmodule
