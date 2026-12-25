module beep(
    input           clk         ,//频率控制音色 占空比控制音量
    input           rst_n       ,
    output reg      buzzer      //蜂鸣器引脚 J1
);

    parameter CLK_PRE = 50_000_000     ,//时钟频率
              TIME_300MS = 24'd15_000_000 ; //0.3s所需要的时钟周期

    parameter DO = CLK_PRE / 523   ,  //实现DO的频率所需要的时钟周期个数
              RE = CLK_PRE / 587   ,
              MI = CLK_PRE / 659   ,
              FA = CLK_PRE / 698   ,
              SO = CLK_PRE / 784   ,
              LA = CLK_PRE / 880   ,
              SI = CLK_PRE / 988   ,
              LSO = CLK_PRE / 392  ,
              LA_L = CLK_PRE / 440 ,  //低音LA
              DO_H = CLK_PRE / 1046;  //高音DO

    reg [16:0]  cnt1        ;   //频率计数器
    wire        add_cnt1,end_cnt1;
    reg [16:0]  X           ;   //当前是哪一个音符

    reg [26:0]  cnt2        ;   //每一个音符的时值计数器（最大6*300ms）
    wire        add_cnt2,end_cnt2;
    wire [26:0] note_len    ;   //当前音符的总时长（时钟周期数）
    reg [2:0]   dlen        ;   //当前音符时值：单位TIME_300MS（1=0.3s 2=0.6s 4=1.2s 6=1.8s）

    reg [5:0]   cnt3        ;   //乐谱计数器 计数21个音符
    wire        add_cnt3,end_cnt3;

    reg         ctrl        ;   //停顿 每一个音符后25%消音

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            cnt1 <= 'd0;
        end
        else if(end_cnt2)begin      //音符时间300ms计数完成
            cnt1 <= 'd0;            //归0 从0开始计数才能表示音符的频率
        end
        else if(add_cnt1)begin
            if(end_cnt1)begin
                cnt1 <= 'd0;
            end
            else begin
                cnt1 <= cnt1 + 'd1;
            end
        end
        else begin
            cnt1 <= cnt1;
        end
    end
    assign add_cnt1 = 1;      //上电之后 蜂鸣器开始播放
    assign end_cnt1 = add_cnt1 && cnt1 == X - 1;

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            cnt2 <= 'd0;
        end
        else if(add_cnt2)begin
            if(end_cnt2)begin
                cnt2 <= 'd0;
            end
            else begin
                cnt2 <= cnt2 + 'd1;
            end
        end
        else begin
            cnt2 <= cnt2;
        end
    end
    assign add_cnt2 = add_cnt1;    //和cnt1保持一致
    assign note_len = TIME_300MS * dlen;
    assign end_cnt2 = add_cnt2 && cnt2 == note_len - 1;

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            cnt3 <= 'd0;
        end
        else if(add_cnt3)begin
            if(end_cnt3)begin
                cnt3 <= 'd0;
            end
            else begin
                cnt3 <= cnt3 + 'd1;
            end
        end
        else begin
            cnt3 <= cnt3;
        end
    end
    assign add_cnt3 = end_cnt2; //当前音符时值计数完成 跳到下一个音符
    assign end_cnt3 = add_cnt3 && cnt3 == 20;

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            X <= 'd1;
            dlen <= 3'd1;
        end
        else begin
            case(cnt3)         //《圣诞快乐，劳伦斯先生》高潮段（主题高音再现，4小节循环）
                0 :  begin X <= RE;   dlen <= 3'd1; end
                1 :  begin X <= MI;   dlen <= 3'd1; end
                2 :  begin X <= RE;   dlen <= 3'd1; end
                3 :  begin X <= LA_L; dlen <= 3'd1; end
                4 :  begin X <= RE;   dlen <= 3'd6; end   //跨小节连音（二分+四分）

                5 :  begin X <= RE;   dlen <= 3'd1; end
                6 :  begin X <= MI;   dlen <= 3'd1; end
                7 :  begin X <= RE;   dlen <= 3'd1; end
                8 :  begin X <= MI;   dlen <= 3'd1; end
                9 :  begin X <= SO;   dlen <= 3'd1; end
                10 : begin X <= MI;   dlen <= 3'd1; end

                11 : begin X <= RE;   dlen <= 3'd1; end
                12 : begin X <= MI;   dlen <= 3'd1; end
                13 : begin X <= RE;   dlen <= 3'd1; end
                14 : begin X <= LA_L; dlen <= 3'd1; end
                15 : begin X <= DO;   dlen <= 3'd4; end   //二分音符

                16 : begin X <= DO_H; dlen <= 3'd2; end   //四分音符
                17 : begin X <= SI;   dlen <= 3'd1; end
                18 : begin X <= SO;   dlen <= 3'd1; end
                19 : begin X <= MI;   dlen <= 3'd2; end   //四分音符

                20 : begin X <= 1;    dlen <= 3'd2; end   //四分休止符
                default : begin X <= 1; dlen <= 3'd1; end
            endcase
        end
    end

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            ctrl <= 0;
        end
        else if(X == 1)begin        //休止符
            ctrl <= 1;
        end
        // 后25% -> cnt2 大于最大值的75% -> 50% + 25%
        else if(cnt2 >= ((note_len >> 1) + (note_len >> 2)))begin
            ctrl <= 1;
        end
        else begin
            ctrl <= 0;
        end
    end

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            buzzer <= 1;
        end
        else if(ctrl)begin
            buzzer <= 1;            //消音
        end
        //占空比为50%的方波
        else if(cnt1 <= (X >> 1))begin      //小于最大值一半
            buzzer <= 0;                    //低电平
        end
        else begin
            buzzer <= 1;                    //大于最大值一半
        end
    end

endmodule
