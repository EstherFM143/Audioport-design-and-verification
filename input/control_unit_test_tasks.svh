//////////////////////////////////////////////////////////////////////////////////////
task reset_test;
//////////////////////////////////////////////////////////////////////////////////////
  @(negedge clk);
  req_in = '0;
  apb.init;
  rst_n = '1;
  @(negedge clk);
  rst_n = '0;
  @(negedge clk);
  @(negedge clk);
  rst_n = '1;
endtask


//////////////////////////////////////////////////////////////////////////////////////
task apb_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("apb_test");

  // 1
  reset_test;
  req_in = '0;

  // 2
  addr  = CMD_REG_ADDRESS;
  wdata = CMD_NOP;
  apb.write(addr, wdata, wfail);
  apb.read (addr, rdata, rfail);

  ia_apb_test_1: assert(!wfail && !rfail)
    else assert_error("ia_apb_test_1");

  // 3
  repeat(10) 
    @(posedge clk);

  // 4
  addr  = AUDIOPORT_START_ADDRESS - 4;
  wdata = $urandom;
  apb.write(addr, wdata, wfail);
  apb.read (addr, rdata, rfail);

  update_test_stats;
endtask


//////////////////////////////////////////////////////////////////////////////////////
task address_decoding_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("address_decoding_test");
  reset_test;

  addr = AUDIOPORT_START_ADDRESS;
  for (int i = 0; i < 104; i++) begin
    apb.read(addr, rdata, rfail);
    addr = addr + 4;
  end

  // read outside range
  apb.read(addr, rdata, rfail);

  update_test_stats;
endtask


//////////////////////////////////////////////////////////////////////////////////////
task register_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("register_test");
  reset_test;

  addr = AUDIOPORT_START_ADDRESS;
  for (int i = 0; i < 104; i++) begin
    wdata = 7 + i; // A=7

    apb.write(addr, wdata, wfail);
    apb.read (addr, rdata, rfail);

    // must not compare if transfer failed
    ia_register_test_ok: assert(!wfail && !rfail)
      else assert_error("ia_register_test_ok");

    // FIFO registers are 24-bit wide
    if (addr == LEFT_FIFO_ADDRESS || addr == RIGHT_FIFO_ADDRESS) begin
      ia_register_test_1: assert(rdata[23:0] == wdata[23:0])
        else assert_error("ia_register_test_1");
    end

    addr += 4;
  end
endtask


//////////////////////////////////////////////////////////////////////////////////////
task fifo_bus_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("fifo_bus_test");
  // (not implemented here)
endtask


//////////////////////////////////////////////////////////////////////////////////////
task prdata_off_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("prdata_off_test");
  // (not implemented here)
endtask


//////////////////////////////////////////////////////////////////////////////////////
task cmd_start_stop_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("cmd_start_stop_test");
  // (not implemented here)
endtask


//////////////////////////////////////////////////////////////////////////////////////
task status_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("status_test");
  // (not implemented here)
endtask


