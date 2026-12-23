onerror {quit -code 1}
if {![file exists work]} {vlib work}
vmap work work
vlog ../rtl/shapes.v
vlog -sv check.sv
vsim -onfinish stop work.test
run -all
quit -f
