// ============================================================================
// 3x3 Morphological Erosion / Dilation (1-bit M9K Line Buffer = 1 M9K each!)
//   - IS_DILATE = 0 (Erosion / Denoise): connectivity-preserving 3x3 erosion
//       outputs 1 iff center p22==1 AND >= 3 lit pixels in 3x3 window
//       (erases isolated 1px/2px lighting speckles while preserving real edges!)
//   - IS_DILATE = 1 (Dilation): standard 3x3 OR dilation (|window)
//       (reconnects and thickens cleaned intruder contours into solid blobs)
//   - Cascading Erode -> Dilate forms Morphological Opening!
//   - Latency: 2 (line_buf) + 1 (logic) = 3 cycles
// ============================================================================
module morph_3x3 #(
    parameter IS_DILATE = 0    ,
    parameter IMG_W     = 1280 ,
    parameter RAM_DEPTH = 2048 ,
    parameter ADDR_W    = 11
)(
    input                       clk         ,
    input                       rst_n       ,
    input                       din_sop     ,
    input                       din_eop     ,
    input                       din_vld     ,
    input                       din         ,

    output reg                  dout_sop    ,
    output reg                  dout_eop    ,
    output reg                  dout_vld    ,
    output reg  [ADDR_W-1:0]    dout_x      ,
    output reg  [9:0]           dout_y      ,
    output reg                  dout
);

    wire                w_sop, w_eop, w_vld;
    wire [ADDR_W-1:0]   w_x;
    wire [9:0]          w_y;
    wire                p11, p12, p13;
    wire                p21, p22, p23;
    wire                p31, p32, p33;

    line_buf_3x3 #(
        .DATA_W    (1        ),
        .IMG_W     (IMG_W    ),
        .RAM_DEPTH (RAM_DEPTH),
        .ADDR_W    (ADDR_W   )
    ) u_line_buf (
        .clk       (clk      ),
        .rst_n     (rst_n    ),
        .din_sop   (din_sop  ),
        .din_eop   (din_eop  ),
        .din_vld   (din_vld  ),
        .din       (din      ),
        .dout_sop  (w_sop    ),
        .dout_eop  (w_eop    ),
        .dout_vld  (w_vld    ),
        .dout_x    (w_x      ),
        .dout_y    (w_y      ),
        .p11(p11), .p12(p12), .p13(p13),
        .p21(p21), .p22(p22), .p23(p23),
        .p31(p31), .p32(p32), .p33(p33)
    );

    wire [3:0] nbr_cnt = {3'b0, p11} + {3'b0, p12} + {3'b0, p13} +
                         {3'b0, p21} + {3'b0, p22} + {3'b0, p23} +
                         {3'b0, p31} + {3'b0, p32} + {3'b0, p33};

    // Stronger connectivity-preserving erosion: center + at least 3 of 8 neighbors (cnt >= 4)
    // Erases thin 1px vertical stripe artifacts & speckles while keeping real object contours!
    wire morph_res = IS_DILATE ? (nbr_cnt != 4'd0)
                               : (p22 && (nbr_cnt >= 4'd4));

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dout_sop <= 1'b0;
            dout_eop <= 1'b0;
            dout_vld <= 1'b0;
            dout_x   <= {ADDR_W{1'b0}};
            dout_y   <= 10'd0;
            dout     <= 1'b0;
        end
        else begin
            dout_sop <= w_sop;
            dout_eop <= w_eop;
            dout_vld <= w_vld;
            dout_x   <= w_x;
            dout_y   <= w_y;
            if (w_vld)
                dout <= morph_res;
        end
    end

endmodule
