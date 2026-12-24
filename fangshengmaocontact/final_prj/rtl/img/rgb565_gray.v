// ============================================================================
// RGB565 to 8-bit Grayscale (3-stage pipelined, BT.601 fixed-point weights)
// Gray = (306*R + 601*G + 117*B) >> 10
// ============================================================================
module rgb565_gray(
    input               clk         ,
    input               rst_n       ,
    input               din_sop     ,
    input               din_eop     ,
    input               din_vld     ,
    input       [15:0]  din         ,
    output              dout_sop    ,
    output              dout_eop    ,
    output              dout_vld    ,
    output      [7:0]   dout
);

    reg     [2:0]   sop, eop, vld;
    reg     [7:0]   data_r, data_g, data_b;
    reg     [17:0]  pix_r, pix_g, pix_b;
    reg     [19:0]  sum;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sop <= 3'd0;
            eop <= 3'd0;
            vld <= 3'd0;
        end
        else begin
            sop <= {sop[1:0], din_sop};
            eop <= {eop[1:0], din_eop};
            vld <= {vld[1:0], din_vld};
        end
    end

    // Stage 1: RGB565 -> RGB888
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            data_r <= 8'd0;
            data_g <= 8'd0;
            data_b <= 8'd0;
        end
        else if (din_vld) begin
            data_r <= {din[15:11], din[15:13]};
            data_g <= {din[10:5],  din[10:9]};
            data_b <= {din[4:0],   din[4:2]};
        end
    end

    // Stage 2: Weighted multiply
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pix_r <= 18'd0;
            pix_g <= 18'd0;
            pix_b <= 18'd0;
        end
        else if (vld[0]) begin
            pix_r <= data_r * 10'd306;
            pix_g <= data_g * 10'd601;
            pix_b <= data_b * 10'd117;
        end
    end

    // Stage 3: Sum & shift
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            sum <= 20'd0;
        else if (vld[1])
            sum <= pix_r + pix_g + pix_b;
    end

    assign dout_sop = sop[2];
    assign dout_eop = eop[2];
    assign dout_vld = vld[2];
    assign dout     = sum[17:10];

endmodule
