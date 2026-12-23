onerror {quit -code 1 -f}
if {![file exists work]} {vlib work}
vlog -sv ../day14/rtl/controls.v ../day12/rtl/window.v ../day13/rtl/edge_filter.v tb.sv
vsim work.tb
onfinish stop
run -all
quit -f
