module rgb565_gray(
    input           clk         ,   //pclk 
    input           rst_n       ,
    input           din_sop     ,
    input           din_eop     ,
    input           din_vld     ,
    input   [15:0]  din         ,   //rgb565
    output          dout_sop    ,
    output          dout_eop    ,
    output          dout_vld    ,
    output  [7:0]   dout            //灰度输出
);  

    //流水线设计  
    reg     [1:0]   sop     ;
    reg     [1:0]   eop     ;
    reg     [1:0]   vld     ;

    reg     [7:0]   data_r,data_g,data_b;
    reg     [17:0]  pix_r,pix_g,pix_b;
    reg     [19:0]  sum     ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sop <= 0;
            eop <= 0;
            vld <= 0;
        end 
        else begin 
            sop <= {sop[0],din_sop};    //舍弃最高位 数据拼接低位 
            eop <= {eop[0],din_eop};    //一个2级移位寄存器 
            vld <= {vld[0],din_vld};    //打两拍 以匹配三级流水得数据延迟          
        end 
    end

    //第一拍 rgb565 -> rgb888
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            data_r <= 0;
            data_g <= 0;
            data_b <= 0;
        end 
        else if(din_vld)begin 
            data_r <= {din[15:11],din[13:11]};  //补上数据 变成8位  带补偿 r5,r4,r3,r2,r1,r3,r2,r1
            data_g <= {din[10:5],din[6:5]};
            data_b <= {din[4:0],din[2:0]};            
        end 
        else begin 
            data_r <= data_r;
            data_g <= data_g;
            data_b <= data_b;           
        end 
    end

    //第二拍 加权乘法 
    //Gray(i,j)=0.299∗R(i,j)+0.587∗G(i,j)+0.114∗B(i,j)
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            pix_r <= 0;
            pix_g <= 0;
            pix_b <= 0;
        end 
        else if(vld[0])begin 
            pix_r <= data_r * 306;  //放大1024倍
            pix_g <= data_g * 601;
            pix_b <= data_b * 117;            
        end 
        else begin 
            pix_r <= pix_r;
            pix_g <= pix_g;
            pix_b <= pix_b;          
        end 
    end

    //第三拍 累加求和 以及输出
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sum <= 0;
        end 
        else if(vld[1])begin 
            sum <= pix_r + pix_g + pix_b;
        end 
        else begin 
            sum <= sum;
        end 
    end

    //第三拍的时候进行输出 
    assign dout_sop = sop[1];
    assign dout_eop = eop[1];
    assign dout_vld = vld[1];
    assign dout     = sum[10+:8];   //[17:10]  缩小1024倍

endmodule