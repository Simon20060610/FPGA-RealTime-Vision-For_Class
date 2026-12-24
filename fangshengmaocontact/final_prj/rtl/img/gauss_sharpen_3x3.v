// ============================================================================
// Shared 3x3 Window: Parallel Gaussian Smoothing + Laplacian Sharpening
//   - Shares ONE M9K line_buf_3x3 (zero extra RAM for Sharpen!)
//   - Gaussian: [1 2 1; 2 4 2; 1 2 1] >> 4
//   - Sharpen : [0 -1 0; -1 5 -1; 0 -1 0] clamped to [0, 255]
//   - Latency : 2 (line_buf) + 2 (arith) = 4 cycles
// ============================================================================
module gauss_sharpen_3x3 #(
    parameter IMG_W     = 1280 ,
    parameter RAM_DEPTH = 2048 ,
    parameter ADDR_W    = 11
)(
    input                       clk         ,
    input                       rst_n       ,
    input                       din_sop     ,
    input                       din_eop     ,
    input                       din_vld     ,
    input       [7:0]           din         ,

    output                      dout_sop    ,
    output                      dout_eop    ,
    output                      dout_vld    ,
    output      [ADDR_W-1:0]    dout_x      ,
    output      [9:0]           dout_y      ,
    output reg  [7:0]           gauss_out   ,
    output reg  [7:0]           sharp_out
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

    // Stage 1: Row sums for Gaussian + Center/Neighbor terms for Sharpen
    reg [10:0]          gs_r1, gs_r2, gs_r3;
    reg [10:0]          sh_center5;
    reg [10:0]          sh_nbr4;
    reg [1:0]           sop_r, eop_r, vld_r;
    reg [ADDR_W-1:0]    x_r0, x_r1;
    reg [9:0]           y_r0, y_r1;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sop_r <= 2'd0; eop_r <= 2'd0; vld_r <= 2'd0;
            x_r0  <= 0;    x_r1  <= 0;
            y_r0  <= 0;    y_r1  <= 0;
            gs_r1 <= 0;    gs_r2 <= 0;    gs_r3 <= 0;
            sh_center5 <= 0;
            sh_nbr4    <= 0;
        end
        else begin
            sop_r <= {sop_r[0], w_sop};
            eop_r <= {eop_r[0], w_eop};
            vld_r <= {vld_r[0], w_vld};
            x_r0  <= w_x;  x_r1  <= x_r0;
            y_r0  <= w_y;  y_r1  <= y_r0;
            if (w_vld) begin
                gs_r1      <= {3'b0, p11} + {2'b0, p12, 1'b0} + {3'b0, p13};
                gs_r2      <= {2'b0, p21, 1'b0} + {1'b0, p22, 2'b0} + {2'b0, p23, 1'b0};
                gs_r3      <= {3'b0, p31} + {2'b0, p32, 1'b0} + {3'b0, p33};
                sh_center5 <= {1'b0, p22, 2'b0} + {3'b0, p22}; // 5 * p22
                sh_nbr4    <= {3'b0, p12} + {3'b0, p21} + {3'b0, p23} + {3'b0, p32};
            end
        end
    end

    // Stage 2: Final Gaussian sum & Clamped Laplacian Sharpen
    wire [11:0] gs_sum   = {1'b0, gs_r1} + {1'b0, gs_r2} + {1'b0, gs_r3};
    wire signed [12:0] sh_diff = $signed({2'b0, sh_center5}) - $signed({2'b0, sh_nbr4});

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            gauss_out <= 8'd0;
            sharp_out <= 8'd0;
        end
        else if (vld_r[0]) begin
            gauss_out <= gs_sum[11:4];
            if (sh_diff < 13'sd0)
                sharp_out <= 8'd0;
            else if (sh_diff > 13'sd255)
                sharp_out <= 8'd255;
            else
                sharp_out <= sh_diff[7:0];
        end
    end

    assign dout_sop = sop_r[1];
    assign dout_eop = eop_r[1];
    assign dout_vld = vld_r[1];
    assign dout_x   = x_r1;
    assign dout_y   = y_r1;

endmodule
