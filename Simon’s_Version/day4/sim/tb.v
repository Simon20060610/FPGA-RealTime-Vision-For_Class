`timescale 1ns/1ns
// 课堂波形。用 defparam 仅覆盖仿真参数。
module tb;
    reg clk, rst_n;
    wire [5:0] sel;
    wire [7:0] dig;
    top inst_top(.clk(clk), .rst_n(rst_n), .sel(sel), .dig(dig));
    always #10 clk = ~clk;
    defparam inst_top.inst_counter.TIME_1S = 500,
             inst_top.inst_sel_driver.TIME_20US = 100;

    initial begin
        clk = 0;
        rst_n = 0;
        #60;
        rst_n = 1;
        #(20 * 500 * 60 * 2);
        if ({inst_top.cnt_h, inst_top.cnt_m, inst_top.cnt_s} !== {5'd0,6'd2,6'd0})
            $display("FAIL classroom");
        else
            $display("PASS classroom 00:02:00");
        $stop;
    end
endmodule
