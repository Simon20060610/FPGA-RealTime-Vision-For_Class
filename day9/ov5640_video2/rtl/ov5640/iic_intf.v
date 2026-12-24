module iic_intf #(parameter SYS_CLOCK = 50_000_000,//系统时钟频率
                            IIC_CLOCK = 100_000    //IIC传输速率
)( 
    input               clk       ,
    input               rst_n     ,
    //rw_ctrl
    input               start_en  ,//读/写使能信号
    input       [3:0]   cmd       ,//命令信号 cmd[0]:起始 cmd[1]:写 cmd[2]:读 cmd[3]:停止信号 带起始信号的写：4‘b0011
    input       [7:0]   wr_data   ,//写入的数据（ID、地址、数据）
    output  reg [7:0]   rd_data   ,//读出的数据
    output              trans_done,//一帧（字节）数据传输完成
    output  reg         slave_ack ,//从机应答信号
    //iic slave
    output  reg         scl       ,
    input               sda_in    ,
    output  reg         sda_out   ,
    output  reg         sda_out_en
);

localparam  IDLE    = 7'b000_0001,
            START   = 7'b000_0010,
            WR_DATA = 7'b000_0100,
            RD_DATA = 7'b000_1000,
            R_ACK   = 7'b001_0000,
            S_ACK   = 7'b010_0000,
            STOP    = 7'b100_0000;

localparam  CMD_START = 4'b0001,
            CMD_WRITE = 4'b0010,
            CMD_READ  = 4'b0100,
            CMD_STOP  = 4'b1000;

localparam  MAX_CNT_SCL = SYS_CLOCK/IIC_CLOCK,
            CHANGE_TIME = (MAX_CNT_SCL>>2)   ,//四分之一串行时钟周期
            SAMPLE_TIME =  (MAX_CNT_SCL>>1) +  (MAX_CNT_SCL>>2);//四分之三串行时钟周期
    
reg     [6:0]   state_c;
reg     [6:0]   state_n;
reg		[9:0]	cnt_scl	   ;//串行时钟计数器
wire			add_cnt_scl;
wire			end_cnt_scl;
reg		[2:0]	cnt_bit	   ;//读写数据比特计数器
wire			add_cnt_bit;
wire			end_cnt_bit;

wire            idle2start   ;
wire            idle2wr_data ;
wire            idle2rd_data ;
wire            start2wr_data;
wire            start2rd_data;
wire            wr_data2r_ack;
wire            r_ack2idle   ;
wire            r_ack2stop   ;
wire            rd_data2s_ack;
wire            s_ack2idle   ;
wire            s_ack2stop   ;
wire            stop2idle    ;

//---------<State Machine>------------------------------------------------- 
always @(posedge clk or negedge rst_n)begin 
    if(!rst_n)begin
        state_c <= IDLE;
    end 
    else begin 
        state_c <= state_n;
    end 
end

always @(*) begin
    case(state_c)
        IDLE    : begin
            if(idle2start)  //带起始信号的传输优先级高于其它传输
                state_n = START;
            else if(idle2wr_data)
                state_n = WR_DATA;
            else if(idle2rd_data)
                state_n = RD_DATA;
            else 
                state_n = state_c;
        end
        START   : begin
            if(start2wr_data)
                state_n = WR_DATA;
            else if(start2rd_data)
                state_n = RD_DATA;
            else 
                state_n = state_c;
        end
        WR_DATA : begin
            if(wr_data2r_ack)
                state_n = R_ACK;
            else 
                state_n = state_c;
        end
        RD_DATA : begin
            if(rd_data2s_ack)
                state_n = S_ACK;
            else 
                state_n = state_c;
        end
        R_ACK   : begin
            if(r_ack2idle)
                state_n = IDLE;
            else if(r_ack2stop)
                state_n = STOP;
            else 
                state_n = state_c;
        end
        S_ACK   : begin
            if(s_ack2idle)
                state_n = IDLE;
            else if(s_ack2stop)
                state_n = STOP;
            else 
                state_n = state_c;
        end
        STOP    : begin
            if(stop2idle)
                state_n = IDLE;
            else 
                state_n = state_c;
        end
        default : state_n = IDLE;
    endcase
end

