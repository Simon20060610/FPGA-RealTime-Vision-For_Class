# ============================================================================
# Timing Constraints (SDC) — SmartVision Guard (AWC_C4MB / EP4CE6F17C8)
# ============================================================================
create_clock -name sys_clk   -period 20.000 [get_ports {sys_clk}]
create_clock -name cmos_pclk -period 11.905 [get_ports {cmos_pclk}]

derive_pll_clocks
derive_clock_uncertainty

# Asynchronous clock domains (all cross-domain paths use CDC synchronizers / DCFIFO)
set_clock_groups -asynchronous \
    -group [get_clocks {sys_clk}] \
    -group [get_clocks {cmos_pclk}] \
    -group [get_clocks {pll_1_inst|altpll_component|auto_generated|pll1|clk[0]}] \
    -group [get_clocks {pll_1_inst|altpll_component|auto_generated|pll1|clk[1] pll_1_inst|altpll_component|auto_generated|pll1|clk[2]}] \
    -group [get_clocks {pll_1_inst|altpll_component|auto_generated|pll1|clk[3]}]

# False paths on slow mechanical I/Os & async reset
set_false_path -from [get_ports {sys_rst_n key_in_n[*] sw_in[*]}]
set_false_path -to   [get_ports {led[*] buzzer ws2812_din seg_sel[*] seg_dig[*] uart_txd cmos_pwdn cmos_resetb}]
