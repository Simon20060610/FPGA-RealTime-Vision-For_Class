`timescale 1ns/1ns
module tb();

    reg        clk;
    reg        rst_n;
    reg  [1:0] key;
    wire [3:0] led;

    led inst_led(
        .clk   (clk),
        .rst_n (rst_n),
        .key   (key),
        .led   (led)
    );

    parameter cycle = 20;
    always #(cycle/2) clk = ~clk;

    // 仅在仿真中将两路消抖时间缩短到 200 个时钟周期
    defparam inst_led.inst_key.TIME_20MS  = 200,
             inst_led.inst_key1.TIME_20MS = 200;

    initial begin
        clk = 0;
        rst_n = 0;       // 开始复位
        key = 2'b11;     // 空闲时为高电平
        #(cycle * 3);
        rst_n = 1;       // 解除复位

        // 第一次按下低位按键
        #(cycle * 500);
        key = 2'b10;
        #(cycle * 300);
        key = 2'b11;     // 释放后左移 0001 -> 0010

        // 第二次按下低位按键
        #(cycle * 500);
        key = 2'b10;
        #(cycle * 300);
        key = 2'b11;     // 释放后左移 0010 -> 0100

        // 第三次按下高位按键
        #(cycle * 500);
        key = 2'b01;
        #(cycle * 300);
        key = 2'b11;     // 释放后右移 0100 -> 0010

        #(cycle * 1000);
        $stop;
    end

endmodule
