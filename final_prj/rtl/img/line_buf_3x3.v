// ============================================================================
// True 2D 3x3 Sliding Window Line Buffer (M9K Simple Dual-Port RAM Inferred)
//   - Fixes the day9 altshift_taps tap_distance=3 bug with true IMG_W=1280 lines
//   - Packs row(y-1) and row(y-2) into a single 2*DATA_W wide M9K RAM:
//       DATA_W=8 -> 16x2048 (4 M9K), DATA_W=1 -> 2x2048 (1 M9K)
//   - Zero same-address read/write collision (read at T, write at T+1)
//   - Clean top/left border replication (no wrap-around artifacts)
//   - Latency: 2 clock cycles (outputs 3x3 matrix + exact x, y coordinates)
// ============================================================================
module line_buf_3x3 #(
    parameter DATA_W    = 8    ,
    parameter IMG_W     = 1280 ,
    parameter RAM_DEPTH = 2048 ,
    parameter ADDR_W    = 11
)(
    input                       clk     ,
    input                       rst_n   ,
    input                       din_sop ,
    input                       din_eop ,
    input                       din_vld ,
    input       [DATA_W-1:0]    din     ,

    output reg                  dout_sop,
    output reg                  dout_eop,
    output reg                  dout_vld,
    output reg  [ADDR_W-1:0]    dout_x  ,
    output reg  [9:0]           dout_y  ,
    // 3x3 window: row1=y-2 (top), row2=y-1 (mid), row3=y (bottom)
    // col1=x-2 (left), col2=x-1 (center), col3=x (right)
    output reg  [DATA_W-1:0]    p11, p12, p13,
    output reg  [DATA_W-1:0]    p21, p22, p23,
    output reg  [DATA_W-1:0]    p31, p32, p33
);

    (* ramstyle = "M9K, no_rw_check" *) reg [2*DATA_W-1:0] line_ram [0:RAM_DEPTH-1];

    reg  [ADDR_W-1:0]   col_ptr ;
    reg  [9:0]          row_ptr ;

    wire [ADDR_W-1:0]   rd_addr = din_sop ? {ADDR_W{1'b0}} : col_ptr;
    wire [9:0]          cur_row = din_sop ? 10'd0 : row_ptr;

    reg  [2*DATA_W-1:0] ram_q   ;
    reg  [DATA_W-1:0]   din_d1  ;
    reg                 sop_d1  ;
    reg                 eop_d1  ;
    reg                 vld_d1  ;
    reg  [ADDR_W-1:0]   wr_addr ;
    reg  [9:0]          row_d1  ;

    // Stage 1: Synchronous RAM read & address tracking
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            col_ptr <= {ADDR_W{1'b0}};
            row_ptr <= 10'd0;
            din_d1  <= {DATA_W{1'b0}};
            sop_d1  <= 1'b0;
            eop_d1  <= 1'b0;
            vld_d1  <= 1'b0;
            wr_addr <= {ADDR_W{1'b0}};
            row_d1  <= 10'd0;
        end
        else begin
            vld_d1 <= din_vld;
            sop_d1 <= din_sop;
            eop_d1 <= din_eop;
            if (din_vld) begin
                din_d1  <= din;
                wr_addr <= rd_addr;
                row_d1  <= cur_row;
                if (rd_addr == IMG_W - 1) begin
                    col_ptr <= {ADDR_W{1'b0}};
                    row_ptr <= cur_row + 10'd1;
                end
                else begin
                    col_ptr <= rd_addr + {{(ADDR_W-1){1'b0}}, 1'b1};
                    row_ptr <= cur_row;
                end
            end
        end
    end

    // Separate RAM read/write block for clean M9K inference
    always @(posedge clk) begin
        if (din_vld)
            ram_q <= line_ram[rd_addr];
        if (vld_d1)
            line_ram[wr_addr] <= {ram_q[DATA_W-1:0], din_d1};
    end

    // Stage 2: Border-replicated 3x3 shift window
    wire [DATA_W-1:0] col_bot = din_d1;
    wire [DATA_W-1:0] col_mid = (row_d1 == 10'd0) ? din_d1 : ram_q[DATA_W-1:0];
    wire [DATA_W-1:0] col_top = (row_d1 == 10'd0) ? din_d1 :
                                (row_d1 == 10'd1) ? ram_q[DATA_W-1:0] :
                                                    ram_q[2*DATA_W-1:DATA_W];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dout_sop <= 1'b0;
            dout_eop <= 1'b0;
            dout_vld <= 1'b0;
            dout_x   <= {ADDR_W{1'b0}};
            dout_y   <= 10'd0;
            p11 <= 0; p12 <= 0; p13 <= 0;
            p21 <= 0; p22 <= 0; p23 <= 0;
            p31 <= 0; p32 <= 0; p33 <= 0;
        end
        else begin
            dout_vld <= vld_d1;
            dout_sop <= sop_d1;
            dout_eop <= eop_d1;
            dout_x   <= wr_addr;
            dout_y   <= row_d1;
            if (vld_d1) begin
                if (wr_addr == {ADDR_W{1'b0}}) begin
                    p11 <= col_top; p12 <= col_top; p13 <= col_top;
                    p21 <= col_mid; p22 <= col_mid; p23 <= col_mid;
                    p31 <= col_bot; p32 <= col_bot; p33 <= col_bot;
                end
                else begin
                    p11 <= p12; p12 <= p13; p13 <= col_top;
                    p21 <= p22; p22 <= p23; p23 <= col_mid;
                    p31 <= p32; p32 <= p33; p33 <= col_bot;
                end
            end
        end
    end

endmodule
