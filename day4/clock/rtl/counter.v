module counter(
    input clk,
    input rst_n,
    output reg [5:0] cnt_s,//60s计数器
    output reg [5:0] cnt_m,//60m计数器
    output reg [4:0] cnt_h //24h计数器
);
    parameter TIME_1S=26'd50_000_000;  //50MHz时钟下1s=50_000_000个周期

    reg [25:0] cnt;//1s计数器
    wire add_cnt,end_cnt;

    wire add_cnt_s,end_cnt_s;
    wire add_cnt_m,end_cnt_m;
    wire add_cnt_h,end_cnt_h;

    //上电初值：从 23:59:55 开始计时（上板下载后先显示23:59:55）
    initial begin
        cnt_s = 6'd55;
        cnt_m = 6'd59;
        cnt_h = 5'd23;
    end

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt <= 0;
        end 
        else if(add_cnt)begin 
            if(end_cnt)begin 
                cnt <= 0;
            end 
            else begin 
                cnt <= cnt + 1;
            end 
        end 
        else begin 
            cnt <= cnt;
        end 
    end 
    
    assign add_cnt = 1;
    assign end_cnt = add_cnt && cnt == TIME_1S - 1;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt_s <= 6'd55;
        end 
        else if(add_cnt_s)begin 
            if(end_cnt_s)begin 
                cnt_s <= 0;
            end 
            else begin 
                cnt_s <= cnt_s + 1;
            end 
        end 
        else begin 
            cnt_s <= cnt_s;
        end 
    end 
    
    assign add_cnt_s = end_cnt;
    assign end_cnt_s = add_cnt_s && cnt_s == 59 ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt_m <= 6'd59;
        end 
        else if(add_cnt_m)begin 
            if(end_cnt_m)begin 
                cnt_m <= 0;
            end 
            else begin 
                cnt_m <= cnt_m + 1;
            end 
        end 
        else begin 
            cnt_m <= cnt_m;
        end 
    end 
    
    assign add_cnt_m = end_cnt_s;
    assign end_cnt_m = add_cnt_m && cnt_m == 59 ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt_h <= 5'd23;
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
    
    assign add_cnt_h = end_cnt_m;
    assign end_cnt_h = add_cnt_h && cnt_h == 23 ;
    
endmodule
