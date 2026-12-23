module sel_driver(
    input clk, input rst_n,
    input [5:0] cnt_s, cnt_m,
    input [4:0] cnt_h,
    output reg [5:0] sel,
    output reg [7:0] dig
);
    // 共阳极段码，低电平点亮。位序为 gfedcba，最高位另接小数点。
    localparam ZER = 7'b1000000;
    localparam ONE = 7'b1111001;
    localparam TWO = 7'b0100100;
    localparam THR = 7'b0110000;
    localparam FOU = 7'b0011001;
    localparam FIV = 7'b0010010;
    localparam SIX = 7'b0000010;
    localparam SEV = 7'b1111000;
    localparam EIG = 7'b0000000;
    localparam NIN = 7'b0010000;
    parameter TIME_20US = 10'd1000;
    reg [9:0] cnt;
    wire add_cnt, end_cnt;

    // 除以 10 取十位，余数为个位。
    wire [3:0] sec_l = cnt_s % 10;
    wire [3:0] sec_h = cnt_s / 10;
    wire [3:0] min_l = cnt_m % 10;
    wire [3:0] min_h = cnt_m / 10;
    wire [3:0] hou_l = cnt_h % 10;
    wire [3:0] hou_h = cnt_h / 10;
    reg [3:0] data;
    reg dot;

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
    assign end_cnt = add_cnt && (cnt == TIME_20US - 1);

    // 每 20 us 把唯一的低电平循环右移一位。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            sel <= 6'b011_111;
        else if (end_cnt)
            sel <= {sel[0], sel[5:1]};
        else
            sel <= sel;
    end

    // 保留课堂的两级寄存器。切位后一拍更新 data、dot，再一拍更新 dig。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            data <= 0;
            dot <= 0;
        end else begin
            case (sel)
                6'b011111: begin data <= sec_l; dot <= 1; end
                6'b101111: begin data <= sec_h; dot <= 1; end
                6'b110111: begin data <= min_l; dot <= 0; end
                6'b111011: begin data <= min_h; dot <= 1; end
                6'b111101: begin data <= hou_l; dot <= 0; end
                6'b111110: begin data <= hou_h; dot <= 1; end
                default: begin data <= 0; dot <= 0; end
            endcase
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            dig <= 0;
        else begin
            case (data)
                0: dig <= {dot, ZER};
                1: dig <= {dot, ONE};
                2: dig <= {dot, TWO};
                3: dig <= {dot, THR};
                4: dig <= {dot, FOU};
                5: dig <= {dot, FIV};
                6: dig <= {dot, SIX};
                7: dig <= {dot, SEV};
                8: dig <= {dot, EIG};
                9: dig <= {dot, NIN};
                default: dig <= 0;
            endcase
        end
    end
endmodule
