module sdram_top(
    input               clk                 ,   //100mhz 时钟
    input               clk_in              ,   //pclk 84m
    input               clk_out             ,   //vga模块时钟 720p 75m  (480p 25m)
    input               rst_n               ,
    //capture
    input       [15:0]  pixel_data          ,   //RGB565数据
    input               pixel_vld           ,   //数据有效信号
    input               sop                 ,   //帧头
    input               eop                 ,   //帧尾
    //vga
    input               vga_rdreq           ,   //请求信号
    output      [15:0]  vga_data            ,   //让vga显示的数据
    output              vga_vld             ,   //数据有效信号
    //sdram引脚信号
    output      [12:0]  mem_addr            ,
    output      [1:0]   mem_ba              ,
    output              mem_cas_n           ,
    output              mem_cke             ,
    output              mem_cs_n            ,
    inout       [15:0]  mem_dq              ,
    output      [1:0]   mem_dqm             ,
    output              mem_ras_n           ,
    output              mem_we_n
);

    //_n低电平有效 没有_n高电平有效
    wire    [23:0]  avs_address             ;   //地址 bank地址[23][9] 行[22:10] 列地址[8:0]
    wire    [1:0]   avs_byteenable_n        ;   //字节使能
    wire            avs_chipselect          ;   //片选信号
    wire    [15:0]  avs_writedata           ;   //写的数据
    wire            avs_read_n              ;   //读使能
    wire            avs_write_n             ;   //写使能
    wire    [15:0]  avs_readdata            ;   //读数据
    wire            avs_readdatavalid       ;   //读数据有效信号
    wire            avs_waitrequest         ;   //等待请求信号

    sdram_ctrl inst_sdram_ctrl (
        .clk                (clk                ),
        .clk_in             (clk_in             ),
        .clk_out            (clk_out            ),
        .rst_n              (rst_n              ),
        .pixel_data         (pixel_data         ),
        .pixel_vld          (pixel_vld          ),
        .sop                (sop                ),
        .eop                (eop                ),
        .vga_rdreq          (vga_rdreq          ),
        .vga_data           (vga_data           ),
        .vga_vld            (vga_vld            ),
        .avs_address        (avs_address        ),
        .avs_byteenable_n   (avs_byteenable_n   ),
        .avs_chipselect     (avs_chipselect     ),
        .avs_writedata      (avs_writedata      ),
        .avs_read_n         (avs_read_n         ),
        .avs_write_n        (avs_write_n        ),
        .avs_readdata       (avs_readdata       ),
        .avs_readdatavalid  (avs_readdatavalid  ),
        .avs_waitrequest    (avs_waitrequest    )
    );

    sdram_ip inst_sdram_ip (
        .avs_address        (avs_address        ),  //   avs.address
        .avs_byteenable_n   (avs_byteenable_n   ),  //      .byteenable_n
        .avs_chipselect     (avs_chipselect     ),  //      .chipselect
        .avs_writedata      (avs_writedata      ),  //      .writedata
        .avs_read_n         (avs_read_n         ),  //      .read_n
        .avs_write_n        (avs_write_n        ),  //      .write_n
        .avs_readdata       (avs_readdata       ),  //      .readdata
        .avs_readdatavalid  (avs_readdatavalid  ),  //      .readdatavalid
        .avs_waitrequest    (avs_waitrequest    ),  //      .waitrequest
        .clk_clk            (clk                ),  //   clk.clk
        .mem_addr           (mem_addr           ),  //   mem.addr
        .mem_ba             (mem_ba             ),  //      .ba
        .mem_cas_n          (mem_cas_n          ),  //      .cas_n
        .mem_cke            (mem_cke            ),  //      .cke
        .mem_cs_n           (mem_cs_n           ),  //      .cs_n
        .mem_dq             (mem_dq             ),  //      .dq
        .mem_dqm            (mem_dqm            ),  //      .dqm
        .mem_ras_n          (mem_ras_n          ),  //      .ras_n
        .mem_we_n           (mem_we_n           ),  //      .we_n
        .reset_reset_n      (rst_n              )   // reset.reset_n
    );

endmodule
