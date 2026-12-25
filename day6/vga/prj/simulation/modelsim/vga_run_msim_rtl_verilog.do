transcript on
if {[file exists rtl_work]} {
	vdel -lib rtl_work -all
}
vlib rtl_work
vmap work rtl_work

vlog -vlog01compat -work work +incdir+D:/intelfpga/18.1/code/vga/rtl {D:/intelfpga/18.1/code/vga/rtl/vga_top.v}
vlog -vlog01compat -work work +incdir+D:/intelfpga/18.1/code/vga/rtl {D:/intelfpga/18.1/code/vga/rtl/vga_interface.v}
vlog -vlog01compat -work work +incdir+D:/intelfpga/18.1/code/vga/rtl {D:/intelfpga/18.1/code/vga/rtl/vga_display.v}
vlog -vlog01compat -work work +incdir+D:/intelfpga/18.1/code/vga/ip/pll {D:/intelfpga/18.1/code/vga/ip/pll/pll.v}
vlog -vlog01compat -work work +incdir+D:/intelfpga/18.1/code/vga/prj/db {D:/intelfpga/18.1/code/vga/prj/db/pll_altpll.v}

vlog -vlog01compat -work work +incdir+D:/intelfpga/18.1/code/vga/prj/../tb {D:/intelfpga/18.1/code/vga/prj/../tb/tb.v}

vsim -t 1ps -L altera_ver -L lpm_ver -L sgate_ver -L altera_mf_ver -L altera_lnsim_ver -L cycloneive_ver -L rtl_work -L work -voptargs="+acc"  tb

add wave *
view structure
view signals
run -all
