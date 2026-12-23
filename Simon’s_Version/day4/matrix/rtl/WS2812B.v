// 50 MHz，低有效复位。MODE 0 混播，1 三图，2 动画。
module WS2812B #(
    parameter MODE = 0, parameter FLIP_Y = 0,
    parameter STILL = 50_000_000, parameter MOVIE = 5_000_000
)(input clk, input rst_n, output reg MT_IN);
    `include "length.vh"
    localparam IDLE=3'b001, DATA=3'b010, RST=3'b100;
    localparam FIRST = MODE==2 ? 3 : 0;
    localparam LAST = MODE==1 ? 2 : FRAMES-1;
    reg [2:0] state_c, state_n;
    reg [5:0] cnt_bit, cnt_64;
    reg [4:0] cnt_24;
    reg [25:0] cnt_rst;
    reg [11:0] cnt;
    // 一行十六进制代表一整帧。同步读在首个高脉冲前完成。
    reg [63:0] data1 [0:FRAMES-1];
    reg [63:0] bitmap;
    initial $readmemh("frames.hex",data1);
    always @(posedge clk) bitmap <= data1[cnt];

    wire [5:0] pixel = FLIP_Y ? (cnt_64 ^ 6'd56) : cnt_64;
    wire [23:0] color = cnt==0 ? 24'h0c1800 : // 金色，GRB
                        cnt==1 ? 24'h001802 : // 红色
                        cnt==2 ? 24'h100018 : // 青蓝
                                 24'h090909;
    wire [23:0] data2 = bitmap[63-pixel] ? color : 24'd0;
    wire data3 = data2[23-cnt_24];

    // 每位 60 拍，每灯 24 位，每帧 64 灯。只在帧间切换图像。
    wire add_cnt_bit = state_c==DATA;
    wire end_cnt_bit = add_cnt_bit && cnt_bit==59;
    wire add_cnt_24 = end_cnt_bit;
    wire end_cnt_24 = add_cnt_24 && cnt_24==23;
    wire add_cnt_64 = end_cnt_24;
    wire end_cnt_64 = add_cnt_64 && cnt_64==63;
    // 发送占 92160 拍，另有一拍 IDLE。上电也先保持至少 300 us 低电平。
    wire [25:0] period_ticks = cnt<3 ? STILL : MOVIE;
    wire [25:0] low_ticks = period_ticks>107161 ? period_ticks-92161 : 15000;
    wire add_cnt_rst = state_c==RST || state_c==IDLE;
    wire end_cnt_rst = state_c==RST && cnt_rst==low_ticks-1;
    wire add_cnt = end_cnt_rst;
    wire end_cnt = add_cnt && cnt==LAST;
    reg startup;

    always @(*) begin
        state_n = state_c;
        case(state_c)
            IDLE: if (!startup || cnt_rst==14999) state_n=DATA;
            DATA: if (end_cnt_64) state_n=RST;
            RST: if (end_cnt_rst) state_n=IDLE;
            default: state_n=IDLE;
        endcase
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_c <= IDLE;
            startup <= 1;
            cnt_bit <= 0;
            cnt_24 <= 0;
            cnt_64 <= 0;
            cnt_rst <= 0;
            cnt <= FIRST;
            MT_IN <= 0;
        end else begin
            state_c <= state_n;
            if (state_n==DATA) startup <= 0;
            if (add_cnt_bit) cnt_bit <= end_cnt_bit ? 0 : cnt_bit+1'b1;
            if (add_cnt_24) cnt_24 <= end_cnt_24 ? 0 : cnt_24+1'b1;
            if (add_cnt_64) cnt_64 <= end_cnt_64 ? 0 : cnt_64+1'b1;
            if (add_cnt_rst)
                cnt_rst <= (end_cnt_rst || state_n==DATA) ? 0 : cnt_rst+1'b1;
            if (add_cnt) cnt <= end_cnt ? FIRST : cnt+1'b1;
            // 0 码高 15 拍，1 码高 30 拍，其他时间均输出低。
            MT_IN <= add_cnt_bit && (cnt_bit < (data3 ? 30 : 15));
        end
    end
endmodule
