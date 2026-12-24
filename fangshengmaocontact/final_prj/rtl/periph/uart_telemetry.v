// ============================================================================
// Lightweight UART Telemetry Transmitter (115200 8N1 @ 50MHz, PIN_G1)
//   Streams real-time system status & 8x8 spatial radar over onboard CP2102
//   Type-C USB-UART cable at ~5Hz (zero extra wiring for PC Python Dashboard!)
//   Frame format (64 bytes ASCII):
//     $SVG,M<0-5>,S<0-4>,L<1-4>,F<0-1>,C<00-99>,B<00-FF>,G<32-hex-chars>\r\n
//   where G<32-hex> packs 64 cells * 2-bit (nibble i = {cell[2i+1], cell[2i]})
// ============================================================================
module uart_telemetry #(
    parameter BAUD_DIV    = 16'd434        , // 50MHz / 115200 = 434.03
    parameter SEND_PERIOD = 24'd10_000_000   // 200ms (5Hz) @ 50MHz (override in sim)
)(
    input               clk             ,
    input               rst_n           ,
    input       [2:0]   view_mode       ,
    input       [2:0]   sys_state       ,
    input       [1:0]   sens_level      ,
    input               freeze_en       ,
    input       [3:0]   alarm_cnt_tens  ,
    input       [3:0]   alarm_cnt_ones  ,
    input       [7:0]   frame_mean      ,
    input       [127:0] radar_map       ,
    output reg          uart_txd
);

    function [7:0] hex2ascii;
        input [3:0] nib;
        begin
            hex2ascii = (nib < 4'd10) ? (8'h30 + {4'd0, nib}) : (8'h41 + {4'd0, nib} - 8'd10);
        end
    endfunction

    // Snapshot telemetry at start of each packet so a line is always self-consistent
    reg [2:0]   snap_mode;
    reg [2:0]   snap_state;
    reg [1:0]   snap_sens;
    reg         snap_freeze;
    reg [3:0]   snap_tens, snap_ones;
    reg [7:0]   snap_mean;
    reg [127:0] snap_radar;

    reg [23:0]  period_cnt;
    reg         pkt_active;
    reg [5:0]   byte_idx;

    // Low-level UART 8N1 shift transmitter
    reg         tx_busy;
    reg [15:0]  baud_cnt;
    reg [3:0]   bit_idx;
    reg [9:0]   tx_shift; // {stop=1, data[7:0], start=0}

    // Current byte lookup (total 64 bytes: index 0..63)
    // 0:$ 1:S 2:V 3:G 4:, 5:M 6:<m> 7:, 8:S 9:<s> 10:, 11:L 12:<l> 13:,
    // 14:F 15:<f> 16:, 17:C 18:<t> 19:<o> 20:, 21:B 22:<h1> 23:<h0> 24:,
    // 25:G 26..57:<32 hex> 58:* 59:\r 60:\n  (61 bytes total: 0..60)
    wire [4:0]  nib_idx  = byte_idx - 6'd26;
    wire [3:0]  grid_nib = snap_radar[4*nib_idx +: 4];

    reg [7:0] cur_byte;
    always @(*) begin
        if (byte_idx >= 6'd26 && byte_idx <= 6'd57) begin
            cur_byte = hex2ascii(grid_nib);
        end
        else begin
            case (byte_idx)
                6'd0:  cur_byte = "$";
                6'd1:  cur_byte = "S";
                6'd2:  cur_byte = "V";
                6'd3:  cur_byte = "G";
                6'd4:  cur_byte = ",";
                6'd5:  cur_byte = "M";
                6'd6:  cur_byte = 8'h30 + {5'd0, snap_mode};
                6'd7:  cur_byte = ",";
                6'd8:  cur_byte = "S";
                6'd9:  cur_byte = 8'h30 + {5'd0, snap_state};
                6'd10: cur_byte = ",";
                6'd11: cur_byte = "L";
                6'd12: cur_byte = 8'h31 + {6'd0, snap_sens};
                6'd13: cur_byte = ",";
                6'd14: cur_byte = "F";
                6'd15: cur_byte = snap_freeze ? "1" : "0";
                6'd16: cur_byte = ",";
                6'd17: cur_byte = "C";
                6'd18: cur_byte = 8'h30 + {4'd0, snap_tens};
                6'd19: cur_byte = 8'h30 + {4'd0, snap_ones};
                6'd20: cur_byte = ",";
                6'd21: cur_byte = "B";
                6'd22: cur_byte = hex2ascii(snap_mean[7:4]);
                6'd23: cur_byte = hex2ascii(snap_mean[3:0]);
                6'd24: cur_byte = ",";
                6'd25: cur_byte = "G";
                6'd58: cur_byte = "*";
                6'd59: cur_byte = 8'h0D; // \r
                default: cur_byte = 8'h0A; // \n
            endcase
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            period_cnt  <= 24'd0;
            pkt_active  <= 1'b0;
            byte_idx    <= 6'd0;
            tx_busy     <= 1'b0;
            baud_cnt    <= 16'd0;
            bit_idx     <= 4'd0;
            tx_shift    <= 10'h3FF;
            uart_txd    <= 1'b1;
            snap_mode   <= 3'd0;
            snap_state  <= 3'd0;
            snap_sens   <= 2'd0;
            snap_freeze <= 1'b0;
            snap_tens   <= 4'd0;
            snap_ones   <= 4'd0;
            snap_mean   <= 8'd0;
            snap_radar  <= 128'd0;
        end
        else begin
            // Packet trigger timer
            if (!pkt_active) begin
                if (period_cnt >= SEND_PERIOD - 1) begin
                    period_cnt  <= 24'd0;
                    pkt_active  <= 1'b1;
                    byte_idx    <= 6'd0;
                    snap_mode   <= view_mode;
                    snap_state  <= sys_state;
                    snap_sens   <= sens_level;
                    snap_freeze <= freeze_en;
                    snap_tens   <= alarm_cnt_tens;
                    snap_ones   <= alarm_cnt_ones;
                    snap_mean   <= frame_mean;
                    snap_radar  <= radar_map;
                end
                else begin
                    period_cnt <= period_cnt + 24'd1;
                end
            end

            // UART byte shifter
            if (tx_busy) begin
                if (baud_cnt >= BAUD_DIV - 1) begin
                    baud_cnt <= 16'd0;
                    if (bit_idx == 4'd9) begin
                        tx_busy  <= 1'b0;
                        uart_txd <= 1'b1;
                        if (byte_idx == 6'd60) begin
                            pkt_active <= 1'b0;
                            byte_idx   <= 6'd0;
                        end
                        else begin
                            byte_idx <= byte_idx + 6'd1;
                        end
                    end
                    else begin
                        bit_idx  <= bit_idx + 4'd1;
                        uart_txd <= tx_shift[bit_idx + 4'd1];
                    end
                end
                else begin
                    baud_cnt <= baud_cnt + 16'd1;
                end
            end
            else if (pkt_active) begin
                tx_shift <= {1'b1, cur_byte, 1'b0};
                tx_busy  <= 1'b1;
                baud_cnt <= 16'd0;
                bit_idx  <= 4'd0;
                uart_txd <= 1'b0; // Start bit
            end
            else begin
                uart_txd <= 1'b1;
            end
        end
    end

endmodule
