
module sdram_ip (
	clk_clk,
	reset_reset_n,
	avs_address,
	avs_byteenable_n,
	avs_chipselect,
	avs_writedata,
	avs_read_n,
	avs_write_n,
	avs_readdata,
	avs_readdatavalid,
	avs_waitrequest,
	mem_addr,
	mem_ba,
	mem_cas_n,
	mem_cke,
	mem_cs_n,
	mem_dq,
	mem_dqm,
	mem_ras_n,
	mem_we_n);	

	input		clk_clk;
	input		reset_reset_n;
	input	[23:0]	avs_address;
	input	[1:0]	avs_byteenable_n;
	input		avs_chipselect;
	input	[15:0]	avs_writedata;
	input		avs_read_n;
	input		avs_write_n;
	output	[15:0]	avs_readdata;
	output		avs_readdatavalid;
	output		avs_waitrequest;
	output	[12:0]	mem_addr;
	output	[1:0]	mem_ba;
	output		mem_cas_n;
	output		mem_cke;
	output		mem_cs_n;
	inout	[15:0]	mem_dq;
	output	[1:0]	mem_dqm;
	output		mem_ras_n;
	output		mem_we_n;
endmodule
