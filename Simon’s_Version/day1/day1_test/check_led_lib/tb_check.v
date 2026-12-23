`timescale 1ns/1ps
module test1_led_tb;

    reg tb_clk;
    reg tb_rst_n;
    wire [3:0] tb_led;
        led inst_led(
            .clk(tb_clk),
            .rst_n(tb_rst_n),
            .led(tb_led)
        );
    parameter cycle = 20;
    always #(cycle/2) tb_clk = ~tb_clk;

    defparam inst_led.TIME_1S = 500;

    initial begin
        tb_clk = 0;
        tb_rst_n = 0;
        #(cycle*3);
        tb_rst_n = 1;
        #(cycle * 500 * 4);
        $stop;
    end
endmodule
