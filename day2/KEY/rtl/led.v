module led#(parameter TIME_20MS = 20'b1000_000)(
    input               clk     ,
    input               rst_n   ,
    input       [1:0]   key     ,//端口引脚传递进来 未消抖的按键
    output  reg [3:0]   led
);

    wire    [1:0]   key_out ;
    key#(.TIME_20MS(TIME_20MS)) inst_key(
        .clk     (clk       ),
        .rst_n   (rst_n     ),
        .key_in  (key    ), //端口引脚传递未消抖的按键 低位
        .key_out (key_out)  //输出消抖完成的按键
    );

    key inst_key1(
        .clk     (clk       ),
        .rst_n   (rst_n     ),
        .key_in  (key[1]    ), //端口引脚传递未消抖的按键 低位
        .key_out (key_out[1])  //输出消抖完成的按键
    );
    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            led <= 4'b0001; //初始值为0001    
        end
        else if (key_out[0])begin           //按下低位按键
            led <= {led[2:0],led[3]};       //自右向左流水灯
        end
        else if (key_out[1])begin
            led <= {led[0],led[3:1]};       //自左向右流水灯
        end
        else begin
            led <= led;
        end
    end

endmodule