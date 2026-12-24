#tcl脚本  自动化仿真                         
#创建工作库 名为work                       
vlib work                       
                                    
#映射工作库 work 到 work                   
vmap work work                           
   
#编译testbench文件                     
vlog tb_cfg_top.v                       
                                                    
#若要仿真IP核必须添加该文件                                 
#vlog altera_mf.v                                   
                                                          
#编译被仿真文件                                                
vlog ../rtl/ov5640/*.v                                                                                 
                                                           
#对IP核进行仿真                                               
#vlog ../par/ipcore/pll.v                                    
                                                             
#指定仿真顶层                                                 
vsim -novopt work.tb_cfg_top
                                                            
#添加testbench顶层模块中的信号到波形窗
add wave -position insertpoint sim:/tb_cfg_top//*            
add wave -position insertpoint sim:/tb_cfg_top/u_cfg_top/u_cfg_ctrl/*            
add wave -position insertpoint sim:/tb_cfg_top/u_cfg_top/u_iic_intf/*            

                                                            
#表示让该tb_clk信号显示黄色									
#add wave -noupdate -color Yellow /follow_led_tb/tb_clk		
                                                             
#运行2000个时间单位                                           
#run 2000                                                     
                                                             
#一直仿真下去                                                 
run -all                                                    