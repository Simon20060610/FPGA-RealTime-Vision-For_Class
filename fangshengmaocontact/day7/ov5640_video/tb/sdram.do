vlib work
vmap work work

#编译testbench文件
vlog     sdram_ctrl_tb.v
#编译   设计文件与FIFO IP
vlog ../rtl/param.v
vlog ../ip/wr_fifo/wr_fifo.v
vlog ../ip/rd_fifo/rd_fifo.v
vlog ../rtl/sdram/sdram_ctrl.v

#指定仿真顶层 (链接 Altera dcfifo 仿真库)
vsim -novopt -L altera_mf_ver work.sdram_ctrl_tb
