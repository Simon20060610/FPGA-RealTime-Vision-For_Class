`include "../param.v"
module capture(
    input                   rst_n       ,
    input                   cfg_done    ,   //cfg模块传递过来的配置完成信号
    //ov5640
    input                   clk         ,   //pclk 84m
    input                   vsync       ,   //帧/场同步信号
    input                   href        ,   //行有效
    input           [7:0]   din         ,   //像素字节 第一字节 R5G3   第二个字节 G3B5
    //SDRAM（或者图像处理模块）
    output reg      [15:0]  pixel_data  ,   //RGB565数据
    output reg              pixel_vld   ,   //数据有效信号
    output reg              sop         ,   //帧头
    output reg              eop             //帧尾
);

    reg                     vsync_r0,vsync_r1;
    wire                    pedge       ;
    reg                     flag        ;   //一帧数据传输标志

    reg             [11:0]  cnt_h       ;   //水平方向计数器 2个pclk才是一个像素点  计数1280*2
    wire                    add_cnt_h,end_cnt_h;

    reg             [9:0]   cnt_v       ;   //垂直方向计数器 720
    wire                    add_cnt_v,end_cnt_v;

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            vsync_r0 <= 0;
            vsync_r1 <= 0;
        end
        else begin
            vsync_r0 <= vsync;  //同步到时钟上升沿
            vsync_r1 <= vsync_r0;   //r0在下一个时钟周期上升沿 给到r1
        end
    end
    assign pedge = vsync_r0 & ~vsync_r1;    //上升沿

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            flag <= 0;
        end
        else if(pedge && cfg_done)begin //检测到帧同步上升沿 并且 寄存器配置完成
            flag <= 1;                  //开始传输数据
        end
        else if(end_cnt_v)begin         //一帧数据传输完成
            flag <= 0;                  //传输结束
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
    assign add_cnt_h = flag && href;    //传输数据中 并且行有效的时候
    assign end_cnt_h = add_cnt_h && cnt_h == `H_AV * 2 - 1;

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
    assign add_cnt_v = end_cnt_h;       //水平方向计数完成 垂直方向加一
    assign end_cnt_v = add_cnt_v && cnt_v == `V_AV - 1;

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            pixel_data <= 16'd0;
            pixel_vld  <= 1'd0;
            sop        <= 1'd0;
            eop        <= 1'd0;
        end
        else begin
            pixel_data <= {pixel_data[7:0],din};    //每一个舍弃掉高8位 新的数据放到低8位
            pixel_vld  <= add_cnt_h && cnt_h[0];    //2pclk才会有效一个数据 奇数的时候才是有效数据
            sop        <= add_cnt_h && cnt_h == 1 && cnt_v == 0;    //第一行的第一个数据
            eop        <= end_cnt_v;                //最后一个数据
        end
    end

endmodule
