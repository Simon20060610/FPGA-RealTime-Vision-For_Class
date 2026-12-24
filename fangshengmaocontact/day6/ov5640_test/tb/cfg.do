vlib work
vmap work work
                                           
#编译testbench文件					       	
vlog    cfg_tb.v
#编译 	设计文件					       	 
vlog ../rtl/ov5640/cfg_top.v
vlog ../rtl/ov5640/cfg_ctrl.v
vlog ../rtl/ov5640/iic_intf.v
                                            
#指定仿真顶层 							     
vsim -novopt work.cfg_tb 
