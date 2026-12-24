// ============================================================================
// System FSM & Security Controller (50MHz Domain)
//   States:
//     3'd0: DISARM  (live preview, alarms off)
//     3'd1: CALIB   (waiting for 1 background-learning frame)
//     3'd2: ARMED   (monitoring electronic fence)
//     3'd3: WARN    (outer warning zone intrusion)
//     3'd4: ALARM   (core fire-lane / restricted zone intrusion!)
//
//   Keys (active-high 1-cycle pulses from key_sw_ctrl):
//     key_pulse[0] (KEY2): cycle view_mode 0..5 (RAW/GRAY/SHARP/BIN/SOBEL/MORPH)
//     key_pulse[1] (KEY3): DISARM -> CALIB+ARM; ARMED/WARN/ALARM -> DISARM
//     key_pulse[2] (KEY4): toggle manual FREEZE (also clears auto-freeze)
//     key_pulse[3] (KEY5): cycle sensitivity 0..3 (displayed as 1..4)
//
//   Switches (AWC_C4MB: UP=0 default, DOWN=1):
//     sw_sync[0] (SW1): 0=HUD ON, 1=HUD OFF
//     sw_sync[1] (SW2): 0=Buzzer ON, 1=Buzzer MUTE
//     sw_sync[2] (SW3): 0=WS2812 Radar Map, 1=WS2812 Status Icons
//     sw_sync[3] (SW4): 0=Normal, 1=Auto-Freeze on ALARM
//     sw_sync[4] (SW5): 0=4x4 Core Fence, 1=2x2 Compact Fence
//     sw_sync[5] (SW6): 0=Normal Binary, 1=Inverted Binary polarity
// ============================================================================
module sys_fsm_ctrl #(
    parameter ALARM_ON_FRAMES  = 4'd6  ,   // ~0.15s continuous core hit to alarm
    parameter WARN_ON_FRAMES   = 4'd4  ,   // ~0.10s continuous warn hit to warn
    parameter CLEAR_OFF_FRAMES = 4'd8  ,   // ~0.20s clean frames to clear alarm
    parameter BLINK_DIV        = 25'd25_000_000 // 0.5s @ 50MHz
)(
    input               clk             ,   // 50MHz
    input               rst_n           ,
    input       [3:0]   key_pulse       ,
    input       [5:0]   sw_sync         ,
    // Snapshot from cmos_pclk detector
    input               frame_done_tog  ,
    input               calib_done_raw  ,
    input               core_intrude_raw,
    input               warn_intrude_raw,
    input       [6:0]   active_cells_raw,
    input       [7:0]   frame_mean_raw  ,
    input       [2:0]   box_gx_min_raw  ,
    input       [2:0]   box_gx_max_raw  ,
    input       [2:0]   box_gy_min_raw  ,
    input       [2:0]   box_gy_max_raw  ,
    input               box_valid_raw   ,
    input       [127:0] radar_map_raw   ,
    // Outputs to ISP & Detector
    output reg  [2:0]   view_mode       ,
    output reg  [1:0]   sens_level      ,
    output reg          calib_tog       ,
    output              bin_invert      ,
    output              zone_small      ,
    // Outputs to SDRAM, HUD, WS2812, Buzzer, 7-Seg, LED, UART
    output reg  [2:0]   sys_state       ,
    output              freeze_en       ,
    output              hud_en          ,
    output              buzzer_mute     ,
    output              ws_icon_mode    ,
    output reg          calib_beep_pulse,
    output reg  [3:0]   alarm_cnt_tens  ,
    output reg  [3:0]   alarm_cnt_ones  ,
    output reg  [7:0]   frame_mean_sync ,
    output reg  [6:0]   active_cells_sync,
    output reg  [2:0]   box_gx_min_sync ,
    output reg  [2:0]   box_gx_max_sync ,
    output reg  [2:0]   box_gy_min_sync ,
    output reg  [2:0]   box_gy_max_sync ,
    output reg          box_valid_sync  ,
    output reg  [127:0] radar_map_sync  ,
    output      [3:0]   led             ,
    output reg          blink_slow      ,
    output reg          blink_fast
);

    localparam ST_DISARM = 3'd0,
               ST_CALIB  = 3'd1,
               ST_ARMED  = 3'd2,
               ST_WARN   = 3'd3,
               ST_ALARM  = 3'd4;

    assign hud_en       = ~sw_sync[0];
    assign buzzer_mute  =  sw_sync[1];
    assign ws_icon_mode =  sw_sync[2];
    wire   auto_frz_cfg =  sw_sync[3];
    assign zone_small   =  sw_sync[4];
    assign bin_invert   =  sw_sync[5];

    reg manual_freeze;
    reg auto_freeze;
    assign freeze_en = manual_freeze | auto_freeze;

    // CDC toggle detection for frame_done_tog
    reg [2:0] fdone_r;
    wire frame_tick = fdone_r[2] ^ fdone_r[1];

    reg       calib_done_s;
    reg       core_hit_s;
    reg       warn_hit_s;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fdone_r           <= 3'b000;
            calib_done_s      <= 1'b0;
            core_hit_s        <= 1'b0;
            warn_hit_s        <= 1'b0;
            frame_mean_sync   <= 8'd110;
            active_cells_sync <= 7'd0;
            box_gx_min_sync   <= 3'd0;
            box_gx_max_sync   <= 3'd0;
            box_gy_min_sync   <= 3'd0;
            box_gy_max_sync   <= 3'd0;
            box_valid_sync    <= 1'b0;
            radar_map_sync    <= 128'd0;
        end
        else begin
            fdone_r <= {fdone_r[1:0], frame_done_tog};
            if (frame_tick) begin
                calib_done_s      <= calib_done_raw;
                core_hit_s        <= core_intrude_raw;
                warn_hit_s        <= warn_intrude_raw;
                frame_mean_sync   <= frame_mean_raw;
                active_cells_sync <= active_cells_raw;
                box_gx_min_sync   <= box_gx_min_raw;
                box_gx_max_sync   <= box_gx_max_raw;
                box_gy_min_sync   <= box_gy_min_raw;
                box_gy_max_sync   <= box_gy_max_raw;
                box_valid_sync    <= box_valid_raw;
                radar_map_sync    <= radar_map_raw;
            end
        end
    end

    // Blink timers
    reg [24:0] blink_cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            blink_cnt  <= 25'd0;
            blink_slow <= 1'b0;
            blink_fast <= 1'b0;
        end
        else begin
            if (blink_cnt >= BLINK_DIV - 1) begin
                blink_cnt  <= 25'd0;
                blink_slow <= ~blink_slow;
            end
            else begin
                blink_cnt <= blink_cnt + 25'd1;
            end
            if (blink_cnt == (BLINK_DIV >> 2) - 1 || blink_cnt == (BLINK_DIV >> 1) - 1 ||
                blink_cnt == ((BLINK_DIV >> 1) + (BLINK_DIV >> 2)) - 1 || blink_cnt == BLINK_DIV - 1)
                blink_fast <= ~blink_fast;
        end
    end

    // Temporal debounce counters & Main FSM
    reg [3:0] core_cnt;
    reg [3:0] warn_cnt;
    reg [3:0] clear_cnt;
    reg [1:0] calib_wait_frames;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            view_mode         <= 3'd0;
            sens_level        <= 2'd1;
            calib_tog         <= 1'b0;
            sys_state         <= ST_DISARM;
            manual_freeze     <= 1'b0;
            auto_freeze       <= 1'b0;
            calib_beep_pulse  <= 1'b0;
            alarm_cnt_tens    <= 4'd0;
            alarm_cnt_ones    <= 4'd0;
            core_cnt          <= 4'd0;
            warn_cnt          <= 4'd0;
            clear_cnt         <= 4'd0;
            calib_wait_frames <= 2'd0;
        end
        else begin
            calib_beep_pulse <= 1'b0;

            // KEY2: cycle 6 ISP view modes
            if (key_pulse[0])
                view_mode <= (view_mode == 3'd5) ? 3'd0 : (view_mode + 3'd1);

            // KEY4: toggle manual freeze (or unfreeze auto-freeze)
            if (key_pulse[2]) begin
                if (auto_freeze)
                    auto_freeze <= 1'b0;
                else
                    manual_freeze <= ~manual_freeze;
            end

            // KEY5: cycle sensitivity 0..3
            if (key_pulse[3])
                sens_level <= sens_level + 2'd1;

            // KEY3: Arm + Calibrate / Disarm
            if (key_pulse[1]) begin
                if (sys_state == ST_DISARM) begin
                    sys_state         <= ST_CALIB;
                    calib_tog         <= ~calib_tog;
                    calib_wait_frames <= 2'd0;
                    core_cnt          <= 4'd0;
                    warn_cnt          <= 4'd0;
                    clear_cnt         <= 4'd0;
                    auto_freeze       <= 1'b0;
                    manual_freeze     <= 1'b0;
                end
                else begin
                    sys_state   <= ST_DISARM;
                    core_cnt    <= 4'd0;
                    warn_cnt    <= 4'd0;
                    clear_cnt   <= 4'd0;
                    auto_freeze <= 1'b0;
                end
            end
            else if (frame_tick) begin
                case (sys_state)
                    ST_DISARM: begin
                        core_cnt  <= 4'd0;
                        warn_cnt  <= 4'd0;
                        clear_cnt <= 4'd0;
                    end

                    ST_CALIB: begin
                        // Wait 2 frame ticks so calib_pending is guaranteed captured on a full frame
                        if (calib_wait_frames >= 2'd1 && calib_done_raw) begin
                            sys_state        <= ST_ARMED;
                            calib_beep_pulse <= 1'b1;
                        end
                        else begin
                            calib_wait_frames <= calib_wait_frames + 2'd1;
                        end
                    end

                    ST_ARMED: begin
                        clear_cnt <= 4'd0;
                        if (core_intrude_raw) begin
                            if (core_cnt >= ALARM_ON_FRAMES - 1) begin
                                sys_state <= ST_ALARM;
                                core_cnt  <= 4'd0;
                                warn_cnt  <= 4'd0;
                                if (auto_frz_cfg)
                                    auto_freeze <= 1'b1;
                                // Increment 00..99 alarm counter
                                if (alarm_cnt_ones == 4'd9) begin
                                    alarm_cnt_ones <= 4'd0;
                                    alarm_cnt_tens <= (alarm_cnt_tens == 4'd9) ? 4'd0 : (alarm_cnt_tens + 4'd1);
                                end
                                else begin
                                    alarm_cnt_ones <= alarm_cnt_ones + 4'd1;
                                end
                            end
                            else begin
                                core_cnt <= core_cnt + 4'd1;
                            end
                        end
                        else begin
                            core_cnt <= 4'd0;
                            if (warn_intrude_raw) begin
                                if (warn_cnt >= WARN_ON_FRAMES - 1) begin
                                    sys_state <= ST_WARN;
                                    warn_cnt  <= 4'd0;
                                end
                                else begin
                                    warn_cnt <= warn_cnt + 4'd1;
                                end
                            end
                            else begin
                                warn_cnt <= 4'd0;
                            end
                        end
                    end

                    ST_WARN: begin
                        if (core_intrude_raw) begin
                            clear_cnt <= 4'd0;
                            if (core_cnt >= ALARM_ON_FRAMES - 1) begin
                                sys_state <= ST_ALARM;
                                core_cnt  <= 4'd0;
                                if (auto_frz_cfg)
                                    auto_freeze <= 1'b1;
                                if (alarm_cnt_ones == 4'd9) begin
                                    alarm_cnt_ones <= 4'd0;
                                    alarm_cnt_tens <= (alarm_cnt_tens == 4'd9) ? 4'd0 : (alarm_cnt_tens + 4'd1);
                                end
                                else begin
                                    alarm_cnt_ones <= alarm_cnt_ones + 4'd1;
                                end
                            end
                            else begin
                                core_cnt <= core_cnt + 4'd1;
                            end
                        end
                        else if (warn_intrude_raw) begin
                            core_cnt  <= 4'd0;
                            clear_cnt <= 4'd0;
                        end
                        else begin
                            core_cnt <= 4'd0;
                            if (clear_cnt >= CLEAR_OFF_FRAMES - 1) begin
                                sys_state <= ST_ARMED;
                                clear_cnt <= 4'd0;
                            end
                            else begin
                                clear_cnt <= clear_cnt + 4'd1;
                            end
                        end
                    end

                    ST_ALARM: begin
                        if (core_intrude_raw) begin
                            clear_cnt <= 4'd0;
                        end
                        else if (clear_cnt >= CLEAR_OFF_FRAMES - 1) begin
                            sys_state <= warn_intrude_raw ? ST_WARN : ST_ARMED;
                            clear_cnt <= 4'd0;
                        end
                        else begin
                            clear_cnt <= clear_cnt + 4'd1;
                        end
                    end

                    default: sys_state <= ST_DISARM;
                endcase
            end
        end
    end

    // 4 Board LEDs (active-high on AWC_C4MB)
    assign led[0] = (sys_state != ST_DISARM) ? blink_slow : 1'b0;          // Armed heartbeat
    assign led[1] = calib_done_s;                                          // Background calibrated
    assign led[2] = (sys_state == ST_WARN) || (sys_state == ST_ALARM);     // Warning active
    assign led[3] = (sys_state == ST_ALARM) ? blink_fast : 1'b0;           // Core alarm flashing

endmodule
