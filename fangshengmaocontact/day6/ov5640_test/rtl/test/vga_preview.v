`include "../param.v"
// ============================================================================
// 免 SDRAM 的片内 M9K VGA 实时预览模块
//   - 使用片内 160x120x8bit (RGB332, 约 153.6Kbits) 双口 RAM 缓存一帧降采样图像
//   - 1280x720 按 8x6 降采样为 160x120; 640x480 按 4x4 降采样为 160x120
//   - VGA 640x480@60Hz (25MHz) 按 4x4 放大输出全屏实时画面
//   - 未收到摄像头画面前输出深蓝色带白框待机画面, 便于同时验证 VGA 显示器本身
// ============================================================================
module vga_preview(
    input               rst_n       ,
    // 写侧 (cmos_pclk 域, 接 capture 输出)
    input               cmos_pclk   ,
    input       [15:0]  pixel_data  ,
    input               pixel_vld   ,
    input               sop         ,
    input               eop         ,
    // 读侧 (25MHz VGA 时钟域)
    input               vga_clk     ,
    input               has_frame   ,
    output reg          vga_hsync   ,
    output reg          vga_vsync   ,
    output reg  [15:0]  vga_rgb
);

    // ------------------------------------------------------------------------
    // 1. 双时钟片内 M9K RAM (160 * 120 = 19200 x 8bit)
    // ------------------------------------------------------------------------
    (* ramstyle = "M9K" *) reg [7:0] fb_mem [0:19199];

    // ------------------------------------------------------------------------
    // 2. 写侧: 跟踪 capture 像素坐标并降采样写入 160x120 帧缓存
    // ------------------------------------------------------------------------
    reg [10:0] cap_x;
    reg [9:0]  cap_y;
    reg [2:0]  row_mod;     // 720p 下 0~5 计数, 480p 下 0~3 计数
    reg [6:0]  wr_row;      // 0~119

    wire [7:0] rgb332_in = {pixel_data[15:13], pixel_data[10:8], pixel_data[4:3]};

`ifdef PIXEL_1280x720
    wire       col_hit   = (cap_x[2:0] == 3'd0);
    wire [7:0] wr_col    = cap_x[10:3];
    localparam [2:0] ROW_DEC_MAX = 3'd5;
`else
    wire       col_hit   = (cap_x[1:0] == 2'd0);
    wire [7:0] wr_col    = {1'b0, cap_x[9:2]};
    localparam [2:0] ROW_DEC_MAX = 3'd3;
`endif

    wire        wr_en   = pixel_vld && col_hit && (row_mod == 3'd0) && (wr_row < 7'd120) && (wr_col < 8'd160);
    // wr_row * 160 + wr_col = (wr_row << 7) + (wr_row << 5) + wr_col
    wire [14:0] wr_addr = {1'b0, wr_row, 7'd0} + {3'd0, wr_row, 5'd0} + {7'd0, wr_col};

    always @(posedge cmos_pclk or negedge rst_n) begin
        if (!rst_n) begin
            cap_x   <= 11'd0;
            cap_y   <= 10'd0;
            row_mod <= 3'd0;
            wr_row  <= 7'd0;
        end
        else if (sop) begin
            // sop 与第0行第0个像素同时有效 -> 下一像素为 (1, 0)
            cap_x   <= 11'd1;
            cap_y   <= 10'd0;
            row_mod <= 3'd0;
            wr_row  <= 7'd0;
        end
        else if (pixel_vld) begin
            if (cap_x == `H_AV - 1) begin
                cap_x <= 11'd0;
                cap_y <= cap_y + 1'b1;
                if (row_mod == ROW_DEC_MAX) begin
                    row_mod <= 3'd0;
                    wr_row  <= wr_row + 1'b1;
                end
                else begin
                    row_mod <= row_mod + 1'b1;
                end
            end
            else begin
                cap_x <= cap_x + 1'b1;
            end
        end
    end

    // sop 拍强制写入地址 0 (避免 sop 前旧坐标错位)
    wire        mem_we   = sop ? 1'b1 : wr_en;
    wire [14:0] mem_wadr = sop ? 15'd0 : wr_addr;

    always @(posedge cmos_pclk) begin
        if (mem_we)
            fb_mem[mem_wadr] <= rgb332_in;
    end

    // ------------------------------------------------------------------------
    // 3. 读侧: VGA 640x480@60Hz (25MHz) 扫描与 4x 放大输出
    // ------------------------------------------------------------------------
    localparam  H_SYNC   = 10'd96 ,
                H_BACK   = 10'd48 ,
                H_ACTIVE = 10'd640,
                H_TOTAL  = 10'd800;

    localparam  V_SYNC   = 10'd2  ,
                V_BACK   = 10'd33 ,
                V_ACTIVE = 10'd480,
                V_TOTAL  = 10'd525;

    reg [9:0] cnt_h;
    reg [9:0] cnt_v;

    always @(posedge vga_clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt_h <= 10'd0;
            cnt_v <= 10'd0;
        end
        else if (cnt_h == H_TOTAL - 1) begin
            cnt_h <= 10'd0;
            cnt_v <= (cnt_v == V_TOTAL - 1) ? 10'd0 : (cnt_v + 1'b1);
        end
        else begin
            cnt_h <= cnt_h + 1'b1;
        end
    end

    wire       de_pre    = (cnt_h >= H_SYNC + H_BACK) && (cnt_h < H_SYNC + H_BACK + H_ACTIVE)
                        && (cnt_v >= V_SYNC + V_BACK) && (cnt_v < V_SYNC + V_BACK + V_ACTIVE);
    wire [9:0] px_x      = de_pre ? (cnt_h - H_SYNC - H_BACK) : 10'd0;
    wire [9:0] px_y      = de_pre ? (cnt_v - V_SYNC - V_BACK) : 10'd0;
    wire [7:0] rd_col    = px_x[9:2]; // 0~159
    wire [6:0] rd_row    = px_y[8:2]; // 0~119
    wire [14:0] rd_addr  = {1'b0, rd_row, 7'd0} + {3'd0, rd_row, 5'd0} + {7'd0, rd_col};

    wire       hsync_pre = (cnt_h >= H_SYNC);
    wire       vsync_pre = (cnt_v >= V_SYNC);
    wire       border_pre = (px_x < 10'd4) || (px_x >= 10'd636) || (px_y < 10'd4) || (px_y >= 10'd476);

    // 同步 has_frame 到 vga_clk 域
    reg [1:0] has_frame_sync;
    always @(posedge vga_clk or negedge rst_n) begin
        if (!rst_n) has_frame_sync <= 2'b00;
        else        has_frame_sync <= {has_frame_sync[0], has_frame};
    end

    // 1 拍 RAM 读延迟对齐
    reg [7:0] fb_q;
    reg       de_d1, hsync_d1, vsync_d1, border_d1;

    always @(posedge vga_clk) begin
        fb_q <= fb_mem[rd_addr];
    end

    always @(posedge vga_clk or negedge rst_n) begin
        if (!rst_n) begin
            de_d1     <= 1'b0;
            hsync_d1  <= 1'b1;
            vsync_d1  <= 1'b1;
            border_d1 <= 1'b0;
        end
        else begin
            de_d1     <= de_pre;
            hsync_d1  <= hsync_pre;
            vsync_d1  <= vsync_pre;
            border_d1 <= border_pre;
        end
    end

    // RGB332 -> RGB565 满幅扩展
    wire [4:0] r5 = {fb_q[7:5], fb_q[7:6]};
    wire [5:0] g6 = {fb_q[4:2], fb_q[4:2]};
    wire [4:0] b5 = {fb_q[1:0], fb_q[1:0], fb_q[1]};

    always @(posedge vga_clk or negedge rst_n) begin
        if (!rst_n) begin
            vga_hsync <= 1'b1;
            vga_vsync <= 1'b1;
            vga_rgb   <= 16'd0;
        end
        else begin
            vga_hsync <= hsync_d1;
            vga_vsync <= vsync_d1;
            if (!de_d1)
                vga_rgb <= 16'h0000;
            else if (has_frame_sync[1])
                vga_rgb <= {r5, g6, b5};
            else
                vga_rgb <= border_d1 ? 16'hFFFF : 16'h0010; // 待机蓝底白框
        end
    end

endmodule
