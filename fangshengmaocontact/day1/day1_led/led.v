module led( 
    input            clk,       //晶振50MHz 时钟周期20ns
    input            rst_n,     //低电平有效 
    output reg [3:0] led        //LED输出端口
);
    //时间过1s led亮灭取反循环 0000->1111->0000... 
    parameter TIME_1S = 26'd50_000_000; //计数50 000 000 次为1s
    
    reg [25:0] cnt; //计数器
    //计数
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt <= 26'd0; // Reset
        end else if (cnt == TIME_1S - 1) begin
            cnt <= 26'd0; // Reset counter
        end else begin
            cnt <= cnt + 26'd1; // Increment counter
        end
    end
    //update led
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            led <= 4'b0000; // Reset LED
        end else if(cnt == TIME_1S - 1) begin
            led <= ~led; // Toggle LED
        end else begin
            led <= led; // Maintain current LED state
        end
    end
endmodule