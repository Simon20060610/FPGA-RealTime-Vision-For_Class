// 顶层只负责连线，时分秒总线从计数器接到显示驱动。
module top(
    input clk, input rst_n,
    output [5:0] sel,
    output [7:0] dig
);
    wire [5:0] cnt_s, cnt_m;
    wire [4:0] cnt_h;

    counter inst_counter(
        .clk(clk), .rst_n(rst_n),
        .cnt_s(cnt_s), .cnt_m(cnt_m), .cnt_h(cnt_h)
    );

    sel_driver inst_sel_driver(
        .clk(clk), .rst_n(rst_n),
        .cnt_s(cnt_s), .cnt_m(cnt_m), .cnt_h(cnt_h),
        .sel(sel), .dig(dig)
    );
endmodule
