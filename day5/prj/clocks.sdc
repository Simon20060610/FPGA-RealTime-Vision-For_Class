create_clock -name host -period 20 [get_ports sys_clk]
derive_pll_clocks
derive_clock_uncertainty
create_clock -name camera -period 11.90 [get_ports cmos_pclk]
set_clock_groups -asynchronous -group [get_clocks camera]
