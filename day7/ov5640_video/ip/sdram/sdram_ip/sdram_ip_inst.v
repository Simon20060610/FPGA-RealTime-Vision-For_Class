	sdram_ip u0 (
		.clk_clk           (<connected-to-clk_clk>),           //   clk.clk
		.reset_reset_n     (<connected-to-reset_reset_n>),     // reset.reset_n
		.avs_address       (<connected-to-avs_address>),       //   avs.address
		.avs_byteenable_n  (<connected-to-avs_byteenable_n>),  //      .byteenable_n
		.avs_chipselect    (<connected-to-avs_chipselect>),    //      .chipselect
		.avs_writedata     (<connected-to-avs_writedata>),     //      .writedata
		.avs_read_n        (<connected-to-avs_read_n>),        //      .read_n
		.avs_write_n       (<connected-to-avs_write_n>),       //      .write_n
		.avs_readdata      (<connected-to-avs_readdata>),      //      .readdata
		.avs_readdatavalid (<connected-to-avs_readdatavalid>), //      .readdatavalid
		.avs_waitrequest   (<connected-to-avs_waitrequest>),   //      .waitrequest
		.mem_addr          (<connected-to-mem_addr>),          //   mem.addr
		.mem_ba            (<connected-to-mem_ba>),            //      .ba
		.mem_cas_n         (<connected-to-mem_cas_n>),         //      .cas_n
		.mem_cke           (<connected-to-mem_cke>),           //      .cke
		.mem_cs_n          (<connected-to-mem_cs_n>),          //      .cs_n
		.mem_dq            (<connected-to-mem_dq>),            //      .dq
		.mem_dqm           (<connected-to-mem_dqm>),           //      .dqm
		.mem_ras_n         (<connected-to-mem_ras_n>),         //      .ras_n
		.mem_we_n          (<connected-to-mem_we_n>)           //      .we_n
	);

