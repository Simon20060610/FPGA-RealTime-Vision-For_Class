transcript on
if {[file exists rtl_work]} {
	vdel -lib rtl_work -all
}
vlib rtl_work
vmap work rtl_work

vlog -vlog01compat -work work +incdir+D:/05_Prj/haiyunFPGA/FPGA-RealTime-Vision-For_Class/day4/clock/rtl {D:/05_Prj/haiyunFPGA/FPGA-RealTime-Vision-For_Class/day4/clock/rtl/top.v}
vlog -vlog01compat -work work +incdir+D:/05_Prj/haiyunFPGA/FPGA-RealTime-Vision-For_Class/day4/clock/rtl {D:/05_Prj/haiyunFPGA/FPGA-RealTime-Vision-For_Class/day4/clock/rtl/sel_driver.v}
vlog -vlog01compat -work work +incdir+D:/05_Prj/haiyunFPGA/FPGA-RealTime-Vision-For_Class/day4/clock/rtl {D:/05_Prj/haiyunFPGA/FPGA-RealTime-Vision-For_Class/day4/clock/rtl/counter.v}

vlog -vlog01compat -work work +incdir+D:/05_Prj/haiyunFPGA/FPGA-RealTime-Vision-For_Class/day4/clock/prj/../tb {D:/05_Prj/haiyunFPGA/FPGA-RealTime-Vision-For_Class/day4/clock/prj/../tb/tb.v}

vsim -t 1ps -L altera_ver -L lpm_ver -L sgate_ver -L altera_mf_ver -L altera_lnsim_ver -L cycloneive_ver -L rtl_work -L work -voptargs="+acc"  tb

add wave *
view structure
view signals
run -all
