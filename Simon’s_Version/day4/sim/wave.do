add wave sim:/tb/clk sim:/tb/rst_n
add wave -radix unsigned sim:/tb/inst_top/inst_counter/cnt
add wave sim:/tb/inst_top/inst_counter/end_cnt sim:/tb/inst_top/inst_counter/end_cnt_s sim:/tb/inst_top/inst_counter/end_cnt_m
add wave -radix unsigned sim:/tb/inst_top/cnt_h sim:/tb/inst_top/cnt_m sim:/tb/inst_top/cnt_s
add wave -radix binary sim:/tb/sel
add wave -radix unsigned sim:/tb/inst_top/inst_sel_driver/data
add wave sim:/tb/inst_top/inst_sel_driver/dot
add wave -radix hexadecimal sim:/tb/dig
