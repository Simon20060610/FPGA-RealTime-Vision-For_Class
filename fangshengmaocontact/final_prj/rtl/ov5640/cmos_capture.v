`include "../param.v"
module cmos_capture (
    input               clk         ,   //pclk 84m
    input               rst_n       ,
    input               cfg_done    ,
    input               vsync       ,
    input               href        ,
    input       [7:0]   din         ,   //像素字节  第一个字节 R5 G3 第二个字节G3 B5
    output  reg [15:0]  pixel_data  ,   //rgb565
    output  reg         pixel_vld   ,   //输出有效
    output  reg         sop         ,   //帧头
    output  reg         eop             //帧尾
);

    //水平方向像素个数计数器 2个pclk传一个像素
    reg     [11:0]      cnt_h       ;
    wire                add_cnt_h   ;
    wire                end_cnt_h   ;
    //垂直方向计数器 
    reg     [9:0]       cnt_v       ;
    wire                add_cnt_v   ;
    wire                end_cnt_v   ;

    reg                 flag        ;//一帧数据传输的标志 
    reg     [1:0]       vsync_r     ;//打拍
    wire                pedge       ; //上升沿

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            vsync_r <= 2'b00;
        end 
        else begin 
            vsync_r <= {vsync_r[0],vsync};
        end 
    end

    assign pedge = vsync_r[0] & ~vsync_r[1];

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            flag <= 0;
        end 
        else if(cfg_done && pedge)begin     
            flag <= 1;
        end 
        else if(end_cnt_v)begin 
            flag <= 0;
        end
        else begin 
            flag <= flag;
        end 
    end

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
    assign add_cnt_h = flag & href;
    assign end_cnt_h = add_cnt_h && cnt_h == `H_AV*2 - 1 ;  //2个pck才是一个像素数据 所以要乘2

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
    assign end_cnt_v = add_cnt_v && cnt_v == `V_AV - 1 ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            pixel_data <= 16'd0;
            pixel_vld  <= 1'd0;
            sop        <= 1'd0;
            eop        <= 1'd0;
        end 
        else begin 
            pixel_data <= {pixel_data[7:0],din};
            pixel_vld <= add_cnt_h && cnt_h[0];
            sop <= add_cnt_h && cnt_v == 0 && cnt_h == 1;    //第一行第一个像素数据
            eop <= end_cnt_v;   //最后一个数据
        end 
    end



    
endmodule