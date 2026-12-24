module img_process(
    input           clk         ,   //pclk 
    input           rst_n       ,
    input           din_sop     ,
    input           din_eop     ,
    input           din_vld     ,
    input   [15:0]  din         ,   //rgb565

    output          dout_sop    ,
    output          dout_eop    ,
    output          dout_vld    ,
    output  [15:0]  dout            
);

    wire            gray_sop    ;
    wire            gray_eop    ;
    wire            gray_vld    ;
    wire   [7:0]    gray        ;

    wire            gauss_sop   ;
    wire            gauss_eop   ;
    wire            gauss_vld   ;
    wire   [7:0]    gauss       ;

    wire            binary_sop  ;
    wire            binary_eop  ;
    wire            binary_vld  ;
    wire            binary      ;

    wire            sobel_sop   ;
    wire            sobel_eop   ;
    wire            sobel_vld   ;
    wire            sobel       ;


    rgb565_gray     inst_rgb565_gray(
        .clk         (clk           ),
        .rst_n       (rst_n         ),
        .din_sop     (din_sop       ),
        .din_eop     (din_eop       ),
        .din_vld     (din_vld       ),
        .din         (din           ),
        .dout_sop    (gray_sop      ),
        .dout_eop    (gray_eop      ),
        .dout_vld    (gray_vld      ),
        .dout        (gray          ) 
    );


    gauss_filter    inst_gauss_filter(
        .clk         (clk           ),
        .rst_n       (rst_n         ),
        .din_sop     (gray_sop      ),
        .din_eop     (gray_eop      ),
        .din_vld     (gray_vld      ),
        .din         (gray          ),
        .dout_sop    (gauss_sop     ),
        .dout_eop    (gauss_eop     ),
        .dout_vld    (gauss_vld     ),
        .dout        (gauss         ) 
    );

    gray_bin        inst_gray_bin(
        .clk         (clk           ),
        .rst_n       (rst_n         ),
        .din_sop     (gauss_sop     ),
        .din_eop     (gauss_eop     ),
        .din_vld     (gauss_vld     ),
        .din         (gauss         ),
        .dout_sop    (binary_sop    ),
        .dout_eop    (binary_eop    ),
        .dout_vld    (binary_vld    ),
        .dout        (binary        ) 
    );

    sobel           inst_sobel(
        .clk         (clk           ),
        .rst_n       (rst_n         ),
        .din_sop     (binary_sop    ),
        .din_eop     (binary_eop    ),
        .din_vld     (binary_vld    ),
        .din         (binary        ),
        .dout_sop    (sobel_sop     ),
        .dout_eop    (sobel_eop     ),
        .dout_vld    (sobel_vld     ),
        .dout        (sobel         ) 
    );

    assign dout_sop = sobel_sop     ;
    assign dout_eop = sobel_eop     ;
    assign dout_vld = sobel_vld     ;
    assign dout     = {16{sobel}}   ;

    //灰度化的图像  ：  8 -> rgb888 (拼接三次灰度图像) -> rgb565( 截取高5位6位5位)
    //二值化的图像 ： 把1位拼接16次 16个0 或者16个1 要么显示黑色要么显示白色


endmodule