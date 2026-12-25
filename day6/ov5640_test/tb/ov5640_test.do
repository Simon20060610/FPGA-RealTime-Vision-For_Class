vlib work
vmap work work

# 编译设计与测试文件
vlog ../ip/pll_cam/pll_cam.v
vlog ../rtl/ov5640/iic_intf.v
vlog ../rtl/ov5640/capture.v
vlog ../rtl/test/ov5640_init_ctrl.v
vlog ../rtl/test/ov5640_monitor.v
vlog ../rtl/test/seg_hex_driver.v
vlog ../rtl/test/vga_preview.v
vlog ../rtl/test/ov5640_test_top.v
vlog ov5640_test_tb.v

# 启动仿真 (链接 altera_mf_ver 以仿真 altpll)
vsim -novopt -L altera_mf_ver work.ov5640_test_tb
add wave /ov5640_test_tb/cmos_pwdn
add wave /ov5640_test_tb/cmos_resetb
add wave /ov5640_test_tb/cmos_scl
add wave /ov5640_test_tb/cmos_sda
add wave -radix hex /ov5640_test_tb/dut/chip_id
add wave /ov5640_test_tb/dut/id_ok
add wave /ov5640_test_tb/dut/ack_err
add wave /ov5640_test_tb/dut/cfg_done
add wave /ov5640_test_tb/led
add wave -radix unsigned /ov5640_test_tb/dut/meas_h_px
add wave -radix unsigned /ov5640_test_tb/dut/meas_v_lines
add wave -radix unsigned /ov5640_test_tb/dut/avg_luma
run -all
