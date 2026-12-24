module vga_interface( 
    input               clk     ,
    input               rst_n   ,
    output reg          hsync   ,   //行同步信号
    output reg          vsync   ,   //场同步信号
    output      [10:0]  pixel_x ,   //有效区域 横坐标
    output      [10:0]  pixel_y     //有效区域 纵坐标
);
    //行 
    parameter   H_SYNC   = 96   ,   //同步
                H_BACK   = 48   ,   //后沿
                H_ACTIVE = 640  ,   //有效区域
                H_FRONT  = 16   ,   //前沿
                H_TOTAL  = 800  ;   //总共
    //场
    parameter   V_SYNC   = 2    ,   
                V_BACK   = 33   ,   
                V_ACTIVE = 480  ,   
                V_FRONT  = 10   ,
                V_TOTAL  = 525  ;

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
    assign end_cnt_h = add_cnt_h && cnt_h == H_TOTAL - 1 ;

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
    assign end_cnt_v = add_cnt_v && cnt_v == V_TOTAL - 1 ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            hsync <= 0;
        end 
        else if(cnt_h == H_SYNC - 1)begin 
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
        else if(end_cnt_h && cnt_v == V_SYNC - 1)begin 
            vsync <= 1;
        end 
        else if(end_cnt_v)begin 
            vsync <= 0;
        end
        else begin 
            vsync <= vsync;
        end 
    end

    assign DE = ((cnt_h > H_SYNC + H_BACK - 1) && (cnt_h <= H_SYNC + H_BACK + H_ACTIVE - 1)) 
              && ((cnt_v > V_SYNC + V_BACK - 1) && (cnt_v <= V_SYNC + V_BACK + V_ACTIVE - 1));

    assign pixel_x = DE ? (cnt_h - H_SYNC - H_BACK) : 0;    //坐标从0开始
    assign pixel_y = DE ? (cnt_v - V_SYNC - V_BACK) : 0;


endmodule