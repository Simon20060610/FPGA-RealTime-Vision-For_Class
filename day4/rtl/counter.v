// 四级同步计数器。进位只作使能，所有寄存器共用 clk。
module counter(
    input clk, input rst_n,
    output reg [5:0] cnt_s, cnt_m,
    output reg [4:0] cnt_h
);
    // 50 MHz 下课堂演示每 0.2 秒走一格。正常计时改成 26'd50_000_000。
    parameter TIME_1S = 26'd10_000_000;
    reg [25:0] cnt;
    wire add_cnt, end_cnt, add_cnt_s, end_cnt_s;
    wire add_cnt_m, end_cnt_m, add_cnt_h, end_cnt_h;

    // 从 0 开始，计满 N 拍时末值为 N-1。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cnt <= 0;
        else if (add_cnt) begin
            if (end_cnt)
                cnt <= 0;
            else
                cnt <= cnt + 1'b1;
        end else
            cnt <= cnt;
    end
    assign add_cnt = 1'b1;
    assign end_cnt = add_cnt && (cnt == TIME_1S - 1);

    // 秒停在 59 时，还要等下一次节拍才能进位。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cnt_s <= 0;
        else if (add_cnt_s) begin
            if (end_cnt_s)
                cnt_s <= 0;
            else
                cnt_s <= cnt_s + 1'b1;
        end else
            cnt_s <= cnt_s;
    end
    assign add_cnt_s = end_cnt;
    assign end_cnt_s = add_cnt_s && (cnt_s == 59);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cnt_m <= 0;
        else if (add_cnt_m) begin
            if (end_cnt_m)
                cnt_m <= 0;
            else
                cnt_m <= cnt_m + 1'b1;
        end else
            cnt_m <= cnt_m;
    end
    assign add_cnt_m = end_cnt_s;
    assign end_cnt_m = add_cnt_m && (cnt_m == 59);

    // 23:59:59 的下一拍同时清零时、分、秒。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cnt_h <= 0;
        else if (add_cnt_h) begin
            if (end_cnt_h)
                cnt_h <= 0;
            else
                cnt_h <= cnt_h + 1'b1;
        end else
            cnt_h <= cnt_h;
    end
    assign add_cnt_h = end_cnt_m;
    assign end_cnt_h = add_cnt_h && (cnt_h == 23);
endmodule
