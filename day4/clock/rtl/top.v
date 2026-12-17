module top(
    input               clk     ,
    input               rst_n   ,
    output      [5:0]   sel     ,//数码管 片选信号
    output      [7:0]   dig      //数码管 段选信号
);

    wire [5:0]  cnt_s   ;//60s计数器
    wire [5:0]  cnt_m   ;//60m计数器
    wire [4:0]  cnt_h   ;//24h计数器

    counter     inst_counter(
        .clk        (clk       ),
        .rst_n      (rst_n     ),
        .cnt_s      (cnt_s     ),
        .cnt_m      (cnt_m     ),
        .cnt_h      (cnt_h     )
    );

    sel_driver  inst_sel_driver(
        .clk        (clk       ),
        .rst_n      (rst_n     ),
        .cnt_s      (cnt_s     ),
        .cnt_m      (cnt_m     ),
        .cnt_h      (cnt_h     ),
        .sel        (sel       ),
        .dig        (dig       )
    );

endmodule
