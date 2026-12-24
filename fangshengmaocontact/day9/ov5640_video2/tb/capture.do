vlib work
vmap work work
                                           
#编译testbench文件					       	
vlog    capture_tb.v
#编译 	设计文件					       	 
vlog ../rtl/ov5640/capture.v
vlog ../rtl/param.v
                          
#指定仿真顶层 							     
vsim -novopt work.capture_tb 

