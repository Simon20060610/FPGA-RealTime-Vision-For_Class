module binary( 
    input               clk         ,
    input               rst_n       ,
    //gauss传递过来的
    input       [7:0]   gs_data     ,   //8位经过了高斯滤波的灰度图像 
    input               gs_vld      ,
    input               gs_sop      ,
    input               gs_eop      ,
    //传递给sobel 
    output reg          bin_data    ,   //输出二值化的像素点
    output reg          bin_vld     ,
    output reg          bin_sop     ,
    output reg          bin_eop         
);

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            bin_data <= 0;
            bin_vld  <= 0;
            bin_sop  <= 0;
            bin_eop  <= 0;
        end 
        else begin 
            bin_data <= gs_data > 100 ? 1 : 0 ; //阈值100 可以调整 
            bin_vld  <= gs_vld;
            bin_sop  <= gs_sop;
            bin_eop  <= gs_eop;        
        end 
    end

endmodule