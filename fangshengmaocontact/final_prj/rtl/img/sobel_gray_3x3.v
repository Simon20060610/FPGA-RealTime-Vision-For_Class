// ============================================================================
// Illumination-Invariant 8-bit Grayscale Sobel Edge Detector (Fixed sum_y3!)
//   - Operates directly on 8-bit Gaussian-smoothed grayscale (cancels DC light shift)
//   - True 1280-pixel 3x3 M9K line buffer
//   - Suppresses outer 2px frame border to prevent artificial screen-edge triggers
//   - Latency: 2 (line_buf) + 3 (arith) = 5 cycles
// ============================================================================
module sobel_gray_3x3 #(
    parameter IMG_W     = 1280 ,
    parameter IMG_H     = 720  ,
    parameter RAM_DEPTH = 2048 ,
    parameter ADDR_W    = 11
)(
    input                       clk         ,
    input                       rst_n       ,
    input                       din_sop     ,
    input                       din_eop     ,
    input                       din_vld     ,
    input       [7:0]           din         ,
    input       [7:0]           frame_mean  ,   // Auto lighting-proportional threshold scaling!
    input       [1:0]           sens_level  ,   // 0: sensitive .. 3: strict

    output                      dout_sop    ,
    output                      dout_eop    ,
    output                      dout_vld    ,
    output      [ADDR_W-1:0]    dout_x      ,
    output      [9:0]           dout_y      ,
    output reg                  dout
);

    wire                w_sop, w_eop, w_vld;
    wire [ADDR_W-1:0]   w_x;
    wire [9:0]          w_y;
    wire [7:0]          p11, p12, p13;
    wire [7:0]          p21, p22, p23;
    wire [7:0]          p31, p32, p33;

    line_buf_3x3 #(
        .DATA_W    (8        ),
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

    reg [10:0]          sum_x1, sum_x3;
    reg [10:0]          sum_y1, sum_y3;
    reg [10:0]          gx_abs, gy_abs;
    reg [2:0]           sop_r, eop_r, vld_r;
    reg [ADDR_W-1:0]    x_r0, x_r1, x_r2;
    reg [9:0]           y_r0, y_r1, y_r2;

    // Stage 1: Sobel X and Y positive/negative column & row sums (sum_y3 fixed!)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sop_r  <= 3'd0; eop_r <= 3'd0; vld_r <= 3'd0;
            x_r0   <= 0;    x_r1  <= 0;    x_r2  <= 0;
            y_r0   <= 0;    y_r1  <= 0;    y_r2  <= 0;
            sum_x1 <= 0;    sum_x3 <= 0;
            sum_y1 <= 0;    sum_y3 <= 0;
        end
        else begin
            sop_r <= {sop_r[1:0], w_sop};
            eop_r <= {eop_r[1:0], w_eop};
            vld_r <= {vld_r[1:0], w_vld};
            x_r0  <= w_x;  x_r1 <= x_r0;  x_r2 <= x_r1;
            y_r0  <= w_y;  y_r1 <= y_r0;  y_r2 <= y_r1;
            if (w_vld) begin
                sum_x1 <= {3'b0, p11} + {2'b0, p21, 1'b0} + {3'b0, p31};
                sum_x3 <= {3'b0, p13} + {2'b0, p23, 1'b0} + {3'b0, p33};
                sum_y1 <= {3'b0, p11} + {2'b0, p12, 1'b0} + {3'b0, p13};
                sum_y3 <= {3'b0, p31} + {2'b0, p32, 1'b0} + {3'b0, p33};
            end
        end
    end

    // Stage 2: |Gx| and |Gy|
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            gx_abs <= 11'd0;
            gy_abs <= 11'd0;
        end
        else if (vld_r[0]) begin
            gx_abs <= (sum_x1 > sum_x3) ? (sum_x1 - sum_x3) : (sum_x3 - sum_x1);
            gy_abs <= (sum_y1 > sum_y3) ? (sum_y1 - sum_y3) : (sum_y3 - sum_y1);
        end
    end

    // Luma-proportional auto Sobel threshold:
    //   In bright rooms, stripes & gradients scale up -> threshold auto-raises!
    //   In dim rooms, gradients shrink -> threshold auto-lowers!
    reg [10:0] base_thr;
    always @(*) begin
        case (sens_level)
            2'd0:    base_thr = 11'd84;    // S1: 高灵敏度
            2'd1:    base_thr = 11'd120;   // S2: 默认抗噪均衡
            2'd2:    base_thr = 11'd160;   // S3: 中低灵敏度
            default: base_thr = 11'd208;   // S4: 强抗干扰
        endcase
    end
    wire [10:0] edge_thr = base_thr + {4'd0, frame_mean[7:1]}; // + frame_mean/2 (auto lighting adapt!)

    wire [11:0] grad_mag = {1'b0, gx_abs} + {1'b0, gy_abs};
    wire        in_inner = (x_r1 >= 2) && (x_r1 < IMG_W - 2) &&
                           (y_r1 >= 2) && (y_r1 < IMG_H - 2);

    // Stage 3: Threshold & border mask
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            dout <= 1'b0;
        else if (vld_r[1])
            dout <= in_inner && (grad_mag >= {1'b0, edge_thr});
    end

    assign dout_sop = sop_r[2];
    assign dout_eop = eop_r[2];
    assign dout_vld = vld_r[2];
    assign dout_x   = x_r2;
    assign dout_y   = y_r2;

endmodule
