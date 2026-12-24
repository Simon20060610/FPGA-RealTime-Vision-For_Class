// ============================================================================
// 6位共阳极七段数码管十六进制/符号动态扫描驱动 (适配 AWC_C4MB)
//   sel[0] = PIN_A4 = S1 (最左位), ..., sel[5] = PIN_B1 = S6 (最右位), 低有效
//   dig[7:0] = {DP, G, F, E, D, C, B, A}, 低有效
// 编码 d0(最右) ~ d5(最左):
//   5'h00~5'h0F : 0~9, A, b, C, d, E, F
//   5'h10       : P (Pass)
//   5'h11       : - (横杠)
//   其他        : 熄灭
// ============================================================================
module seg_hex_driver #(
    parameter SCAN_DIV = 16'd50_000   // 1ms @ 50MHz -> 整屏刷新约 167Hz
)(
    input               clk     ,
    input               rst_n   ,
    input       [4:0]   d5      ,   // 最左 S1
    input       [4:0]   d4      ,   // S2
    input       [4:0]   d3      ,   // S3
    input       [4:0]   d2      ,   // S4
    input       [4:0]   d1      ,   // S5
    input       [4:0]   d0      ,   // 最右 S6
    input       [5:0]   dp_en   ,   // 小数点使能 (高有效), dp_en[5]=S1 .. dp_en[0]=S6
    output reg  [5:0]   sel     ,
    output reg  [7:0]   dig
);

    reg [15:0] scan_cnt;
    reg [2:0]  pos;
    reg [4:0]  cur_ch;
    reg        cur_dp;
    reg [6:0]  seg7;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scan_cnt <= 16'd0;
            pos      <= 3'd0;
        end
        else if (scan_cnt >= SCAN_DIV - 1) begin
            scan_cnt <= 16'd0;
            pos      <= (pos == 3'd5) ? 3'd0 : (pos + 1'b1);
        end
        else begin
            scan_cnt <= scan_cnt + 1'b1;
        end
    end

    always @(*) begin
        case (pos)
            3'd0: begin cur_ch = d5; cur_dp = dp_en[5]; end // S1 (sel[0]=0)
            3'd1: begin cur_ch = d4; cur_dp = dp_en[4]; end // S2 (sel[1]=0)
            3'd2: begin cur_ch = d3; cur_dp = dp_en[3]; end // S3 (sel[2]=0)
            3'd3: begin cur_ch = d2; cur_dp = dp_en[2]; end // S4 (sel[3]=0)
            3'd4: begin cur_ch = d1; cur_dp = dp_en[1]; end // S5 (sel[4]=0)
            3'd5: begin cur_ch = d0; cur_dp = dp_en[0]; end // S6 (sel[5]=0)
            default: begin cur_ch = 5'h1F; cur_dp = 1'b0; end
        endcase
    end

    always @(*) begin
        case (cur_ch)
            5'h00: seg7 = 7'b100_0000; // 0
            5'h01: seg7 = 7'b111_1001; // 1
            5'h02: seg7 = 7'b010_0100; // 2
            5'h03: seg7 = 7'b011_0000; // 3
            5'h04: seg7 = 7'b001_1001; // 4
            5'h05: seg7 = 7'b001_0010; // 5
            5'h06: seg7 = 7'b000_0010; // 6
            5'h07: seg7 = 7'b111_1000; // 7
            5'h08: seg7 = 7'b000_0000; // 8
            5'h09: seg7 = 7'b001_0000; // 9
            5'h0A: seg7 = 7'b000_1000; // A
            5'h0B: seg7 = 7'b000_0011; // b
            5'h0C: seg7 = 7'b100_0110; // C
            5'h0D: seg7 = 7'b010_0001; // d
            5'h0E: seg7 = 7'b000_0110; // E
            5'h0F: seg7 = 7'b000_1110; // F
            5'h10: seg7 = 7'b000_1100; // P
            5'h11: seg7 = 7'b011_1111; // -
            default: seg7 = 7'b111_1111; // blank
        endcase
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sel <= 6'b111_111;
            dig <= 8'hFF;
        end
        else begin
            sel <= ~(6'b000_001 << pos);
            dig <= {~cur_dp, seg7};
        end
    end

endmodule
