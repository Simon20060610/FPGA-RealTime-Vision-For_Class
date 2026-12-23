onerror {quit -code 1}
if {![file exists work]} {vlib work}
vmap work work
vlog +incdir+. ../rtl/WS2812B.v
vlog -sv +incdir+. ../sim/check.sv
vsim -onfinish stop work.check
run -all
quit -f
