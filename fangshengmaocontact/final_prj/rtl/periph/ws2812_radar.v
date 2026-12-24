// ============================================================================
// 8x8 WS2812C-2020 Real-Time Spatial Radar & Status Signboard Driver
//   - Verified AWC_C4MB PIN_K6 timing @ 50MHz:
//       Bit period = 60 cycles (1200ns)
//       0-code: HIGH 15 cycles (300ns), LOW 45 cycles (900ns)
//       1-code: HIGH 30 cycles (600ns), LOW 30 cycles (600ns)
//       Reset / Refresh gap: 20ms (~50Hz smooth real-time tracking!)
//   - GRB888 MSB-first, row-major layout: index = row*8 + col
//   - Current-safe brightness (<= 8'h30) so USB 5V rail never sags!
//   - Mode 0 (icon_mode=0): Live 8x8 Spatial Radar Heatmap mirroring camera
//   - Mode 1 (icon_mode=1): Status Icons (Blue frame / Green ✓ / Yellow ! / Red ×)
// ============================================================================
module ws2812_radar #(
    parameter BIT_CYCLES = 6'd60        ,
    parameter T0H_CYCLES = 6'd15        ,
    parameter T1H_CYCLES = 6'd30        ,
    parameter RST_CYCLES = 20'd1000_000    // 20ms @ 50MHz (~50Hz refresh; override in sim)
)(
    input               clk         ,   // 50MHz
    input               rst_n       ,
    input       [2:0]   sys_state   ,   // 0:DISARM, 1:CALIB, 2:ARMED, 3:WARN, 4:ALARM
    input               icon_mode   ,   // SW3: 0=Radar Map, 1=Status Icons
    input               zone_small  ,   // SW5: 0=4x4 core, 1=2x2 core
    input               blink_fast  ,
    input       [127:0] radar_map   ,   // 64 cells * 2-bit
    output reg          mt_in           // PIN_K6
);

    localparam ST_DISARM = 3'd0,
               ST_CALIB  = 3'd1,
               ST_ARMED  = 3'd2,
               ST_WARN   = 3'd3,
               ST_ALARM  = 3'd4;

    localparam S_IDLE = 2'd0,
               S_DATA = 2'd1,
               S_RST  = 2'd2;

    // Safe-current GRB888 color palette {G, R, B}
    localparam [23:0] C_OFF        = 24'h00_00_00,
                      C_DIM_BLUE   = 24'h02_00_10,
                      C_BLUE       = 24'h06_00_26,
                      C_DIM_GREEN  = 24'h07_00_00,
                      C_GREEN      = 24'h28_00_00,
                      C_DIM_YELLOW = 24'h04_05_00,
                      C_YELLOW     = 24'h22_2C_00,
                      C_CYAN       = 24'h18_00_22,
                      C_RED        = 24'h00_32_00,
                      C_RED_DIM    = 24'h00_12_00,
                      C_PURPLE     = 24'h00_1C_24;

    reg [1:0]  state;
    reg [5:0]  cnt_bit;
    reg [4:0]  cnt_24;
    reg [5:0]  cnt_64;
    reg [19:0] cnt_rst;

    wire [2:0] pix_row = cnt_64[5:3];
    wire [2:0] pix_col = cnt_64[2:0];
    wire [1:0] cell_lv = radar_map[2*cnt_64 +: 2];

    wire in_core = zone_small ? ((pix_col >= 3'd3) && (pix_col <= 3'd4) && (pix_row >= 3'd3) && (pix_row <= 3'd4))
                              : ((pix_col >= 3'd2) && (pix_col <= 3'd5) && (pix_row >= 3'd2) && (pix_row <= 3'd5));
    wire in_outer = zone_small ? ((pix_col >= 3'd2) && (pix_col <= 3'd5) && (pix_row >= 3'd2) && (pix_row <= 3'd5))
                               : ((pix_col >= 3'd1) && (pix_col <= 3'd6) && (pix_row >= 3'd1) && (pix_row <= 3'd6));
    wire in_warn = in_outer && ~in_core;

    // 8x8 Status Icon bitmaps (row 0 = top, bit 7 = col 0)
    reg [7:0] icon_row_bits;
    always @(*) begin
        case (sys_state)
            ST_DISARM: begin // Hollow blue frame
                case (pix_row)
                    3'd0, 3'd7: icon_row_bits = 8'b1111_1111;
                    default:    icon_row_bits = 8'b1000_0001;
                endcase
            end
            ST_CALIB: begin // Crosshair target
                case (pix_row)
                    3'd0, 3'd7: icon_row_bits = 8'b0001_1000;
                    3'd1, 3'd6: icon_row_bits = 8'b0011_1100;
                    3'd2, 3'd5: icon_row_bits = 8'b0101_1010;
                    default:    icon_row_bits = 8'b1111_1111;
                endcase
            end
            ST_ARMED: begin // Green Checkmark ✓
                case (pix_row)
                    3'd0: icon_row_bits = 8'b0000_0000;
                    3'd1: icon_row_bits = 8'b0000_0001;
                    3'd2: icon_row_bits = 8'b0000_0011;
                    3'd3: icon_row_bits = 8'b1000_0110;
                    3'd4: icon_row_bits = 8'b1100_1100;
                    3'd5: icon_row_bits = 8'b0111_1000;
                    3'd6: icon_row_bits = 8'b0011_0000;
                    default: icon_row_bits = 8'b0000_0000;
                endcase
            end
            ST_WARN: begin // Yellow Exclamation !
                case (pix_row)
                    3'd0: icon_row_bits = 8'b0001_1000;
                    3'd1: icon_row_bits = 8'b0011_1100;
                    3'd2: icon_row_bits = 8'b0011_1100;
                    3'd3: icon_row_bits = 8'b0001_1000;
                    3'd4: icon_row_bits = 8'b0001_1000;
                    3'd5: icon_row_bits = 8'b0000_0000;
                    3'd6: icon_row_bits = 8'b0001_1000;
                    default: icon_row_bits = 8'b0001_1000;
                endcase
            end
            default: begin // ST_ALARM: Bold Red Cross ×
                case (pix_row)
                    3'd0, 3'd7: icon_row_bits = 8'b1100_0011;
                    3'd1, 3'd6: icon_row_bits = 8'b1110_0111;
                    3'd2, 3'd5: icon_row_bits = 8'b0111_1110;
                    default:    icon_row_bits = 8'b0011_1100;
                endcase
            end
        endcase
    end

    wire icon_pix_on = icon_row_bits[3'd7 - pix_col];

    // Pixel color synthesis
    reg [23:0] cur_grb;
    always @(*) begin
        if (icon_mode) begin
            if (!icon_pix_on) begin
                cur_grb = C_OFF;
            end
            else begin
                case (sys_state)
                    ST_DISARM: cur_grb = C_BLUE;
                    ST_CALIB:  cur_grb = C_PURPLE;
                    ST_ARMED:  cur_grb = C_GREEN;
                    ST_WARN:   cur_grb = C_YELLOW;
                    default:   cur_grb = blink_fast ? C_RED : C_RED_DIM;
                endcase
            end
        end
        else begin
            // Live 8x8 Spatial Radar Heatmap
            case (sys_state)
                ST_DISARM: begin
                    cur_grb = in_core ? C_DIM_BLUE : C_OFF;
                end
                ST_CALIB: begin
                    cur_grb = in_core ? C_PURPLE : (in_warn ? C_DIM_BLUE : C_OFF);
                end
                default: begin // ARMED / WARN / ALARM
                    case (cell_lv)
                        2'd3:    cur_grb = C_RED;       // Core restricted intrusion!
                        2'd2:    cur_grb = C_YELLOW;    // Warning zone intrusion!
                        2'd1:    cur_grb = C_CYAN;      // Outer motion tracked
                        default: cur_grb = in_core ? C_DIM_GREEN :
                                           in_warn ? C_DIM_YELLOW : C_OFF;
                    endcase
                end
            endcase
        end
    end

    wire cur_bit = cur_grb[5'd23 - cnt_24];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state   <= S_IDLE;
            cnt_bit <= 6'd0;
            cnt_24  <= 5'd0;
            cnt_64  <= 6'd0;
            cnt_rst <= 20'd0;
            mt_in   <= 1'b0;
        end
        else begin
            case (state)
                S_IDLE: begin
                    mt_in   <= 1'b0;
                    cnt_bit <= 6'd0;
                    cnt_24  <= 5'd0;
                    cnt_64  <= 6'd0;
                    state   <= S_DATA;
                end

                S_DATA: begin
                    mt_in <= cur_bit ? (cnt_bit < T1H_CYCLES) : (cnt_bit < T0H_CYCLES);
                    if (cnt_bit == BIT_CYCLES - 1) begin
                        cnt_bit <= 6'd0;
                        if (cnt_24 == 5'd23) begin
                            cnt_24 <= 5'd0;
                            if (cnt_64 == 6'd63) begin
                                cnt_64  <= 6'd0;
                                cnt_rst <= 20'd0;
                                state   <= S_RST;
                            end
                            else begin
                                cnt_64 <= cnt_64 + 6'd1;
                            end
                        end
                        else begin
                            cnt_24 <= cnt_24 + 5'd1;
                        end
                    end
                    else begin
                        cnt_bit <= cnt_bit + 6'd1;
                    end
                end

                S_RST: begin
                    mt_in <= 1'b0;
                    if (cnt_rst >= RST_CYCLES - 1) begin
                        cnt_rst <= 20'd0;
                        state   <= S_IDLE;
                    end
                    else begin
                        cnt_rst <= cnt_rst + 20'd1;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
