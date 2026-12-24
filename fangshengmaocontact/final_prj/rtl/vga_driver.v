// ============================================================================
// VGA Timing Driver (1280x720@60Hz @ 75MHz)
// Outputs phase-aligned pos_x/pos_y/vga_de/vga_rgb for downstream HUD OSD
// ============================================================================
`include "param.v"
module vga_driver(
    input               clk         ,   // 75MHz
    input               rst_n       ,
    input       [15:0]  rgb_din     ,   // RGB565 from rd_fifo
    output              tx_req      ,   // rd_fifo read request (1 cycle early)
    output reg  [10:0]  pos_x       ,   // registered X aligned with vga_rgb/vga_de
    output reg  [10:0]  pos_y       ,   // registered Y aligned with vga_rgb/vga_de
    output reg          vga_hsync   ,
    output reg          vga_vsync   ,
    output reg  [15:0]  vga_rgb     ,
    output reg          vga_de
);

    reg [10:0] cnt_h;
    reg [10:0] cnt_v;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cnt_h <= 11'd0;
        else if (cnt_h == `H_TOTAL - 1)
            cnt_h <= 11'd0;
        else
            cnt_h <= cnt_h + 11'd1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cnt_v <= 11'd0;
        else if (cnt_h == `H_TOTAL - 1) begin
            if (cnt_v == `V_TOTAL - 1)
                cnt_v <= 11'd0;
            else
                cnt_v <= cnt_v + 11'd1;
        end
    end

    wire h_vld = (cnt_h >= `H_SP + `H_BP) && (cnt_h < `H_TOTAL - `H_FP);
    wire v_vld = (cnt_v >= `V_SP + `V_BP) && (cnt_v < `V_TOTAL - `V_FP);
    wire de_c  = h_vld & v_vld;

    assign tx_req = (cnt_h >= `H_SP + `H_BP - 1) && (cnt_h < `H_TOTAL - `H_FP - 1) && v_vld;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vga_hsync <= 1'b0;
            vga_vsync <= 1'b0;
            vga_rgb   <= 16'd0;
            vga_de    <= 1'b0;
            pos_x     <= 11'd0;
            pos_y     <= 11'd0;
        end
        else begin
            vga_hsync <= (cnt_h < `H_SP) ? 1'b0 : 1'b1;
            vga_vsync <= (cnt_v < `V_SP) ? 1'b0 : 1'b1;
            vga_de    <= de_c;
            vga_rgb   <= de_c ? rgb_din : 16'd0;
            pos_x     <= de_c ? (cnt_h - (`H_SP + `H_BP)) : 11'd0;
            pos_y     <= de_c ? (cnt_v - (`V_SP + `V_BP)) : 11'd0;
        end
    end

endmodule
