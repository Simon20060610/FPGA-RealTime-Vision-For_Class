// AWC_C4 DVK，50 MHz。KEY1 复位，KEY2 模式，KEY3 下一张，KEY4 上一张。
module shapes #(
    parameter integer FILTER=1_000_000, // 20 ms
    parameter integer PERIOD=100_000_000 // 2 s
)(
    input clk, rst_n, key2_n, key3_n, key4_n,
    output reg MT_IN,
    output [5:0] sel,
    output [7:0] dig
);
    // 异步复位，同步释放。上电先经过两拍复位。
    reg [1:0] ready = 0;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) ready <= 0;
        else ready <= {ready[0],1'b1};
    wire reset_n = ready[1];
    wire toggle, forward, backward;
    button #(FILTER) mode_key(clk,reset_n,key2_n,toggle);
    button #(FILTER) next_key(clk,reset_n,key3_n,forward);
    button #(FILTER) prev_key(clk,reset_n,key4_n,backward);

    reg auto_mode;
    reg [1:0] requested;
    reg [26:0] timer;
    wire [1:0] successor = requested==2 ? 2'd0 : requested+2'd1;
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            auto_mode <= 0;
            requested <= 0;
            timer <= 0;
        end else if (toggle) begin
            auto_mode <= !auto_mode;
            timer <= 0;
        end else if (auto_mode) begin
            if (timer==PERIOD-1) begin
                timer <= 0;
                requested <= successor;
            end else timer <= timer+1'b1;
        end else if (forward) requested <= successor;
        else if (backward) requested <= requested==0 ? 2'd2 : requested-2'd1;
    end

    // 发送期间固定图号。帧间低电平满 300 us 后再更新数码管。
    reg [1:0] frame, shown;
    reg sending, valid;
    reg [13:0] gap;
    reg [5:0] cnt_bit, cnt_64;
    reg [4:0] cnt_24;
    wire [63:0] bitmap = frame==0 ? 64'h1818ff7e3c3c66c3 :
                         frame==1 ? 64'h66ffffff7e3c1800 :
                                    64'h007e424242427e00;
    // 从左上角开始，每行八位。图案左右对称。
    wire [23:0] grb = frame==0 ? 24'h0c1800 :
                      frame==1 ? 24'h001802 : 24'h100018;
    wire data = bitmap[63-cnt_64] && grb[23-cnt_24];
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            sending <= 0;
            valid <= 0;
            frame <= 0;
            shown <= 0;
            cnt_bit <= 0;
            cnt_24 <= 0;
            cnt_64 <= 0;
            gap <= 0;
            MT_IN <= 0;
        end else if (!sending) begin
            MT_IN <= 0;
            if (gap==14999) begin
                gap <= 0;
                sending <= 1;
                shown <= frame;
                frame <= requested;
            end else gap <= gap+1'b1;
        end else begin
            // 60 拍一位，0 码高 15 拍，1 码高 30 拍。
            MT_IN <= cnt_bit < (data ? 6'd30 : 6'd15);
            if (cnt_bit==59) begin
                cnt_bit <= 0;
                if (cnt_24==23) begin
                    cnt_24 <= 0;
                    if (cnt_64==63) begin
                        cnt_64 <= 0;
                        sending <= 0;
                        valid <= 1;
                    end else cnt_64 <= cnt_64+1'b1;
                end else cnt_24 <= cnt_24+1'b1;
            end else cnt_bit <= cnt_bit+1'b1;
        end
    end

    // 保留电子钟个位的 1/6 占空比，其余五位熄灭。
    reg [12:0] scan;
    always @(posedge clk or negedge reset_n)
        if (!reset_n) scan <= 0;
        else scan <= scan==5999 ? 13'd0 : scan+1'b1;
    assign sel = valid && scan<1000 ? 6'b011111 : 6'b111111;
    wire [6:0] segments = shown==0 ? 7'h79 : shown==1 ? 7'h24 : 7'h30;
    assign dig = {!auto_mode,segments};
endmodule

// 双触发器同步。按下和释放都需连续稳定 FILTER 拍，长按只产生一个脉冲。
module button #(parameter integer FILTER=1_000_000)(
    input clk, reset_n, key_n, output reg pulse
);
    reg meta, sync, level;
    reg [19:0] count;
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            meta <= 1;
            sync <= 1;
            level <= 1;
            count <= 0;
            pulse <= 0;
        end else begin
            meta <= key_n;
            sync <= meta;
            pulse <= 0;
            if (sync==level) count <= 0;
            else if (count==FILTER-1) begin
                level <= sync;
                count <= 0;
                pulse <= !sync;
            end else count <= count+1'b1;
        end
    end
endmodule
