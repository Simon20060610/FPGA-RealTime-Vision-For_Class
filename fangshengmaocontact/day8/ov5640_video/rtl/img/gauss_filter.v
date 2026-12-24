module gauss_filter(
    input           clk         ,   //pclk 
    input           rst_n       ,
    input           din_sop     ,
    input           din_eop     ,
    input           din_vld     ,
    input   [7:0]   din         ,   //灰度输入
    output          dout_sop    ,
    output          dout_eop    ,
    output          dout_vld    ,
    output  [7:0]   dout            //经过了高斯滤波 灰度输出
);

    wire    [7:0]   taps0       ;
    wire    [7:0]   taps1       ;
    wire    [7:0]   taps2       ;

    //第一行 
    reg     [7:0]   line1_1     ;   
    reg     [7:0]   line1_2     ;
    reg     [7:0]   line1_3     ;
    //第二行 
    reg     [7:0]   line2_1     ;
    reg     [7:0]   line2_2     ;
    reg     [7:0]   line2_3     ;
    //第三行 
    reg     [7:0]   line3_1     ;
    reg     [7:0]   line3_2     ;
    reg     [7:0]   line3_3     ;

    reg     [10:0]   sum_1       ;   //第一行加和结果 
    reg     [10:0]   sum_2       ;   //第二行加和结果 
    reg     [10:0]   sum_3       ;   //第三行加和结果 

    reg     [11:0]  sum         ;   //3行总共加起来的结果 


    //流水线设计 
    //1.缓存数据进入shift  2.得到3*3 9个像素的数据 3.和行卷积模板进行卷积 4.每行加和 
    reg     [2:0]   sop         ;
    reg     [2:0]   eop         ;
    reg     [2:0]   vld         ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sop <= 0;
            eop <= 0;
            vld <= 0;
        end 
        else begin 
            sop <= {sop[1:0],din_sop};      //打三拍 
            eop <= {eop[1:0],din_eop};
            vld <= {vld[1:0],din_vld};            
        end 
    end

    //第二拍 
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            line1_1 <= 0; line2_1 <= 0; line3_1 <= 0;
            line1_2 <= 0; line2_2 <= 0; line3_2 <= 0;
            line1_3 <= 0; line2_3 <= 0; line3_3 <= 0;
        end 
        else if(vld[0])begin 
            line1_1 <= taps0; line1_2 <= line1_1;line1_3 <= line1_2;
            line2_1 <= taps1; line2_2 <= line2_1;line2_3 <= line2_2;
            line3_1 <= taps2; line3_2 <= line3_1;line3_3 <= line3_2;
        end 
        else begin 
            line1_1 <= line1_1; line1_2 <= line1_2; line1_3 <= line1_3;
            line2_1 <= line2_1; line2_2 <= line2_2; line2_3 <= line2_3;
            line3_1 <= line3_1; line3_2 <= line3_2; line3_3 <= line3_3;   
        end 
    end

    //第三拍 每行进行卷积加和 
    //高斯滤波 卷积模板 
    //[1 2 1]
    //[2 4 2]
    //[1 2 1]
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sum_1 <= 0;
            sum_2 <= 0;
            sum_3 <= 0;
        end 
        else if(vld[1])begin 
            // sum_1 <= line1_1 + line1_2 * 2 + line1_3;
            sum_1 <= {2'b0,line1_1} + {1'b0,line1_2,1'b0} + {2'b0,line1_3};
            sum_2 <= {1'b0,line2_1,1'b0} + {line2_2,2'b0} + {1'b0,line2_3,1'b0};
            sum_3 <= {2'b0,line3_1} + {1'b0,line3_2,1'b0} + {2'b0,line3_3};
        end 
        else begin 
            sum_1 <= sum_1;
            sum_2 <= sum_2;
            sum_3 <= sum_3;         
        end 
    end

    //第四拍 加和3行的数据 
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sum <= 0;
        end 
        else if(vld[2])begin 
            sum <= sum_1 + sum_2 + sum_3;
        end 
        else begin 
            sum <= sum;
        end 
    end


    gs_shift	gs_shift_inst (
    	.aclr       (~rst_n     ),
    	.clken      (din_vld    ),      //第一拍 缓存数据进入shift 
    	.clock      (clk        ),
    	.shiftin    (din        ),
    	.shiftout   (           ),
    	.taps0x     (taps0      ),
    	.taps1x     (taps1      ),
    	.taps2x     (taps2      )
    );

    //第四拍的时候输出结果 
    assign dout_sop = sop[2];
    assign dout_eop = eop[2];
    assign dout_vld = vld[2];
    assign dout     = sum[4+:8];        //缩小16倍  11：4


endmodule