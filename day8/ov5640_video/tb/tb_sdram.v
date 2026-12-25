`include "../rtl/param.v"
`timescale 1ns/1ps
module tb_sdram();

    reg             rst_n       ;
    reg             clk         ;
    //pll_0
    wire            clk_100m    ; 
    wire            clk_100m_s  ; 
    wire            clk_75m     ;   
    wire            locked0     ;
    //pll_debug
    wire            cmos_pclk     ;   
    wire            locked1     ;
    //capature
    reg             cfg_done    ;
    reg             vsync       ;
    reg             href        ;
    reg    [7:0]    din         ;
    wire   [15:0]   pixel_data  ;
    wire            pixel_vld   ;
    wire            sop         ;
    wire            eop         ;

    wire            vga_rdreq   ;       
    wire  [15:0]    vga_dout    ;
    wire            vga_doutvld ;

    wire  [12:0]     mem_addr  ;
    wire  [1:0]      mem_ba    ;
    wire             mem_cas_n ;
    wire             mem_cke   ;
    wire             mem_cs_n  ;
    wire  [15:0]     mem_dq    ;
    wire  [1:0]      mem_dqm   ;
    wire             mem_ras_n ;
    wire             mem_we_n  ;


    pll_1	pll_1_inst (
    	.areset     (~rst_n ),
    	.inclk0     (clk    ),
    	.c0         (),
    	.c1         (clk_100m   ),
    	.c2         (clk_100m_s ),
    	.c3         (clk_75m    ),
    	.locked     (locked0    )
    );


    pll_debug	pll_debug_inst (
    	.areset     (~rst_n ),
    	.inclk0     (clk    ),
    	.c0         (cmos_pclk ),
    	.locked     (locked1 )
    );

    cmos_capture u_cmos_capture(
        .clk        (cmos_pclk        ),
        .rst_n      (rst_n & locked1     ),
        .cfg_done   (cfg_done   ),
        .vsync      (vsync      ),
        .href       (href       ),
        .din        (din        ),
        .pixel_data (pixel_data ),
        .pixel_vld  (pixel_vld  ),
        .sop        (sop        ),
        .eop        (eop        )
    );
    
    sdram_top u_sdram_top(
        .clk           (clk_100m        ),
        .clk_in        (cmos_pclk         ),
        .clk_out       (clk_75m         ),
        .rst_n         (rst_n & locked0 ),
        .pixel_din     (pixel_data      ),
        .pixel_dinvld  (pixel_vld       ),
        .sop           (sop             ),
        .eop           (eop             ),
        .rdreq         (vga_rdreq       ),
        .pixel_dout    (vga_dout        ),
        .pixel_doutvld (vga_doutvld     ),
        .mem_addr      (mem_addr        ),
        .mem_ba        (mem_ba          ),
        .mem_cas_n     (mem_cas_n       ),
        .mem_cke       (mem_cke         ),
        .mem_cs_n      (mem_cs_n        ),
        .mem_dq        (mem_dq          ),
        .mem_dqm       (mem_dqm         ),
        .mem_ras_n     (mem_ras_n       ),
        .mem_we_n      (mem_we_n        )
    );
    
    vga_driver u_vga_driver(
        .clk       (clk_75m   ),
        .rst_n     (rst_n & locked0),
        .rgb_din   (vga_dout   ),
        .tx_req    (vga_rdreq  ),
        .pos_x     (),
        .pos_y     (),
        .vga_hsync (),
        .vga_vsync (),
        .vga_rgb   (),
        .vga_de    ()
    );
    

    sdr u_sdr(
        .Clk   (clk_100m_s  ),
        .Cke   (mem_cke   ),
        .Cs_n  (mem_cs_n  ),
        .Ras_n (mem_ras_n ),
        .Cas_n (mem_cas_n ),
        .We_n  (mem_we_n  ),
        .Addr  (mem_addr  ),
        .Ba    (mem_ba    ),
        .Dq    (mem_dq    ),
        .Dqm   (mem_dqm   )
    );
       
    parameter CYCLE = 20;     
    always #10 clk = ~clk;
    
    reg  [39:0] state;
    always @(*)begin 
        case (u_sdram_top.inst_sdram_ctrl.state_c)
            u_sdram_top.inst_sdram_ctrl.IDLE : state  = " IDLE"; 
            u_sdram_top.inst_sdram_ctrl.WRITE : state = "WRITE"; 
            u_sdram_top.inst_sdram_ctrl.READ : state  = " READ"; 
            u_sdram_top.inst_sdram_ctrl.DONE : state  = " DONE"; 
            default: state = 0;
        endcase
    end

    integer i,j;
    initial begin 
        clk = 0;
        rst_n = 1'b0;
        cfg_done = 1'b1;//默认配置完成
        vsync = 1'b0;
        href = 1'b0;
        din = 0;
        #(CYCLE*20);
        rst_n = 1'b1;
        # 250000;//等待上电初始化完成
        repeat(10)begin//产生5帧图像数据
            //DVP接口传输一帧的完整时序
            vsync = 1'b1;
             repeat(3000) @(posedge cmos_pclk);
            vsync = 1'b0;
            repeat(5000) @(posedge cmos_pclk);
            for (j=0;j<`V_AV;j=j+1)  begin  //产生一帧图像的像素数据
                for ( i=0;i<(`H_AV*2);i=i+1) begin //产生一行像素数据
                    #1
                    href = 1'b1;
                    din = $random;
                    @(posedge cmos_pclk);
                end
                href = 1'b0;
                din = 0;
                repeat(500) @(posedge cmos_pclk);
            end
            #(CYCLE*2000);
        end
        $stop;

   end 
     
    
  
   

endmodule