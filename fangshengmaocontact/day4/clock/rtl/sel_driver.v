module sel_driver(
    input           clk     ,
    input           rst_n   ,
    input   [5:0]   cnt_s   ,//60s计数器
    input   [5:0]   cnt_m   ,//60m计数器
    input   [4:0]   cnt_h   ,//24h计数器
    output reg [5:0] sel    ,//数码管 片选信号
    output reg [7:0] dig     //数码管 段选信号
);

    parameter ZER = 7'b100_0000 ,//段选一共8位 最高位是小数点 单独设计
              ONE = 7'b111_1001 ,
              TWO = 7'b010_0100 ,
              THR = 7'b011_0000 ,
              FOU = 7'b001_1001 ,
              FIV = 7'b001_0010 ,
              SIX = 7'b000_0010 ,
              SEV = 7'b111_1000 ,
              EIG = 7'b000_0000 ,
              NIN = 7'b001_0000 ;

    parameter TIME_20US = 10'd1000;
    reg  [9:0]  cnt         ;//扫描计数器 让数码管切换
    wire        add_cnt,end_cnt;

    wire [3:0]  sec_l = cnt_s % 10;
    wire [3:0]  sec_h = cnt_s / 10;
    wire [3:0]  min_l = cnt_m % 10;
    wire [3:0]  min_h = cnt_m / 10;
    wire [3:0]  hou_l = cnt_h % 10;
    wire [3:0]  hou_h = cnt_h / 10;

    reg  [3:0]  data        ;//寄存时分秒
    reg         dot         ;//小数点

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            cnt <= 0;
        end
        else if(add_cnt)begin
            if(end_cnt)begin
                cnt <= 0;
            end
            else begin
                cnt <= cnt + 1;
            end
        end
        else begin
            cnt <= cnt;
        end
    end
    assign add_cnt = 1;
    assign end_cnt = add_cnt && cnt == TIME_20US - 1;

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            sel <= 6'b011_111;      //初始值只有1位显示上
        end
        else if(end_cnt)begin       //20us 让数码管进行切换
            sel <= {sel[0],sel[5:1]};  //拼接移位
            //sel <= {sel[4:0],sel[5]};
        end
        else begin
            sel <= sel;
        end
    end

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            data <= 0; dot <= 0;
        end
        else begin
            case(sel)
                6'b011_111 : begin data <= sec_l; dot <= 1; end
                6'b101_111 : begin data <= sec_h; dot <= 1; end
                6'b110_111 : begin data <= min_l; dot <= 0; end  //显示上小数点
                6'b111_011 : begin data <= min_h; dot <= 1; end
                6'b111_101 : begin data <= hou_l; dot <= 0; end  //显示上小数点
                6'b111_110 : begin data <= hou_h; dot <= 1; end
                default    : begin data <= 0;     dot <= 0; end
            endcase
        end
    end

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            dig <= 0;
        end
        else begin
            case(data)
                0 : dig <= {dot,ZER};
                1 : dig <= {dot,ONE};
                2 : dig <= {dot,TWO};
                3 : dig <= {dot,THR};
                4 : dig <= {dot,FOU};
                5 : dig <= {dot,FIV};
                6 : dig <= {dot,SIX};
                7 : dig <= {dot,SEV};
                8 : dig <= {dot,EIG};
                9 : dig <= {dot,NIN};
                default : dig <= 0;
            endcase
        end
    end

endmodule
