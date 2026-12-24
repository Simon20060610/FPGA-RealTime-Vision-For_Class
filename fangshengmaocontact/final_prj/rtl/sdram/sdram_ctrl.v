// ============================================================================
// SDRAM Ping-Pong Frame Buffer Controller with Clean Frame-Freeze Support
// Based on verified day9 1280x720@60Hz controller; adds freeze_en CDC gating
// ============================================================================
`include "../param.v"
module sdram_ctrl(
    input                   clk                 ,   // 100MHz
    input                   clk_in              ,   // cmos pclk ~84MHz
    input                   clk_out             ,   // vga pclk 75MHz
    input                   rst_n               ,
    input                   freeze_en           ,   // 1: 冻结当前显示帧(禁止Bank切换)
    // capture / isp
    input       [15:0]      pixel_din           ,
    input                   pixel_dinvld        ,
    input                   sop                 ,
    input                   eop                 ,
    // vga
    input                   rdreq               ,
    output      [15:0]      pixel_dout          ,
    output                  pixel_doutvld       ,
    // avs
    output      [23:0]      avs_address         ,
    output      [1:0]       avs_byteenable_n    ,
    output                  avs_chipselect      ,
    output      [15:0]      avs_writedata       ,
    output                  avs_read_n          ,
    output                  avs_write_n         ,
    input       [15:0]      avs_readdata        ,
    input                   avs_readdatavalid   ,
    input                   avs_waitrequest
);

    parameter   IDLE        = 4'b0001 ,
                WRITE       = 4'b0010 ,
                READ        = 4'b0100 ,
                DONE        = 4'b1000 ;

    parameter   BURST_LENTH = 512     ;
    parameter   UP_VALUE    = 1400    ,
                LOW_VALUE   = 600     ;

    reg     [3:0]       state_c, state_n ;

    wire                idle2write       ;
    wire                idle2read        ;
    wire                write2done       ;
    wire                read2done        ;

    reg                 wr_flag          ;
    reg                 rd_flag          ;
    reg                 last_flag        ;
    reg                 prior_flag       ;

    reg     [9:0]       cnt_burst        ;
    wire                add_cnt_burst, end_cnt_burst;

    reg     [1:0]       wr_bank          ;
    reg     [21:0]      wr_addr          ;
    wire                add_wr_addr      ;
    wire                end_wr_addr      ;

    reg     [1:0]       rd_bank          ;
    reg     [21:0]      rd_addr          ;
    wire                add_rd_addr      ;
    wire                end_rd_addr      ;

    reg                 wr_finish_flag   ;
    reg     [1:0]       wr_finish_flag_r ;
    reg                 wr_wrfifo_flag   ;
    reg     [1:0]       freeze_sync_r    ;
    wire                freeze_sync      = freeze_sync_r[1];

    wire                wrfifo_rdreq     ;
    wire                wrfifo_wrreq     ;
    wire    [15:0]      wrfifo_q         ;
    wire                wrfifo_rdempty   ;
    wire                wrfifo_wrfull    ;
    wire    [10:0]      wrfifo_rdusedw   ;
    wire    [10:0]      wrfifo_wrusedw   ;

    wire                rdfifo_rdreq     ;
    wire                rdfifo_wrreq     ;
    wire    [15:0]      rdfifo_q         ;
    wire                rdfifo_rdempty   ;
    wire                rdfifo_wrfull    ;
    wire    [10:0]      rdfifo_wrusedw   ;
    wire    [10:0]      rdfifo_rdusedw   ;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            freeze_sync_r <= 2'b00;
        else
            freeze_sync_r <= {freeze_sync_r[0], freeze_en};
    end

    wr_fifo wr_fifo_inst (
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
    assign wrfifo_rdreq = ~wrfifo_rdempty && (state_c == WRITE) && ~avs_waitrequest;

    rd_fifo rd_fifo_inst (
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

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state_c <= IDLE;
        else
            state_c <= state_n;
    end

    always @(*) begin
        case (state_c)
            IDLE    : if (idle2write)      state_n = WRITE;
                      else if (idle2read)  state_n = READ;
                      else                 state_n = state_c;
            WRITE   : if (write2done)      state_n = DONE;
                      else                 state_n = state_c;
            READ    : if (read2done)       state_n = DONE;
                      else                 state_n = state_c;
            DONE    : state_n = IDLE;
            default : state_n = IDLE;
        endcase
    end

    assign idle2write = (state_c == IDLE)  && ~prior_flag && (wrfifo_rdusedw >= BURST_LENTH);
    assign idle2read  = (state_c == IDLE)  &&  prior_flag && (rdfifo_wrusedw <= UP_VALUE);
    assign write2done = (state_c == WRITE) && end_cnt_burst;
    assign read2done  = (state_c == READ)  && end_cnt_burst;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            wr_flag <= 1'b0;
        else if (wrfifo_rdusedw >= BURST_LENTH)
            wr_flag <= 1'b1;
        else
            wr_flag <= 1'b0;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            rd_flag <= 1'b0;
        else if (rdfifo_wrusedw < LOW_VALUE)
            rd_flag <= 1'b1;
        else if (rdfifo_wrusedw > UP_VALUE)
            rd_flag <= 1'b0;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            last_flag <= 1'b0;
        else if (write2done)
            last_flag <= 1'b0;
        else if (read2done)
            last_flag <= 1'b1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            prior_flag <= 1'b0;
        else if ((wr_flag && ~rd_flag) || (wr_flag && rd_flag && last_flag))
            prior_flag <= 1'b0;
        else if ((~wr_flag && rd_flag) || (wr_flag && rd_flag && ~last_flag))
            prior_flag <= 1'b1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cnt_burst <= 10'd0;
        else if (add_cnt_burst) begin
            if (end_cnt_burst)
                cnt_burst <= 10'd0;
            else
                cnt_burst <= cnt_burst + 10'd1;
        end
    end
    assign add_cnt_burst = (state_c == WRITE || state_c == READ) && ~avs_waitrequest;
    assign end_cnt_burst = add_cnt_burst && (cnt_burst == BURST_LENTH - 1);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            wr_addr <= 22'd0;
        else if (add_wr_addr) begin
            if (end_wr_addr)
                wr_addr <= 22'd0;
            else
                wr_addr <= wr_addr + 22'd1;
        end
    end
    assign add_wr_addr = (state_c == WRITE) && ~avs_waitrequest;
    assign end_wr_addr = add_wr_addr && (wr_addr == `H_AV * `V_AV - 1);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            rd_addr <= 22'd0;
        else if (add_rd_addr) begin
            if (end_rd_addr)
                rd_addr <= 22'd0;
            else
                rd_addr <= rd_addr + 22'd1;
        end
    end
    assign add_rd_addr = (state_c == READ) && ~avs_waitrequest;
    assign end_rd_addr = add_rd_addr && (rd_addr == `H_AV * `V_AV - 1);

    // Ping-Pong Bank Swap (gated by ~freeze_sync to hold current displayed frame cleanly)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_bank <= 2'b01;
            rd_bank <= 2'b10;
        end
        else if (wr_finish_flag && end_rd_addr && ~freeze_sync) begin
            wr_bank <= rd_bank;
            rd_bank <= wr_bank;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            wr_finish_flag <= 1'b0;
        else if (end_wr_addr)
            wr_finish_flag <= 1'b1;
        else if (wr_finish_flag && end_rd_addr && ~freeze_sync)
            wr_finish_flag <= 1'b0;
    end

    always @(posedge clk_in or negedge rst_n) begin
        if (!rst_n)
            wr_wrfifo_flag <= 1'b0;
        else if (~wr_finish_flag_r[1] && sop)
            wr_wrfifo_flag <= 1'b1;
        else if (eop)
            wr_wrfifo_flag <= 1'b0;
    end

    always @(posedge clk_in or negedge rst_n) begin
        if (!rst_n)
            wr_finish_flag_r <= 2'b00;
        else
            wr_finish_flag_r <= {wr_finish_flag_r[0], wr_finish_flag};
    end

    assign pixel_dout       = rdfifo_q;
    assign pixel_doutvld    = rdfifo_rdreq;
    assign avs_byteenable_n = 2'b00;
    assign avs_chipselect   = 1'b1;
    assign avs_writedata    = wrfifo_q;
    assign avs_read_n       = ~(state_c == READ);
    assign avs_write_n      = ~(state_c == WRITE);
    assign avs_address      = (state_c == WRITE) ? {wr_bank[1], wr_addr[21:9], wr_bank[0], wr_addr[8:0]} :
                                                   {rd_bank[1], rd_addr[21:9], rd_bank[0], rd_addr[8:0]};

endmodule
