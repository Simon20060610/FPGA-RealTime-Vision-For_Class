module sobel( 
    input               clk         ,
    input               rst_n       ,
    //binary输入过来的
    input               bin_data    ,   //输出二值化的像素点
    input               bin_vld     ,
    input               bin_sop     ,
    input               bin_eop     ,
    //输出image_top 
    output              sobel_data  ,   
    output              sobel_vld   ,
    output              sobel_sop   ,
    output              sobel_eop     
);

    //流水线设计 5拍 
    //1.缓存数据到shift  2.得到3*3的数据 3.水平垂直方向进行卷积 4.水平垂直每行进行加和 5.水平和垂直运算进行相加
    reg     [3:0]       vld_r,sop_r,eop_r;
    wire                taps0x,taps1x,taps2x;
    reg                 line1_1,line1_2,line1_3;  
    reg                 line2_1,line2_2,line2_3;
    reg                 line3_1,line3_2,line3_3;

    reg     [2:0]       sum_x1,sum_x3;  //水平方向 第一列 第三列 
    reg     [2:0]       sum_y1,sum_y3;  //垂直方向 第一行 第三行 
    reg     [2:0]       x,y;            //水平方向与 垂直方向 计算出来的绝对值    
    reg     [3:0]       sobel_g;        //边缘检测的值

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            vld_r <= 0; sop_r <= 0; eop_r <= 0;
        end 
        else begin 
            vld_r <= {vld_r[2:0],bin_vld};
            sop_r <= {sop_r[2:0],bin_sop};
            eop_r <= {eop_r[2:0],bin_eop};
        end 
    end

    //第二拍 得到3*3卷积数据 
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            line1_1 <= 0; line1_2 <= 0; line1_3 <= 0;
            line2_1 <= 0; line2_2 <= 0; line2_3 <= 0;
            line3_1 <= 0; line3_2 <= 0; line3_3 <= 0;
        end 
        else if(vld_r[0])begin 
            line1_1 <= taps0x; line1_2 <= line1_1; line1_3 <= line1_2;
            line2_1 <= taps1x; line2_2 <= line2_1; line2_3 <= line2_2;
            line3_1 <= taps2x; line3_2 <= line3_1; line3_3 <= line3_2;
        end 
        else begin 
            line1_1 <= line1_1; line1_2 <= line1_2; line1_3 <= line1_3;
            line2_1 <= line2_1; line2_2 <= line2_2; line2_3 <= line2_3;
            line3_1 <= line3_1; line3_2 <= line3_2; line3_3 <= line3_3;
        end 
    end

    //第三拍 sobel卷积 
    //   x 方向                y方向 
    //  [-1 0 1 ]          [-1 -2 -1 ]
    //  [-2 0 2 ]          [ 0  0  0 ]
    //  [-1 0 1 ]          [ 1  2  1 ]
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sum_x1 <= 0; sum_x3 <= 0; sum_y1 <= 0; sum_y3 <= 0;
        end 
        else if(vld_r[1])begin 
            sum_x1 <= line1_1 + {line2_1,1'b0} + line3_1;//第一列
            sum_x3 <= line1_3 + {line2_3,1'b0} + line3_3;//第三列
            sum_y1 <= line1_1 + {line1_2,1'b0} + line1_3;//第一行
            sum_y3 <= line3_1 + {line3_2,1'b0} + line3_3;//第三列
        end 
        else begin 
            sum_x1 <= sum_x1; sum_x3 <= sum_x3; sum_y1 <= sum_y1; sum_y3 <= sum_y3;
        end 
    end

    //第四拍 水平垂直每行进行加和   
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            x <= 0; y <= 0;
        end 
        else if(vld_r[2])begin 
            x <= (sum_x1 > sum_x3) ? (sum_x1 - sum_x3) : (sum_x3 - sum_x1); //大的减去小的  求绝对值
            y <= (sum_y1 > sum_y3) ? (sum_y1 - sum_y3) : (sum_y3 - sum_y1);
        end 
        else begin 
            x <= x ; y <= y;
        end 
    end

    //第五拍 计算出sobel边缘值
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sobel_g <= 0;
        end 
        else if(vld_r[3])begin 
            sobel_g <= x + y;
        end 
        else begin 
            sobel_g <= sobel_g;
        end 
    end

    sobel_shift	sobel_shift_inst (
	    .aclr       (~rst_n     ),
	    .clken      (bin_vld    ),  //第一拍
	    .clock      (clk        ),
	    .shiftin    (bin_data   ),
	    .shiftout   (),
	    .taps0x     (taps0x     ),
	    .taps1x     (taps1x     ),
	    .taps2x     (taps2x     )
	);

    //第五拍计算完成之后才进行输出 
    //0没有边缘  1-2 细微边缘 3-4中等强度边缘 5-8明显边缘 8-12强烈边缘 
    assign sobel_data = sobel_g >= 3 ? 1 : 0;   //sobel阈值 
    assign sobel_vld  = vld_r[3];
    assign sobel_sop  = sop_r[3];
    assign sobel_eop  = eop_r[3];

endmodule