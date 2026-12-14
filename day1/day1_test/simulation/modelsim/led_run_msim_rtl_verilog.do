transcript on
if {[file exists rtl_work]} {
	vdel -lib rtl_work -all
}
vlib rtl_work
vmap work rtl_work

vlog -vlog01compat -work work +incdir+C:/FPGA_design/day1_test {C:/FPGA_design/day1_test/test1_led.v}

vlog -vlog01compat -work work +incdir+C:/FPGA_design/day1_test {C:/FPGA_design/day1_test/test1_led_tb.v}

vsim -t 1ps -L altera_ver -L lpm_ver -L sgate_ver -L altera_mf_ver -L altera_lnsim_ver -L cycloneive_ver -L rtl_work -L work -voptargs="+acc"  test1_led_tb

add wave *
view structure
view signals
run -all
