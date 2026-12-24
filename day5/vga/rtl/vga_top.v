module vga_top(
    input           clk     ,
    input           rst_n   ,
    output          hsync   ,   //行同步信号
    output          vsync   ,   //场同步信号
    output  [15:0]  rgb_data    //rgb565
);

    //pll
    wire            clk_25m ;
    wire            locked  ;
    //interface
    wire    [10:0]  pixel_x ;
    wire    [10:0]  pixel_y ;
    wire            DE      ;

    pll     pll_inst (
        .areset     (~rst_n ), //高有效的复位
        .inclk0     (clk    ), //输入50m时钟
        .c0         (clk_25m), //输出25m时钟
        .locked     (locked )  //代表pll设置完成
    );

    vga_interface   inst_vga_interface(
        .clk        (clk_25m),
        .rst_n      (rst_n & locked),
        .hsync      (hsync  ),
        .vsync      (vsync  ),
        .pixel_x    (pixel_x),
        .pixel_y    (pixel_y),
        .DE         (DE     )
    );

    vga_display     inst_vga_display(
        .clk        (clk_25m),
        .rst_n      (rst_n & locked ),
        .pixel_x    (pixel_x),
        .pixel_y    (pixel_y),
        .DE         (DE     ),
        .rgb_data   (rgb_data)
    );

endmodule
