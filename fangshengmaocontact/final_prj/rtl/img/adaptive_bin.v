// ============================================================================
// Illumination-Adaptive Binarization (Zero-Divider Power-of-2 Frame Mean)
//   - Accumulates grayscale brightness in central 512x512 ROI (2^18 pixels)
//   - Updates frame_mean = sum >> 18 at eop (automatically tracks ambient light)
//   - Threshold = clamp(frame_mean + offset, 20, 235) or manual fallback
//   - Latency: 1 cycle
// ============================================================================
module adaptive_bin #(
    parameter ROI_X0    = 384 , // 384..895 -> width 512
    parameter ROI_X1    = 896 ,
    parameter ROI_Y0    = 104 , // 104..615 -> height 512
    parameter ROI_Y1    = 616 ,
    parameter MEAN_SHFT = 18  , // log2(512*512) = 18
    parameter ADDR_W    = 11
)(
    input                       clk         ,
    input                       rst_n       ,
    input                       din_sop     ,
    input                       din_eop     ,
    input                       din_vld     ,
    input       [ADDR_W-1:0]    din_x       ,
    input       [9:0]           din_y       ,
    input       [7:0]           din         ,
    input       [1:0]           sens_level  ,   // 0..3 adjusts threshold offset
    input                       invert_en   ,   // 1: invert binary polarity

    output reg                  dout_sop    ,
    output reg                  dout_eop    ,
    output reg                  dout_vld    ,
    output reg                  dout        ,
    output reg  [7:0]           frame_mean
);

    reg [MEAN_SHFT+7:0] gray_sum;

    wire in_mean_roi = (din_x >= ROI_X0) && (din_x < ROI_X1) &&
                       (din_y >= ROI_Y0) && (din_y < ROI_Y1);

    // Accumulate mean brightness over central 512x512 ROI
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            gray_sum   <= 0;
            frame_mean <= 8'd110;
        end
        else if (din_vld) begin
            if (din_sop) begin
                gray_sum <= in_mean_roi ? {{MEAN_SHFT{1'b0}}, din} : 0;
            end
            else begin
                if (in_mean_roi)
                    gray_sum <= gray_sum + {{MEAN_SHFT{1'b0}}, din};
                if (din_eop)
                    frame_mean <= gray_sum[MEAN_SHFT +: 8];
            end
        end
    end

    // Sensitivity-linked offset around frame_mean
    reg signed [8:0] thr_offset;
    always @(*) begin
        case (sens_level)
            2'd0:    thr_offset = -9'sd20;
            2'd1:    thr_offset = -9'sd6;
            2'd2:    thr_offset =  9'sd10;
            default: thr_offset =  9'sd24;
        endcase
    end

    wire signed [9:0] thr_raw = $signed({2'b0, frame_mean}) + $signed({thr_offset[8], thr_offset});
    wire [7:0] thr_clamped = (thr_raw < 10'sd20)  ? 8'd20  :
                             (thr_raw > 10'sd235) ? 8'd235 : thr_raw[7:0];

    wire raw_bin = (din > thr_clamped);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dout_sop <= 1'b0;
            dout_eop <= 1'b0;
            dout_vld <= 1'b0;
            dout     <= 1'b0;
        end
        else begin
            dout_sop <= din_sop;
            dout_eop <= din_eop;
            dout_vld <= din_vld;
            dout     <= invert_en ? ~raw_bin : raw_bin;
        end
    end

endmodule
