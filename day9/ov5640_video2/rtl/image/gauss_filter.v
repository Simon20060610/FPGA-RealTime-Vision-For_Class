module gauss_filter( 
    input               clk         ,
    input               rst_n       ,
    //gray传递过来的
    input       [7:0]   gray_data   ,   //8位的灰度图像 
    input               gray_vld    ,
    input               gray_sop    ,
    input               gray_eop    ,
    //传递给binary
    output      [7:0]   gs_data     ,   //8位经过了高斯滤波的灰度图像 
    output              gs_vld      ,
    output              gs_sop      ,
    output              gs_eop              
);

    //流水线设计 
    //1.缓存数据进入shift 2.得到3*3像素数据 3.每一行进行卷积加和 4.3行全部加起来
    reg     [2:0]       vld_r,sop_r,eop_r;

    wire    [7:0]       taps0x  ;
    wire    [7:0]       taps1x  ;
    wire    [7:0]       taps2x  ;

    reg     [7:0]       line1_1,line1_2,line1_3;    //第一行 三个数据 
    reg     [7:0]       line2_1,line2_2,line2_3;    //第二行 三个数据 
    reg     [7:0]       line3_1,line3_2,line3_3;    //第三行 三个数据 

    reg     [10:0]      sum_1,sum_2,sum_3;  //每一行的数据卷积之后的结果 
    reg     [12:0]      sum;                //3行全部加起来的结果  

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            vld_r <= 0; sop_r <= 0; eop_r <= 0;
        end 
        else begin 
            vld_r <= {vld_r[1:0],gray_vld};
            sop_r <= {sop_r[1:0],gray_sop};
            eop_r <= {eop_r[1:0],gray_eop};
        end 
    end
    //1.gray_vld 2.vld_r[0] 3.vld_r[1] 4.vld_r[2]

    //第二拍 得到3*3像素数据 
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

    //第三拍 每一行进行卷积加和
    //    [ 1 2 1 ]      高斯滤波   放大了16倍
    //    [ 2 4 2 ]
    //    [ 1 2 1 ]
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sum_1 <= 0; sum_2 <= 0; sum_3 <= 0;
        end 
        else if(vld_r[1])begin 
            sum_1 <= line1_1 + {line1_2,1'b0} + line1_3;
            sum_2 <= {line2_1,1'b0} + {line2_2,2'b00} + {line2_3,1'b0};
            sum_3 <= line3_1 + {line3_2,1'b0} + line3_3;
        end 
        else begin 
            sum_1 <= sum_1;
            sum_2 <= sum_2;
            sum_3 <= sum_3;         
        end 
    end

    //第四拍 3行数据 全部加起来
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            sum <= 0;
        end 
        else if(vld_r[2])begin 
            sum <= sum_1 + sum_2 + sum_3;
        end 
        else begin 
            sum <= sum;
        end 
    end

    gs_shfit	gs_shfit_inst (
	    .aclr       (~rst_n     ),
        .clken      (gray_vld   ),  //第一拍 缓存数据进入到vld 
	    .clock      (clk        ),
	    .shiftin    (gray_data  ),
	    .shiftout   (),
	    .taps0x     (taps0x     ),
	    .taps1x     (taps1x     ),
	    .taps2x     (taps2x     )
	);

    //第四拍 完成运算之后 进行输出 
    assign gs_data = sum[11:4]; //sum[4+:8]    缩小16倍
    assign gs_vld  = vld_r[2] ;
    assign gs_sop  = sop_r[2] ;
    assign gs_eop  = eop_r[2] ;

endmodule