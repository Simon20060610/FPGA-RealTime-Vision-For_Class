// ============================================================================
// OV5640 DVP 与采集实时自检监控模块
// 测量内容 (全部跨时钟域安全同步到 clk_50m):
//   - pclk_mhz     : 实测 CMOS_PCLK 频率 (单位 MHz, 正常约 84)
//   - fps          : 实测 CMOS_VSYNC 帧率 (单位 fps, 正常约 30)
//   - meas_h_px    : 实测单行 HREF 有效像素数 (正常 1280 或 640)
//   - meas_v_lines : 实测单帧 HREF 行数 (正常 720 或 480)
//   - avg_luma     : 实测画面中心 128x128 区域平均亮度 (0~255, 遮光/打光可实时变化)
//   - cap_frames   : capture 模块完整输出帧数 (eop 计数)
//   - led_pclk / led_vsync / led_eop : 肉眼可见心跳指示灯
// ============================================================================
module ov5640_monitor #(
    parameter ONE_SEC_50M  = 26'd50_000_000, // 1秒 @ 50MHz
    parameter PCLK_DIV_1M  = 20'd1_000_000   // 每 1,000,000 个 PCLK 翻转一次 -> 边沿数即 MHz
)(
    input               clk_50m     ,
    input               rst_n       ,
    // 来自 OV5640 DVP
    input               cmos_pclk   ,
    input               cmos_vsync  ,
    input               cmos_href   ,
    // 来自 capture 模块
    input       [15:0]  pixel_data  ,
    input               pixel_vld   ,
    input               sop         ,
    input               eop         ,
    // 心跳指示灯
    output              led_pclk    ,
    output              led_vsync   ,
    output              led_eop     ,
    // 同步到 clk_50m 域的测量结果
    output reg  [7:0]   pclk_mhz    ,
    output reg  [7:0]   fps         ,
    output reg  [11:0]  meas_h_px   ,
    output reg  [11:0]  meas_v_lines,
    output reg  [7:0]   avg_luma    ,
    output reg  [7:0]   cap_frames  ,
    output reg          has_frame
);

    // ========================================================================
    // 1. cmos_pclk 域: 心跳分频、1M 翻转脉冲、原始行列测量、亮度均值、eop 统计
    // ========================================================================
    reg [25:0] pclk_hb_cnt;
    reg [19:0] pclk_1m_cnt;
    reg        pclk_1m_tog;

    always @(posedge cmos_pclk or negedge rst_n) begin
        if (!rst_n) begin
            pclk_hb_cnt <= 26'd0;
            pclk_1m_cnt <= 20'd0;
            pclk_1m_tog <= 1'b0;
        end
        else begin
            pclk_hb_cnt <= pclk_hb_cnt + 1'b1;
            if (pclk_1m_cnt >= PCLK_DIV_1M - 1) begin
                pclk_1m_cnt <= 20'd0;
                pclk_1m_tog <= ~pclk_1m_tog;
            end
            else begin
                pclk_1m_cnt <= pclk_1m_cnt + 1'b1;
            end
        end
    end
    assign led_pclk = pclk_hb_cnt[25]; // 84MHz / 2^26 ≈ 1.25Hz

    // 原始 HREF / VSYNC 行列测量
    reg        href_d0, href_d1;
    reg        vs_d0, vs_d1;
    reg [12:0] raw_h_cnt;      // HREF 高电平持续的 PCLK 数 (2个PCLK=1像素)
    reg [11:0] raw_v_cnt;      // 两个 VSYNC 之间 HREF 脉冲数
    reg [11:0] snap_h_px;
    reg [11:0] snap_v_lines;
    reg        raw_snap_tog;

    wire href_pos = href_d0 & ~href_d1;
    wire href_neg = ~href_d0 & href_d1;
    wire vs_pos   = vs_d0 & ~vs_d1;

    always @(posedge cmos_pclk or negedge rst_n) begin
        if (!rst_n) begin
            href_d0      <= 1'b0;
            href_d1      <= 1'b0;
            vs_d0        <= 1'b0;
            vs_d1        <= 1'b0;
            raw_h_cnt    <= 13'd0;
            raw_v_cnt    <= 12'd0;
            snap_h_px    <= 12'd0;
            snap_v_lines <= 12'd0;
            raw_snap_tog <= 1'b0;
        end
        else begin
            href_d0 <= cmos_href;
            href_d1 <= href_d0;
            vs_d0   <= cmos_vsync;
            vs_d1   <= vs_d0;

            if (href_d0)
                raw_h_cnt <= raw_h_cnt + 1'b1;
            else if (href_neg) begin
                snap_h_px <= raw_h_cnt[12:1]; // 除以2得到像素数
                raw_h_cnt <= 13'd0;
            end

            if (vs_pos) begin
                snap_v_lines <= raw_v_cnt;
                raw_v_cnt    <= 12'd0;
                raw_snap_tog <= ~raw_snap_tog;
            end
            else if (href_pos) begin
                raw_v_cnt <= raw_v_cnt + 1'b1;
            end
        end
    end

    // capture 输出帧数 + 平均亮度采样 (取帧内均匀 8192=2^13 点, 右移13位求平均, 兼容 720p 与 480p)
    reg  [7:0]  eop_cnt_pclk;
    reg  [13:0] sample_cnt;
    reg  [20:0] luma_acc;
    reg  [7:0]  snap_luma;
    reg  [7:0]  snap_cap_frames;
    reg         cap_snap_tog;

    // 简单 8-bit 亮度近似: 0.25*R + 0.5*G + 0.25*B (范围 0~248)
    wire [7:0] px_r    = {pixel_data[15:11], 3'b000};
    wire [7:0] px_g    = {pixel_data[10:5],  2'b00};
    wire [7:0] px_b    = {pixel_data[4:0],   3'b000};
    wire [7:0] px_luma = {2'b00, px_r[7:2]} + {1'b0, px_g[7:1]} + {2'b00, px_b[7:2]};

    reg  [4:0] px_skip; // 每 32 个有效像素采样 1 次 -> 480p有9600点, 720p有28800点, 均 >= 8192

    always @(posedge cmos_pclk or negedge rst_n) begin
        if (!rst_n) begin
            eop_cnt_pclk    <= 8'd0;
            sample_cnt      <= 14'd0;
            luma_acc        <= 21'd0;
            snap_luma       <= 8'd0;
            snap_cap_frames <= 8'd0;
            cap_snap_tog    <= 1'b0;
            px_skip         <= 5'd0;
        end
        else begin
            if (sop) begin
                sample_cnt <= 14'd1;
                luma_acc   <= {13'd0, px_luma};
                px_skip    <= 5'd1;
            end
            else if (pixel_vld) begin
                px_skip <= px_skip + 1'b1;
                if (px_skip == 5'd0 && !sample_cnt[13]) begin
                    sample_cnt <= sample_cnt + 1'b1;
                    luma_acc   <= luma_acc + {13'd0, px_luma};
                end
            end

            if (eop) begin
                eop_cnt_pclk    <= eop_cnt_pclk + 1'b1;
                snap_cap_frames <= eop_cnt_pclk + 1'b1;
                snap_luma       <= sample_cnt[13] ? luma_acc[20:13] : px_luma;
                cap_snap_tog    <= ~cap_snap_tog;
            end
        end
    end
    assign led_eop = eop_cnt_pclk[4]; // 30fps / 32 ≈ 1Hz

    // ========================================================================
    // 2. clk_50m 域: 1 秒门控测 PCLK MHz 与 VSYNC FPS, 并同步快照寄存器
    // ========================================================================
    reg [2:0]  pclk_tog_sync;
    reg [2:0]  vsync_sync;
    reg [2:0]  raw_tog_sync;
    reg [2:0]  cap_tog_sync;

    wire pclk_1m_pulse = pclk_tog_sync[2] ^ pclk_tog_sync[1];
    wire vsync_50m_pos = vsync_sync[1] & ~vsync_sync[2];
    wire raw_snap_edge = raw_tog_sync[2] ^ raw_tog_sync[1];
    wire cap_snap_edge = cap_tog_sync[2] ^ cap_tog_sync[1];

    reg [25:0] cnt_1s;
    reg [7:0]  pclk_mhz_acc;
    reg [7:0]  fps_acc;
    reg [4:0]  vsync_hb_cnt;

    always @(posedge clk_50m or negedge rst_n) begin
        if (!rst_n) begin
            pclk_tog_sync <= 3'b0;
            vsync_sync    <= 3'b0;
            raw_tog_sync  <= 3'b0;
            cap_tog_sync  <= 3'b0;
            cnt_1s        <= 26'd0;
            pclk_mhz_acc  <= 8'd0;
            fps_acc       <= 8'd0;
            vsync_hb_cnt  <= 5'd0;
            pclk_mhz      <= 8'd0;
            fps           <= 8'd0;
            meas_h_px     <= 12'd0;
            meas_v_lines  <= 12'd0;
            avg_luma      <= 8'd0;
            cap_frames    <= 8'd0;
            has_frame     <= 1'b0;
        end
        else begin
            pclk_tog_sync <= {pclk_tog_sync[1:0], pclk_1m_tog};
            vsync_sync    <= {vsync_sync[1:0],    cmos_vsync};
            raw_tog_sync  <= {raw_tog_sync[1:0],  raw_snap_tog};
            cap_tog_sync  <= {cap_tog_sync[1:0],  cap_snap_tog};

            if (vsync_50m_pos)
                vsync_hb_cnt <= vsync_hb_cnt + 1'b1;

            if (cnt_1s >= ONE_SEC_50M - 1) begin
                cnt_1s       <= 26'd0;
                pclk_mhz     <= pclk_mhz_acc;
                fps          <= fps_acc;
                pclk_mhz_acc <= pclk_1m_pulse ? 8'd1 : 8'd0;
                fps_acc      <= vsync_50m_pos ? 8'd1 : 8'd0;
            end
            else begin
                cnt_1s <= cnt_1s + 1'b1;
                if (pclk_1m_pulse && pclk_mhz_acc != 8'hFF)
                    pclk_mhz_acc <= pclk_mhz_acc + 1'b1;
                if (vsync_50m_pos && fps_acc != 8'hFF)
                    fps_acc <= fps_acc + 1'b1;
            end

            if (raw_snap_edge) begin
                meas_h_px    <= snap_h_px;
                meas_v_lines <= snap_v_lines;
            end

            if (cap_snap_edge) begin
                avg_luma   <= snap_luma;
                cap_frames <= snap_cap_frames;
                has_frame  <= 1'b1;
            end
        end
    end

    assign led_vsync = vsync_hb_cnt[4]; // 30fps / 32 ≈ 1Hz

endmodule
