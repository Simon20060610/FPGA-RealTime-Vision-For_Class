module sdram_ctrl(
    input                   clk                 ,   //100m 
    input                   clk_in              ,   //ov5640 84m
    input                   clk_out             ,   //vga 75m
    input                   rst_n               ,
    //capture
    input       [15:0]      pixel_din           ,   //输入进来的像素数据
    input                   pixel_dinvld        ,
    input                   sop                 ,  
    input                   eop                 ,
    //vga
    input                   rdreq               ,
    output      [15:0]      pixel_dout          ,   //输出给vga的rgb565数据
    output                  pixel_doutvld       ,
    //avs 输入输出方向交换 
	output      [23:0]      avs_address         ,   //地址 {bank[1],row[12:0],bank[0],cols[8:0]}
	output      [1:0]       avs_byteenable_n    ,   //字节使能信号 
	output                  avs_chipselect      ,   //片选 
	output      [15:0]      avs_writedata       ,   //写数据 -> 传输给sdram 
	output                  avs_read_n          ,   //读使能 低有效
	output                  avs_write_n         ,   //写使能 低有效
	input       [15:0]      avs_readdata        ,   //读数据  从sdram读出来的数据 
	input                   avs_readdatavalid   ,   //读数据有效的信号 
	input                   avs_waitrequest         //等待信号 

);

    parameter   IDLE    =   4'b0001     ,
                WRITE   =   4'b0010     ,
                READ    =   4'b0100     ,
                DONE    =   4'b1000     ;

    parameter   BURST_LENTH = 512       ;       //突发长度  

    parameter   UP_VALUE = 1400     ,
                LOW_VALUE = 600     ;

    reg     [3:0]       state_c,state_n ;

    wire                idle2write      ;
    wire                idle2read       ;
    wire                write2done      ;
    wire                read2done       ;

    reg                 wr_flag         ;   //突发写sdram标志 
    reg                 rd_flag         ;   //突发读sdram标志
    reg                 last_flag       ;   //上一次的标志 0w 1r
    reg                 prior_flag      ;   //读写突发优先级标志 0w 1r
                            
    reg     [9:0]       cnt_burst       ;
    wire                add_cnt_burst,end_cnt_burst;

    reg     [1:0]       wr_bank         ;
    reg     [21:0]      wr_addr         ;   //{row[12:0],col[8:0]}
    wire                add_wr_addr     ;
    wire                end_wr_addr     ;

    reg     [1:0]       rd_bank         ;
    reg     [21:0]      rd_addr         ;   //{row[12:0],col[8:0]}
    wire                add_rd_addr     ;
    wire                end_rd_addr     ;

    reg                 wr_finish_flag  ;   //一帧写完的标志 写完一帧拉高 bank切换时重置
    reg     [1:0]       wr_finish_flag_r;   //跨时钟域同步传输寄存器
    reg                 wr_wrfifo_flag  ;

    wire                wrfifo_rdreq    ;
    wire                wrfifo_wrreq    ;
    wire    [15:0]      wrfifo_q        ;
    wire                wrfifo_rdempty  ;
    wire                wrfifo_wrfull   ;
    wire    [10:0]      wrfifo_rdusedw  ;
    wire    [10:0]      wrfifo_wrusedw  ;

    wire                rdfifo_rdreq    ;
    wire                rdfifo_wrreq    ;
    wire    [15:0]      rdfifo_q        ;
    wire                rdfifo_rdempty  ;
    wire                rdfifo_wrfull   ;
    wire    [10:0]      rdfifo_wrusedw  ;
    wire    [10:0]      rdfifo_rdusedw  ;

    //写FIFO
    wr_fifo	wr_fifo_inst (
    	.aclr       (~rst_n             ),
    	.data       (pixel_din          ),
    	.rdclk      (clk                ),
    	.rdreq      (wrfifo_rdreq       ),
    	.wrclk      (clk_in             ),
    	.wrreq      (wrfifo_wrreq       ),
    	.q          (wrfifo_q           ),
    	.rdempty    (wrfifo_rdempty     ),
    	.rdusedw    (wrfifo_rdusedw     ),
    	.wrfull     (wrfifo_wrfull      ),
        .wrusedw    (wrfifo_wrusedw     )
    );
    assign wrfifo_wrreq = ~wrfifo_wrfull && pixel_dinvld && (wr_wrfifo_flag || (~wr_finish_flag_r[1] && sop));
    assign wrfifo_rdreq = ~wrfifo_rdempty && state_c == WRITE && ~avs_waitrequest;

    //读FIFO
    rd_fifo	rd_fifo_inst (
    	.aclr       (~rst_n             ),
    	.data       (avs_readdata       ),
    	.rdclk      (clk_out            ),
    	.rdreq      (rdfifo_rdreq       ),
    	.wrclk      (clk                ),
    	.wrreq      (rdfifo_wrreq       ),
    	.q          (rdfifo_q           ),
    	.rdempty    (rdfifo_rdempty     ),
        .rdusedw    (rdfifo_rdusedw     ),
    	.wrfull     (rdfifo_wrfull      ),
    	.wrusedw    (rdfifo_wrusedw     )
        
    );
    assign rdfifo_wrreq = ~rdfifo_wrfull && avs_readdatavalid;
    assign rdfifo_rdreq = ~rdfifo_rdempty && rdreq;    
    
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            state_c <= IDLE;
        end 
        else begin 
            state_c <= state_n;
        end 
    end

    always @(*)begin 
        case(state_c)
            IDLE    :   if(idle2write)
                            state_n = WRITE;
                        else if(idle2read)
                            state_n = READ;
                        else 
                            state_n = state_c;
            WRITE   :   if(write2done)
                            state_n = DONE;
                        else 
                            state_n = state_c;
            READ    :   if(read2done)
                            state_n = DONE;
                        else 
                            state_n = state_c;
            DONE    :   state_n = IDLE;
            default :   state_n = IDLE;
        endcase
    end

    assign idle2write = state_c == IDLE  && ~prior_flag && wrfifo_rdusedw >= BURST_LENTH;  
    assign idle2read  = state_c == IDLE  && prior_flag && rdfifo_wrusedw <= UP_VALUE ;  
    assign write2done = state_c == WRITE && end_cnt_burst ;  
    assign read2done  = state_c == READ  && end_cnt_burst ;  

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            wr_flag <= 0;
        end 
        else if(wrfifo_rdusedw >= BURST_LENTH)begin 
            wr_flag <= 1;
        end 
        else begin 
            wr_flag <= 0;
        end 
    end

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            rd_flag <= 0;
        end 
        else if(rdfifo_wrusedw < LOW_VALUE)begin 
            rd_flag <= 1;
        end 
        else if(rdfifo_wrusedw > UP_VALUE)begin 
            rd_flag <= 0;
        end 
        else begin 
            rd_flag <= rd_flag;
        end 
    end

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            last_flag <= 0;
        end 
        else if(write2done)begin 
            last_flag <= 0;     //上一次是写操作 
        end 
        else if(read2done)begin 
            last_flag <= 1;     //上一次是读操作 
        end
        else begin 
            last_flag <= last_flag;
        end 
    end

    //优先级标志 1.只写 2.只读  3.读写同时存在 (上次写本次读 上次读本次写)
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            prior_flag <= 0;
        end 
        //1.只写 2.读写同时存在 上次读
        else if((wr_flag && ~rd_flag) || (wr_flag && rd_flag && last_flag))begin         
            prior_flag <= 0;    //写优先
        end 
        //1.只读 2.读写同时存在 上次写
        else if((~wr_flag && rd_flag) || (wr_flag && rd_flag && ~last_flag))begin          
            prior_flag <= 1;    //读优先
        end 
        else begin 
            prior_flag <= prior_flag;
        end 
    end

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt_burst <= 0;
        end 
        else if(add_cnt_burst)begin 
            if(end_cnt_burst)begin 
                cnt_burst <= 0;
            end
            else begin 
                cnt_burst <= cnt_burst + 1;
            end 
        end
        else begin 
            cnt_burst <= cnt_burst;
        end 
    end 
    assign add_cnt_burst = (state_c == WRITE || state_c == READ) && ~avs_waitrequest;
    assign end_cnt_burst = add_cnt_burst && cnt_burst == BURST_LENTH - 1 ;

    //读写地址控制 BANK切换
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            wr_addr <= 0;
        end 
        else if(add_wr_addr)begin 
            if(end_wr_addr)begin 
                wr_addr <= 0;
            end
            else begin 
                wr_addr <= wr_addr + 1;
            end 
        end
        else begin 
            wr_addr <= wr_addr;
        end 
    end 
    assign add_wr_addr = state_c == WRITE && ~avs_waitrequest;
    assign end_wr_addr = add_wr_addr && wr_addr == 1280*720 -1 ;
    
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            rd_addr <= 0;
        end 
        else if(add_rd_addr)begin 
            if(end_rd_addr)begin 
                rd_addr <= 0;
            end
            else begin 
                rd_addr <= rd_addr + 1;
            end 
        end
        else begin 
            rd_addr <= rd_addr;
        end 
    end 
    assign add_rd_addr = state_c == READ && ~avs_waitrequest;
    assign end_rd_addr = add_rd_addr && rd_addr == 1280*720 -1 ;
    
    //BANK
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            wr_bank <= 2'b01;
            rd_bank <= 2'b10;
        end 
        else if(wr_finish_flag && end_rd_addr)begin //一帧写完 且当前读的这帧读完 切换bank
            wr_bank <= rd_bank;
            rd_bank <= wr_bank;
        end 
        else begin 
            wr_bank <= wr_bank;
            rd_bank <= rd_bank;            
        end 
    end
    
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            wr_finish_flag <= 0;
        end 
        else if(end_wr_addr)begin   //写完一帧
            wr_finish_flag <= 1;
        end 
        else if(wr_finish_flag && end_rd_addr)begin //bank切换重置
            wr_finish_flag <= 0;
        end 
        else begin 
            wr_finish_flag <= wr_finish_flag;
        end 
    end
    
    //丢帧 
    //什么时候丢帧 ：写完一帧 但是当前帧未读完 又来新的一帧 考虑什么时候可以向写fifo写数据
    //写fifo的写侧  使用pclk
    always @(posedge clk_in or negedge rst_n)begin 
        if(!rst_n)begin
            wr_wrfifo_flag <= 0;
        end 
        else if(~wr_finish_flag_r[1] && sop)begin 
            wr_wrfifo_flag <= 1;
        end 
        else if(eop)begin 
            wr_wrfifo_flag <= 0;
        end
        else begin 
            wr_wrfifo_flag <= wr_wrfifo_flag;
        end 
    end     

    //单比特信号 不是脉冲信号 跨时钟域同步 100m -> 84m 
    always @(posedge clk_in or negedge rst_n)begin 
        if(!rst_n)begin
            wr_finish_flag_r <= 2'b00;
        end 
        else begin 
            wr_finish_flag_r <= {wr_finish_flag_r[0],wr_finish_flag};
        end 
    end

    assign pixel_dout       = rdfifo_q;
    assign pixel_doutvld    = rdfifo_rdreq;       
    assign avs_byteenable_n = 2'b00;   
    assign avs_chipselect   = 1'b1;   
    assign avs_writedata    = wrfifo_q;   
    assign avs_read_n       = ~(state_c == READ);   
    assign avs_write_n      = ~(state_c == WRITE);   
    assign avs_address      = (state_c == WRITE) ? {wr_bank[1],wr_addr[21:9],wr_bank[0],wr_addr[8:0]} :
                                                {rd_bank[1],rd_addr[21:9],rd_bank[0],rd_addr[8:0]};

endmodule