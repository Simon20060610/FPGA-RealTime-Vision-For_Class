`timescale 1ns/1ns 
module tb();

    reg             clk     ;
    reg             rst_n   ;
    wire            hsync   ;
    wire            vsync   ;
    wire   [15:0]   rgb_data;

    vga_top     inst_vga_top( 
        .clk        (clk     ),
        .rst_n      (rst_n   ),
        .hsync      (hsync   ),
        .vsync      (vsync   ),
        .rgb_data   (rgb_data) 
    );

    always #10 clk = ~clk;
    initial begin 
        clk = 0;
        rst_n = 0;
        #100;
        rst_n = 1;
        #(40 * 800 * 525 + 100);
        $stop;
    end

endmodule 