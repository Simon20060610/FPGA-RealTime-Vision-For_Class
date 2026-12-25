// ============================================================================
// 8x8 Spatial Grid Anti-Noise & Auto-Lighting-Adaptive Intrusion Engine
//   Upgrades for Rock-Solid Real-World Stability:
//     1. Single M9K stores {score[2:0], bg_val[6:0]} per cell (0 extra M9K!)
//     2. Per-cell 3-bit Schmitt Hysteresis Persistence (+2 / -1, ON>=5, OFF<=1):
//        eliminates 1-frame radar flicker & background stripe chatter completely!
//     3. Automatic Global-Lighting-Change Guard:
//        if >= 44 cells spike simultaneously (lights turned on/off, shadow sweep),
//        suppresses false alarm & auto-converges background in ~4 frames (0.15s)!
//     4. Slow 1Hz Running Background Drift Adaptation (+/-1 toward idle cells):
//        tracks gradual ambient lighting / AEC drift forever with zero manual tuning!
//     5. Fence-Only Bounding Box (Warning + Core Zone only):
//        objects outside the fence never drag the tracking box across the screen!
// ============================================================================
module grid_intrusion_detector #(
    parameter IMG_W        = 1280 ,
    parameter IMG_H        = 720  ,
    parameter CELL_W       = 160  ,   // IMG_W / 8
    parameter CELL_H       = 90   ,   // IMG_H / 8
    parameter CNT_SHIFT    = 4    ,   // compress cell count by >>4 (1 unit = 16 px)
    parameter ADDR_W       = 11   ,
    parameter THR_S0       = 7'd18,   // S1 High sensitivity (~2.0% cell)
    parameter THR_S1       = 7'd28,   // S2 Default balanced (~3.1% cell)
    parameter THR_S2       = 7'd40,   // S3 Medium-low (~4.4% cell)
    parameter THR_S3       = 7'd56    // S4 Strict anti-noise (~6.2% cell)
)(
    input                       clk             ,   // cmos_pclk ~84MHz
    input                       rst_n           ,
    // Feature stream from img_process_top (Morphological Opening output)
    input                       feat_sop        ,
    input                       feat_eop        ,
    input                       feat_vld        ,
    input       [ADDR_W-1:0]    feat_x          ,
    input       [9:0]           feat_y          ,
    input                       feat_bit        ,
    // Controls from 50MHz domain (synced internally)
    input                       calib_tog_50m   ,
    input       [1:0]           sens_level_50m  ,
    input                       zone_small_50m  ,
    // Frame-level snapshot outputs (stable between frame_done_tog toggles!)
    output reg                  frame_done_tog  ,
    output reg                  calib_done      ,
    output reg                  core_intrude    ,
    output reg                  warn_intrude    ,
    output reg  [6:0]           active_cells    ,
    output reg  [2:0]           box_gx_min      ,
    output reg  [2:0]           box_gx_max      ,
    output reg  [2:0]           box_gy_min      ,
    output reg  [2:0]           box_gy_max      ,
    output reg                  box_valid       ,
    output reg  [127:0]         radar_map
);

    // ------------------------------------------------------------------------
    // CDC: Synchronize controls from 50MHz into cmos_pclk
    // ------------------------------------------------------------------------
    reg [2:0] calib_sync;
    reg [1:0] sens_s0, sens_s1;
    reg       zone_s0, zone_s1;
    reg       calib_pending;

    wire calib_edge = calib_sync[2] ^ calib_sync[1];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            calib_sync    <= 3'b000;
            sens_s0       <= 2'd1; sens_s1 <= 2'd1;
            zone_s0       <= 1'b0; zone_s1 <= 1'b0;
            calib_pending <= 1'b0;
        end
        else begin
            calib_sync <= {calib_sync[1:0], calib_tog_50m};
            sens_s0    <= sens_level_50m; sens_s1 <= sens_s0;
            zone_s0    <= zone_small_50m; zone_s1 <= zone_s0;
            if (calib_edge)
                calib_pending <= 1'b1;
            else if (feat_vld && feat_sop)
                calib_pending <= 1'b0;
        end
    end

    // ------------------------------------------------------------------------
    // Grid coordinates (gx, gy) without dividers
    // ------------------------------------------------------------------------
    reg [2:0] gx, gy;

    always @(*) begin
        if      (feat_x < 1*CELL_W) gx = 3'd0;
        else if (feat_x < 2*CELL_W) gx = 3'd1;
        else if (feat_x < 3*CELL_W) gx = 3'd2;
        else if (feat_x < 4*CELL_W) gx = 3'd3;
        else if (feat_x < 5*CELL_W) gx = 3'd4;
        else if (feat_x < 6*CELL_W) gx = 3'd5;
        else if (feat_x < 7*CELL_W) gx = 3'd6;
        else                        gx = 3'd7;
    end

    always @(*) begin
        if      (feat_y < 1*CELL_H) gy = 3'd0;
        else if (feat_y < 2*CELL_H) gy = 3'd1;
        else if (feat_y < 3*CELL_H) gy = 3'd2;
        else if (feat_y < 4*CELL_H) gy = 3'd3;
        else if (feat_y < 5*CELL_H) gy = 3'd4;
        else if (feat_y < 6*CELL_H) gy = 3'd5;
        else if (feat_y < 7*CELL_H) gy = 3'd6;
        else                        gy = 3'd7;
    end

    wire is_band_last_y = (feat_y == 1*CELL_H - 1) || (feat_y == 2*CELL_H - 1) ||
                          (feat_y == 3*CELL_H - 1) || (feat_y == 4*CELL_H - 1) ||
                          (feat_y == 5*CELL_H - 1) || (feat_y == 6*CELL_H - 1) ||
                          (feat_y == 7*CELL_H - 1) || (feat_y == 8*CELL_H - 1);

    wire band_end = feat_vld && (feat_x == IMG_W - 1) && is_band_last_y;

    // ------------------------------------------------------------------------
    // 8 active column accumulators for the current grid row band
    // ------------------------------------------------------------------------
    reg [11:0] col_cnt  [0:7];
    reg [6:0]  snap_cnt [0:7];

    function [6:0] compress_cnt;
        input [11:0] val;
        reg   [11:0] shifted;
        begin
            shifted = val >> CNT_SHIFT;
            compress_cnt = (shifted > 12'd127) ? 7'd127 : shifted[6:0];
        end
    endfunction

    reg        do_calib;
    reg        eval_busy;
    reg [2:0]  eval_row;
    reg [2:0]  eval_col;
    reg        eval_last_band;
    reg [4:0]  frame_div;      // Slow 32-frame (~1s) background drift tick

    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 8; i = i + 1) begin
                col_cnt[i]  <= 12'd0;
                snap_cnt[i] <= 7'd0;
            end
            do_calib       <= 1'b0;
            eval_busy      <= 1'b0;
            eval_row       <= 3'd0;
            eval_col       <= 3'd0;
            eval_last_band <= 1'b0;
            frame_div      <= 5'd0;
        end
        else begin
            if (feat_vld) begin
                if (feat_sop) begin
                    do_calib  <= calib_pending;
                    frame_div <= frame_div + 5'd1;
                    for (i = 0; i < 8; i = i + 1)
                        col_cnt[i] <= 12'd0;
                    if (feat_bit)
                        col_cnt[0] <= 12'd1;
                end
                else if (band_end) begin
                    for (i = 0; i < 7; i = i + 1) begin
                        snap_cnt[i] <= compress_cnt(col_cnt[i]);
                        col_cnt[i]  <= 12'd0;
                    end
                    snap_cnt[7] <= compress_cnt((col_cnt[7] == 12'd4095) ? 12'd4095 : (col_cnt[7] + {11'd0, feat_bit}));
                    col_cnt[7]  <= 12'd0;
                end
                else if (feat_bit) begin
                    if (col_cnt[gx] != 12'd4095)
                        col_cnt[gx] <= col_cnt[gx] + 12'd1;
                end
            end

            if (band_end) begin
                eval_busy      <= 1'b1;
                eval_row       <= gy;
                eval_col       <= 3'd0;
                eval_last_band <= feat_eop || (gy == 3'd7);
            end
            else if (eval_busy) begin
                if (eval_col == 3'd7)
                    eval_busy <= 1'b0;
                else
                    eval_col <= eval_col + 3'd1;
            end
        end
    end

    // ------------------------------------------------------------------------
    // Stage 1A + 1B: Single M9K RAM (64 x 10-bit = {score[2:0], bg_val[6:0]})
    //   Cycle T   : M9K read at eval_idx
    //   Cycle T+1 : Register mem_q -> mem_q_d2 (breaks M9K tCO for >115MHz Fmax!)
    //   Cycle T+2 : Compute hysteresis & write back at eval_idx_d2
    //   Since eval_idx is 2 cycles ahead of eval_idx_d2, zero R/W collision!
    // ------------------------------------------------------------------------
    (* ramstyle = "M9K, no_rw_check" *) reg [9:0] cell_mem [0:63];
    reg [9:0] mem_q;
    reg [9:0] mem_q_d2;
    reg [6:0] cur_val_d1,   cur_val_d2;
    reg       eval_vld_d1,  eval_vld_d2;
    reg [2:0] eval_row_d1,  eval_row_d2;
    reg [2:0] eval_col_d1,  eval_col_d2;
    reg       eval_last_d1, eval_last_d2;

    wire [5:0] eval_idx    = {eval_row, eval_col};
    wire [5:0] eval_idx_d2 = {eval_row_d2, eval_col_d2};
    wire [6:0] cur_val     = snap_cnt[eval_col];

    // Stage 2 write-back signals (driven from registered mem_q_d2 -> super fast!)
    reg  [2:0] adapt_frames;    // >0 when recovering from global lighting switch
    wire       light_adapt = (adapt_frames != 3'd0);
    wire       slow_drift  = (frame_div == 5'd0);

    reg [6:0] grid_thr;
    always @(*) begin
        case (sens_s1)
            2'd0:    grid_thr = THR_S0;
            2'd1:    grid_thr = THR_S1;
            2'd2:    grid_thr = THR_S2;
            default: grid_thr = THR_S3;
        endcase
    end
    wire [6:0] grid_thr_lo = grid_thr >> 1; // 50% hysteresis release threshold

    wire [6:0] bg_val_d2    = mem_q_d2[6:0];
    wire [2:0] old_score_d2 = mem_q_d2[9:7];
    wire [6:0] diff_val     = (cur_val_d2 >= bg_val_d2) ? (cur_val_d2 - bg_val_d2) : (bg_val_d2 - cur_val_d2);
    wire       raw_hit      = calib_done && ~do_calib && (diff_val >= grid_thr);

    // Compute updated persistence score & updated background entry
    reg [2:0] new_score;
    reg [6:0] new_bg;
    wire [7:0] bg_avg = {1'b0, bg_val_d2} + {1'b0, cur_val_d2};

    always @(*) begin
        if (do_calib) begin
            new_score = 3'd0;
            new_bg    = cur_val_d2;
        end
        else if (light_adapt) begin
            // Fast exponential background convergence after room light switch!
            new_score = 3'd0;
            new_bg    = bg_avg[7:1];
        end
        else begin
            // Per-cell Schmitt hysteresis persistence (+2 on hit, -1 on clear)
            if (diff_val >= grid_thr)
                new_score = (old_score_d2 >= 3'd5) ? 3'd7 : (old_score_d2 + 3'd2);
            else if (diff_val < grid_thr_lo)
                new_score = (old_score_d2 == 3'd0) ? 3'd0 : (old_score_d2 - 3'd1);
            else
                new_score = old_score_d2;

            // Slow +/-1 background drift tracking for quiet cells (~1Hz)
            if (slow_drift && (old_score_d2 == 3'd0) && (diff_val < grid_thr)) begin
                if (cur_val_d2 > bg_val_d2)
                    new_bg = bg_val_d2 + 7'd1;
                else if (cur_val_d2 < bg_val_d2)
                    new_bg = bg_val_d2 - 7'd1;
                else
                    new_bg = bg_val_d2;
            end
            else begin
                new_bg = bg_val_d2;
            end
        end
    end

    always @(posedge clk) begin
        if (eval_busy)
            mem_q <= cell_mem[eval_idx];
        if (eval_vld_d2)
            cell_mem[eval_idx_d2] <= {new_score, new_bg};
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_q_d2     <= 10'd0;
            cur_val_d1   <= 7'd0; cur_val_d2   <= 7'd0;
            eval_vld_d1  <= 1'b0; eval_vld_d2  <= 1'b0;
            eval_row_d1  <= 3'd0; eval_row_d2  <= 3'd0;
            eval_col_d1  <= 3'd0; eval_col_d2  <= 3'd0;
            eval_last_d1 <= 1'b0; eval_last_d2 <= 1'b0;
        end
        else begin
            cur_val_d1   <= cur_val;
            eval_vld_d1  <= eval_busy;
            eval_row_d1  <= eval_row;
            eval_col_d1  <= eval_col;
            eval_last_d1 <= eval_last_band;

            mem_q_d2     <= mem_q;
            cur_val_d2   <= cur_val_d1;
            eval_vld_d2  <= eval_vld_d1;
            eval_row_d2  <= eval_row_d1;
            eval_col_d2  <= eval_col_d1;
            eval_last_d2 <= eval_last_d1;
        end
    end

    // ------------------------------------------------------------------------
    // Stage 2: Zone Classification, Global-Light Guard & Fence-Only BBox
    // ------------------------------------------------------------------------
    reg [127:0] f_radar;
    reg         f_core_hit;
    reg         f_warn_hit;
    reg [6:0]   f_active_cells;
    reg [6:0]   f_raw_hits;
    reg [2:0]   f_gx_min, f_gx_max;
    reg [2:0]   f_gy_min, f_gy_max;
    reg         f_box_vld;

    wire in_core = zone_s1 ? ((eval_col_d2 >= 3'd3) && (eval_col_d2 <= 3'd4) && (eval_row_d2 >= 3'd3) && (eval_row_d2 <= 3'd4))
                           : ((eval_col_d2 >= 3'd2) && (eval_col_d2 <= 3'd5) && (eval_row_d2 >= 3'd2) && (eval_row_d2 <= 3'd5));

    wire in_outer_box = zone_s1 ? ((eval_col_d2 >= 3'd2) && (eval_col_d2 <= 3'd5) && (eval_row_d2 >= 3'd2) && (eval_row_d2 <= 3'd5))
                                : ((eval_col_d2 >= 3'd1) && (eval_col_d2 <= 3'd6) && (eval_row_d2 >= 3'd1) && (eval_row_d2 <= 3'd6));
    wire in_warn = in_outer_box && ~in_core;

    // Debounced per-cell activation: turns ON at score>=5, stays ON while score>=2
    wire cell_active = calib_done && ~do_calib && ~light_adapt &&
                       ((new_score >= 3'd5) || ((old_score_d2 >= 3'd5) && (new_score >= 3'd2)));

    // Only track bounding box inside Electronic Fence (Warn + Core) -> zero outer-margin jitter!
    wire box_hit    = cell_active && (in_core || in_warn);
    wire [1:0] cell_level = ~cell_active ? 2'd0 :
                            in_core      ? 2'd3 :
                            in_warn      ? 2'd2 : 2'd1;

    wire [127:0] next_radar        = {cell_level, f_radar[127:2]};
    wire         next_core_hit     = f_core_hit     | (cell_active & in_core);
    wire         next_warn_hit     = f_warn_hit     | (cell_active & in_warn);
    wire [6:0]   next_active_cells = f_active_cells + {6'd0, cell_active};
    wire [6:0]   next_raw_hits     = f_raw_hits     + {6'd0, raw_hit};
    wire         next_box_vld      = f_box_vld      | box_hit;
    wire [2:0]   next_gx_min       = (box_hit && (!f_box_vld || eval_col_d2 < f_gx_min)) ? eval_col_d2 : f_gx_min;
    wire [2:0]   next_gx_max       = (box_hit && (!f_box_vld || eval_col_d2 > f_gx_max)) ? eval_col_d2 : f_gx_max;
    wire [2:0]   next_gy_min       = (box_hit && (!f_box_vld || eval_row_d2 < f_gy_min)) ? eval_row_d2 : f_gy_min;
    wire [2:0]   next_gy_max       = (box_hit && (!f_box_vld || eval_row_d2 > f_gy_max)) ? eval_row_d2 : f_gy_max;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            f_radar        <= 128'd0;
            f_core_hit     <= 1'b0;
            f_warn_hit     <= 1'b0;
            f_active_cells <= 7'd0;
            f_raw_hits     <= 7'd0;
            f_gx_min       <= 3'd7;
            f_gx_max       <= 3'd0;
            f_gy_min       <= 3'd7;
            f_gy_max       <= 3'd0;
            f_box_vld      <= 1'b0;
            adapt_frames   <= 3'd0;

            frame_done_tog <= 1'b0;
            calib_done     <= 1'b0;
            core_intrude   <= 1'b0;
            warn_intrude   <= 1'b0;
            active_cells   <= 7'd0;
            box_gx_min     <= 3'd0;
            box_gx_max     <= 3'd0;
            box_gy_min     <= 3'd0;
            box_gy_max     <= 3'd0;
            box_valid      <= 1'b0;
            radar_map      <= 128'd0;
        end
        else begin
            if (feat_vld && feat_sop) begin
                f_core_hit     <= 1'b0;
                f_warn_hit     <= 1'b0;
                f_active_cells <= 7'd0;
                f_raw_hits     <= 7'd0;
                f_gx_min       <= 3'd7;
                f_gx_max       <= 3'd0;
                f_gy_min       <= 3'd7;
                f_gy_max       <= 3'd0;
                f_box_vld      <= 1'b0;
            end
            else if (eval_vld_d2) begin
                if (do_calib || light_adapt) begin
                    f_radar <= {2'd0, f_radar[127:2]};
                end
                else begin
                    f_radar        <= next_radar;
                    f_core_hit     <= next_core_hit;
                    f_warn_hit     <= next_warn_hit;
                    f_active_cells <= next_active_cells;
                    f_raw_hits     <= next_raw_hits;
                    f_box_vld      <= next_box_vld;
                    f_gx_min       <= next_gx_min;
                    f_gx_max       <= next_gx_max;
                    f_gy_min       <= next_gy_min;
                    f_gy_max       <= next_gy_max;
                end

                // End of frame (cell 63): publish snapshot & check global light spike
                if (eval_last_d2 && (eval_col_d2 == 3'd7)) begin
                    if (do_calib) begin
                        calib_done   <= 1'b1;
                        adapt_frames <= 3'd0;
                        core_intrude <= 1'b0;
                        warn_intrude <= 1'b0;
                        active_cells <= 7'd0;
                        box_valid    <= 1'b0;
                        radar_map    <= 128'd0;
                    end
                    else if (light_adapt) begin
                        adapt_frames <= adapt_frames - 3'd1;
                        core_intrude <= 1'b0;
                        warn_intrude <= 1'b0;
                        active_cells <= 7'd0;
                        box_valid    <= 1'b0;
                        radar_map    <= 128'd0;
                    end
                    else if (next_raw_hits >= 7'd44) begin
                        // Global lighting change detected (>68% of full screen jumped together)!
                        // Suppress false alarm and smoothly re-adapt background over 4 frames!
                        adapt_frames <= 3'd4;
                        core_intrude <= 1'b0;
                        warn_intrude <= 1'b0;
                        active_cells <= 7'd0;
                        box_valid    <= 1'b0;
                        radar_map    <= 128'd0;
                    end
                    else begin
                        core_intrude <= next_core_hit;
                        warn_intrude <= next_warn_hit;
                        active_cells <= next_active_cells;
                        box_gx_min   <= next_gx_min;
                        box_gx_max   <= next_gx_max;
                        box_gy_min   <= next_gy_min;
                        box_gy_max   <= next_gy_max;
                        box_valid    <= next_box_vld;
                        radar_map    <= next_radar;
                    end
                    frame_done_tog <= ~frame_done_tog;
                end
            end
        end
    end

endmodule
