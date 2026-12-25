`timescale 1ns/1ps //单位/精度
module led_tb();
    //模拟输入 看输出是否与预期符合
    reg             tb_clk      ;//initial语句中使用 所以reg
    reg             tb_rst_n    ;
    wire    [3:0]   tb_led      ;
    //模块实例化
    led     inst_led(
        .clk        (tb_clk     ),
        .rst_n      (tb_rst_n   ),
        .led        (tb_led     )
    );

    parameter cycle = 20;//周期20ns
    always #(cycle/2) tb_clk = ~tb_clk;

    defparam inst_led.TIME_1S=500; //跨模块修改参数 不影响源文件 只对仿真起作用

    initial begin
        tb_clk   = 0;
        tb_rst_n = 0;
        #(cycle*3);
        tb_rst_n = 1;
        #(cycle*500*4);
        $stop;
    end
endmodule
