// ============================================================================
// 6-in-1 Illumination-Robust Image Processing Pipeline
//   view_mode (latched atomically at din_sop for zero frame tear):
//     0: RAW RGB565        (Day 8 original live camera)
//     1: GRAYSCALE         (Teacher extension)
//     2: LAPLACIAN SHARPEN (Teacher extension, shares Gaussian 3x3 M9K!)
//     3: ADAPTIVE BINARY   (Teacher extension + auto frame-mean lighting track)
//     4: GRAYSCALE SOBEL   (Day 9 upgraded + bugfix, illumination invariant)
//     5: MORPH OPENING     (Teacher extension: 3x3 Erode -> 3x3 Dilate)
//   Always outputs live morph_bit stream to intrusion detection engine!
// ============================================================================
module img_process_top #(
    parameter IMG_W     = 1280 ,
    parameter IMG_H     = 720  ,
    parameter RAM_DEPTH = 2048 ,
    parameter ADDR_W    = 11   ,
    parameter ROI_X0    = 384  ,
    parameter ROI_X1    = 896  ,
    parameter ROI_Y0    = 104  ,
    parameter ROI_Y1    = 616  ,
    parameter MEAN_SHFT = 18
)(
    input                       clk         ,   // cmos_pclk ~84MHz
    input                       rst_n       ,
    // Controls (already synchronized or quasi-static)
    input       [2:0]           view_mode   ,
    input       [1:0]           sens_level  ,
    input                       bin_invert  ,
    // Input from cmos_capture
    input                       din_sop     ,
    input                       din_eop     ,
    input                       din_vld     ,
    input       [15:0]          din         ,
    // Selected display stream -> SDRAM
    output reg                  dout_sop    ,
    output reg                  dout_eop    ,
    output reg                  dout_vld    ,
    output reg  [15:0]          dout        ,
    // Always-on cleaned edge feature stream -> 8x8 Intrusion Detector
    output                      feat_sop    ,
    output                      feat_eop    ,
    output                      feat_vld    ,
    output      [ADDR_W-1:0]    feat_x      ,
    output      [9:0]           feat_y      ,
    output                      feat_bit    ,
    output      [7:0]           frame_mean
);

    // Synchronize slow controls into cmos_pclk domain
    reg [2:0] mode_s0, mode_s1;
    reg [1:0] sens_s0, sens_s1;
    reg       inv_s0,  inv_s1;
    reg [2:0] active_mode;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mode_s0     <= 3'd0; mode_s1 <= 3'd0;
            sens_s0     <= 2'd1; sens_s1 <= 2'd1;
            inv_s0      <= 1'b0; inv_s1  <= 1'b0;
            active_mode <= 3'd0;
        end
        else begin
            mode_s0 <= view_mode;  mode_s1 <= mode_s0;
            sens_s0 <= sens_level; sens_s1 <= sens_s0;
            inv_s0  <= bin_invert; inv_s1  <= inv_s0;
            // Latch display mode only at frame start (during vblank all pipes are idle)
            if (din_vld && din_sop)
                active_mode <= mode_s1;
        end
    end

    // 1. RGB565 -> 8-bit Grayscale
    wire        gray_sop, gray_eop, gray_vld;
    wire [7:0]  gray_data;

    rgb565_gray u_gray (
        .clk      (clk      ),
        .rst_n    (rst_n    ),
        .din_sop  (din_sop  ),
        .din_eop  (din_eop  ),
        .din_vld  (din_vld  ),
        .din      (din      ),
        .dout_sop (gray_sop ),
        .dout_eop (gray_eop ),
        .dout_vld (gray_vld ),
        .dout     (gray_data)
    );

    // 2. Shared 3x3 Window -> Gaussian + Laplacian Sharpen
    wire                gs_sop, gs_eop, gs_vld;
    wire [ADDR_W-1:0]   gs_x;
    wire [9:0]          gs_y;
    wire [7:0]          gauss_data, sharp_data;

    gauss_sharpen_3x3 #(
        .IMG_W     (IMG_W    ),
        .RAM_DEPTH (RAM_DEPTH),
        .ADDR_W    (ADDR_W   )
    ) u_gauss_sharpen (
        .clk       (clk       ),
        .rst_n     (rst_n     ),
        .din_sop   (gray_sop  ),
        .din_eop   (gray_eop  ),
        .din_vld   (gray_vld  ),
        .din       (gray_data ),
        .dout_sop  (gs_sop    ),
        .dout_eop  (gs_eop    ),
        .dout_vld  (gs_vld    ),
        .dout_x    (gs_x      ),
        .dout_y    (gs_y      ),
        .gauss_out (gauss_data),
        .sharp_out (sharp_data)
    );

    // 3. Adaptive Binarization (tracks frame_mean automatically)
    wire bin_sop, bin_eop, bin_vld, bin_data;

    adaptive_bin #(
        .ROI_X0    (ROI_X0   ),
        .ROI_X1    (ROI_X1   ),
        .ROI_Y0    (ROI_Y0   ),
        .ROI_Y1    (ROI_Y1   ),
        .MEAN_SHFT (MEAN_SHFT),
        .ADDR_W    (ADDR_W   )
    ) u_adaptive_bin (
        .clk        (clk       ),
        .rst_n      (rst_n     ),
        .din_sop    (gs_sop    ),
        .din_eop    (gs_eop    ),
        .din_vld    (gs_vld    ),
        .din_x      (gs_x      ),
        .din_y      (gs_y      ),
        .din        (gauss_data),
        .sens_level (sens_s1   ),
        .invert_en  (inv_s1    ),
        .dout_sop   (bin_sop   ),
        .dout_eop   (bin_eop   ),
        .dout_vld   (bin_vld   ),
        .dout       (bin_data  ),
        .frame_mean (frame_mean)
    );

    // 4. Illumination-Invariant Grayscale Sobel
    wire                sob_sop, sob_eop, sob_vld, sob_data;
    wire [ADDR_W-1:0]   sob_x;
    wire [9:0]          sob_y;

    sobel_gray_3x3 #(
        .IMG_W     (IMG_W    ),
        .IMG_H     (IMG_H    ),
        .RAM_DEPTH (RAM_DEPTH),
        .ADDR_W    (ADDR_W   )
    ) u_sobel (
        .clk        (clk       ),
        .rst_n      (rst_n     ),
        .din_sop    (gs_sop    ),
        .din_eop    (gs_eop    ),
        .din_vld    (gs_vld    ),
        .din        (gauss_data),
        .frame_mean (frame_mean),
        .sens_level (sens_s1   ),
        .dout_sop   (sob_sop   ),
        .dout_eop   (sob_eop   ),
        .dout_vld   (sob_vld   ),
        .dout_x     (sob_x     ),
        .dout_y     (sob_y     ),
        .dout       (sob_data  )
    );

    // 5. Morphological Opening: 3x3 Erosion -> 3x3 Dilation
    wire                ero_sop, ero_eop, ero_vld, ero_data;
    wire [ADDR_W-1:0]   ero_x;
    wire [9:0]          ero_y;

    morph_3x3 #(
        .IS_DILATE (0        ),
        .IMG_W     (IMG_W    ),
        .RAM_DEPTH (RAM_DEPTH),
        .ADDR_W    (ADDR_W   )
    ) u_erode (
        .clk      (clk     ),
        .rst_n    (rst_n   ),
        .din_sop  (sob_sop ),
        .din_eop  (sob_eop ),
        .din_vld  (sob_vld ),
        .din      (sob_data),
        .dout_sop (ero_sop ),
        .dout_eop (ero_eop ),
        .dout_vld (ero_vld ),
        .dout_x   (ero_x   ),
        .dout_y   (ero_y   ),
        .dout     (ero_data)
    );

    morph_3x3 #(
        .IS_DILATE (1        ),
        .IMG_W     (IMG_W    ),
        .RAM_DEPTH (RAM_DEPTH),
        .ADDR_W    (ADDR_W   )
    ) u_dilate (
        .clk      (clk     ),
        .rst_n    (rst_n   ),
        .din_sop  (ero_sop ),
        .din_eop  (ero_eop ),
        .din_vld  (ero_vld ),
        .din      (ero_data),
        .dout_sop (feat_sop),
        .dout_eop (feat_eop),
        .dout_vld (feat_vld),
        .dout_x   (feat_x  ),
        .dout_y   (feat_y  ),
        .dout     (feat_bit)
    );

    wire [2:0] next_mode = (din_vld && din_sop) ? mode_s1 : active_mode;

    // Registered Output Mux for SDRAM display
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dout_sop <= 1'b0;
            dout_eop <= 1'b0;
            dout_vld <= 1'b0;
            dout     <= 16'd0;
        end
        else begin
            case (next_mode)
                3'd0: begin // RAW RGB565
                    dout_sop <= din_sop;
                    dout_eop <= din_eop;
                    dout_vld <= din_vld;
                    dout     <= din;
                end
                3'd1: begin // GRAYSCALE
                    dout_sop <= gray_sop;
                    dout_eop <= gray_eop;
                    dout_vld <= gray_vld;
                    dout     <= {gray_data[7:3], gray_data[7:2], gray_data[7:3]};
                end
                3'd2: begin // LAPLACIAN SHARPEN
                    dout_sop <= gs_sop;
                    dout_eop <= gs_eop;
                    dout_vld <= gs_vld;
                    dout     <= {sharp_data[7:3], sharp_data[7:2], sharp_data[7:3]};
                end
                3'd3: begin // ADAPTIVE BINARY
                    dout_sop <= bin_sop;
                    dout_eop <= bin_eop;
                    dout_vld <= bin_vld;
                    dout     <= {16{bin_data}};
                end
                3'd4: begin // GRAYSCALE SOBEL
                    dout_sop <= sob_sop;
                    dout_eop <= sob_eop;
                    dout_vld <= sob_vld;
                    dout     <= {16{sob_data}};
                end
                default: begin // 3'd5: MORPH OPENING (Erode + Dilate)
                    dout_sop <= feat_sop;
                    dout_eop <= feat_eop;
                    dout_vld <= feat_vld;
                    dout     <= {16{feat_bit}};
                end
            endcase
        end
    end

endmodule