assign idle2start    = (state_c == IDLE) && start_en && cmd[0];//(cmd & CMD_START)
assign idle2wr_data  = (state_c == IDLE) && start_en && cmd[1];
assign idle2rd_data  = (state_c == IDLE) && start_en && cmd[2];
assign start2wr_data = (state_c == START) && end_cnt_scl && cmd[1];
assign start2rd_data = (state_c == START) && end_cnt_scl && cmd[2];
assign wr_data2r_ack = (state_c == WR_DATA) && end_cnt_bit;
assign r_ack2idle    = (state_c == R_ACK) && end_cnt_scl && cmd[3] == 1'b0;
assign r_ack2stop    = (state_c == R_ACK) && end_cnt_scl && cmd[3] == 1'b1;
assign rd_data2s_ack = (state_c == RD_DATA) && end_cnt_bit;
assign s_ack2idle    = (state_c == S_ACK) && end_cnt_scl && cmd[3] == 1'b0;
assign s_ack2stop    = (state_c == S_ACK) && end_cnt_scl && cmd[3] == 1'b1;
assign stop2idle     = (state_c == STOP) && end_cnt_scl;

//---------<cnt_scl>-------------------------------------------------   
always @(posedge clk or negedge rst_n)begin 
   if(!rst_n)begin
        cnt_scl <= 'd0;
    end 
    else if(add_cnt_scl)begin 
        if(end_cnt_scl)begin 
            cnt_scl <= 'd0;
        end
        else begin 
            cnt_scl <= cnt_scl + 1'b1;
        end 
    end
end 

assign add_cnt_scl = state_c != IDLE;
assign end_cnt_scl = add_cnt_scl && cnt_scl == MAX_CNT_SCL - 1;

//---------<cnt_bit>------------------------------------------------- 
always @(posedge clk or negedge rst_n)begin 
   if(!rst_n)begin
        cnt_bit <= 'd0;
    end 
    else if(add_cnt_bit)begin 
        if(end_cnt_bit)begin 
            cnt_bit <= 'd0;
        end
        else begin 
            cnt_bit <= cnt_bit + 1'b1;
        end 
    end
end 

assign add_cnt_bit = (state_c == WR_DATA || state_c == RD_DATA) && end_cnt_scl;
assign end_cnt_bit = add_cnt_bit && cnt_bit == 8 - 1;

//---------<scl>------------------------------------------------- 
always @(posedge clk or negedge rst_n)begin 
    if(!rst_n)begin
        scl <= 1'b1;
    end 
    else if(state_c != IDLE)begin 
        if(cnt_scl < (MAX_CNT_SCL>>1))
            scl <= 1'b0;
        else 
            scl <= 1'b1;
    end 
    else begin 
        scl <= 1'b1;
    end 
end

//---------<sda_out  sda_out_en rd_data>------------------------------------
always @(posedge clk or negedge rst_n)begin 
    if(!rst_n)begin
        sda_out <= 1'b1;
        sda_out_en <= 1'b0;
        rd_data <= 8'd0;
        slave_ack <= 1'b0;
    end 
    else begin 
        case (state_c)
            IDLE    : begin
                sda_out <= 1'b1;
                sda_out_en <= 1'b0;
            end
            START   : begin
                sda_out_en <= 1'b1;
                if(cnt_scl < SAMPLE_TIME)
                    sda_out <= 1'b1;
                else 
                    sda_out <= 1'b0;
            end
            WR_DATA : begin
                sda_out_en <= 1'b1;
                if(cnt_scl == CHANGE_TIME - 1) //并转串 MSB
                    sda_out <= wr_data[7-cnt_bit];
                else 
                    sda_out <= sda_out;
            end
            RD_DATA : begin
                sda_out <= 1'b0;
                sda_out_en <= 1'b0;
                if(cnt_scl == SAMPLE_TIME - 1)
                    rd_data[7-cnt_bit] <= sda_in;
                else 
                    rd_data <= rd_data;
            end
            R_ACK   : begin
                sda_out <= 1'b0;
                sda_out_en <= 1'b0;
                // slave_ack <= (cnt_scl == SAMPLE_TIME - 1) ? sda_in : slave_ack;
                if(cnt_scl == SAMPLE_TIME - 1)
                    slave_ack <= sda_in;
                else 
                    slave_ack <= slave_ack;
            end
            S_ACK   : begin
                sda_out_en <= 1'b1;
                // sda_out <= (cnt_scl == CHANGE_TIME && cmd[3]) ? 1'b1 : 1'b0;
                if(cnt_scl == CHANGE_TIME)
                    sda_out <=  cmd[3] ? 1'b1 : 1'b0;
                else 
                    sda_out <= sda_out;
            end
            STOP    : begin
                sda_out_en <= 1'b1;
                if(cnt_scl == CHANGE_TIME)
                    sda_out <=  1'b0;
                else if(cnt_scl == SAMPLE_TIME)
                    sda_out <= 1'b1;
            end 
            default: begin
                sda_out_en <= 1'b0;
                sda_out <= 1'b0;
                rd_data <= rd_data;
            end
        endcase
    end 
end

//---------<trans_done>------------------------------------------------- 
assign trans_done = r_ack2idle | s_ack2idle | stop2idle;

endmodule