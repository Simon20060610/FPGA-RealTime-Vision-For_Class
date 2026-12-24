`include "../param.v"
module sdram_ctrl #(
    parameter   BURST_LENTH = 512           ,   //突发长度
    parameter   UP_VALUE    = 1400          ,   //读fifo高阈值
    parameter   LOW_VALUE   = 600           ,   //读fifo低阈值
    parameter   FRAME_SIZE  = `H_AV * `V_AV     //单帧图像像素总数
)(
    input               clk                 ,   //100mhz 时钟
    input               clk_in              ,   //pclk 84m
    input               clk_out             ,   //vga模块时钟 720p 75m  (480p 25m)
    input               rst_n               ,
    //capture
    input       [15:0]  pixel_data          ,   //RGB565数据
    input               pixel_vld           ,   //数据有效信号
    input               sop                 ,   //帧头
    input               eop                 ,   //帧尾
    //vga
    input               vga_rdreq           ,   //请求信号
    output      [15:0]  vga_data            ,   //让vga显示的数据
    output              vga_vld             ,   //数据有效信号
    //avs 方向转换
    output      [23:0]  avs_address         ,   //地址 bank地址[23][9] 行[22:10] 列地址[8:0]
    output      [1:0]   avs_byteenable_n    ,   //字节使能
    output              avs_chipselect      ,   //片选信号
    output      [15:0]  avs_writedata       ,   //写的数据
    output              avs_read_n          ,   //读使能
    output              avs_write_n         ,   //写使能
    input       [15:0]  avs_readdata        ,   //读数据
    input               avs_readdatavalid   ,   //读数据有效信号
    input               avs_waitrequest         //等待请求信号
);

    //状态机状态定义
    localparam  IDLE  = 4'b0001 ,   //空闲
                WRITE = 4'b0010 ,   //写SDRAM
                READ  = 4'b0100 ,   //读SDRAM
                DONE  = 4'b1000 ;   //读写完成

    wire            idle2write  ;   //wrfifo数据量大于等于突发长度 且写优先级更高
    wire            idle2read   ;   //rdfifo数据量小于等于阈值 且读优先级更高
    wire            write2done  ;   //一次写突发完成
    wire            read2done   ;   //一次读突发完成

    reg     [3:0]   state_c, state_n    ;

    reg     [9:0]   cnt_burst           ;   //计数突发长度512
    wire            add_cnt_burst, end_cnt_burst;

    reg             wr_flag             ;   //突发写sdram标志
    reg             rd_flag             ;   //突发读sdram标志
    reg             last_flag           ;   //上一次是读还是写 (0:写 1:读)
    reg             prior_flag          ;   //读写突发优先级   (0:写优先 1:读优先)

    //地址进行设计
    reg     [1:0]   wr_bank             ;   //4个bank   00 01 10 11
    reg     [21:0]  wr_addr             ;   //行列地址  8192行 512列 {row[12:0], col[8:0]}
    wire            add_wr_addr, end_wr_addr;

    reg     [1:0]   rd_bank             ;   //4个bank   00 01 10 11
    reg     [21:0]  rd_addr             ;   //行列地址  8192行 512列 {row[12:0], col[8:0]}
    wire            add_rd_addr, end_rd_addr;

    reg             wr_finish_flag      ;   //一帧写完成标志 (clk 100MHz 域)
    reg     [1:0]   wr_finish_flag_r    ;   //同步到 clk_in 84MHz 域的两级打拍寄存器
    reg             wr_wrfifo_flag      ;   //允许当前帧写入 wrfifo 的标志

    //写fifo设计
    wire            wrfifo_rdreq        ;
    wire            wrfifo_wrreq        ;
    //写fifo使用
    wire    [15:0]  wrfifo_q            ;
    wire            wrfifo_rdempty      ;
    wire    [10:0]  wrfifo_rdusedw      ;
    wire            wrfifo_wrfull       ;
    wire    [10:0]  wrfifo_wrusedw      ;

    //读fifo设计
    wire            rdfifo_rdreq        ;
    wire            rdfifo_wrreq        ;
    //读fifo使用
    wire    [15:0]  rdfifo_q            ;
    wire            rdfifo_rdempty      ;
    wire    [10:0]  rdfifo_rdusedw      ;
    wire            rdfifo_wrfull       ;
    wire    [10:0]  rdfifo_wrusedw      ;

    // ------------------------------------------------------------------------
    // 1. 跨时钟域处理: 异步双口 FIFO (前显模式 Show-Ahead)
    //    写链路: capture (84MHz) -> wr_fifo -> sdram_ip (100MHz)
    //    读链路: sdram_ip (100MHz) -> rd_fifo -> vga (75MHz/25MHz)
    // ------------------------------------------------------------------------
    //写FIFO 前显模式
    wr_fifo wr_fifo_inst (
        .aclr       (~rst_n         ),
        .data       (pixel_data     ),
        .rdclk      (clk            ),  //sdram读 100m
        .rdreq      (wrfifo_rdreq   ),
        .wrclk      (clk_in         ),  //capture写 84m
        .wrreq      (wrfifo_wrreq   ),
        .q          (wrfifo_q       ),
        .rdempty    (wrfifo_rdempty ),
        .rdusedw    (wrfifo_rdusedw ),
        .wrfull     (wrfifo_wrfull  ),
        .wrusedw    (wrfifo_wrusedw )
    );

    //读FIFO 前显模式
    rd_fifo rd_fifo_inst (
        .aclr       (~rst_n         ),
        .data       (avs_readdata   ),  //sdram读出的数据写入读fifo
        .rdclk      (clk_out        ),  //vga读数据 75m (480p 25m)
        .rdreq      (rdfifo_rdreq   ),
        .wrclk      (clk            ),  //sdram写数据 100m
        .wrreq      (rdfifo_wrreq   ),
        .q          (rdfifo_q       ),
        .rdempty    (rdfifo_rdempty ),
        .rdusedw    (rdfifo_rdusedw ),
        .wrfull     (rdfifo_wrfull  ),
        .wrusedw    (rdfifo_wrusedw )
    );

    //时序逻辑下一拍才更新 wr_wrfifo_flag, 因此 sop 当拍同步允许写入帧头像素点
    assign wrfifo_wrreq = ~wrfifo_wrfull && pixel_vld && (wr_wrfifo_flag || (~wr_finish_flag_r[1] && sop));
    assign wrfifo_rdreq = ~wrfifo_rdempty && (state_c == WRITE) && ~avs_waitrequest;
    assign rdfifo_wrreq = ~rdfifo_wrfull && avs_readdatavalid;
    assign rdfifo_rdreq = ~rdfifo_rdempty && vga_rdreq;

    // ------------------------------------------------------------------------
    // 2. 仲裁机制与优先级判断 (迟滞阈值 + 读写轮询公平仲裁)
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            wr_flag <= 1'b0;
        end
        else if(wrfifo_rdusedw >= BURST_LENTH)begin //wrfifo读侧数据量 >= 突发长度
            wr_flag <= 1'b1;
        end
        else begin
            wr_flag <= 1'b0;
        end
    end

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            rd_flag <= 1'b0;
        end
        else if(rdfifo_wrusedw < LOW_VALUE)begin    //rdfifo写侧数据量 < 低阈值, 启动从sdram读数据
            rd_flag <= 1'b1;
        end
        else if(rdfifo_wrusedw > UP_VALUE)begin     //rdfifo写侧数据量 > 高阈值, 停止从sdram读数据
            rd_flag <= 1'b0;
        end
        else begin
            rd_flag <= rd_flag;
        end
    end

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            last_flag <= 1'b0;
        end
        else if(idle2write)begin    //检测到IDLE跳转到WRITE, 上一次是写操作
            last_flag <= 1'b0;      //写的情况置为0
        end
        else if(idle2read)begin     //检测到IDLE跳转到READ, 上一次是读操作
            last_flag <= 1'b1;      //读的情况置为1
        end
        else begin
            last_flag <= last_flag;
        end
    end

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            prior_flag <= 1'b0;
        end
        //1.写成立读不成立  2.读写同时成立且上一次为读 -> 写优先
        else if((wr_flag && ~rd_flag) || (wr_flag && rd_flag && last_flag))begin
            prior_flag <= 1'b0;     //0: 写优先级更高
        end
        //1.读成立写不成立  2.读写同时成立且上一次为写 -> 读优先
        else if((rd_flag && ~wr_flag) || (rd_flag && wr_flag && ~last_flag))begin
            prior_flag <= 1'b1;     //1: 读优先级更高
        end
        else begin
            prior_flag <= prior_flag;
        end
    end

    //突发长度计数器 (512)
    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            cnt_burst <= 10'd0;
        end
        else if(add_cnt_burst)begin
            if(end_cnt_burst)begin
                cnt_burst <= 10'd0;
            end
            else begin
                cnt_burst <= cnt_burst + 10'd1;
            end
        end
        else begin
            cnt_burst <= cnt_burst;
        end
    end
    assign add_cnt_burst = (state_c == WRITE || state_c == READ) && ~avs_waitrequest;
    assign end_cnt_burst = add_cnt_burst && (cnt_burst == BURST_LENTH - 1);

    //状态机第一段: 时序逻辑描述状态转移
    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            state_c <= IDLE;
        end
        else begin
            state_c <= state_n;
        end
    end

    //状态机第二段: 组合逻辑判断状态转移条件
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
            DONE    :   state_n = IDLE;             //无条件直接回到IDLE状态
            default :   state_n = IDLE;
        endcase
    end

    //注意: idle2read 位于 clk(100MHz) 域, 应使用 rd_fifo 写侧的 rdfifo_wrusedw (避免跨时钟域直接读 rdfifo_rdusedw)
    assign idle2write = (state_c == IDLE)  && ~prior_flag && (wrfifo_rdusedw >= BURST_LENTH);
    assign idle2read  = (state_c == IDLE)  &&  prior_flag && (rdfifo_wrusedw <= UP_VALUE);
    assign write2done = (state_c == WRITE) && end_cnt_burst;
    assign read2done  = (state_c == READ)  && end_cnt_burst;

    // ------------------------------------------------------------------------
    // 3. 读写行列地址计数 + 4. 乒乓缓存 (Bank 切换保证单帧完整性)
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            wr_addr <= 22'd0;
        end
        else if(add_wr_addr)begin
            if(end_wr_addr)begin
                wr_addr <= 22'd0;
            end
            else begin
                wr_addr <= wr_addr + 22'd1;
            end
        end
        else begin
            wr_addr <= wr_addr;
        end
    end
    assign add_wr_addr = (state_c == WRITE) && ~avs_waitrequest;
    assign end_wr_addr = add_wr_addr && (wr_addr == FRAME_SIZE - 1);    //一帧数据写完, 地址归0

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            rd_addr <= 22'd0;
        end
        else if(add_rd_addr)begin
            if(end_rd_addr)begin
                rd_addr <= 22'd0;
            end
            else begin
                rd_addr <= rd_addr + 22'd1;
            end
        end
        else begin
            rd_addr <= rd_addr;
        end
    end
    assign add_rd_addr = (state_c == READ) && ~avs_waitrequest;
    assign end_rd_addr = add_rd_addr && (rd_addr == FRAME_SIZE - 1);    //一帧数据读完, 地址归0

    //乒乓缓存: 写完 1 个 bank 且读侧读完当前帧后互换 bank, 保证每一帧图像完整无撕裂
    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            wr_finish_flag <= 1'b0;
        end
        else if(end_wr_addr)begin                       //一帧数据写完成
            wr_finish_flag <= 1'b1;
        end
        else if(wr_finish_flag && end_rd_addr)begin     //写完且读完 -> 切换bank并清零标志
            wr_finish_flag <= 1'b0;
        end
        else begin
            wr_finish_flag <= wr_finish_flag;
        end
    end

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            wr_bank <= 2'b01;                           //初始值写 01 bank
            rd_bank <= 2'b10;                           //初始值读 10 bank
        end
        else if(wr_finish_flag && end_rd_addr)begin     //写完并且读完成 -> 互换bank
            wr_bank <= rd_bank;
            rd_bank <= wr_bank;
        end
        else begin
            wr_bank <= wr_bank;
            rd_bank <= rd_bank;
        end
    end

    // ------------------------------------------------------------------------
    // 5. 丢帧处理: 写完一帧但读侧尚未读完时, 整帧丢弃新到来的帧
    //    单bit信号跨时钟域处理: 同步两级打拍 (clk 100MHz -> clk_in 84MHz)
    // ------------------------------------------------------------------------
    always @(posedge clk_in or negedge rst_n)begin
        if(!rst_n)begin
            wr_finish_flag_r <= 2'b00;
        end
        else begin
            wr_finish_flag_r <= {wr_finish_flag_r[0], wr_finish_flag};
        end
    end

    always @(posedge clk_in or negedge rst_n)begin
        if(!rst_n)begin
            wr_wrfifo_flag <= 1'b0;
        end
        else if(~wr_finish_flag_r[1] && sop)begin       //帧头到达且非丢帧状态 -> 开始写入wrfifo
            wr_wrfifo_flag <= 1'b1;
        end
        else if(eop)begin                               //帧尾之后停止写入, 等待下一帧sop判断
            wr_wrfifo_flag <= 1'b0;
        end
        else begin
            wr_wrfifo_flag <= wr_wrfifo_flag;
        end
    end

    // ------------------------------------------------------------------------
    // 输出接口 & Avalon-MM (AVS) 总线信号映射
    // ------------------------------------------------------------------------
    assign vga_data         = rdfifo_q;
    assign vga_vld          = rdfifo_rdreq;
    assign avs_byteenable_n = 2'b00;
    assign avs_chipselect   = 1'b1;
    assign avs_writedata    = wrfifo_q;
    assign avs_read_n       = ~(state_c == READ);
    assign avs_write_n      = ~(state_c == WRITE);
    //与 sdram_ip_SDRAM_IP.v 一致: bank={addr[23],addr[9]}, row=addr[22:10], col=addr[8:0]
    assign avs_address      = (state_c == WRITE) ? ({wr_bank[1], wr_addr[21:9], wr_bank[0], wr_addr[8:0]})
                                                 : ({rd_bank[1], rd_addr[21:9], rd_bank[0], rd_addr[8:0]});

endmodule
