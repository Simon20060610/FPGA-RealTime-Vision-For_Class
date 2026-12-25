module gray( 
    input               clk         ,   //pclk 
    input               rst_n       ,
    //capture 传递进来
    input       [15:0]  pixel_data  ,   //RGB565数据 
    input               pixel_vld   ,   //数据有效信号 
    input               sop         ,   //帧头
    input               eop         ,   //帧尾
    //传递给gauss
    output      [7:0]   gray_data   ,   //8位的灰度图像 
    output              gray_vld    ,
    output              gray_sop    ,
    output              gray_eop        
);
    //RGB565 -> RGB888 -> 加权平均值 -> 每一个分量加起来 
    //流水线设计 ： 一个时钟周期完成一部计算操作  
    //打拍延时2拍 
    reg     [1:0]       vld_r,sop_r,eop_r       ;  
    reg     [7:0]       data_r,data_g,data_b    ;   //rgb888的数据
    reg     [17:0]      pix_r,pix_g,pix_b       ;   //加权之后的颜色数据  
    reg     [19:0]      sum                     ;   //加权之后求和  

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            vld_r <= 2'b00;
            sop_r <= 2'b00;
            eop_r <= 2'b00;
        end 
        else begin 
            vld_r <= {vld_r[0],pixel_vld};   
            sop_r <= {sop_r[0],sop      };   
            eop_r <= {eop_r[0],eop      };              
        end 
    end
    //pixel_vld vld_r[0] vld_r[1]  一共三拍    

    //第一拍 RGB565 -> RGB888
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            data_r <= 0; data_g <= 0; data_b <= 0;
        end 
        else if(pixel_vld)begin 
            data_r <= {pixel_data[15:11],pixel_data[13:11]};    //带补偿位 r5r4r3r2r1r3r2r1 拼接成8位数据
            data_g <= {pixel_data[10:5],pixel_data[6:5]}; 
            data_b <= {pixel_data[4:0],pixel_data[2:0]};
        end 
        else begin 
            data_r <= data_r;  
            data_g <= data_g;  
            data_b <= data_b;        
        end 
    end
    
    // gary = 0.299 * r + 0.587 * g + 0.114 * b 
    // gary = 306 * r + 601 * g + 116 * b  整体放大1024倍 
    //第二拍  RGB888 -> 加权平均值
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            pix_r <= 0; pix_g <= 0; pix_b <= 0;
        end 
        else if(vld_r[0])begin 
            pix_r <= 306 * data_r;
            pix_g <= 601 * data_g;
            pix_b <= 116 * data_b;
        end 
        else begin 
            pix_r <= pix_r ;
            pix_g <= pix_g ;
            pix_b <= pix_b ;        
        end 
    end

    //第三拍 每一个分量加起来
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sum <= 0;
        end 
        else if(vld_r[1])begin 
            sum <= pix_r + pix_g + pix_b;
        end 
        else begin 
            sum <= sum;
        end 
    end

    //第三拍运算完成之后 才输出结果
    assign gray_data = sum[17:10];  //缩小1024倍   sum[10+:8]
    assign gray_vld  = vld_r[1];
    assign gray_sop  = sop_r[1];
    assign gray_eop  = eop_r[1];


endmodule  