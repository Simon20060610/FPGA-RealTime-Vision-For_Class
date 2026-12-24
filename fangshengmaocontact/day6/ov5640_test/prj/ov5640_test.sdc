# 50MHz 板载晶振
create_clock -name clk_50m -period 20.000 [get_ports {clk}]

# OV5640 像素时钟 (720P@30fps 约 84MHz, 按 11.9ns 约束)
create_clock -name cmos_pclk -period 11.900 [get_ports {cmos_pclk}]

# 自动推导 PLL 输出时钟 (24MHz XCLK 与 25MHz VGA)
derive_pll_clocks
derive_clock_uncertainty

# 异步时钟域隔离 (clk_50m / PLL时钟 与外部 cmos_pclk 异步)
set_clock_groups -asynchronous \
    -group [get_clocks {clk_50m u_pll_cam|altpll_component|auto_generated|pll1|clk[0] u_pll_cam|altpll_component|auto_generated|pll1|clk[1]}] \
    -group [get_clocks {cmos_pclk}]

# 非关键外部异步 IO
set_false_path -from [get_ports {rst_n sw[*] cmos_scl cmos_sda}]
set_false_path -to   [get_ports {led[*] sel[*] dig[*] cmos_xclk cmos_pwdn cmos_resetb cmos_scl cmos_sda vga_hsync vga_vsync vga_rgb[*]}]
