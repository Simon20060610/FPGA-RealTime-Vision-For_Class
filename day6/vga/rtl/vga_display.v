module vga_display( 
    input               clk     ,
    input               rst_n   ,
    input       [10:0]  pixel_x ,   //有效区域 横坐标
    input       [10:0]  pixel_y ,   //有效区域 纵坐标
    output reg  [15:0]  rgb_data    //rgb565  
);

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            rgb_data <= 0;
        end 
        else if(pixel_x <= 210)begin 
            rgb_data <= 16'hFFFF;         //白色 
        end 
        else if(pixel_x > 210 && pixel_x <= 420)begin 
            rgb_data <= 16'hF800;        //红色
        end 
        else begin 
            rgb_data <= 16'h001F;       //剩下显示蓝色 
        end 
    end

endmodule 