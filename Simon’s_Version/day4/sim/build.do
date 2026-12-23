if {[file exists work] == 0} {vlib work}
vmap work work
vlog ../rtl/counter.v ../rtl/sel_driver.v ../rtl/top.v tb.v
vlog -sv check.sv
