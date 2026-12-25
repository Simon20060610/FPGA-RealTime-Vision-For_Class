vlib work
vmap work work
                                           
#编译testbench文件                          
vlog    tb.v
#编译     设计文件                             
vlog ../rtl/key.v
vlog ../rtl/led.v
                                            
#指定仿真顶层                                  
vsim -novopt work.tb
add wave /tb/*
run -all