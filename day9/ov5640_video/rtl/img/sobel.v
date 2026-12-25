module sobel(
    input               clk         ,   //pclk 
    input               rst_n       ,
    input               din_sop     ,
    input               din_eop     ,
    input               din_vld     ,
    input               din         ,   //二值化的输入 
    output              dout_sop    ,
    output              dout_eop    ,
    output              dout_vld    ,
    output              dout            //二值化结果输出 
);

    wire                taps0   ;
    wire                taps1   ;
    wire                taps2   ;

    //第一行 
    reg                 line1_1     ; 
    reg                 line1_2     ;
    reg                 line1_3     ;
    //第二行 
    reg                 line2_1     ;
    reg                 line2_2     ;
    reg                 line2_3     ;
    //第三行 
    reg                 line3_1     ;
    reg                 line3_2     ;
    reg                 line3_3     ;

    reg     [2:0]       sum_x1      ;
    reg     [2:0]       sum_x3      ;
    reg     [2:0]       sum_y1      ;
    reg     [2:0]       sum_y3      ;

    reg     [2:0]       x_abs       ;
    reg     [2:0]       y_abs       ;

    reg     [3:0]       g           ;   //sobel算子值 

    reg     [3:0]       sop,eop,vld ;
    //流水线设计 5拍
    //1.传入shift里面 2.得到每一行得数据 3.每一行进行卷积 4. 每一行进行加和 5.水平和垂直 加和 
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sop <= 0;
            eop <= 0;
            vld <= 0;
        end 
        else begin 
            sop <= {sop[2:0],din_sop};
            eop <= {eop[2:0],din_eop};
            vld <= {vld[2:0],din_vld};            
        end 
    end

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            line1_1 <= 0;line1_2 <= 0; line1_3 <= 0;
            line2_1 <= 0;line2_2 <= 0; line2_3 <= 0;
            line3_1 <= 0;line3_2 <= 0; line3_3 <= 0;
        end 
        else if(vld[0])begin 
            line1_1 <= taps0;line1_2 <= line1_1;line1_3 <= line1_2;
            line2_1 <= taps1;line2_2 <= line2_1;line2_3 <= line2_2;
            line3_1 <= taps2;line3_2 <= line3_1;line3_3 <= line3_2;            
        end 
        else begin 
            line1_1 <= line1_1;line1_2 <= line1_2;line1_3 <= line1_3;
            line2_1 <= line2_1;line2_2 <= line2_2;line2_3 <= line2_3;
            line3_1 <= line3_1;line3_2 <= line3_2;line3_3 <= line3_3;            
        end 
    end

    //3. sobel卷积 
    //   x方向                  y方向          
    //[-1  0  1]             [-1 -2 -1]     
    //[-2  0  2]             [0   0  0]     
    //[-1  0  1]             [1   2  1]     
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sum_x1 <= 0;
            sum_x3 <= 0;
            sum_y1 <= 0;
            sum_y3 <= 0;
        end 
        else if(vld[1])begin 
            sum_x1 <= {2'b0,line1_1} + {1'b0, line2_1,1'b0} + {2'b0,line3_1};
            sum_x3 <= {2'b0,line1_3} + {1'b0, line2_3,1'b0} + {2'b0,line3_3};
            sum_y1 <= {2'b0,line1_1} + {1'b0, line1_2,1'b0} + {2'b0,line1_3};
            sum_y1 <= {2'b0,line3_1} + {1'b0, line3_2,1'b0} + {2'b0,line3_3};
        end 
        else begin 
            sum_x1 <= sum_x1;
            sum_x3 <= sum_x3;
            sum_y1 <= sum_y1;
            sum_y1 <= sum_y1;          
        end 
    end

    //4.运算结果 取绝对值 
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            x_abs <= 0;
            y_abs <= 0;
        end 
        else if(vld[2])begin 
            x_abs <= (sum_x1 > sum_x3) ? (sum_x1 - sum_x3) : (sum_x3 - sum_x1);
            y_abs <= (sum_y1 > sum_y3) ? (sum_y1 - sum_y3) : (sum_y3 - sum_y1);            
        end 
        else begin 
            x_abs <= x_abs;
            y_abs <= y_abs;         
        end 
    end

    //5.绝对值相加 
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            g <= 0;
        end 
        else if(vld[3])begin 
            g <= x_abs + y_abs;     //绝对值相加 近似看作平方相加开根号
        end 
        else begin 
            g <= g;
        end 
    end
    //0 平坦没有变化 1-2稍微的变化 可能是噪音 
    //3-4 中等强度的变化  5-8 明显的边缘   9 - 12强烈的边缘 

    assign dout_sop = sop[3];
    assign dout_eop = eop[3];
    assign dout_vld = vld[3];
    assign dout     = g >= 3;   //sobel阈值 



    sobel_shift	sobel_shift_inst (
    	.aclr       (~rst_n     ),
    	.clken      (din_vld    ),
    	.clock      (clk        ),
    	.shiftin    (din        ),
    	.shiftout   (           ),
    	.taps0x     (taps0      ),
    	.taps1x     (taps1      ),
    	.taps2x     (taps2      )
    );




endmodule