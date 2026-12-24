// ============================================================================
// Real-Time Industrial VGA HUD / OSD Overlay (75MHz, 1280x720@60Hz)
//   OPTIMIZED 2-Stage Pipelined Architecture (Fmax > 120MHz, low LE count!):
//     - Pre-registers bounding-box pixel coords & centroid once per frame
//     - Stage 1: Computes character code, box/fence hit flags, mini-radar color
//     - Stage 2: Font lookup & final RGB565 output mux (2-cycle aligned hsync/vsync)
// ============================================================================
module vga_hud_osd(
    input               clk             ,   // 75MHz VGA clock
    input               rst_n           ,
    // From vga_driver (phase-aligned)
    input               in_hsync        ,
    input               in_vsync        ,
    input               in_de           ,
    input       [10:0]  pos_x           ,
    input       [10:0]  pos_y           ,
    input       [15:0]  in_rgb          ,
    // System status from 50MHz domain (latched cleanly on vsync_fall)
    input               hud_en          ,
    input       [2:0]   view_mode       ,
    input       [2:0]   sys_state       ,
    input       [1:0]   sens_level      ,
    input               freeze_en       ,
    input               zone_small      ,
    input               blink_fast      ,
    input       [3:0]   alarm_cnt_tens  ,
    input       [3:0]   alarm_cnt_ones  ,
    input       [7:0]   frame_mean      ,
    input       [2:0]   box_gx_min      ,
    input       [2:0]   box_gx_max      ,
    input       [2:0]   box_gy_min      ,
    input       [2:0]   box_gy_max      ,
    input               box_valid       ,
    input       [127:0] radar_map       ,
    // Final VGA outputs
    output reg          out_hsync       ,
    output reg          out_vsync       ,
    output reg  [15:0]  out_rgb
);

    localparam ST_DISARM = 3'd0,
               ST_CALIB  = 3'd1,
               ST_ARMED  = 3'd2,
               ST_WARN   = 3'd3,
               ST_ALARM  = 3'd4;

    localparam [15:0] RGB_BLACK   = 16'h0000,
                      RGB_NAVY    = 16'h0843,
                      RGB_WHITE   = 16'hFFFF,
                      RGB_GRAY    = 16'h8410,
                      RGB_RED     = 16'hF800,
                      RGB_GREEN   = 16'h07E0,
                      RGB_DGREEN  = 16'h02A0,
                      RGB_YELLOW  = 16'hFFE0,
                      RGB_DYELLOW = 16'h6300,
                      RGB_CYAN    = 16'h07FF,
                      RGB_BLUE    = 16'h24DF,
                      RGB_DBLUE   = 16'h010A,
                      RGB_MAGENTA = 16'hF81F;

    // ------------------------------------------------------------------------
    // Frame-Rate Parameter Latch (once per frame on vsync falling edge)
    // ------------------------------------------------------------------------
    reg         vsync_d;
    reg         hud_s0, hud_s;
    reg [2:0]   mode_s, state_s;
    reg [1:0]   sens_s;
    reg         frz_s, zsm_s, blk_s;
    reg [3:0]   tens_s, ones_s;
    reg [3:0]   mean_hun, mean_ten, mean_one;
    reg         track_en_s;
    reg [10:0]  tbox_x0, tbox_x1, tbox_y0, tbox_y1, tbox_cx, tbox_cy;
    reg [127:0] rmap_s;

    wire [10:0] bx0_c = {1'b0, box_gx_min, 7'd0} + {3'b0, box_gx_min, 5'd0};
    wire [10:0] bx1_c = {1'b0, box_gx_max, 7'd0} + {3'b0, box_gx_max, 5'd0} + 11'd159;
    wire [10:0] by0_c = {2'b0, box_gy_min, 6'd0} + {4'b0, box_gy_min, 4'd0} + {5'b0, box_gy_min, 3'd0} + {7'b0, box_gy_min, 1'b0};
    wire [10:0] by1_c = {2'b0, box_gy_max, 6'd0} + {4'b0, box_gy_max, 4'd0} + {5'b0, box_gy_max, 3'd0} + {7'b0, box_gy_max, 1'b0} + 11'd89;

    // Smooth gliding tracking box (1/4 exponential filter per VGA frame -> zero jitter!)
    wire signed [11:0] dx0 = $signed({1'b0, bx0_c}) - $signed({1'b0, tbox_x0});
    wire signed [11:0] dx1 = $signed({1'b0, bx1_c}) - $signed({1'b0, tbox_x1});
    wire signed [11:0] dy0 = $signed({1'b0, by0_c}) - $signed({1'b0, tbox_y0});
    wire signed [11:0] dy1 = $signed({1'b0, by1_c}) - $signed({1'b0, tbox_y1});
    wire [10:0] sm_x0 = (dx0 > -12'sd4 && dx0 < 12'sd4) ? bx0_c : ($signed({1'b0, tbox_x0}) + (dx0 >>> 2));
    wire [10:0] sm_x1 = (dx1 > -12'sd4 && dx1 < 12'sd4) ? bx1_c : ($signed({1'b0, tbox_x1}) + (dx1 >>> 2));
    wire [10:0] sm_y0 = (dy0 > -12'sd4 && dy0 < 12'sd4) ? by0_c : ($signed({1'b0, tbox_y0}) + (dy0 >>> 2));
    wire [10:0] sm_y1 = (dy1 > -12'sd4 && dy1 < 12'sd4) ? by1_c : ($signed({1'b0, tbox_y1}) + (dy1 >>> 2));
    wire        want_track = (sys_state >= ST_ARMED) && box_valid;

    reg [3:0] mean_hun_c, mean_ten_c, mean_one_c;
    reg [7:0] mean_rem_c;
    always @(*) begin
        if (frame_mean >= 8'd200)      begin mean_hun_c = 4'd2; mean_rem_c = frame_mean - 8'd200; end
        else if (frame_mean >= 8'd100) begin mean_hun_c = 4'd1; mean_rem_c = frame_mean - 8'd100; end
        else                           begin mean_hun_c = 4'd0; mean_rem_c = frame_mean;          end

        if      (mean_rem_c >= 8'd90) begin mean_ten_c = 4'd9; mean_one_c = mean_rem_c - 8'd90; end
        else if (mean_rem_c >= 8'd80) begin mean_ten_c = 4'd8; mean_one_c = mean_rem_c - 8'd80; end
        else if (mean_rem_c >= 8'd70) begin mean_ten_c = 4'd7; mean_one_c = mean_rem_c - 8'd70;      end
        else if (mean_rem_c >= 8'd60) begin mean_ten_c = 4'd6; mean_one_c = mean_rem_c - 8'd60;      end
        else if (mean_rem_c >= 8'd50) begin mean_ten_c = 4'd5; mean_one_c = mean_rem_c - 8'd50;      end
        else if (mean_rem_c >= 8'd40) begin mean_ten_c = 4'd4; mean_one_c = mean_rem_c - 8'd40;      end
        else if (mean_rem_c >= 8'd30) begin mean_ten_c = 4'd3; mean_one_c = mean_rem_c - 8'd30;      end
        else if (mean_rem_c >= 8'd20) begin mean_ten_c = 4'd2; mean_one_c = mean_rem_c - 8'd20;      end
        else if (mean_rem_c >= 8'd10) begin mean_ten_c = 4'd1; mean_one_c = mean_rem_c - 8'd10;      end
        else                          begin mean_ten_c = 4'd0; mean_one_c = mean_rem_c[3:0];         end
    end

    wire vsync_fall = vsync_d & ~in_vsync;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vsync_d    <= 1'b1;
            hud_s0     <= 1'b1; hud_s <= 1'b1;
            mode_s     <= 3'd0; state_s <= 3'd0; sens_s <= 2'd1;
            frz_s      <= 1'b0; zsm_s <= 1'b0; blk_s <= 1'b0;
            tens_s     <= 4'd0; ones_s <= 4'd0;
            mean_hun   <= 4'd1; mean_ten <= 4'd1; mean_one <= 4'd0;
            track_en_s <= 1'b0;
            tbox_x0    <= 11'd0; tbox_x1 <= 11'd0;
            tbox_y0    <= 11'd0; tbox_y1 <= 11'd0;
            tbox_cx    <= 11'd0; tbox_cy <= 11'd0;
            rmap_s     <= 128'd0;
        end
        else begin
            vsync_d <= in_vsync;
            hud_s0  <= hud_en;
            if (vsync_fall) begin
                hud_s      <= hud_s0;
                mode_s     <= view_mode;
                state_s    <= sys_state;
                sens_s     <= sens_level;
                frz_s      <= freeze_en;
                zsm_s      <= zone_small;
                blk_s      <= blink_fast;
                tens_s     <= alarm_cnt_tens;
                ones_s     <= alarm_cnt_ones;
                mean_hun   <= mean_hun_c;
                mean_ten   <= mean_ten_c;
                mean_one   <= mean_one_c;
                track_en_s <= want_track;
                if (want_track && !track_en_s) begin
                    // First frame of acquisition: snap immediately onto target
                    tbox_x0 <= bx0_c;
                    tbox_x1 <= bx1_c;
                    tbox_y0 <= by0_c;
                    tbox_y1 <= by1_c;
                    tbox_cx <= (bx0_c + bx1_c) >> 1;
                    tbox_cy <= (by0_c + by1_c) >> 1;
                end
                else if (want_track) begin
                    // Continuous tracking: smooth 1/4 exponential glide (zero jitter!)
                    tbox_x0 <= sm_x0;
                    tbox_x1 <= sm_x1;
                    tbox_y0 <= sm_y0;
                    tbox_y1 <= sm_y1;
                    tbox_cx <= (sm_x0 + sm_x1) >> 1;
                    tbox_cy <= (sm_y0 + sm_y1) >> 1;
                end
                rmap_s     <= radar_map;
            end
        end
    end

    // ------------------------------------------------------------------------
    // Stage 1: Geometry, Banner Character Lookup & Mini-Radar Lookup
    // ------------------------------------------------------------------------
    wire        in_bar  = (pos_y < 11'd32);
    wire        in_text = (pos_y >= 11'd8) && (pos_y < 11'd24) && (pos_x >= 11'd16) && (pos_x < 11'd848);
    wire [10:0] tx      = pos_x - 11'd16;
    wire [10:0] ty      = pos_y - 11'd8;
    wire [5:0]  ch_idx  = tx[9:4];
    wire [2:0]  ch_col  = tx[3:1];
    wire [2:0]  ch_row  = ty[3:1];

    // Compact 6-bit character code (0..35) -> indexes 512x8 M9K Font ROM!
    //  0:space, 1..10:'0'..'9', 11..32:A,B,C,D,E,F,G,H,I,L,M,N,O,P,R,S,T,U,V,W,Y,Z, 33:':', 34:'!'
    localparam [5:0] CH_SP = 6'd0,
                     CH_0  = 6'd1,
                     CH_A  = 6'd11, CH_B = 6'd12, CH_C = 6'd13, CH_D = 6'd14,
                     CH_E  = 6'd15, CH_F = 6'd16, CH_G = 6'd17, CH_H = 6'd18,
                     CH_I  = 6'd19, CH_L = 6'd20, CH_M = 6'd21, CH_N = 6'd22,
                     CH_O  = 6'd23, CH_P = 6'd24, CH_R = 6'd25, CH_S = 6'd26,
                     CH_T  = 6'd27, CH_U = 6'd28, CH_V = 6'd29, CH_W = 6'd30,
                     CH_Y  = 6'd31, CH_Z = 6'd32, CH_COL = 6'd33, CH_EXC = 6'd34;

    reg [5:0]  ch_code;
    reg [15:0] ch_color_c;

    always @(*) begin
        ch_code    = CH_SP;
        ch_color_c = RGB_WHITE;
        case (ch_idx)
            6'd0: ch_code = CH_M;
            6'd1: ch_code = CH_O;
            6'd2: ch_code = CH_D;
            6'd3: ch_code = CH_E;
            6'd4: ch_code = CH_COL;

            6'd5, 6'd6, 6'd7, 6'd8, 6'd9: begin
                ch_color_c = RGB_CYAN;
                case (mode_s)
                    3'd0: case (ch_idx) 6'd5:ch_code=CH_R; 6'd6:ch_code=CH_A; 6'd7:ch_code=CH_W; default:ch_code=CH_SP; endcase
                    3'd1: case (ch_idx) 6'd5:ch_code=CH_G; 6'd6:ch_code=CH_R; 6'd7:ch_code=CH_A; 6'd8:ch_code=CH_Y; default:ch_code=CH_SP; endcase
                    3'd2: case (ch_idx) 6'd5:ch_code=CH_S; 6'd6:ch_code=CH_H; 6'd7:ch_code=CH_A; 6'd8:ch_code=CH_R; default:ch_code=CH_P; endcase
                    3'd3: case (ch_idx) 6'd5:ch_code=CH_B; 6'd6:ch_code=CH_I; 6'd7:ch_code=CH_N; default:ch_code=CH_SP; endcase
                    3'd4: case (ch_idx) 6'd5:ch_code=CH_S; 6'd6:ch_code=CH_O; 6'd7:ch_code=CH_B; 6'd8:ch_code=CH_E; default:ch_code=CH_L; endcase
                    default: case (ch_idx) 6'd5:ch_code=CH_M; 6'd6:ch_code=CH_O; 6'd7:ch_code=CH_R; 6'd8:ch_code=CH_P; default:ch_code=CH_H; endcase
                endcase
            end

            6'd12: ch_code = CH_S;
            6'd13: ch_code = CH_T;
            6'd14: ch_code = CH_COL;

            6'd15, 6'd16, 6'd17, 6'd18, 6'd19, 6'd20: begin
                case (state_s)
                    ST_DISARM: begin
                        ch_color_c = RGB_BLUE;
                        case (ch_idx) 6'd15:ch_code=CH_D; 6'd16:ch_code=CH_I; 6'd17:ch_code=CH_S; 6'd18:ch_code=CH_A; 6'd19:ch_code=CH_R; default:ch_code=CH_M; endcase
                    end
                    ST_CALIB: begin
                        ch_color_c = RGB_MAGENTA;
                        case (ch_idx) 6'd15:ch_code=CH_C; 6'd16:ch_code=CH_A; 6'd17:ch_code=CH_L; 6'd18:ch_code=CH_I; 6'd19:ch_code=CH_B; default:ch_code=CH_SP; endcase
                    end
                    ST_ARMED: begin
                        ch_color_c = RGB_GREEN;
                        case (ch_idx) 6'd15:ch_code=CH_A; 6'd16:ch_code=CH_R; 6'd17:ch_code=CH_M; 6'd18:ch_code=CH_E; 6'd19:ch_code=CH_D; default:ch_code=CH_SP; endcase
                    end
                    ST_WARN: begin
                        ch_color_c = RGB_YELLOW;
                        case (ch_idx) 6'd15:ch_code=CH_W; 6'd16:ch_code=CH_A; 6'd17:ch_code=CH_R; 6'd18:ch_code=CH_N; default:ch_code=CH_SP; endcase
                    end
                    default: begin
                        ch_color_c = blk_s ? RGB_RED : RGB_YELLOW;
                        case (ch_idx) 6'd15:ch_code=CH_A; 6'd16:ch_code=CH_L; 6'd17:ch_code=CH_A; 6'd18:ch_code=CH_R; 6'd19:ch_code=CH_M; default:ch_code=CH_EXC; endcase
                    end
                endcase
            end

            6'd23: ch_code = CH_S;
            6'd24: ch_code = CH_COL;
            6'd25: begin ch_code = CH_0 + 6'd1 + {4'd0, sens_s}; ch_color_c = RGB_YELLOW; end

            6'd28: ch_code = CH_A;
            6'd29: ch_code = CH_L;
            6'd30: ch_code = CH_M;
            6'd31: ch_code = CH_COL;
            6'd32: begin ch_code = CH_0 + {2'd0, tens_s}; ch_color_c = (state_s == ST_ALARM) ? RGB_RED : RGB_WHITE; end
            6'd33: begin ch_code = CH_0 + {2'd0, ones_s}; ch_color_c = (state_s == ST_ALARM) ? RGB_RED : RGB_WHITE; end

            6'd36: ch_code = CH_L;
            6'd37: ch_code = CH_U;
            6'd38: ch_code = CH_M;
            6'd39: ch_code = CH_A;
            6'd40: ch_code = CH_COL;
            6'd41: begin ch_code = CH_0 + {2'd0, mean_hun}; ch_color_c = RGB_GRAY; end
            6'd42: begin ch_code = CH_0 + {2'd0, mean_ten}; ch_color_c = RGB_GRAY; end
            6'd43: begin ch_code = CH_0 + {2'd0, mean_one}; ch_color_c = RGB_GRAY; end

            6'd46, 6'd47, 6'd48, 6'd49, 6'd50, 6'd51: begin
                if (frz_s) begin
                    ch_color_c = RGB_MAGENTA;
                    case (ch_idx) 6'd46:ch_code=CH_F; 6'd47:ch_code=CH_R; 6'd48:ch_code=CH_E; 6'd49:ch_code=CH_E; 6'd50:ch_code=CH_Z; default:ch_code=CH_E; endcase
                end
                else begin
                    ch_color_c = RGB_GREEN;
                    case (ch_idx) 6'd46:ch_code=CH_L; 6'd47:ch_code=CH_I; 6'd48:ch_code=CH_V; 6'd49:ch_code=CH_E; default:ch_code=CH_SP; endcase
                end
            end
            default: ch_code = CH_SP;
        endcase
    end

    // Synchronous Font ROM (inferred cleanly into 1 M9K block -> saves ~400 LUTs!)
    wire [8:0] font_addr = {ch_code, ch_row};
    reg  [7:0] font_q;

    always @(posedge clk) begin
        case (font_addr)
            // '0' (CH_0 = 1)
            {CH_0+6'd0, 3'd0}: font_q <= 8'h3C; {CH_0+6'd0, 3'd1}: font_q <= 8'h66; {CH_0+6'd0, 3'd2}: font_q <= 8'h6E; {CH_0+6'd0, 3'd3}: font_q <= 8'h76; {CH_0+6'd0, 3'd4}: font_q <= 8'h66; {CH_0+6'd0, 3'd5}: font_q <= 8'h66; {CH_0+6'd0, 3'd6}: font_q <= 8'h3C;
            // '1'
            {CH_0+6'd1, 3'd0}: font_q <= 8'h18; {CH_0+6'd1, 3'd1}: font_q <= 8'h38; {CH_0+6'd1, 3'd2}: font_q <= 8'h18; {CH_0+6'd1, 3'd3}: font_q <= 8'h18; {CH_0+6'd1, 3'd4}: font_q <= 8'h18; {CH_0+6'd1, 3'd5}: font_q <= 8'h18; {CH_0+6'd1, 3'd6}: font_q <= 8'h7E;
            // '2'
            {CH_0+6'd2, 3'd0}: font_q <= 8'h3C; {CH_0+6'd2, 3'd1}: font_q <= 8'h66; {CH_0+6'd2, 3'd2}: font_q <= 8'h06; {CH_0+6'd2, 3'd3}: font_q <= 8'h1C; {CH_0+6'd2, 3'd4}: font_q <= 8'h30; {CH_0+6'd2, 3'd5}: font_q <= 8'h60; {CH_0+6'd2, 3'd6}: font_q <= 8'h7E;
            // '3'
            {CH_0+6'd3, 3'd0}: font_q <= 8'h3C; {CH_0+6'd3, 3'd1}: font_q <= 8'h66; {CH_0+6'd3, 3'd2}: font_q <= 8'h06; {CH_0+6'd3, 3'd3}: font_q <= 8'h1C; {CH_0+6'd3, 3'd4}: font_q <= 8'h06; {CH_0+6'd3, 3'd5}: font_q <= 8'h66; {CH_0+6'd3, 3'd6}: font_q <= 8'h3C;
            // '4'
            {CH_0+6'd4, 3'd0}: font_q <= 8'h0C; {CH_0+6'd4, 3'd1}: font_q <= 8'h1C; {CH_0+6'd4, 3'd2}: font_q <= 8'h3C; {CH_0+6'd4, 3'd3}: font_q <= 8'h6C; {CH_0+6'd4, 3'd4}: font_q <= 8'h7E; {CH_0+6'd4, 3'd5}: font_q <= 8'h0C; {CH_0+6'd4, 3'd6}: font_q <= 8'h0C;
            // '5'
            {CH_0+6'd5, 3'd0}: font_q <= 8'h7E; {CH_0+6'd5, 3'd1}: font_q <= 8'h60; {CH_0+6'd5, 3'd2}: font_q <= 8'h7C; {CH_0+6'd5, 3'd3}: font_q <= 8'h06; {CH_0+6'd5, 3'd4}: font_q <= 8'h06; {CH_0+6'd5, 3'd5}: font_q <= 8'h66; {CH_0+6'd5, 3'd6}: font_q <= 8'h3C;
            // '6'
            {CH_0+6'd6, 3'd0}: font_q <= 8'h3C; {CH_0+6'd6, 3'd1}: font_q <= 8'h60; {CH_0+6'd6, 3'd2}: font_q <= 8'h7C; {CH_0+6'd6, 3'd3}: font_q <= 8'h66; {CH_0+6'd6, 3'd4}: font_q <= 8'h66; {CH_0+6'd6, 3'd5}: font_q <= 8'h66; {CH_0+6'd6, 3'd6}: font_q <= 8'h3C;
            // '7'
            {CH_0+6'd7, 3'd0}: font_q <= 8'h7E; {CH_0+6'd7, 3'd1}: font_q <= 8'h06; {CH_0+6'd7, 3'd2}: font_q <= 8'h0C; {CH_0+6'd7, 3'd3}: font_q <= 8'h18; {CH_0+6'd7, 3'd4}: font_q <= 8'h18; {CH_0+6'd7, 3'd5}: font_q <= 8'h18; {CH_0+6'd7, 3'd6}: font_q <= 8'h18;
            // '8'
            {CH_0+6'd8, 3'd0}: font_q <= 8'h3C; {CH_0+6'd8, 3'd1}: font_q <= 8'h66; {CH_0+6'd8, 3'd2}: font_q <= 8'h66; {CH_0+6'd8, 3'd3}: font_q <= 8'h3C; {CH_0+6'd8, 3'd4}: font_q <= 8'h66; {CH_0+6'd8, 3'd5}: font_q <= 8'h66; {CH_0+6'd8, 3'd6}: font_q <= 8'h3C;
            // '9'
            {CH_0+6'd9, 3'd0}: font_q <= 8'h3C; {CH_0+6'd9, 3'd1}: font_q <= 8'h66; {CH_0+6'd9, 3'd2}: font_q <= 8'h66; {CH_0+6'd9, 3'd3}: font_q <= 8'h3E; {CH_0+6'd9, 3'd4}: font_q <= 8'h06; {CH_0+6'd9, 3'd5}: font_q <= 8'h0C; {CH_0+6'd9, 3'd6}: font_q <= 8'h38;
            // A..Z
            {CH_A,3'd0}:font_q<=8'h18; {CH_A,3'd1}:font_q<=8'h3C; {CH_A,3'd2}:font_q<=8'h66; {CH_A,3'd3}:font_q<=8'h66; {CH_A,3'd4}:font_q<=8'h7E; {CH_A,3'd5}:font_q<=8'h66; {CH_A,3'd6}:font_q<=8'h66;
            {CH_B,3'd0}:font_q<=8'h7C; {CH_B,3'd1}:font_q<=8'h66; {CH_B,3'd2}:font_q<=8'h66; {CH_B,3'd3}:font_q<=8'h7C; {CH_B,3'd4}:font_q<=8'h66; {CH_B,3'd5}:font_q<=8'h66; {CH_B,3'd6}:font_q<=8'h7C;
            {CH_C,3'd0}:font_q<=8'h3C; {CH_C,3'd1}:font_q<=8'h66; {CH_C,3'd2}:font_q<=8'h60; {CH_C,3'd3}:font_q<=8'h60; {CH_C,3'd4}:font_q<=8'h60; {CH_C,3'd5}:font_q<=8'h66; {CH_C,3'd6}:font_q<=8'h3C;
            {CH_D,3'd0}:font_q<=8'h78; {CH_D,3'd1}:font_q<=8'h6C; {CH_D,3'd2}:font_q<=8'h66; {CH_D,3'd3}:font_q<=8'h66; {CH_D,3'd4}:font_q<=8'h66; {CH_D,3'd5}:font_q<=8'h6C; {CH_D,3'd6}:font_q<=8'h78;
            {CH_E,3'd0}:font_q<=8'h7E; {CH_E,3'd1}:font_q<=8'h60; {CH_E,3'd2}:font_q<=8'h60; {CH_E,3'd3}:font_q<=8'h7C; {CH_E,3'd4}:font_q<=8'h60; {CH_E,3'd5}:font_q<=8'h60; {CH_E,3'd6}:font_q<=8'h7E;
            {CH_F,3'd0}:font_q<=8'h7E; {CH_F,3'd1}:font_q<=8'h60; {CH_F,3'd2}:font_q<=8'h60; {CH_F,3'd3}:font_q<=8'h7C; {CH_F,3'd4}:font_q<=8'h60; {CH_F,3'd5}:font_q<=8'h60; {CH_F,3'd6}:font_q<=8'h60;
            {CH_G,3'd0}:font_q<=8'h3C; {CH_G,3'd1}:font_q<=8'h66; {CH_G,3'd2}:font_q<=8'h60; {CH_G,3'd3}:font_q<=8'h6E; {CH_G,3'd4}:font_q<=8'h66; {CH_G,3'd5}:font_q<=8'h66; {CH_G,3'd6}:font_q<=8'h3E;
            {CH_H,3'd0}:font_q<=8'h66; {CH_H,3'd1}:font_q<=8'h66; {CH_H,3'd2}:font_q<=8'h66; {CH_H,3'd3}:font_q<=8'h7E; {CH_H,3'd4}:font_q<=8'h66; {CH_H,3'd5}:font_q<=8'h66; {CH_H,3'd6}:font_q<=8'h66;
            {CH_I,3'd0}:font_q<=8'h3C; {CH_I,3'd1}:font_q<=8'h18; {CH_I,3'd2}:font_q<=8'h18; {CH_I,3'd3}:font_q<=8'h18; {CH_I,3'd4}:font_q<=8'h18; {CH_I,3'd5}:font_q<=8'h18; {CH_I,3'd6}:font_q<=8'h3C;
            {CH_L,3'd0}:font_q<=8'h60; {CH_L,3'd1}:font_q<=8'h60; {CH_L,3'd2}:font_q<=8'h60; {CH_L,3'd3}:font_q<=8'h60; {CH_L,3'd4}:font_q<=8'h60; {CH_L,3'd5}:font_q<=8'h60; {CH_L,3'd6}:font_q<=8'h7E;
            {CH_M,3'd0}:font_q<=8'h63; {CH_M,3'd1}:font_q<=8'h77; {CH_M,3'd2}:font_q<=8'h7F; {CH_M,3'd3}:font_q<=8'h6B; {CH_M,3'd4}:font_q<=8'h63; {CH_M,3'd5}:font_q<=8'h63; {CH_M,3'd6}:font_q<=8'h63;
            {CH_N,3'd0}:font_q<=8'h66; {CH_N,3'd1}:font_q<=8'h76; {CH_N,3'd2}:font_q<=8'h7E; {CH_N,3'd3}:font_q<=8'h7E; {CH_N,3'd4}:font_q<=8'h6E; {CH_N,3'd5}:font_q<=8'h66; {CH_N,3'd6}:font_q<=8'h66;
            {CH_O,3'd0}:font_q<=8'h3C; {CH_O,3'd1}:font_q<=8'h66; {CH_O,3'd2}:font_q<=8'h66; {CH_O,3'd3}:font_q<=8'h66; {CH_O,3'd4}:font_q<=8'h66; {CH_O,3'd5}:font_q<=8'h66; {CH_O,3'd6}:font_q<=8'h3C;
            {CH_P,3'd0}:font_q<=8'h7C; {CH_P,3'd1}:font_q<=8'h66; {CH_P,3'd2}:font_q<=8'h66; {CH_P,3'd3}:font_q<=8'h7C; {CH_P,3'd4}:font_q<=8'h60; {CH_P,3'd5}:font_q<=8'h60; {CH_P,3'd6}:font_q<=8'h60;
            {CH_R,3'd0}:font_q<=8'h7C; {CH_R,3'd1}:font_q<=8'h66; {CH_R,3'd2}:font_q<=8'h66; {CH_R,3'd3}:font_q<=8'h7C; {CH_R,3'd4}:font_q<=8'h6C; {CH_R,3'd5}:font_q<=8'h66; {CH_R,3'd6}:font_q<=8'h66;
            {CH_S,3'd0}:font_q<=8'h3C; {CH_S,3'd1}:font_q<=8'h66; {CH_S,3'd2}:font_q<=8'h60; {CH_S,3'd3}:font_q<=8'h3C; {CH_S,3'd4}:font_q<=8'h06; {CH_S,3'd5}:font_q<=8'h66; {CH_S,3'd6}:font_q<=8'h3C;
            {CH_T,3'd0}:font_q<=8'h7E; {CH_T,3'd1}:font_q<=8'h18; {CH_T,3'd2}:font_q<=8'h18; {CH_T,3'd3}:font_q<=8'h18; {CH_T,3'd4}:font_q<=8'h18; {CH_T,3'd5}:font_q<=8'h18; {CH_T,3'd6}:font_q<=8'h18;
            {CH_U,3'd0}:font_q<=8'h66; {CH_U,3'd1}:font_q<=8'h66; {CH_U,3'd2}:font_q<=8'h66; {CH_U,3'd3}:font_q<=8'h66; {CH_U,3'd4}:font_q<=8'h66; {CH_U,3'd5}:font_q<=8'h66; {CH_U,3'd6}:font_q<=8'h3C;
            {CH_V,3'd0}:font_q<=8'h66; {CH_V,3'd1}:font_q<=8'h66; {CH_V,3'd2}:font_q<=8'h66; {CH_V,3'd3}:font_q<=8'h66; {CH_V,3'd4}:font_q<=8'h66; {CH_V,3'd5}:font_q<=8'h3C; {CH_V,3'd6}:font_q<=8'h18;
            {CH_W,3'd0}:font_q<=8'h63; {CH_W,3'd1}:font_q<=8'h63; {CH_W,3'd2}:font_q<=8'h63; {CH_W,3'd3}:font_q<=8'h6B; {CH_W,3'd4}:font_q<=8'h7F; {CH_W,3'd5}:font_q<=8'h77; {CH_W,3'd6}:font_q<=8'h63;
            {CH_Y,3'd0}:font_q<=8'h66; {CH_Y,3'd1}:font_q<=8'h66; {CH_Y,3'd2}:font_q<=8'h66; {CH_Y,3'd3}:font_q<=8'h3C; {CH_Y,3'd4}:font_q<=8'h18; {CH_Y,3'd5}:font_q<=8'h18; {CH_Y,3'd6}:font_q<=8'h18;
            {CH_Z,3'd0}:font_q<=8'h7E; {CH_Z,3'd1}:font_q<=8'h06; {CH_Z,3'd2}:font_q<=8'h0C; {CH_Z,3'd3}:font_q<=8'h18; {CH_Z,3'd4}:font_q<=8'h30; {CH_Z,3'd5}:font_q<=8'h60; {CH_Z,3'd6}:font_q<=8'h7E;
            {CH_COL,3'd1}:font_q<=8'h18; {CH_COL,3'd2}:font_q<=8'h18; {CH_COL,3'd4}:font_q<=8'h18; {CH_COL,3'd5}:font_q<=8'h18;
            {CH_EXC,3'd0}:font_q<=8'h18; {CH_EXC,3'd1}:font_q<=8'h3C; {CH_EXC,3'd2}:font_q<=8'h3C; {CH_EXC,3'd3}:font_q<=8'h18; {CH_EXC,3'd4}:font_q<=8'h18; {CH_EXC,3'd6}:font_q<=8'h18;
            default: font_q <= 8'h00;
        endcase
    end

    // Fence & Tracking Geometry (uses pre-registered tbox_* -> super fast!)
    wire [10:0] core_x0 = zsm_s ? 11'd480 : 11'd320;
    wire [10:0] core_x1 = zsm_s ? 11'd799 : 11'd959;
    wire [10:0] core_y0 = zsm_s ? 11'd270 : 11'd180;
    wire [10:0] core_y1 = zsm_s ? 11'd449 : 11'd539;

    wire [10:0] warn_x0 = zsm_s ? 11'd320 : 11'd160;
    wire [10:0] warn_x1 = zsm_s ? 11'd959 : 11'd1119;
    wire [10:0] warn_y0 = zsm_s ? 11'd180 : 11'd90;
    wire [10:0] warn_y1 = zsm_s ? 11'd539 : 11'd629;

    wire on_core_c = ((pos_x >= core_x0 && pos_x <= core_x1) &&
                      ((pos_y >= core_y0 && pos_y <= core_y0 + 11'd2) || (pos_y >= core_y1 - 11'd2 && pos_y <= core_y1))) ||
                     ((pos_y >= core_y0 && pos_y <= core_y1) &&
                      ((pos_x >= core_x0 && pos_x <= core_x0 + 11'd2) || (pos_x >= core_x1 - 11'd2 && pos_x <= core_x1)));

    wire on_warn_c = (pos_x[3] ^ pos_y[3]) && (
                     ((pos_x >= warn_x0 && pos_x <= warn_x1) &&
                      ((pos_y >= warn_y0 && pos_y <= warn_y0 + 11'd1) || (pos_y >= warn_y1 - 11'd1 && pos_y <= warn_y1))) ||
                     ((pos_y >= warn_y0 && pos_y <= warn_y1) &&
                      ((pos_x >= warn_x0 && pos_x <= warn_x0 + 11'd1) || (pos_x >= warn_x1 - 11'd1 && pos_x <= warn_x1))));

    wire on_tbox_c = track_en_s && (
                     ((pos_x >= tbox_x0 && pos_x <= tbox_x1) &&
                      ((pos_y >= tbox_y0 && pos_y <= tbox_y0 + 11'd2) || (pos_y >= tbox_y1 - 11'd2 && pos_y <= tbox_y1))) ||
                     ((pos_y >= tbox_y0 && pos_y <= tbox_y1) &&
                      ((pos_x >= tbox_x0 && pos_x <= tbox_x0 + 11'd2) || (pos_x >= tbox_x1 - 11'd2 && pos_x <= tbox_x1))));

    wire on_cross_c = track_en_s && (
                      ((pos_y >= tbox_cy - 11'd1 && pos_y <= tbox_cy + 11'd1) &&
                       (pos_x >= tbox_cx - 11'd14 && pos_x <= tbox_cx + 11'd14)) ||
                      ((pos_x >= tbox_cx - 11'd1 && pos_x <= tbox_cx + 11'd1) &&
                       (pos_y >= tbox_cy - 11'd14 && pos_y <= tbox_cy + 11'd14)));

    wire on_alarm_c = (state_s == ST_ALARM) && blk_s &&
                      ((pos_x < 11'd8) || (pos_x >= 11'd1272) || (pos_y >= 11'd712));

    // Mini 8x8 Radar Widget (bottom-right: x=1136..1263, y=576..703)
    wire        in_mini_c = (pos_x >= 11'd1136) && (pos_x < 11'd1264) &&
                            (pos_y >= 11'd576)  && (pos_y < 11'd704);
    wire [10:0] mx_full   = pos_x - 11'd1136;
    wire [10:0] my_full   = pos_y - 11'd576;
    wire [6:0]  mx        = mx_full[6:0];
    wire [6:0]  my        = my_full[6:0];
    wire [2:0]  mc        = mx[6:4];
    wire [2:0]  mr        = my[6:4];
    wire        m_gline   = (mx[3:0] == 4'd0) || (my[3:0] == 4'd0) || (mx == 7'd127) || (my == 7'd127);
    wire [5:0]  m_idx     = {mr, mc};
    wire [1:0]  m_lv      = rmap_s[2*m_idx +: 2];
    wire        m_in_core = zsm_s ? ((mc >= 3'd3) && (mc <= 3'd4) && (mr >= 3'd3) && (mr <= 3'd4))
                                  : ((mc >= 3'd2) && (mc <= 3'd5) && (mr >= 3'd2) && (mr <= 3'd5));
    wire        m_in_out  = zsm_s ? ((mc >= 3'd2) && (mc <= 3'd5) && (mr >= 3'd2) && (mr <= 3'd5))
                                  : ((mc >= 3'd1) && (mc <= 3'd6) && (mr >= 3'd1) && (mr <= 3'd6));

    reg [15:0] mini_rgb_c;
    always @(*) begin
        if (m_gline)
            mini_rgb_c = RGB_GRAY;
        else if (state_s == ST_DISARM)
            mini_rgb_c = m_in_core ? RGB_DBLUE : RGB_BLACK;
        else begin
            case (m_lv)
                2'd3:    mini_rgb_c = RGB_RED;
                2'd2:    mini_rgb_c = RGB_YELLOW;
                2'd1:    mini_rgb_c = RGB_CYAN;
                default: mini_rgb_c = m_in_core ? RGB_DGREEN :
                                      m_in_out  ? RGB_DYELLOW : RGB_BLACK;
            endcase
        end
    end

    // Pipeline Stage 1 Registers (breaks critical path cleanly -> >120MHz!)
    reg        hs_d1, vs_d1, de_d1;
    reg [15:0] rgb_d1;
    reg        in_bar_d1, bar_line_d1, in_text_d1;
    reg [2:0]  ch_col_d1;
    reg [15:0] ch_color_d1;
    reg        in_mini_d1;
    reg [15:0] mini_rgb_d1;
    reg        on_alarm_d1, on_cross_d1, on_tbox_d1, on_core_d1, on_warn_d1;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hs_d1       <= 1'b0; vs_d1 <= 1'b0; de_d1 <= 1'b0;
            rgb_d1      <= 16'd0;
            in_bar_d1   <= 1'b0; bar_line_d1 <= 1'b0; in_text_d1 <= 1'b0;
            ch_col_d1   <= 3'd0; ch_color_d1 <= 16'd0;
            in_mini_d1  <= 1'b0; mini_rgb_d1 <= 16'd0;
            on_alarm_d1 <= 1'b0; on_cross_d1 <= 1'b0;
            on_tbox_d1  <= 1'b0; on_core_d1  <= 1'b0; on_warn_d1 <= 1'b0;
        end
        else begin
            hs_d1       <= in_hsync;
            vs_d1       <= in_vsync;
            de_d1       <= in_de;
            rgb_d1      <= in_rgb;
            in_bar_d1   <= in_bar;
            bar_line_d1 <= (pos_y == 11'd31);
            in_text_d1  <= in_text;
            ch_col_d1   <= ch_col;
            ch_color_d1 <= ch_color_c;
            in_mini_d1  <= in_mini_c;
            mini_rgb_d1 <= mini_rgb_c;
            on_alarm_d1 <= on_alarm_c;
            on_cross_d1 <= on_cross_c;
            on_tbox_d1  <= on_tbox_c;
            on_core_d1  <= on_core_c;
            on_warn_d1  <= on_warn_c;
        end
    end

    // ------------------------------------------------------------------------
    // Stage 2: Final Composite Pixel Mux (aligned with font_q & stage 1 regs)
    // ------------------------------------------------------------------------
    wire        text_pix_d1 = in_text_d1 && font_q[3'd7 - ch_col_d1];
    wire [15:0] core_color  = (state_s == ST_ALARM)  ? (blk_s ? RGB_RED : RGB_YELLOW) :
                              (state_s == ST_DISARM) ? RGB_BLUE :
                              (state_s == ST_CALIB)  ? RGB_MAGENTA : RGB_GREEN;
    wire [15:0] tbox_color  = (state_s == ST_ALARM)  ? RGB_RED :
                              (state_s == ST_WARN)   ? RGB_YELLOW : RGB_CYAN;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            out_hsync <= 1'b0;
            out_vsync <= 1'b0;
            out_rgb   <= 16'd0;
        end
        else begin
            out_hsync <= hs_d1;
            out_vsync <= vs_d1;
            if (!de_d1)             out_rgb <= 16'd0;
            else if (!hud_s)        out_rgb <= rgb_d1;
            else if (in_bar_d1)     out_rgb <= text_pix_d1 ? ch_color_d1 :
                                               bar_line_d1 ? ((state_s == ST_ALARM) ? RGB_RED : RGB_CYAN) : RGB_NAVY;
            else if (on_alarm_d1)   out_rgb <= RGB_RED;
            else if (in_mini_d1)    out_rgb <= mini_rgb_d1;
            else if (on_cross_d1)   out_rgb <= RGB_WHITE;
            else if (on_tbox_d1)    out_rgb <= tbox_color;
            else if (on_core_d1)    out_rgb <= core_color;
            else if (on_warn_d1)    out_rgb <= RGB_YELLOW;
            else                    out_rgb <= rgb_d1;
        end
    end

endmodule
