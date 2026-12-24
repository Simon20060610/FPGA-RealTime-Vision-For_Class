#tcl脚本  自动化仿真                         
#创建工作库 名为work                       
vlib work                       
                                    
#映射工作库 work 到 work                   
vmap work work                           
   
#编译testbench文件                     
vlog tb_sdram.v                       
                                                    
#若要仿真IP核必须添加该文件                                 
vlog altera_mf.v                                   
                                                          
#编译被仿真文件                                                
vlog ../rtl/ov5640/cmos_capture.v                                                                                 
vlog ../rtl/param.v                                                                                 
vlog ../rtl/vga_driver.v                                                                                 
vlog ../rtl/sdram/*.v  
vlog ./sdram_slave_model/*.v                                                                         
                                                           
#对IP核进行仿真                                               
vlog ../ip/wr_fifo/wr_fifo.v   
vlog ../ip/rd_fifo/rd_fifo.v                        
vlog ../ip/pll_debug/pll_debug.v                           
vlog ../ip/pll_1/pll_1.v
vlog ../ip/sdram/synthesis/*.v
vlog ../ip/sdram/synthesis/submodules/*.v    

#指定仿真顶层                                                 
vsim -novopt work.tb_sdram
                                                            
#添加testbench顶层模块中的信号到波形窗
add wave -position insertpoint sim:/tb_sdram//*            
add wave -position insertpoint sim:/tb_sdram/u_cmos_capture/* 
add wave -position insertpoint sim:/tb_sdram/u_sdram_top/inst_sdram_ctrl/*            
add wave -position insertpoint sim:/tb_sdram/u_vga_driver/*            
                                                      
#表示让该tb_clk信号显示黄色									
#add wave -noupdate -color Yellow /follow_led_tb/tb_clk		
                                                             
#运行2000个时间单位                                           
#run 2000                                                     
                                                             
#一直仿真下去                                                 
run -all                                                    