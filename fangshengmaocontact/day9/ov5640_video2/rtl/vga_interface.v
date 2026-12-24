`include "param.v"
module vga_interface( 
    input               clk         ,
    input               rst_n       ,
    //sdram
    input       [15:0]  vga_data    ,
    output              vga_rdreq   ,
    //引脚
    output reg          hsync       ,   //行同步信号
    output reg          vsync       ,   //场同步信号
    output reg  [15:0]  rgb_data            

);

    reg     [10:0]      cnt_h   ;   //行计数器
    wire                add_cnt_h,end_cnt_h; 

    reg     [10:0]      cnt_v   ;   //场计数器
    wire                add_cnt_v,end_cnt_v; 

    wire                DE  ;   //有效显示区域 

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt_h <= 0;
        end 
        else if(add_cnt_h)begin 
            if(end_cnt_h)begin 
                cnt_h <= 0;
            end
            else begin 
                cnt_h <= cnt_h + 1;
            end 
        end
        else begin 
            cnt_h <= cnt_h;
        end 
    end 
    assign add_cnt_h = 1;       //上电之后开始扫描
    assign end_cnt_h = add_cnt_h && cnt_h == `H_TOTAL - 1 ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt_v <= 0;
        end 
        else if(add_cnt_v)begin 
            if(end_cnt_v)begin 
                cnt_v <= 0;
            end
            else begin 
                cnt_v <= cnt_v + 1;
            end 
        end
        else begin 
            cnt_v <= cnt_v;
        end 
    end 
    assign add_cnt_v = end_cnt_h;
    assign end_cnt_v = add_cnt_v && cnt_v == `V_TOTAL - 1 ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            hsync <= 0;
        end 
        else if(cnt_h == `H_SP - 1)begin 
            hsync <= 1;
        end 
        else if(end_cnt_h)begin 
            hsync <= 0;
        end
        else begin 
            hsync <= hsync;
        end 
    end

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            vsync <= 0;
        end 
        else if(end_cnt_h && cnt_v == `V_SP - 1)begin 
            vsync <= 1;
        end 
        else if(end_cnt_v)begin 
            vsync <= 0;
        end
        else begin 
            vsync <= vsync;
        end 
    end

    assign DE = ((cnt_h > `H_SP + `H_BP - 1) && (cnt_h <= `H_SP + `H_BP + `H_AV - 1)) 
              && ((cnt_v > `V_SP + `V_BP - 1) && (cnt_v <= `V_SP + `V_BP + `V_AV - 1));

    // 请求提前一拍产生  因为前面FIFO前显模式 
    assign vga_rdreq = ((cnt_h > `H_SP + `H_BP - 2) && (cnt_h <= `H_SP + `H_BP + `H_AV - 2)) 
                    && ((cnt_v > `V_SP + `V_BP - 1) && (cnt_v <= `V_SP + `V_BP + `V_AV - 1));
  
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            rgb_data <= 0;
        end 
        else if(DE)begin 
            rgb_data <= vga_data;
        end 
        else begin 
            rgb_data <= 0;
        end 
    end

endmodule