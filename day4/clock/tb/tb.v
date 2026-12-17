`timescale 1ns/1ns
module tb();

    reg         clk     ;
    reg         rst_n   ;
    wire [5:0]  sel     ;
    wire [7:0]  dig     ;

    top         inst_top(
        .clk        (clk       ),
        .rst_n      (rst_n     ),
        .sel        (sel       ),
        .dig        (dig       )
    );

    always #10 clk = ~clk;
    defparam inst_top.inst_counter.TIME_1S = 500,
             inst_top.inst_sel_driver.TIME_20US = 100;

    initial begin
        clk = 0;
        rst_n = 0;
        #60;
        rst_n = 1;
        #(20 * 500 * 60 * 2);   //2分钟的程序
        $stop;
    end
endmodule
