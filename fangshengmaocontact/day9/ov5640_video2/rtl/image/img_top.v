module img_top( 
    input               clk         ,   //pclk 
    input               rst_n       ,
    //capture 传递进来
    input       [15:0]  pixel_data  ,   //RGB565数据 
    input               pixel_vld   ,   //数据有效信号 
    input               sop         ,   //帧头
    input               eop         ,   //帧尾
    //传递给sdram缓存 
    output      [15:0]  img_data    ,
    output              img_vld     ,
    output              img_sop     ,
    output              img_eop             
);

    wire        [7:0]   gray_data   ;
    wire                gray_vld    ;
    wire                gray_sop    ;
    wire                gray_eop    ;

    wire        [7:0]   gs_data     ;
    wire                gs_vld      ;
    wire                gs_sop      ;
    wire                gs_eop      ;

    wire                bin_data    ;
    wire                bin_vld     ;
    wire                bin_sop     ;
    wire                bin_eop     ;

    wire                sobel_data  ;
    wire                sobel_vld   ;
    wire                sobel_sop   ;
    wire                sobel_eop   ;

    gray            inst_gray( 
        .clk            (clk         ),
        .rst_n          (rst_n       ),
        .pixel_data     (pixel_data  ),
        .pixel_vld      (pixel_vld   ),
        .sop            (sop         ),
        .eop            (eop         ),
        .gray_data      (gray_data   ),
        .gray_vld       (gray_vld    ),
        .gray_sop       (gray_sop    ),
        .gray_eop       (gray_eop    ) 
    );

    gauss_filter    inst_gauss_filter( 
        .clk            (clk         ),
        .rst_n          (rst_n       ),
        .gray_data      (gray_data   ),
        .gray_vld       (gray_vld    ),
        .gray_sop       (gray_sop    ),
        .gray_eop       (gray_eop    ),
        .gs_data        (gs_data     ),
        .gs_vld         (gs_vld      ),
        .gs_sop         (gs_sop      ),
        .gs_eop         (gs_eop      ) 
    );

    binary          inst_binary( 
        .clk            (clk         ),
        .rst_n          (rst_n       ),
        .gs_data        (gs_data     ),
        .gs_vld         (gs_vld      ),
        .gs_sop         (gs_sop      ),
        .gs_eop         (gs_eop      ),
        .bin_data       (bin_data    ),
        .bin_vld        (bin_vld     ),
        .bin_sop        (bin_sop     ),
        .bin_eop        (bin_eop     ) 
    );

    sobel           inst_sobel( 
        .clk            (clk         ),
        .rst_n          (rst_n       ),
        .bin_data       (bin_data    ),
        .bin_vld        (bin_vld     ),
        .bin_sop        (bin_sop     ),
        .bin_eop        (bin_eop     ),
        .sobel_data     (sobel_data  ),
        .sobel_vld      (sobel_vld   ),
        .sobel_sop      (sobel_sop   ),
        .sobel_eop      (sobel_eop   ) 
    );

    //输出灰度化图像  8 -> RGB888 -> RGB565
    //{gray_data[7:3],gray_data[7:2],gray_data[7:3]}
    //输出二值化图像 1 -> 拼接16次  16'hff 白色  16'h00黑色
    //{16{sobel_data}}

    assign img_data = {16{sobel_data}};
    assign img_vld  = sobel_vld;
    assign img_sop  = sobel_sop;
    assign img_eop  = sobel_eop;

endmodule