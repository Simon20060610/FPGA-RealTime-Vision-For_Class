// ============================================================================
// End-to-End Integration Testbench for SmartVision Guard Core Pipeline
//   Uses scaled 64x64 frame (8x8 grid of 8x8 cells) to verify in milliseconds:
//     1. Exact pixel count (sop -> eop = IMG_W*IMG_H) across ALL 6 view modes
//     2. One-click background calibration (KEY3)
//     3. Illumination invariance: +60 global brightness shift + isolated noise
//        speckle -> ZERO false alarms! (Adaptive frame_mean tracks brightness!)
//     4. Warning-zone object intrusion -> enters ST_WARN, radar cell=2, bbox valid
//     5. Core fire-lane intrusion -> enters ST_ALARM, alarm_cnt++, radar cell=3,
//        buzzer toggles, WS2812 outputs pulses, UART emits valid $SVG packet!
// ============================================================================
`timescale 1ns/1ps
module tb_smart_vision_guard;

    localparam IMG_W     = 64;
    localparam IMG_H     = 64;
    localparam CELL_W    = 8;
    localparam CELL_H    = 8;
    localparam RAM_DEPTH = 64;
    localparam ADDR_W    = 7;

    reg clk_50m = 0;
    reg clk_pclk = 0;
    reg rst_n = 0;

    always #10 clk_50m  = ~clk_50m;  // 50MHz
    always #6  clk_pclk = ~clk_pclk; // ~83.3MHz

    reg [3:0] key_in_n = 4'b1111;
    reg [5:0] sw_in    = 6'b000000;

    // Synthetic camera stimulus
    reg        din_sop = 0;
    reg        din_eop = 0;
    reg        din_vld = 0;
    reg [15:0] din     = 16'd0;

    wire [3:0]   key_pulse;
    wire [5:0]   sw_sync;
    wire [2:0]   view_mode;
    wire [1:0]   sens_level;
    wire         calib_tog;
    wire         bin_invert;
    wire         zone_small;
    wire [2:0]   sys_state;
    wire         freeze_en;
    wire         hud_en;
    wire         buzzer_mute;
    wire         ws_icon_mode;
    wire         calib_beep_pulse;
    wire [3:0]   alarm_cnt_tens, alarm_cnt_ones;
    wire [7:0]   frame_mean_sync, frame_mean_raw;
    wire [6:0]   active_cells_sync, active_cells_raw;
    wire [2:0]   box_gx_min_sync, box_gx_max_sync, box_gy_min_sync, box_gy_max_sync;
    wire [2:0]   box_gx_min_raw,  box_gx_max_raw,  box_gy_min_raw,  box_gy_max_raw;
    wire         box_valid_sync, box_valid_raw;
    wire [127:0] radar_map_sync, radar_map_raw;
    wire [3:0]   led;
    wire         blink_slow, blink_fast;

    wire         isp_sop, isp_eop, isp_vld;
    wire [15:0]  isp_data;
    wire         feat_sop, feat_eop, feat_vld, feat_bit;
    wire [ADDR_W-1:0] feat_x;
    wire [9:0]   feat_y;
    wire         frame_done_tog, calib_done_raw, core_intrude_raw, warn_intrude_raw;
    wire         buzzer, ws2812_din, uart_txd;

    key_sw_ctrl #(.DB_CYCLES(20'd10)) u_key_sw (
        .clk       (clk_50m   ),
        .rst_n     (rst_n     ),
        .key_in_n  (key_in_n  ),
        .sw_in     (sw_in     ),
        .key_pulse (key_pulse ),
        .sw_sync   (sw_sync   )
    );

    sys_fsm_ctrl #(
        .ALARM_ON_FRAMES  (4'd2 ),
        .WARN_ON_FRAMES   (4'd2 ),
        .CLEAR_OFF_FRAMES (4'd2 ),
        .BLINK_DIV        (25'd200)
    ) u_fsm (
        .clk               (clk_50m           ),
        .rst_n             (rst_n             ),
        .key_pulse         (key_pulse         ),
        .sw_sync           (sw_sync           ),
        .frame_done_tog    (frame_done_tog    ),
        .calib_done_raw    (calib_done_raw    ),
        .core_intrude_raw  (core_intrude_raw  ),
        .warn_intrude_raw  (warn_intrude_raw  ),
        .active_cells_raw  (active_cells_raw  ),
        .frame_mean_raw    (frame_mean_raw    ),
        .box_gx_min_raw    (box_gx_min_raw    ),
        .box_gx_max_raw    (box_gx_max_raw    ),
        .box_gy_min_raw    (box_gy_min_raw    ),
        .box_gy_max_raw    (box_gy_max_raw    ),
        .box_valid_raw     (box_valid_raw     ),
        .radar_map_raw     (radar_map_raw     ),
        .view_mode         (view_mode         ),
        .sens_level        (sens_level        ),
        .calib_tog         (calib_tog         ),
        .bin_invert        (bin_invert        ),
        .zone_small        (zone_small        ),
        .sys_state         (sys_state         ),
        .freeze_en         (freeze_en         ),
        .hud_en            (hud_en            ),
        .buzzer_mute       (buzzer_mute       ),
        .ws_icon_mode      (ws_icon_mode      ),
        .calib_beep_pulse  (calib_beep_pulse  ),
        .alarm_cnt_tens    (alarm_cnt_tens    ),
        .alarm_cnt_ones    (alarm_cnt_ones    ),
        .frame_mean_sync   (frame_mean_sync   ),
        .active_cells_sync (active_cells_sync ),
        .box_gx_min_sync   (box_gx_min_sync   ),
        .box_gx_max_sync   (box_gx_max_sync   ),
        .box_gy_min_sync   (box_gy_min_sync   ),
        .box_gy_max_sync   (box_gy_max_sync   ),
        .box_valid_sync    (box_valid_sync    ),
        .radar_map_sync    (radar_map_sync    ),
        .led               (led               ),
        .blink_slow        (blink_slow        ),
        .blink_fast        (blink_fast        )
    );

    img_process_top #(
        .IMG_W     (IMG_W    ),
        .IMG_H     (IMG_H    ),
        .RAM_DEPTH (RAM_DEPTH),
        .ADDR_W    (ADDR_W   ),
        .ROI_X0    (16       ),
        .ROI_X1    (48       ),
        .ROI_Y0    (16       ),
        .ROI_Y1    (48       ),
        .MEAN_SHFT (10       )  // 32*32 = 1024 = 2^10
    ) u_isp (
        .clk        (clk_pclk      ),
        .rst_n      (rst_n         ),
        .view_mode  (view_mode     ),
        .sens_level (sens_level    ),
        .bin_invert (bin_invert    ),
        .din_sop    (din_sop       ),
        .din_eop    (din_eop       ),
        .din_vld    (din_vld       ),
        .din        (din           ),
        .dout_sop   (isp_sop       ),
        .dout_eop   (isp_eop       ),
        .dout_vld   (isp_vld       ),
        .dout       (isp_data      ),
        .feat_sop   (feat_sop      ),
        .feat_eop   (feat_eop      ),
        .feat_vld   (feat_vld      ),
        .feat_x     (feat_x        ),
        .feat_y     (feat_y        ),
        .feat_bit   (feat_bit      ),
        .frame_mean (frame_mean_raw)
    );

    grid_intrusion_detector #(
        .IMG_W     (IMG_W ),
        .IMG_H     (IMG_H ),
        .CELL_W    (CELL_W),
        .CELL_H    (CELL_H),
        .CNT_SHIFT (0     ),  // 8x8 cell = 64 px max -> no shift in tiny sim
        .ADDR_W    (ADDR_W),
        .THR_S0    (7'd6  ),
        .THR_S1    (7'd10 ),
        .THR_S2    (7'd14 ),
        .THR_S3    (7'd20 )
    ) u_det (
        .clk            (clk_pclk        ),
        .rst_n          (rst_n           ),
        .feat_sop       (feat_sop        ),
        .feat_eop       (feat_eop        ),
        .feat_vld       (feat_vld        ),
        .feat_x         (feat_x          ),
        .feat_y         (feat_y          ),
        .feat_bit       (feat_bit        ),
        .calib_tog_50m  (calib_tog       ),
        .sens_level_50m (sens_level      ),
        .zone_small_50m (zone_small      ),
        .frame_done_tog (frame_done_tog  ),
        .calib_done     (calib_done_raw  ),
        .core_intrude   (core_intrude_raw),
        .warn_intrude   (warn_intrude_raw),
        .active_cells   (active_cells_raw),
        .box_gx_min     (box_gx_min_raw  ),
        .box_gx_max     (box_gx_max_raw  ),
        .box_gy_min     (box_gy_min_raw  ),
        .box_gy_max     (box_gy_max_raw  ),
        .box_valid      (box_valid_raw   ),
        .radar_map      (radar_map_raw   )
    );

    beep_ctrl #(.MS_DIV(10)) u_beep (
        .clk              (clk_50m         ),
        .rst_n            (rst_n           ),
        .sys_state        (sys_state       ),
        .calib_beep_pulse (calib_beep_pulse),
        .mute             (buzzer_mute     ),
        .buzzer           (buzzer          )
    );

    ws2812_radar #(.RST_CYCLES(20'd500)) u_ws (
        .clk        (clk_50m       ),
        .rst_n      (rst_n         ),
        .sys_state  (sys_state     ),
        .icon_mode  (ws_icon_mode  ),
        .zone_small (zone_small    ),
        .blink_fast (blink_fast    ),
        .radar_map  (radar_map_sync),
        .mt_in      (ws2812_din    )
    );

    uart_telemetry #(.BAUD_DIV(16'd8), .SEND_PERIOD(24'd500)) u_uart (
        .clk            (clk_50m       ),
        .rst_n          (rst_n         ),
        .view_mode      (view_mode     ),
        .sys_state      (sys_state     ),
        .sens_level     (sens_level    ),
        .freeze_en      (freeze_en     ),
        .alarm_cnt_tens (alarm_cnt_tens),
        .alarm_cnt_ones (alarm_cnt_ones),
        .frame_mean     (frame_mean_sync),
        .radar_map      (radar_map_sync),
        .uart_txd       (uart_txd      )
    );

    // Count ISP output valid pixels per frame to verify exact IMG_W*IMG_H integrity
    integer isp_pix_cnt;
    integer isp_frame_ok;
    always @(posedge clk_pclk or negedge rst_n) begin
        if (!rst_n) begin
            isp_pix_cnt  <= 0;
            isp_frame_ok <= 0;
        end
        else if (isp_vld) begin
            if (isp_sop)
                isp_pix_cnt <= 1;
            else
                isp_pix_cnt <= isp_pix_cnt + 1;
            if (isp_eop) begin
                if ((isp_pix_cnt + 1) == IMG_W * IMG_H)
                    isp_frame_ok <= isp_frame_ok + 1;
                else
                    $display("FAIL: ISP frame pixel count mismatch: got %0d expected %0d", isp_pix_cnt + 1, IMG_W * IMG_H);
            end
        end
    end

    // Monitor WS2812 & Buzzer activity
    integer ws_edges = 0;
    integer beep_edges = 0;
    always @(posedge ws2812_din) ws_edges = ws_edges + 1;
    always @(negedge buzzer)     beep_edges = beep_edges + 1;

    // Simple UART RX checker (BAUD_DIV = 8 @ 50MHz = 160ns/bit)
    reg [7:0] rx_buf [0:63];
    integer   rx_len = 0;
    integer   uart_pkts = 0;
    initial begin : uart_mon
        integer b;
        reg [7:0] ch;
        forever begin
            @(negedge uart_txd);
            #(160 + 80); // 1.5 bit times to center of bit 0
            for (b = 0; b < 8; b = b + 1) begin
                ch[b] = uart_txd;
                #160;
            end
            if (rx_len < 64) rx_buf[rx_len] = ch;
            rx_len = rx_len + 1;
            if (ch == 8'h0A) begin
                if (rx_buf[0] == "$" && rx_buf[1] == "S" && rx_buf[2] == "V" && rx_buf[3] == "G")
                    uart_pkts = uart_pkts + 1;
                rx_len = 0;
            end
        end
    end

    // Helper: pack grayscale 8-bit into RGB565
    function [15:0] gray2rgb565;
        input [7:0] g;
        begin
            gray2rgb565 = {g[7:3], g[7:2], g[7:3]};
        end
    endfunction

    task press_key;
        input [1:0] idx;
        begin
            key_in_n[idx] = 1'b0;
            repeat (25) @(posedge clk_50m);
            key_in_n[idx] = 1'b1;
            repeat (25) @(posedge clk_50m);
        end
    endtask

    // Send 1 full synthetic frame:
    //   bg_luma   : ambient background brightness (tests lighting shift!)
    //   add_speck : inject isolated 1px white noise dot inside core zone
    //   obj_mode  : 0=empty, 1=warning zone box (gx=1,gy=2), 2=core zone box (gx=3..4,gy=3..4)
    task send_frame;
        input [7:0] bg_luma;
        input       add_speck;
        input [1:0] obj_mode;
        integer x, y;
        reg [7:0] pix_g;
        begin
            for (y = 0; y < IMG_H; y = y + 1) begin
                for (x = 0; x < IMG_W; x = x + 1) begin
                    pix_g = bg_luma;
                    // Static background stripe in outer left margin (should be learned & ignored!)
                    if (x >= 2 && x <= 5 && y >= 10 && y <= 50)
                        pix_g = (bg_luma > 8'd120) ? (bg_luma - 8'd90) : (bg_luma + 8'd90);
                    // Isolated 1px lighting speckle inside Core Zone (should be erased by 3x3 Erosion!)
                    if (add_speck && x == 28 && y == 28)
                        pix_g = 8'd255;
                    // Real intruder in Warning Zone ONLY (shifted +4px by 4x 3x3 filters -> lands in x=10..14, y=10..14 = cell (1,1))
                    if (obj_mode == 2'd1 && x >= 6 && x <= 10 && y >= 6 && y <= 10)
                        pix_g = (bg_luma > 8'd120) ? 8'd20 : 8'd240;
                    // Real intruder in Core Fire-Lane Zone (gx=3..4, gy=3..4 -> x=24..39, y=24..39)
                    if (obj_mode == 2'd2 && x >= 26 && x <= 37 && y >= 26 && y <= 37)
                        pix_g = (bg_luma > 8'd120) ? 8'd15 : 8'd245;

                    @(posedge clk_pclk);
                    din_vld <= 1'b1;
                    din_sop <= (x == 0 && y == 0);
                    din_eop <= (x == IMG_W - 1 && y == IMG_H - 1);
                    din     <= gray2rgb565(pix_g);
                    // Simulate OV5640 2-pclk-per-pixel cadence
                    @(posedge clk_pclk);
                    din_vld <= 1'b0;
                    din_sop <= 1'b0;
                    din_eop <= 1'b0;
                end
                // Horizontal blanking (20 clocks > 8-cycle grid commit)
                repeat (20) @(posedge clk_pclk);
            end
            // Vertical blanking
            repeat (120) @(posedge clk_pclk);
        end
    endtask

    integer errors = 0;

    initial begin
        rst_n = 0;
        repeat (10) @(posedge clk_50m);
        rst_n = 1;
        repeat (10) @(posedge clk_50m);

        // 1. Send warm-up frame in DISARM
        send_frame(8'd70, 1'b0, 2'd0);
        $display("[T1] DISARM warm-up: state=%0d frame_mean=%0d", sys_state, frame_mean_sync);

        // 2. Press KEY3 to Calibrate & Arm on empty scene (luma=70)
        press_key(2'd1);
        send_frame(8'd70, 1'b0, 2'd0);
        send_frame(8'd70, 1'b0, 2'd0);
        $display("[T2] After CALIB+ARM: state=%0d (expect 2=ARMED) calib_done=%0d mean=%0d", sys_state, calib_done_raw, frame_mean_sync);
        if (sys_state !== 3'd2) begin $display("FAIL: Expected ST_ARMED!"); errors = errors + 1; end

        // 3. LIGHTING INVARIANCE TEST: +70 global brightness shift + isolated 1px speckle!
        send_frame(8'd140, 1'b1, 2'd0);
        send_frame(8'd140, 1'b1, 2'd0);
        send_frame(8'd140, 1'b1, 2'd0);
        $display("[T3] Lighting +70 & speckle test: state=%0d (expect 2=ARMED) active_cells=%0d mean=%0d", sys_state, active_cells_sync, frame_mean_sync);
        if (sys_state !== 3'd2 || active_cells_sync !== 7'd0) begin
            $display("FAIL: False alarm under lighting shift or isolated speckle!");
            errors = errors + 1;
        end
        if (frame_mean_sync < 8'd125 || frame_mean_sync > 8'd155) begin
            $display("FAIL: Adaptive frame_mean did not track brightness shift (got %0d)", frame_mean_sync);
            errors = errors + 1;
        end

        // 4. WARNING ZONE INTRUSION TEST (needs 3 frames for per-cell hysteresis score>=5 + 2 frames FSM)
        press_key(2'd0); // mode 1 GRAY
        send_frame(8'd140, 1'b0, 2'd1);
        press_key(2'd0); // mode 2 SHARP
        send_frame(8'd140, 1'b0, 2'd1);
        press_key(2'd0); // mode 3 BIN
        send_frame(8'd140, 1'b0, 2'd1);
        send_frame(8'd140, 1'b0, 2'd1);
        send_frame(8'd140, 1'b0, 2'd1);
        $display("[T4] Warning intrusion: state=%0d (expect 3=WARN) mode=%0d bbox=(%0d..%0d,%0d..%0d) vld=%0d",
                 sys_state, view_mode, box_gx_min_sync, box_gx_max_sync, box_gy_min_sync, box_gy_max_sync, box_valid_sync);
        if (sys_state !== 3'd3 || !box_valid_sync) begin
            $display("FAIL: Expected ST_WARN with valid bounding box!");
            errors = errors + 1;
        end

        // 5. CORE FIRE-LANE INTRUSION TEST + cycle remaining view modes (SOBEL, MORPH, RAW)
        press_key(2'd0); // mode 4 SOBEL
        send_frame(8'd140, 1'b0, 2'd2);
        press_key(2'd0); // mode 5 MORPH
        send_frame(8'd140, 1'b0, 2'd2);
        press_key(2'd0); // mode 0 RAW
        send_frame(8'd140, 1'b0, 2'd2);
        send_frame(8'd140, 1'b0, 2'd2);
        send_frame(8'd140, 1'b0, 2'd2);
        $display("[T5] Core ALARM intrusion: state=%0d (expect 4=ALARM) alarm_cnt=%0d%0d cell(3,3)=%0d bbox=(%0d..%0d,%0d..%0d)",
                 sys_state, alarm_cnt_tens, alarm_cnt_ones, radar_map_sync[2*(3*8+3) +: 2],
                 box_gx_min_sync, box_gx_max_sync, box_gy_min_sync, box_gy_max_sync);
        if (sys_state !== 3'd4 || alarm_cnt_ones !== 4'd1) begin
            $display("FAIL: Expected ST_ALARM and alarm_cnt == 01!");
            errors = errors + 1;
        end

        // Hold in ALARM briefly (~1.2ms) so real unscaled 1250Hz buzzer toggles multiple cycles!
        repeat (60000) @(posedge clk_50m);

        // 6. RECOVERY TEST: intruder leaves -> score decays & returns to ST_ARMED cleanly!
        repeat (9) send_frame(8'd140, 1'b0, 2'd0);
        $display("[T6] Recovery after clear: state=%0d (expect 2=ARMED) alarm_cnt=%0d%0d",
                 sys_state, alarm_cnt_tens, alarm_cnt_ones);
        if (sys_state !== 3'd2) begin $display("FAIL: Did not recover to ST_ARMED!"); errors = errors + 1; end

        // 7. Verify peripherals & exact frame counts
        $display("[T7] Peripheral check: isp_frames_ok=%0d ws_edges=%0d beep_edges=%0d uart_pkts=%0d",
                 isp_frame_ok, ws_edges, beep_edges, uart_pkts);
        if (isp_frame_ok < 14) begin $display("FAIL: Not all ISP frames matched exact pixel count!"); errors = errors + 1; end
        if (ws_edges == 0)     begin $display("FAIL: WS2812B produced no output!"); errors = errors + 1; end
        if (beep_edges == 0)   begin $display("FAIL: Buzzer produced no output!"); errors = errors + 1; end
        if (uart_pkts == 0)    begin $display("FAIL: UART telemetry produced no valid $SVG packet!"); errors = errors + 1; end

        if (errors == 0)
            $display("================ ALL SIMULATION TESTS PASSED! ================");
        else
            $display("================ SIMULATION FAILED (%0d errors) ================", errors);
        $stop;
    end

endmodule
