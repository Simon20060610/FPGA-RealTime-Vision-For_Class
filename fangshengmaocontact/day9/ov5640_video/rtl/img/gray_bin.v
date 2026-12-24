module gray_bin(
    input               clk         ,   //pclk 
    input               rst_n       ,
    input               din_sop     ,
    input               din_eop     ,
    input               din_vld     ,
    input       [7:0]   din         ,   //灰度输入
    output reg          dout_sop    ,
    output reg          dout_eop    ,
    output reg          dout_vld    ,
    output reg          dout            //二值化结果输出 
);


    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            dout_sop <= 0;
            dout_eop <= 0;
            dout_vld <= 0;
            dout     <= 0;
        end 
        else begin 
            dout_sop <= din_sop;
            dout_eop <= din_eop;
            dout_vld <= din_vld;
            dout     <= din > 100;      //二值化的阈值  可调整        
        end 
    end




endmodule