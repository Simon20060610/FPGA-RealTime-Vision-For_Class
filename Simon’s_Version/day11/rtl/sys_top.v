module sys_top(input [3:0] buttons,
    input                   sys_clk     ,
    input                   sys_rst_n   ,
    //ov5640
    output                  cmos_pwdn   ,
    output                  cmos_resetb ,
    output                  cmos_scl    ,
    inout                   cmos_sda    ,
    output                  cmos_xclk   ,   //输出给摄像头的24mhz
    input                   cmos_pclk   ,   //输入的像素时钟84mhz
    input                   cmos_vsync  ,   //帧同步
    input                   cmos_href   ,   //行参考
    input        [7:0]      cmos_din    ,    //输入的像素数据字节
    //sdram
    output       [12:0]     mem_addr    ,
    output       [1:0]      mem_ba      ,
    output                  mem_cas_n   ,
    output                  mem_cke     ,
    output                  mem_cs_n    ,
    inout        [15:0]     mem_dq      ,
    output       [1:0]      mem_dqm     ,
    output                  mem_ras_n   ,
    output                  mem_we_n    ,
    output                  mem_clk     ,    //100m_s
    //vga
    output                  vga_hsync   ,
    output                  vga_vsync   ,
    output       [15:0]     vga_rgb
);
    wire [15:0] id,raw;
    wire [7:0] writes,reads,frames,bad,cmd,level;
    wire [2:0] mode;
    wire hs,vs,de;
    //pll
    wire                    clk_24m     ;
    wire                    clk_100m    ;
    wire                    clk_100m_s  ;
    wire                    clk_75m     ;
    wire                    locked      ;
    //cfg
    wire                    cfg_done    ;
    //capture
    wire        [15:0]      pixel_data  ;
    wire                    pixel_vld   ;
    wire                    sop         ;
    wire                    eop         ;
    //sdram
    wire                    rdreq        ;
    wire        [15:0]      pixel_dout   ;
    wire                    pixel_doutvld;

    assign cmos_xclk = clk_24m;
    assign mem_clk = clk_100m_s;

    pll_1   pll_1_inst (
        .areset     (~sys_rst_n ),
        .inclk0     (sys_clk    ),
        .c0         (clk_24m    ),
        .c1         (clk_100m   ),
        .c2         (clk_100m_s ),
        .c3         (clk_75m    ),
        .locked     (locked     )
    );


    cfg_top u_cfg_top(.id(id),
        .clk      (sys_clk      ),
        .rst_n    (sys_rst_n    ),
        .pwdn     (cmos_pwdn    ),
        .resetb   (cmos_resetb  ),
        .scl      (cmos_scl     ),
        .sda      (cmos_sda     ),
        .cfg_done (cfg_done     )
    );

    cmos_capture u_cmos_capture(
        .clk        (cmos_pclk  ),
        .rst_n      (sys_rst_n  ),
        .cfg_done   (cfg_done   ),
        .vsync      (cmos_vsync ),
        .href       (cmos_href  ),
        .din        (cmos_din   ),
        .pixel_data (pixel_data ),
        .pixel_vld  (pixel_vld  ),
        .sop        (sop        ),
        .eop        (eop        )
    );


    sdram_top u_sdram_top(.writes(writes),.reads(reads),
        .clk           (clk_100m      ),
        .clk_in        (cmos_pclk     ),
        .clk_out       (clk_75m       ),
        .rst_n         (sys_rst_n & locked ),
        .pixel_din     (pixel_data    ),
        .pixel_dinvld  (pixel_vld     ),
        .sop           (sop           ),
        .eop           (eop           ),
        .rdreq         (rdreq         ),
        .pixel_dout    (pixel_dout    ),
        .pixel_doutvld(pixel_doutvld),
        .mem_addr      (mem_addr      ),
        .mem_ba        (mem_ba        ),
        .mem_cas_n     (mem_cas_n     ),
        .mem_cke       (mem_cke       ),
        .mem_cs_n      (mem_cs_n      ),
        .mem_dq        (mem_dq        ),
        .mem_dqm       (mem_dqm       ),
        .mem_ras_n     (mem_ras_n     ),
        .mem_we_n      (mem_we_n      )
    );

    vga_driver u_vga_driver(
        .clk       (clk_75m  ),
        .rst_n     (sys_rst_n & locked ),
        .rgb_din   (pixel_dout),
        .tx_req    (rdreq      ),
        .pos_x     (),
        .pos_y     (),
        .vga_hsync(hs),
        .vga_vsync(vs),
        .vga_rgb(raw),
        .vga_de(de)
    );




    health monitor(cmos_pclk,sys_rst_n,cmos_vsync,cmos_href,pixel_vld,eop,frames,bad);
    view display(clk_75m,sys_rst_n & locked,hs,vs,de,raw,buttons,cmd,
                 vga_hsync,vga_vsync,vga_rgb,mode,level);
    reg [2:0] under=0;
    reg missed=0;
    always @(posedge clk_75m) begin
      if(!vs) missed<=0;
      if(rdreq && !pixel_doutvld && !missed) begin under<=under+1'b1;missed<=1;end
    end
    wire [63:0] status={id,locked,cfg_done,mode,under,level,frames,bad,writes,reads};
    altsource_probe #(.instance_id("LIVE"),.probe_width(64),.source_width(8),
        .source_initial_value("0")) watch(.probe(status),.source(cmd));
endmodule
