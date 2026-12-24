// ============================================================================
// SmartVision Guard — Top-Level System Integration (AWC_C4MB / EP4CE6F17C8)
//   Integrates ALL training modules (Day 2 ~ Day 9) + Teacher Extensions:
//     - OV5640 1280x720@60Hz Acquisition & SDRAM Ping-Pong Buffer + Freeze
//     - 6-in-1 Illumination-Robust ISP Pipeline:
//         RAW / GRAY / LAPLACIAN SHARPEN / ADAPTIVE BIN / GRAY SOBEL / MORPH
//     - 8x8 Grid Background-Diff Electronic Fence & Target Bounding-Box Engine
//     - Industrial VGA HUD/OSD Overlay + Mini 8x8 Radar
//     - 8x8 WS2812B Real-Time Spatial Radar & Status Icons (PIN_K6)
//     - Multi-Tone Passive Buzzer Alarm (PIN_J1)
//     - 6-Digit 7-Segment Telemetry Display + 4 LEDs + 4 Keys + 6 Switches
//     - P1 Bonus: 115200bps USB-UART Telemetry Stream (PIN_G1) for PC Dashboard
// ============================================================================
module sys_top(
    input               sys_clk         ,   // 50MHz PIN_E1
    input               sys_rst_n       ,   // KEY1  PIN_E15 (active-low)
    // User Keys (KEY2..KEY5, active-low) & Slide Switches (SW1..SW6, UP=0)
    input       [3:0]   key_in_n        ,
    input       [5:0]   sw_in           ,
    // OV5640 Camera
    output              cmos_pwdn       ,
    output              cmos_resetb     ,
    output              cmos_scl        ,
    inout               cmos_sda        ,
    output              cmos_xclk       ,   // 24MHz
    input               cmos_pclk       ,   // ~84MHz
    input               cmos_vsync      ,
    input               cmos_href       ,
    input       [7:0]   cmos_din        ,
    // SDRAM
    output      [12:0]  mem_addr        ,
    output      [1:0]   mem_ba          ,
    output              mem_cas_n       ,
    output              mem_cke         ,
    output              mem_cs_n        ,
    inout       [15:0]  mem_dq          ,
    output      [1:0]   mem_dqm         ,
    output              mem_ras_n       ,
    output              mem_we_n        ,
    output              mem_clk         ,   // 100MHz phase-shifted
    // VGA 1280x720@60Hz
    output              vga_hsync       ,
    output              vga_vsync       ,
    output      [15:0]  vga_rgb         ,
    // Peripherals: 8x8 WS2812B, Buzzer, 6-Digit 7-Seg, 4 LEDs, UART TX
    output              ws2812_din      ,   // PIN_K6
    output              buzzer          ,   // PIN_J1
    output      [5:0]   seg_sel         ,
    output      [7:0]   seg_dig         ,
    output      [3:0]   led             ,
    output              uart_txd            // PIN_G1
);

    // ------------------------------------------------------------------------
    // PLL & Reset
    // ------------------------------------------------------------------------
    wire clk_24m;
    wire clk_100m;
    wire clk_100m_s;
    wire clk_75m;
    wire locked;

    wire sys_all_rst_n = sys_rst_n & locked;

    assign cmos_xclk = clk_24m;
    assign mem_clk   = clk_100m_s;

    pll_1 pll_1_inst (
        .areset (~sys_rst_n ),
        .inclk0 (sys_clk    ),
        .c0     (clk_24m    ),
        .c1     (clk_100m   ),
        .c2     (clk_100m_s ),
        .c3     (clk_75m    ),
        .locked (locked     )
    );

    // ------------------------------------------------------------------------
    // Day 2: Key Debounce, Switch Sync & System Security FSM (50MHz)
    // ------------------------------------------------------------------------
    wire [3:0]   key_pulse;
    wire [5:0]   sw_sync;

    key_sw_ctrl u_key_sw (
        .clk       (sys_clk   ),
        .rst_n     (sys_rst_n ),
        .key_in_n  (key_in_n  ),
        .sw_in     (sw_in     ),
        .key_pulse (key_pulse ),
        .sw_sync   (sw_sync   )
    );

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
    wire [3:0]   alarm_cnt_tens;
    wire [3:0]   alarm_cnt_ones;
    wire [7:0]   frame_mean_sync;
    wire [6:0]   active_cells_sync;
    wire [2:0]   box_gx_min_sync;
    wire [2:0]   box_gx_max_sync;
    wire [2:0]   box_gy_min_sync;
    wire [2:0]   box_gy_max_sync;
    wire         box_valid_sync;
    wire [127:0] radar_map_sync;
    wire         blink_slow;
    wire         blink_fast;

    // Raw outputs from cmos_pclk detector
    wire         frame_done_tog;
    wire         calib_done_raw;
    wire         core_intrude_raw;
    wire         warn_intrude_raw;
    wire [6:0]   active_cells_raw;
    wire [7:0]   frame_mean_raw;
    wire [2:0]   box_gx_min_raw;
    wire [2:0]   box_gx_max_raw;
    wire [2:0]   box_gy_min_raw;
    wire [2:0]   box_gy_max_raw;
    wire         box_valid_raw;
    wire [127:0] radar_map_raw;

    sys_fsm_ctrl u_sys_fsm (
        .clk               (sys_clk           ),
        .rst_n             (sys_all_rst_n     ),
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

    // ------------------------------------------------------------------------
    // Day 6: OV5640 SCCB Configuration & DVP Pixel Capture
    // ------------------------------------------------------------------------
    wire        cfg_done;
    wire [15:0] pixel_data;
    wire        pixel_vld;
    wire        cap_sop;
    wire        cap_eop;

    cfg_top u_cfg_top (
        .clk      (sys_clk     ),
        .rst_n    (sys_rst_n   ),
        .pwdn     (cmos_pwdn   ),
        .resetb   (cmos_resetb ),
        .scl      (cmos_scl    ),
        .sda      (cmos_sda    ),
        .cfg_done (cfg_done    )
    );

    cmos_capture u_cmos_capture (
        .clk        (cmos_pclk  ),
        .rst_n      (sys_all_rst_n),
        .cfg_done   (cfg_done   ),
        .vsync      (cmos_vsync ),
        .href       (cmos_href  ),
        .din        (cmos_din   ),
        .pixel_data (pixel_data ),
        .pixel_vld  (pixel_vld  ),
        .sop        (cap_sop    ),
        .eop        (cap_eop    )
    );

    // ------------------------------------------------------------------------
    // Day 9 + Teacher Extensions: 6-in-1 Illumination-Robust ISP Pipeline
    // ------------------------------------------------------------------------
    wire        isp_sop, isp_eop, isp_vld;
    wire [15:0] isp_data;

    wire        feat_sop, feat_eop, feat_vld, feat_bit;
    wire [10:0] feat_x;
    wire [9:0]  feat_y;

    img_process_top u_img_process (
        .clk        (cmos_pclk      ),
        .rst_n      (sys_all_rst_n  ),
        .view_mode  (view_mode      ),
        .sens_level (sens_level     ),
        .bin_invert (bin_invert     ),
        .din_sop    (cap_sop        ),
        .din_eop    (cap_eop        ),
        .din_vld    (pixel_vld      ),
        .din        (pixel_data     ),
        .dout_sop   (isp_sop        ),
        .dout_eop   (isp_eop        ),
        .dout_vld   (isp_vld        ),
        .dout       (isp_data       ),
        .feat_sop   (feat_sop       ),
        .feat_eop   (feat_eop       ),
        .feat_vld   (feat_vld       ),
        .feat_x     (feat_x         ),
        .feat_y     (feat_y         ),
        .feat_bit   (feat_bit       ),
        .frame_mean (frame_mean_raw )
    );

    // ------------------------------------------------------------------------
    // Application Core: 8x8 Grid Background-Diff Intrusion & Tracking Engine
    // ------------------------------------------------------------------------
    grid_intrusion_detector u_detector (
        .clk            (cmos_pclk       ),
        .rst_n          (sys_all_rst_n   ),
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

    // ------------------------------------------------------------------------
    // Day 7/8: SDRAM Ping-Pong Frame Buffer with Freeze Support
    // ------------------------------------------------------------------------
    wire        rdreq;
    wire [15:0] pixel_dout;

    sdram_top u_sdram_top (
        .clk           (clk_100m      ),
        .clk_in        (cmos_pclk     ),
        .clk_out       (clk_75m       ),
        .rst_n         (sys_all_rst_n ),
        .freeze_en     (freeze_en     ),
        .pixel_din     (isp_data      ),
        .pixel_dinvld  (isp_vld       ),
        .sop           (isp_sop       ),
        .eop           (isp_eop       ),
        .rdreq         (rdreq         ),
        .pixel_dout    (pixel_dout    ),
        .pixel_doutvld (              ),
        .mem_addr      (mem_addr      ),
        .mem_ba        (mem_ba        ),
        .mem_cas_n     (mem_cas_n     ),
        .mem_cke       (mem_cke       ),
        .mem_cs_n      (mem_cs_n      ),
        .mem_dq        (mem_dq        ),
        .mem_dqm       (mem_dqm       ),
        .mem_ras_n     (mem_ras_n     ),
        .mem_we_n      (mem_we_n      )
    );

    // ------------------------------------------------------------------------
    // Day 5: VGA Timing Driver + Real-Time Industrial HUD/OSD Overlay (75MHz)
    // ------------------------------------------------------------------------
    wire        drv_hsync, drv_vsync, drv_de;
    wire [15:0] drv_rgb;
    wire [10:0] pos_x, pos_y;

    vga_driver u_vga_driver (
        .clk       (clk_75m       ),
        .rst_n     (sys_all_rst_n ),
        .rgb_din   (pixel_dout    ),
        .tx_req    (rdreq         ),
        .pos_x     (pos_x         ),
        .pos_y     (pos_y         ),
        .vga_hsync (drv_hsync     ),
        .vga_vsync (drv_vsync     ),
        .vga_rgb   (drv_rgb       ),
        .vga_de    (drv_de        )
    );

    vga_hud_osd u_vga_hud (
        .clk            (clk_75m          ),
        .rst_n          (sys_all_rst_n    ),
        .in_hsync       (drv_hsync        ),
        .in_vsync       (drv_vsync        ),
        .in_de          (drv_de           ),
        .pos_x          (pos_x            ),
        .pos_y          (pos_y            ),
        .in_rgb         (drv_rgb          ),
        .hud_en         (hud_en           ),
        .view_mode      (view_mode        ),
        .sys_state      (sys_state        ),
        .sens_level     (sens_level       ),
        .freeze_en      (freeze_en        ),
        .zone_small     (zone_small       ),
        .blink_fast     (blink_fast       ),
        .alarm_cnt_tens (alarm_cnt_tens   ),
        .alarm_cnt_ones (alarm_cnt_ones   ),
        .frame_mean     (frame_mean_sync  ),
        .box_gx_min     (box_gx_min_sync  ),
        .box_gx_max     (box_gx_max_sync  ),
        .box_gy_min     (box_gy_min_sync  ),
        .box_gy_max     (box_gy_max_sync  ),
        .box_valid      (box_valid_sync   ),
        .radar_map      (radar_map_sync   ),
        .out_hsync      (vga_hsync        ),
        .out_vsync      (vga_vsync        ),
        .out_rgb        (vga_rgb          )
    );

    // ------------------------------------------------------------------------
    // Day 3: Multi-Mode Buzzer Alarm (50MHz, PIN_J1)
    // ------------------------------------------------------------------------
    beep_ctrl u_beep (
        .clk              (sys_clk          ),
        .rst_n            (sys_all_rst_n    ),
        .sys_state        (sys_state        ),
        .calib_beep_pulse (calib_beep_pulse ),
        .mute             (buzzer_mute      ),
        .buzzer           (buzzer           )
    );

    // ------------------------------------------------------------------------
    // Day 4: 8x8 WS2812B Spatial Radar & Status Signboard (50MHz, PIN_K6)
    // ------------------------------------------------------------------------
    ws2812_radar u_ws2812 (
        .clk        (sys_clk        ),
        .rst_n      (sys_all_rst_n  ),
        .sys_state  (sys_state      ),
        .icon_mode  (ws_icon_mode   ),
        .zone_small (zone_small     ),
        .blink_fast (blink_fast     ),
        .radar_map  (radar_map_sync ),
        .mt_in      (ws2812_din     )
    );

    // ------------------------------------------------------------------------
    // Day 6: 6-Digit 7-Segment Display [Mode - AlarmCnt(2) - Sens(1..4)]
    //        DP on S1 = FREEZE active; DP on S6 = ARMED active
    // ------------------------------------------------------------------------
    wire [4:0] seg_sens = {3'd0, sens_level} + 5'd1;
    seg_hex_driver u_seg (
        .clk   (sys_clk                       ),
        .rst_n (sys_all_rst_n                 ),
        .d5    ({2'b00, view_mode}            ),   // S1: Mode 0..5
        .d4    (5'h11                         ),   // S2: '-'
        .d3    ({1'b0, alarm_cnt_tens}        ),   // S3: Alarm count tens
        .d2    ({1'b0, alarm_cnt_ones}        ),   // S4: Alarm count ones
        .d1    (5'h11                         ),   // S5: '-'
        .d0    (seg_sens                      ),   // S6: Sensitivity 1..4
        .dp_en ({freeze_en, 4'b0000, (sys_state >= 3'd2)}),
        .sel   (seg_sel                       ),
        .dig   (seg_dig                       )
    );

    // ------------------------------------------------------------------------
    // P1 Bonus: 115200bps USB-UART Telemetry (50MHz, PIN_G1 -> CP2102)
    // ------------------------------------------------------------------------
    uart_telemetry u_uart (
        .clk            (sys_clk        ),
        .rst_n          (sys_all_rst_n  ),
        .view_mode      (view_mode      ),
        .sys_state      (sys_state      ),
        .sens_level     (sens_level     ),
        .freeze_en      (freeze_en      ),
        .alarm_cnt_tens (alarm_cnt_tens ),
        .alarm_cnt_ones (alarm_cnt_ones ),
        .frame_mean     (frame_mean_sync),
        .radar_map      (radar_map_sync ),
        .uart_txd       (uart_txd       )
    );

endmodule
