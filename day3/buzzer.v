// Bad Apple!! 主旋律节选，八小节循环。无源蜂鸣器，高电平静音。
module buzzer #(
    parameter integer CLK_HZ = 50_000_000,
    parameter integer BPM = 138
)(
    input wire clk,
    input wire rst_n,
    output reg buzzer
);
    // 四分音符为一拍。先除再乘，避免 50 MHz * 60 溢出。
    localparam integer STEP = (CLK_HZ / BPM) * 30; // 八分音符
    localparam integer LAST = 52;

    // 一个方波周期需要的时钟数。最低音 G#4 约需 120773 个时钟。
    localparam [16:0] GS4 = CLK_HZ / 415,
                      A4  = CLK_HZ / 440,
                      B4  = CLK_HZ / 494,
                      C5  = CLK_HZ / 523,
                      D5  = CLK_HZ / 587,
                      E5  = CLK_HZ / 659,
                      G5  = CLK_HZ / 784,
                      A5  = CLK_HZ / 880,
                      REST = 0;

    reg [16:0] cnt1; // 方波周期内的位置
    reg [31:0] cnt2; // 当前音符已经播放的时钟数
    reg [5:0]  cnt3; // 乐谱序号
    reg [16:0] period;
    reg long_note;

    // 左边一位决定时长，0 为半拍，1 为一拍。右边是音高。
    always @(*) begin
        case (cnt3)
            6'd00: {long_note, period} = {1'b0, A4};
            6'd01: {long_note, period} = {1'b0, B4};
            6'd02: {long_note, period} = {1'b0, C5};
            6'd03: {long_note, period} = {1'b0, D5};
            6'd04: {long_note, period} = {1'b1, E5};
            6'd05: {long_note, period} = {1'b0, A5};
            6'd06: {long_note, period} = {1'b0, G5};
            6'd07: {long_note, period} = {1'b1, E5};
            6'd08: {long_note, period} = {1'b1, A4};
            6'd09: {long_note, period} = {1'b0, E5};
            6'd10: {long_note, period} = {1'b0, D5};
            6'd11: {long_note, period} = {1'b0, C5};
            6'd12: {long_note, period} = {1'b0, B4};
            6'd13: {long_note, period} = {1'b0, A4};
            6'd14: {long_note, period} = {1'b0, B4};
            6'd15: {long_note, period} = {1'b0, C5};
            6'd16: {long_note, period} = {1'b0, D5};
            6'd17: {long_note, period} = {1'b1, E5};
            6'd18: {long_note, period} = {1'b0, D5};
            6'd19: {long_note, period} = {1'b0, C5};
            6'd20: {long_note, period} = {1'b0, B4};
            6'd21: {long_note, period} = {1'b0, A4};
            6'd22: {long_note, period} = {1'b0, B4};
            6'd23: {long_note, period} = {1'b0, C5};
            6'd24: {long_note, period} = {1'b0, B4};
            6'd25: {long_note, period} = {1'b0, A4};
            6'd26: {long_note, period} = {1'b0, GS4};
            6'd27: {long_note, period} = {1'b0, B4};
            6'd28: {long_note, period} = {1'b0, A4};
            6'd29: {long_note, period} = {1'b0, B4};
            6'd30: {long_note, period} = {1'b0, C5};
            6'd31: {long_note, period} = {1'b0, D5};
            6'd32: {long_note, period} = {1'b1, E5};
            6'd33: {long_note, period} = {1'b0, A5};
            6'd34: {long_note, period} = {1'b0, G5};
            6'd35: {long_note, period} = {1'b1, E5};
            6'd36: {long_note, period} = {1'b1, A4};
            6'd37: {long_note, period} = {1'b0, E5};
            6'd38: {long_note, period} = {1'b0, D5};
            6'd39: {long_note, period} = {1'b0, C5};
            6'd40: {long_note, period} = {1'b0, B4};
            6'd41: {long_note, period} = {1'b0, A4};
            6'd42: {long_note, period} = {1'b0, B4};
            6'd43: {long_note, period} = {1'b0, C5};
            6'd44: {long_note, period} = {1'b0, D5};
            6'd45: {long_note, period} = {1'b1, E5};
            6'd46: {long_note, period} = {1'b0, D5};
            6'd47: {long_note, period} = {1'b0, C5};
            6'd48: {long_note, period} = {1'b1, B4};
            6'd49: {long_note, period} = {1'b1, C5};
            6'd50: {long_note, period} = {1'b1, D5};
            6'd51: {long_note, period} = {1'b0, E5};
            6'd52: {long_note, period} = {1'b0, REST};
            default: {long_note, period} = {1'b0, REST};
        endcase
    end

    wire [31:0] duration = long_note ? 2 * STEP : STEP;
    wire next_note = (cnt2 == duration - 1);
    // 每个音末尾留出约 14 ms，让相邻音符听起来更清楚。
    wire mute = (period == REST) || (cnt2 >= duration - STEP / 16);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt2 <= 0;
            cnt3 <= 0;
        end else if (next_note) begin
            cnt2 <= 0;
            cnt3 <= (cnt3 == LAST) ? 6'd0 : cnt3 + 1'b1;
        end else begin
            cnt2 <= cnt2 + 1'b1;
        end
    end

    // 每次换音从头开始计数，前半周期输出低电平。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt1 <= 0;
            buzzer <= 1'b1;
        end else if (mute || next_note) begin
            cnt1 <= 0;
            buzzer <= 1'b1;
        end else begin
            cnt1 <= (cnt1 == period - 1'b1) ? 17'd0 : cnt1 + 1'b1;
            buzzer <= (cnt1 >= (period >> 1));
        end
    end
endmodule
