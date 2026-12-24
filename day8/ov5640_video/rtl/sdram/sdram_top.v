module sdram_top(
    input                   clk                 ,   //100MHz
    input                   clk_in              ,   //cmos pclk 84MHz
    input                   clk_out             ,   //vga pclk 75MHz
    input                   rst_n               ,
    //capture
    input       [15:0]      pixel_din           ,   //输入进来的像素数据
    input                   pixel_dinvld        ,
    input                   sop                 ,  
    input                   eop                 ,
    //vga
    input                   rdreq               ,
    output      [15:0]      pixel_dout          ,   //输出给vga的rgb565数据
    output                  pixel_doutvld       ,
    //sdram
	output       [12:0]     mem_addr            ,         
	output       [1:0]      mem_ba              ,         
	output                  mem_cas_n           ,         
	output                  mem_cke             ,         
	output                  mem_cs_n            ,         
	inout        [15:0]     mem_dq              ,         
	output       [1:0]      mem_dqm             ,         
	output                  mem_ras_n           ,         
	output                  mem_we_n             
);

    wire    [23:0]      avs_address           ;      
    wire    [1:0]       avs_byteenable_n      ; 
    wire                avs_chipselect        ;   
    wire    [15:0]      avs_writedata         ;    
    wire                avs_read_n            ;       
    wire                avs_write_n           ;      
    wire    [15:0]      avs_readdata          ;     
    wire                avs_readdatavalid     ;
    wire                avs_waitrequest       ;

    sdram   inst_sdram(
        //avs
        .avs_address       (avs_address      ),
        .avs_byteenable_n  (avs_byteenable_n ),
        .avs_chipselect    (avs_chipselect   ),
        .avs_writedata     (avs_writedata    ),
        .avs_read_n        (avs_read_n       ),
        .avs_write_n       (avs_write_n      ),
        .avs_readdata      (avs_readdata     ),
        .avs_readdatavalid (avs_readdatavalid),
        .avs_waitrequest   (avs_waitrequest  ),
        //sdram
        .clk_clk           (clk              ),
        .mem_addr          (mem_addr         ),
        .mem_ba            (mem_ba           ),
        .mem_cas_n         (mem_cas_n        ),
        .mem_cke           (mem_cke          ),
        .mem_cs_n          (mem_cs_n         ),
        .mem_dq            (mem_dq           ),
        .mem_dqm           (mem_dqm          ),
        .mem_ras_n         (mem_ras_n        ),
        .mem_we_n          (mem_we_n         ),
        .reset_reset_n     (rst_n            ) 
	);

    sdram_ctrl      inst_sdram_ctrl(
        .clk                (clk                ),
        .clk_in             (clk_in             ),
        .clk_out            (clk_out            ),
        .rst_n              (rst_n              ),
        //capture
        .pixel_din           (pixel_din         ),   //输入进来的像素数据
        .pixel_dinvld        (pixel_dinvld      ),
        .sop                 (sop               ),  
        .eop                 (eop               ),
        //vga
        .rdreq               (rdreq             ),
        .pixel_dout          (pixel_dout        ),   //输出给vga的rgb565数据
        .pixel_doutvld       (pixel_doutvld     ),
        //avs 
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

endmodule 