//////////////////////////////////////////////////////////////////////////////////////
task cmd_clr_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("cmd_clr_test");
  reset_test;

  wdata = 847; // CBA
  for (int i = 0; i < AUDIO_FIFO_SIZE; i++) begin
    apb.write(LEFT_FIFO_ADDRESS,  {8'h00, wdata[23:0]}, wfail);
    apb.write(RIGHT_FIFO_ADDRESS, {8'h00, wdata[23:0]}, wfail);
  end

  apb.write(CMD_REG_ADDRESS, CMD_CLR, wfail);

  for (int i = 0; i < AUDIO_FIFO_SIZE; i++) begin
    apb.read(LEFT_FIFO_ADDRESS, rdata, rfail);
    #1step; // allow rdata to settle
    ia_cmd_clr_test_1: assert(rdata[23:0] == 24'h0)
      else assert_error("ia_cmd_clr_test_1");

    apb.read(RIGHT_FIFO_ADDRESS, rdata, rfail);
    #1step;
    ia_cmd_clr_test_2: assert(rdata[23:0] == 24'h0)
      else assert_error("ia_cmd_clr_test_2");
  end
endtask


//////////////////////////////////////////////////////////////////////////////////////
task cmd_cfg_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("cmd_cfg_test");
  reset_test;
  apb.write(CMD_REG_ADDRESS, CMD_CFG, wfail);
endtask


//////////////////////////////////////////////////////////////////////////////////////
task cmd_level_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("cmd_level_test");
  reset_test;
  apb.write(CMD_REG_ADDRESS, CMD_LEVEL, wfail);
endtask


//////////////////////////////////////////////////////////////////////////////////////
task clr_error_test;
//////////////////////////////////////////////////////////////////////////////////////
  logic [23:0] left_exp [AUDIO_FIFO_SIZE];
  logic [23:0] right_exp[AUDIO_FIFO_SIZE];
  $info("clr_error_test");

  reset_test;
  req_in = '0;

  // fill FIFOs
  for (int i = 0; i < AUDIO_FIFO_SIZE; i++) begin
    left_exp[i]  = logic'(i + 1);
    right_exp[i] = logic'(AUDIO_FIFO_SIZE - i);

    apb.write(LEFT_FIFO_ADDRESS,  {8'h00, left_exp[i]},  wfail);
    apb.write(RIGHT_FIFO_ADDRESS, {8'h00, right_exp[i]}, wfail);
  end

  // enter play
  apb.write(CMD_REG_ADDRESS, CMD_START, wfail);
  wait (play_out);

  // CLR during play must have no effect
  apb.write(CMD_REG_ADDRESS, CMD_CLR, wfail);

  // stop quickly (avoid any chance of consumption)
  apb.write(CMD_REG_ADDRESS, CMD_STOP, wfail);
  wait (!play_out);

  // read back and compare (allow settle after read)
  for (int i = 0; i < AUDIO_FIFO_SIZE; i++) begin
    apb.read(LEFT_FIFO_ADDRESS, rdata, rfail);
    #1step;
    ia_clr_error_test_1: assert(rdata[23:0] == left_exp[i])
      else assert_error("ia_clr_error_test_1");

    apb.read(RIGHT_FIFO_ADDRESS, rdata, rfail);
    #1step;
    ia_clr_error_test_2: assert(rdata[23:0] == right_exp[i])
      else assert_error("ia_clr_error_test_2");
  end

  update_test_stats;
endtask


//////////////////////////////////////////////////////////////////////////////////////
task req_tick_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("req_tick_test");
   reset_test;
   fork 
     begin : apb_control
     addr  = CMD_REG_ADDRESS;
     wdata = CMD_START;
     apb.write(addr, wdata, wfail);
     repeat(50)
       @(posedge clk);
     wdata = CMD_STOP;
     apb.write(addr, wdata, wfail);
     repeat(50)
       @(posedge clk);
     end   : apb_control
     begin : req_writer
       wait(!play_out);
       forever 
       begin
         repeat(10)
           @(posedge clk);
         req_in = 1;
         @(posedge clk);
         @(negedge clk);    
         req_in = 0;
         iq_req_tick_test_1 : assert((tick_out && play_out) || (!tick_out && !play_out)) else
                              assert_error("iq_req_tick_test_1");    
       end
     end   : req_writer 
   join_any
   disable fork;  
endtask


//////////////////////////////////////////////////////////////////////////////////////
task fifo_test;
//////////////////////////////////////////////////////////////////////////////////////
  logic [23:0] data[AUDIO_FIFO_SIZE];
  $info("fifo_test");

  reset_test;

  // create deterministic dataset 1..AUDIO_FIFO_SIZE
  for (int i = 0; i < AUDIO_FIFO_SIZE; i++)
    data[i] = logic'(i + 1);

  // fill FIFOs: left increasing, right decreasing
  for (int i = 0; i < AUDIO_FIFO_SIZE; i++) begin
    apb.write(LEFT_FIFO_ADDRESS,  {8'h00, data[i]},                   wfail);
    apb.write(RIGHT_FIFO_ADDRESS, {8'h00, data[AUDIO_FIFO_SIZE-1-i]}, wfail);
  end

  fork : fifo_test_fork
    begin : apb_control
      apb.write(CMD_REG_ADDRESS, CMD_START, wfail);

      // For each tick, outputs become valid due to NBAs on that clock edge.
      // Sample after #1step so the updated values are visible.
      for (int i = 0; i < AUDIO_FIFO_SIZE; i++) begin
        @(posedge clk iff tick_out);
        #1step;
        ia_fifo_test_1: assert( (audio0_out == data[i]) &&
                                (audio1_out == data[AUDIO_FIFO_SIZE-1-i]) )
          else assert_error("ia_fifo_test_1");
      end

      // fifo empty => outputs should be zero on subsequent ticks
      for (int j = 0; j < 4; j++) begin
        @(posedge clk iff tick_out);
        #1step;
        ia_fifo_test_2: assert( (audio0_out == '0) && (audio1_out == '0) )
          else assert_error("ia_fifo_test_2");
      end
    end : apb_control

    begin : req_writer
      @(posedge play_out);
      forever begin
        repeat(10) @(posedge clk);
        req_in = 1'b1;
        @(posedge clk);
        req_in = 1'b0;
      end
    end : req_writer
  join_any

  disable fifo_test_fork;

  apb.write(CMD_REG_ADDRESS, CMD_STOP, wfail);
  update_test_stats;
endtask


//////////////////////////////////////////////////////////////////////////////////////
task irq_up_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("irq_up_test");
  // (not implemented here)
endtask


//////////////////////////////////////////////////////////////////////////////////////
task irq_down_test;
//////////////////////////////////////////////////////////////////////////////////////
  $info("irq_down_test");
  // (not implemented here)
endtask


//////////////////////////////////////////////////////////////////////////////////////
task performance_test;
//////////////////////////////////////////////////////////////////////////////////////
  int         irq_counter;
  logic       irq_out_state;
  logic [23:0] stream_wdata;
  logic [23:0] stream_rdata;
  int         cycle_counter;

  $info("performance_test");

  // 1
  reset_test;
  req_in = '0;

  // 2
  stream_wdata   = 24'd1;
  stream_rdata   = 24'd1;
  irq_counter    = 0;
  cycle_counter  = 0;

  // 3: initial fill
  for (int i = 0; i < AUDIO_FIFO_SIZE; i++) begin
    apb.write(LEFT_FIFO_ADDRESS,  {8'h00, stream_wdata}, wfail);
    stream_wdata++;
    apb.write(RIGHT_FIFO_ADDRESS, {8'h00, stream_wdata}, wfail);
    stream_wdata++;
  end

  fork
    begin : host_process
      apb.write(CMD_REG_ADDRESS, CMD_START, wfail);

      while (irq_counter < 3) begin
        irq.monitor(irq_out_state);

        if (!irq_out_state) begin
          cycle_counter++;
          ia_performance_test_1: assert(cycle_counter < (AUDIO_FIFO_SIZE+1) * CLK_DIV_48000)
            else begin
              assert_error("ia_performance_test_1");
              irq_counter = 3;
            end
        end
        else begin
          // refill
          for (int i = 0; i < AUDIO_FIFO_SIZE; i++) begin
            apb.write(LEFT_FIFO_ADDRESS,  {8'h00, stream_wdata}, wfail);
            stream_wdata++;
            apb.write(RIGHT_FIFO_ADDRESS, {8'h00, stream_wdata}, wfail);
            stream_wdata++;
          end

          apb.write(CMD_REG_ADDRESS, CMD_IRQACK, wfail);
          irq_counter++;
          cycle_counter = 0;
        end
      end

      apb.write(CMD_REG_ADDRESS, CMD_STOP, wfail);
    end : host_process

    begin : req_in_driver
      wait (play_out);
      while (play_out) begin
        repeat(CLK_DIV_48000-1) @(posedge clk);
        req_in = 1'b1;
        @(posedge clk);
        req_in = 1'b0;
      end
    end : req_in_driver

    begin : audio_out_reader
      stream_rdata = 24'd1;
      forever begin
        
        @(posedge clk iff tick_out);
        #1step;
        ia_performance_test_2: assert( (audio0_out == stream_rdata) &&
                                       (audio1_out == stream_rdata + 1) )
          else assert_error("ia_performance_test_2");
        stream_rdata += 2;
      end
    end : audio_out_reader
  join_any

  disable fork;

  update_test_stats;
endtask
