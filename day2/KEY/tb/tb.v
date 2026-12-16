`timescale 1ns/1ns
module tb();
    reg clk;
    reg rst_n;
    reg [1:0] key;
    wire [3:0] led;

    led#(.TIME_20MS(200)) inst_led(
        .clk(clk),
        .rst_n(rst_n),
        .key(key),
        .led(led)
    );

    parameter cycle = 20;
    always #(cycle/2) clk = ~clk;

    defparam inst_led.inst_key.TIME_20MS = 200,
             inst_led.inst_key1.TIME_20MS = 200;

    initial begin
        clk=0;
        rst_n=0;
        key=2'b11;
        #(cycle*3);
        rst_n=1;
        #(cycle*500);
        key=2'b10;
        #(cycle*300);
        key=2'b11;
        #(cycle*500);
        key=2'b10;
        #(cycle*300);
        key=2'b11;
        #(cycle*500);
        key=2'b01;
        #(cycle*300);
        key=2'b11;
        #(cycle*1000);
        $stop;
    end
endmodule
