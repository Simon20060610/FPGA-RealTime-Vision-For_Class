quit -sim
# Run from the day2 directory
if {![file isdirectory work]} {vlib work}
vmap work work
vlog key.v led.v tb.v
vsim -voptargs=+acc work.tb
add wave sim:/tb/clk sim:/tb/rst_n
add wave -radix binary sim:/tb/key sim:/tb/inst_led/key_out sim:/tb/led
run -all
if {![batch_mode]} {wave zoom full}
