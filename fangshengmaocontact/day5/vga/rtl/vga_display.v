module vga_display(
    input           clk     ,
    input           rst_n   ,
    input   [10:0]  pixel_x ,   //有效区域 横坐标
    input   [10:0]  pixel_y ,   //有效区域 纵坐标
    input           DE      ,   //有效显示区域
    output reg [15:0] rgb_data  //rgb565
);

    // ------------------------------------------------------------
    // 4 帧循环小动画：64 x 64 像素，每帧 256 色
    // 放大 7 倍显示为 448 x 448，居中：X0=96, Y0=16
    // 每帧保持 FRAME_DIV 个 VGA 帧（约 8 个 60Hz 帧 ≈ 0.13s/帧）
    // ------------------------------------------------------------
    parameter IMG_W     = 64;
    parameter IMG_H     = 64;
    parameter X0        = 96;
    parameter Y0        = 16;
    parameter SCALE     = 7;
    parameter FRAME_DIV = 8;

    wire in_img = DE &&
                  (pixel_x >= X0) && (pixel_x < X0 + IMG_W*SCALE) &&
                  (pixel_y >= Y0) && (pixel_y < Y0 + IMG_H*SCALE);

    wire [10:0] lx  = pixel_x - X0;
    wire [10:0] ly  = pixel_y - Y0;
    wire [5:0]  col = lx / SCALE;      // 横坐标 / 7，范围 0..63
    wire [5:0]  row = ly / SCALE;      // 纵坐标 / 7，范围 0..63

    // 一帧有效画面的起点
    wire frame_start = DE && (pixel_x == 11'd0) && (pixel_y == 11'd0);

    reg [3:0] vga_frame_cnt;
    reg [1:0] img_frame;

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            vga_frame_cnt <= 0;
            img_frame     <= 0;
        end
        else if(frame_start)begin
            if(vga_frame_cnt == FRAME_DIV - 1)begin
                vga_frame_cnt <= 0;
                img_frame     <= img_frame + 1;
            end
            else begin
                vga_frame_cnt <= vga_frame_cnt + 1;
            end
        end
    end

    // 4 帧 * 64 * 64 = 16384 字节；地址 = {帧号, 行, 列}
    wire [13:0] rom_addr = in_img ? {img_frame, row, col} : 14'd0;
    wire [7:0]  idx_data;
    wire [15:0] pal_data;

    img_rom u_img_rom(
        .clk    (clk        ),
        .addr   (rom_addr   ),
        .data   (idx_data   )
    );

    pal_rom u_pal_rom(
        .clk    (clk        ),
        .addr   (idx_data   ),
        .data   (pal_data   )
    );

    reg in_img_d1;
    reg in_img_d2;
    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            in_img_d1 <= 0;
            in_img_d2 <= 0;
            rgb_data  <= 0;
        end
        else begin
            in_img_d1 <= in_img;
            in_img_d2 <= in_img_d1;
            rgb_data  <= in_img_d2 ? pal_data : 16'h0000;  //消隐/图片外输出黑色
        end
    end

endmodule

module img_rom(
    input           clk     ,
    input   [13:0]  addr    ,
    output reg [7:0] data
);
    reg [7:0] mem [0:16383];

    initial begin
        $readmemh("../rtl/img_rom.hex", mem);
    end

    always @(posedge clk)begin
        data <= mem[addr];
    end
endmodule

module pal_rom(
    input           clk     ,
    input   [7:0]   addr    ,
    output reg [15:0] data
);
    reg [15:0] mem [0:255];

    initial begin
        $readmemh("../rtl/img_pal.hex", mem);
    end

    always @(posedge clk)begin
        data <= mem[addr];
    end
endmodule
