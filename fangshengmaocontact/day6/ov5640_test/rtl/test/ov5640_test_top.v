`include "../param.v"
// ============================================================================
// OV5640 一键上板硬件自检顶层 (AWC_C4MB / EP4CE6F17C8)
//
// 拨码开关说明 (AWC_C4MB: 拨上=0, 拨下=1):
//   SW[1:0] (SW1/SW2) 切换 6 位数码管显示模式 (当 SW5=上 时):
//     00 (全上, 默认): [P/E/-][done] . [ChipID 4位HEX]  -> 正常显示 "P1.5640"
//     01 (SW1下)     : [PCLK MHz 3位] . [FPS 3位]       -> 正常显示 "084.030"
//     10 (SW2下)     : [实测行数 3位] . [平均亮度 3位]  -> 正常显示 "720.xxx" (遮光变小/打光变大)
//     11 (SW1+SW2下) : [采集帧数 2位] . [行像素数 4位]  -> 正常显示 "xx.1280"
//   SW[2] (SW3) : 0=正常图像(252寄存器), 1=内部8色彩条(254寄存器), 拨完按 KEY1 复位生效
//   SW[3] (SW4) : 0=CMOS_XCLK 高阻释放(默认, 适配自带24MHz晶振的摄像头模块!)
//                 1=FPGA 输出 24MHz 到 CMOS_XCLK (仅给无板载晶振的模块使用)
//   SW[4] (SW5) : 0=正常自检初始化(默认)
//                 1=SCCB/I2C 全地址扫描模式 (拨下后按 KEY1 复位):
//                   数码管显示 "[找到个数].[首应答8位写地址].[SCL电平][SDA电平]"
//                   正常 OV5640 应显示 "01.78.11" (若无任何器件应答则显示 "00.00.11")
//
// 4 颗 LED 指示灯 (高电平亮):
//   LED[0] (G15) : ID==5640 且 cfg_done==1 且全程无 NACK -> 常亮表示 SCCB 完全通过
//   LED[1] (F16) : CMOS_PCLK 心跳 (约 1.25Hz 闪烁)
//   LED[2] (F15) : CMOS_VSYNC 心跳 (约 1Hz 闪烁)
//   LED[3] (D16) : capture 完整帧 eop 心跳 (约 1Hz 闪烁)
//
// VGA 接口 (可选接显示器):
//   直接通过片内 M9K RAM 输出 160x120 放大到 640x480@60Hz 的实时彩色预览 (无需 SDRAM)
// ============================================================================
module ov5640_test_top #(
    parameter T_PWDN_MS    = 22'd300_000   ,
    parameter T_RST_MS     = 22'd200_000   ,
    parameter T_WAIT_MS    = 22'd2_500_000 ,
    parameter T_SWRST      = 22'd250_000   ,
    parameter T_GAP        = 22'd500       ,
    parameter ONE_SEC_50M  = 26'd50_000_000,
    parameter PCLK_DIV_1M  = 20'd1_000_000 ,
    parameter SCAN_DIV     = 16'd50_000
)(
    input               clk         ,   // 50MHz (PIN_E1)
    input               rst_n       ,   // KEY1  (PIN_E15, 低有效)
    input       [4:0]   sw          ,   // SW1~SW5 (M9, N12, N9, P14, P11)
    // OV5640 接口 (J5)
    inout               cmos_scl    ,   // PIN_C6 (真开漏输出)
    inout               cmos_sda    ,   // PIN_D6 (真开漏双向)
    output              cmos_xclk   ,   // PIN_D3 (默认高阻, SW4下输出24MHz)
    input               cmos_pclk   ,   // PIN_D5 (84MHz)
    input               cmos_vsync  ,   // PIN_F6
    input               cmos_href   ,   // PIN_D1
    output              cmos_resetb ,   // PIN_F1
    output              cmos_pwdn   ,   // PIN_G2
    input       [7:0]   cmos_din    ,   // C3,E5,F2,F3,M1,D4,G5,F5
    // 板载调试外设
    output      [3:0]   led         ,   // D16,F15,F16,G15
    output      [5:0]   sel         ,   // B1,A2,A3,B3,B4,A4
    output      [7:0]   dig         ,   // A5,B8,A7,B6,B5,A6,A8,B7
    // VGA 实时预览 (可选)
    output              vga_hsync   ,   // PIN_C16
    output              vga_vsync   ,   // PIN_D15
    output      [15:0]  vga_rgb         // PIN_C8..C15
);

    // ------------------------------------------------------------------------
    // 1. PLL: 50MHz -> 24MHz (cmos_xclk 可选) & 25MHz (vga_clk)
    // ------------------------------------------------------------------------
    wire clk_24m;
    wire clk_25m;
    wire pll_locked;
    wire sys_rst_n = rst_n & pll_locked;

    pll_cam u_pll_cam(
        .areset (~rst_n     ),
        .inclk0 (clk        ),
        .c0     (clk_24m    ),
        .c1     (clk_25m    ),
        .locked (pll_locked )
    );

    // 默认(SW4上=0)高阻, 避免与摄像头模块自带 24MHz 晶振冲突; SW4下=1 才由 FPGA 输出 24MHz
    assign cmos_xclk = sw[3] ? clk_24m : 1'bz;

    // ------------------------------------------------------------------------
    // 2. OV5640 自检初始化 / SCCB 全地址扫描 (真开漏 SCL/SDA, 50kHz)
    // ------------------------------------------------------------------------
    wire        start_en;
    wire [3:0]  cmd;
    wire [7:0]  wr_data;
    wire [7:0]  rd_data;
    wire        trans_done;
    wire        slave_ack;
    wire        scl_out;
    wire        scl_in;
    wire        sda_in;
    wire        sda_out;
    wire        sda_out_en;

    wire [15:0] chip_id;
    wire        id_valid;
    wire        id_ok;
    wire        ack_err;
    wire [7:0]  ack_err_cnt;
    wire [7:0]  scan_found_cnt;
    wire [7:0]  scan_first_addr;
    wire        cfg_done;

    // 真开漏驱动: 输出 0 时拉低, 输出 1 或释放时高阻由上拉电阻拉高 (兼容 1.8V/2.8V/3.3V 模块)
    assign scl_in   = cmos_scl;
    assign cmos_scl = scl_out ? 1'bz : 1'b0;
    assign sda_in   = cmos_sda;
    assign cmos_sda = (sda_out_en && !sda_out) ? 1'b0 : 1'bz;

    ov5640_init_ctrl #(
        .T_PWDN_MS  (T_PWDN_MS  ),
        .T_RST_MS   (T_RST_MS   ),
        .T_WAIT_MS  (T_WAIT_MS  ),
        .T_SWRST    (T_SWRST    ),
        .T_GAP      (T_GAP      )
    ) u_init_ctrl (
        .clk            (clk            ),
        .rst_n          (sys_rst_n      ),
        .colorbar_en    (sw[2]          ),
        .scan_en        (sw[4]          ),
        .trans_done     (trans_done     ),
        .rd_data        (rd_data        ),
        .slave_ack      (slave_ack      ),
        .start_en       (start_en       ),
        .cmd            (cmd            ),
        .wr_data        (wr_data        ),
        .cmos_pwdn      (cmos_pwdn      ),
        .cmos_resetb    (cmos_resetb    ),
        .chip_id        (chip_id        ),
        .id_valid       (id_valid       ),
        .id_ok          (id_ok          ),
        .ack_err        (ack_err        ),
        .ack_err_cnt    (ack_err_cnt    ),
        .scan_found_cnt (scan_found_cnt ),
        .scan_first_addr(scan_first_addr),
        .cfg_done       (cfg_done       )
    );

    iic_intf #(
        .SYS_CLOCK  (50_000_000 ),
        .IIC_CLOCK  (50_000     )   // 50kHz 更稳健, 兼容弱上拉/长走线
    ) u_iic_intf(
        .clk        (clk        ),
        .rst_n      (sys_rst_n  ),
        .start_en   (start_en   ),
        .cmd        (cmd        ),
        .wr_data    (wr_data    ),
        .rd_data    (rd_data    ),
        .trans_done (trans_done ),
        .slave_ack  (slave_ack  ),
        .scl        (scl_out    ),
        .sda_in     (sda_in     ),
        .sda_out    (sda_out    ),
        .sda_out_en (sda_out_en )
    );

    // ------------------------------------------------------------------------
    // 3. 复用原版 capture 模块采集 RGB565 像素流
    // ------------------------------------------------------------------------
    reg [1:0] cfg_done_pclk_sync;
    always @(posedge cmos_pclk or negedge sys_rst_n) begin
        if (!sys_rst_n) cfg_done_pclk_sync <= 2'b00;
        else            cfg_done_pclk_sync <= {cfg_done_pclk_sync[0], cfg_done && !sw[4]};
    end

    wire [15:0] pixel_data;
    wire        pixel_vld;
    wire        sop;
    wire        eop;

    capture u_capture(
        .rst_n      (sys_rst_n              ),
        .cfg_done   (cfg_done_pclk_sync[1]  ),
        .clk        (cmos_pclk              ),
        .vsync      (cmos_vsync             ),
        .href       (cmos_href              ),
        .din        (cmos_din               ),
        .pixel_data (pixel_data             ),
        .pixel_vld  (pixel_vld              ),
        .sop        (sop                    ),
        .eop        (eop                    )
    );

    // ------------------------------------------------------------------------
    // 4. 实时 DVP 频率/帧率/分辨率/亮度监控
    // ------------------------------------------------------------------------
    wire        led_pclk;
    wire        led_vsync;
    wire        led_eop;
    wire [7:0]  pclk_mhz;
    wire [7:0]  fps;
    wire [11:0] meas_h_px;
    wire [11:0] meas_v_lines;
    wire [7:0]  avg_luma;
    wire [7:0]  cap_frames;
    wire        has_frame;

    ov5640_monitor #(
        .ONE_SEC_50M(ONE_SEC_50M),
        .PCLK_DIV_1M(PCLK_DIV_1M)
    ) u_monitor (
        .clk_50m     (clk         ),
        .rst_n       (sys_rst_n   ),
        .cmos_pclk   (cmos_pclk   ),
        .cmos_vsync  (cmos_vsync  ),
        .cmos_href   (cmos_href   ),
        .pixel_data  (pixel_data  ),
        .pixel_vld   (pixel_vld   ),
        .sop         (sop         ),
        .eop         (eop         ),
        .led_pclk    (led_pclk    ),
        .led_vsync   (led_vsync   ),
        .led_eop     (led_eop     ),
        .pclk_mhz    (pclk_mhz    ),
        .fps         (fps         ),
        .meas_h_px   (meas_h_px   ),
        .meas_v_lines(meas_v_lines),
        .avg_luma    (avg_luma    ),
        .cap_frames  (cap_frames  ),
        .has_frame   (has_frame   )
    );

    // 4 颗 LED 分配
    assign led[0] = sw[4] ? (scan_found_cnt != 8'd0) : (id_ok && cfg_done && !ack_err);
    assign led[1] = led_pclk;                      // PCLK 心跳
    assign led[2] = led_vsync;                     // VSYNC 心跳
    assign led[3] = led_eop;                       // capture 完整帧心跳

    // ------------------------------------------------------------------------
    // 5. 6 位数码管多模式显示 (SW5=1 时显示总线扫描结果, 否则由 SW[1:0] 选择)
    // ------------------------------------------------------------------------
    function [11:0] bin8_to_bcd;
        input [7:0] bin;
        reg   [11:0] bcd;
        integer k;
        begin
            bcd = 12'd0;
            for (k = 7; k >= 0; k = k - 1) begin
                if (bcd[3:0]   >= 4'd5) bcd[3:0]   = bcd[3:0]   + 4'd3;
                if (bcd[7:4]   >= 4'd5) bcd[7:4]   = bcd[7:4]   + 4'd3;
                if (bcd[11:8]  >= 4'd5) bcd[11:8]  = bcd[11:8]  + 4'd3;
                bcd = {bcd[10:0], bin[k]};
            end
            bin8_to_bcd = bcd;
        end
    endfunction

    function [15:0] bin12_to_bcd;
        input [11:0] bin;
        reg   [15:0] bcd;
        integer k;
        begin
            bcd = 16'd0;
            for (k = 11; k >= 0; k = k - 1) begin
                if (bcd[3:0]   >= 4'd5) bcd[3:0]   = bcd[3:0]   + 4'd3;
                if (bcd[7:4]   >= 4'd5) bcd[7:4]   = bcd[7:4]   + 4'd3;
                if (bcd[11:8]  >= 4'd5) bcd[11:8]  = bcd[11:8]  + 4'd3;
                if (bcd[15:12] >= 4'd5) bcd[15:12] = bcd[15:12] + 4'd3;
                bcd = {bcd[14:0], bin[k]};
            end
            bin12_to_bcd = bcd;
        end
    endfunction

    reg [11:0] bcd_pclk, bcd_fps, bcd_luma, bcd_frames;
    reg [15:0] bcd_h_px, bcd_v_lines;

    always @(posedge clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            bcd_pclk    <= 12'd0;
            bcd_fps     <= 12'd0;
            bcd_luma    <= 12'd0;
            bcd_frames  <= 12'd0;
            bcd_h_px    <= 16'd0;
            bcd_v_lines <= 16'd0;
        end
        else begin
            bcd_pclk    <= bin8_to_bcd(pclk_mhz);
            bcd_fps     <= bin8_to_bcd(fps);
            bcd_luma    <= bin8_to_bcd(avg_luma);
            bcd_frames  <= bin8_to_bcd(cap_frames);
            bcd_h_px    <= bin12_to_bcd(meas_h_px);
            bcd_v_lines <= bin12_to_bcd(meas_v_lines);
        end
    end

    reg [4:0] d5, d4, d3, d2, d1, d0;
    reg [5:0] dp_en;

    wire [4:0] status_char = (!id_valid) ? 5'h11 :                  // '-' 读取中
                             (id_ok && !ack_err) ? 5'h10 : 5'h0E;   // 'P' 通过 / 'E' 异常

    always @(*) begin
        if (sw[4]) begin
            // 总线扫描模式: [找到个数2位HEX] . [首应答8位写地址2位HEX] . [SCL电平][SDA电平]
            d5    = {1'b0, scan_found_cnt[7:4]};
            d4    = {1'b0, scan_found_cnt[3:0]};
            d3    = {1'b0, scan_first_addr[7:4]};
            d2    = {1'b0, scan_first_addr[3:0]};
            d1    = {4'd0, scl_in};
            d0    = {4'd0, sda_in};
            dp_en = 6'b010_100;
        end
        else begin
            case (sw[1:0])
                2'b00: begin
                    // 状态 + 配置完成 + 4位HEX芯片ID -> 正常显示 "P1.5640"
                    d5    = status_char;
                    d4    = {4'd0, cfg_done};
                    d3    = {1'b0, chip_id[15:12]};
                    d2    = {1'b0, chip_id[11:8]};
                    d1    = {1'b0, chip_id[7:4]};
                    d0    = {1'b0, chip_id[3:0]};
                    dp_en = 6'b010_000;
                end
                2'b01: begin
                    // PCLK(MHz) . FPS -> 正常显示 "084.030"
                    d5    = {1'b0, bcd_pclk[11:8]};
                    d4    = {1'b0, bcd_pclk[7:4]};
                    d3    = {1'b0, bcd_pclk[3:0]};
                    d2    = {1'b0, bcd_fps[11:8]};
                    d1    = {1'b0, bcd_fps[7:4]};
                    d0    = {1'b0, bcd_fps[3:0]};
                    dp_en = 6'b001_000;
                end
                2'b10: begin
                    // 实测行数 . 平均亮度 -> 正常显示 "720.xxx"
                    d5    = {1'b0, bcd_v_lines[11:8]};
                    d4    = {1'b0, bcd_v_lines[7:4]};
                    d3    = {1'b0, bcd_v_lines[3:0]};
                    d2    = {1'b0, bcd_luma[11:8]};
                    d1    = {1'b0, bcd_luma[7:4]};
                    d0    = {1'b0, bcd_luma[3:0]};
                    dp_en = 6'b001_000;
                end
                2'b11: begin
                    // 采集帧数(00~99) . 实测行像素数 -> 正常显示 "xx.1280"
                    d5    = {1'b0, bcd_frames[7:4]};
                    d4    = {1'b0, bcd_frames[3:0]};
                    d3    = {1'b0, bcd_h_px[15:12]};
                    d2    = {1'b0, bcd_h_px[11:8]};
                    d1    = {1'b0, bcd_h_px[7:4]};
                    d0    = {1'b0, bcd_h_px[3:0]};
                    dp_en = 6'b010_000;
                end
            endcase
        end
    end

    seg_hex_driver #(
        .SCAN_DIV(SCAN_DIV)
    ) u_seg (
        .clk    (clk       ),
        .rst_n  (sys_rst_n ),
        .d5     (d5        ),
        .d4     (d4        ),
        .d3     (d3        ),
        .d2     (d2        ),
        .d1     (d1        ),
        .d0     (d0        ),
        .dp_en  (dp_en     ),
        .sel    (sel       ),
        .dig    (dig       )
    );

    // ------------------------------------------------------------------------
    // 6. 片内 M9K VGA 实时预览 (无需 SDRAM)
    // ------------------------------------------------------------------------
    vga_preview u_vga_preview(
        .rst_n      (sys_rst_n  ),
        .cmos_pclk  (cmos_pclk  ),
        .pixel_data (pixel_data ),
        .pixel_vld  (pixel_vld  ),
        .sop        (sop        ),
        .eop        (eop        ),
        .vga_clk    (clk_25m    ),
        .has_frame  (has_frame  ),
        .vga_hsync  (vga_hsync  ),
        .vga_vsync  (vga_vsync  ),
        .vga_rgb    (vga_rgb    )
    );

endmodule
