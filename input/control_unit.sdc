######################################################################
# control_unit.sdc: Timing Constraints File
######################################################################

# 1. Define clock period and clock edge times in ns

create_clock -name clk -period 17.0 clk

# 2. Define reset input timing wrt clock in ns

set_input_delay  -clock clk 0.0 rst_n

# 3. Define input external delays (arrival times) wrt clock in ns

set_input_delay -clock clk 2.125 PSEL
set_input_delay -clock clk 2.125 PENABLE
set_input_delay -clock clk 2.125 PWRITE
set_input_delay -clock clk 2.125 PADDR
set_input_delay -clock clk 2.125 PWDATA
set_input_delay -clock clk 2.125 req_in

# 4. Define output external delays (setup times) wrt clock in ns

set_output_delay -clock clk 2.125 PRDATA
set_output_delay -clock clk 2.125 PREADY
set_output_delay -clock clk 2.125 PSLVERR
set_output_delay -clock clk 2.125 irq_out
set_output_delay -clock clk 2.125 audio0_out
set_output_delay -clock clk 2.125 audio1_out
set_output_delay -clock clk 2.125 cfg_out
set_output_delay -clock clk 2.125 cfg_reg_out
set_output_delay -clock clk 2.125 level_out
set_output_delay -clock clk 2.125 level_reg_out
set_output_delay -clock clk 2.125 dsp_regs_out
set_output_delay -clock clk 2.125 clr_out   
set_output_delay -clock clk 2.125 tick_out
set_output_delay -clock clk 0.125 play_out

