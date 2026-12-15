module key(
    input       clk             ,
    input       rst_n           ,
    input       key_in          ,
    output reg  key_out
);
//1.状态定义
    parameter IDLE = 4'b0001    ,//空闲
              DOWN = 4'b0010    ,//按下
              HOLD = 4'b0100    ,//保持低电平
              UP   = 4'b1000    ;//按键释放
//  状态转移条件
    wire        idle2down       ;//空闲到按下 下降沿

    wire        down2idle       ;//延时20ms 按键为高
    wire        down2hold       ;//延时20ms 按键为低

    wire        hold2up         ;//保持低电平到按键释放 上升沿
    wire        up2idle         ;//延时一段时间
//  状态寄存器
    reg [3:0]   state_c         ;//当前状态
    reg [3:0]   state_n         ;//下一状态
//  边沿检测
    reg         key_r0          ;//同步到时钟上升沿
    reg         key_r1          ;//延时一个时钟周期
    wire        nedge           ;//按键下降沿
    wire        pedge           ;//按键上升沿

    
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            key_r0 <= 1;
            key_r1 <= 1;
        end else begin
            key_r0 <= key_in;//keyin同步到时钟上升沿
            key_r1 <= key_r0;//延时一个时钟周期读取
        end
    end
    assign nedge = ~key_r0&key_r1;
    assign pedge = key_r0&~key_r1;

//实现20ms延时
    parameter TIME_20MS = 20'd1000_000;         
    reg [19:0]  cnt             ;                
    wire        add_cnt         ;//计数器有效信号
    wire        end_cnt         ;//计数器最大值  

    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            cnt <= 'd0;
        end else if(add_cnt) begin //计数器有效时
            if(end_cnt) begin      //并且计数器到了最大值
                cnt <= 'd0;        //归0 重新开始计数
            end
            else begin
                cnt <= cnt+'d1;    //没有到最大值 计数器加1 
            end
        end
        else begin                 //没有复位 计数器无效
            cnt <= cnt;
        end
    end

    assign add_cnt = (state_c == DOWN || state_c == UP); //状态机处于DOWN和UP时计数
    assign end_cnt = add_cnt&&cnt==TIME_20MS-1; //计数器有效时才会有最大值 



//2.状态机：状态转移
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_c <= IDLE;
        end else begin
            state_c <= state_n;
        end
    end
// 状态机：采用组合逻辑 判断状态转移条件
    always @(*) begin //没有条件直接进入模块
        case(state_c)
            IDLE    :   if     (idle2down)  state_n = DOWN;
                        else                state_n = state_c;

            DOWN    :   if     (down2hold)  state_n=HOLD;
                        else if(down2idle)  state_n=IDLE;
                        else                state_n=state_c;

            HOLD    :   if     (hold2up)    state_n=UP;
                        else                state_n=state_c;

            UP      :   if     (up2idle)    state_n=IDLE;
                        else                state_n=state_c;

            default :                       state_n=IDLE;

        endcase
    end

    assign idle2down = state_c==IDLE&&nedge;//检测到按键放下 下降沿
    assign down2hold = state_c==DOWN&&end_cnt&&~key_r0;//延时20ms 按键值为低电平
    assign down2idle = state_c==DOWN&&end_cnt&&key_r0;//延时20ms 按键值为高点评
    assign hold2up = state_c==HOLD && pedge;//检测到按键释放 上升沿
    assign up2idle = state_c==UP&&end_cnt;//延时一段时间

    //3.状态机：描述输出
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            key_out <= 0; //0没有按键按下 1有效
        end
        else if (hold2up)begin //脉冲信号->上升沿 按键释放才能按键有效
            key_out <= 1;
        end
        else begin
            key_out <= 0;
        end
    end

endmodule
