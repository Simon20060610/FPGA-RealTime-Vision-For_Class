module sys_top( 
    input                   sys_clk     ,
    input                   sys_rst_n   ,
    //cfg_top
    output                  pwdn        ,
    output                  resetb      ,
    output                  scl         ,
    inout                   sda         , 
    output                  xclk        ,   //输出给ov5640时钟信号 
    //capture
    input                   cmos_pclk   ,   //pclk 84m 
    input                   cmos_vsync  ,   //帧/场同步信号 
    input                   cmos_href   ,   //行有效 
    input       [7:0]       cmos_din    ,   //像素字节 第一字节 R5G3   第二个字节 G3B5
    //sdram     
    output                  mem_clk     ,   //给到sdram的时钟信号 
    output      [12:0]      mem_addr    ,
    output      [1:0]       mem_ba      ,
    output                  mem_cas_n   ,
    output                  mem_cke     ,
    output                  mem_cs_n    ,
    inout       [15:0]      mem_dq      ,
    output      [1:0]       mem_dqm     ,
    output                  mem_ras_n   ,
    output                  mem_we_n    ,
    //vga
    output                  vga_hsync   ,
    output                  vga_vsync   ,
    output      [15:0]      vga_rgb_data  
);
    //pll
    wire                    clk_24m     ;
    wire                    clk_100m    ;
    wire                    clk_100m_s  ;
    wire                    clk_75m     ;
    wire                    locked      ;

    wire                    new_rst_n = locked & sys_rst_n;
    assign                  xclk = clk_24m;
    assign                  mem_clk = clk_100m_s;

    //cfg_top
    wire                    cfg_done    ;
    //capture
    wire            [15:0]  pixel_data  ;
    wire                    pixel_vld   ;
    wire                    sop         ;
    wire                    eop         ;
    //sdram
    wire                    vga_rdreq   ;
    wire            [15:0]  vga_data    ;
    //img_top
    wire            [15:0]  img_data    ;
    wire                    img_vld     ;
    wire                    img_sop     ;
    wire                    img_eop     ;


    pll	                pll_inst (
    	.areset         (~sys_rst_n ),
    	.inclk0         (sys_clk    ),
    	.c0             (clk_24m    ),
    	.c1             (clk_100m   ),
    	.c2             (clk_100m_s ),
    	.c3             (clk_75m    ),
    	.locked         (locked     )
    );

    cfg_top             inst_cfg_top( 
        .clk            (sys_clk     ),
        .rst_n          (sys_rst_n   ),
        .cfg_done       (cfg_done    ),
        .pwdn           (pwdn        ),
        .resetb         (resetb      ),
        .scl            (scl         ),
        .sda            (sda         ) 
    );

    capture             inst_capture( 
        .rst_n          (new_rst_n  ),
        .cfg_done       (cfg_done   ),
        .clk            (cmos_pclk  ),
        .vsync          (cmos_vsync ),
        .href           (cmos_href  ),
        .din            (cmos_din   ),
        .pixel_data     (pixel_data ),
        .pixel_vld      (pixel_vld  ),
        .sop            (sop        ),
        .eop            (eop        ) 
    );

    img_top             inst_img_top( 
        .clk            (cmos_pclk   ),
        .rst_n          (new_rst_n   ),
        .pixel_data     (pixel_data  ),
        .pixel_vld      (pixel_vld   ),
        .sop            (sop         ),
        .eop            (eop         ),
        .img_data       (img_data    ),
        .img_vld        (img_vld     ),
        .img_sop        (img_sop     ),
        .img_eop        (img_eop     ) 
    );

    sdram_top           inst_sdram_top( 
        .clk            (clk_100m   ),
        .clk_in         (cmos_pclk  ),
        .clk_out        (clk_75m    ),
        .rst_n          (new_rst_n  ),
        //capture
        .pixel_data     (img_data   ),
        .pixel_vld      (img_vld    ),
        .sop            (img_sop    ),
        .eop            (img_eop    ),
        //vga
        .vga_rdreq      (vga_rdreq  ),
        .vga_data       (vga_data   ),
        .vga_vld        (           ),
        //sdram
        .mem_addr       (mem_addr   ),
        .mem_ba         (mem_ba     ),
        .mem_cas_n      (mem_cas_n  ),
        .mem_cke        (mem_cke    ),
        .mem_cs_n       (mem_cs_n   ),
        .mem_dq         (mem_dq     ),
        .mem_dqm        (mem_dqm    ),
        .mem_ras_n      (mem_ras_n  ),
        .mem_we_n       (mem_we_n   ) 
    );

    vga_interface       inst_vga_interface( 
        .clk             (clk_75m    ),
        .rst_n           (new_rst_n  ),
        .vga_data        (vga_data   ),
        .vga_rdreq       (vga_rdreq  ),
        .hsync           (vga_hsync  ),
        .vsync           (vga_vsync  ),
        .rgb_data        (vga_rgb_data) 
    );

endmodule