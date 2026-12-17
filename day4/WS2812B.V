module WS2812B(
    input           clk     ,
    input           rst_n   ,
    output reg      MT_IN       //ws2812b 引脚  K6
);

    parameter IDLE = 3'b001 ,   //空闲
              DATA = 3'b010 ,   //传输数据
              RST  = 3'b100 ;   //复位 

    wire        idle2data   ;   //直接跳转  
    wire        data2rst    ;   //一帧图像64个像素点发送完成 
    wire        rst2idle    ;   //复位时间结束 

    reg  [2:0]  state_c,state_n;

    parameter TIME_1200NS = 6'd60       ,
              TIME_1S = 26'd50_000_000  ;

    reg     [5:0]       cnt_bit ;   //发送1bit数据 1200ns时间 
    wire                add_cnt_bit,end_cnt_bit ;
    reg     [4:0]       cnt_24  ;   //24bit数据 
    wire                add_cnt_24,end_cnt_24   ;
    reg     [5:0]       cnt_64  ;   //64个像素点
    wire                add_cnt_64,end_cnt_64   ;
    reg     [25:0]      cnt_rst ;   //复位计数器 
    wire                add_cnt_rst,end_cnt_rst ;

    wire    [23:0]      data1[191:0] ;   //定义了64个 24位宽 data1   所有的像素点数据
    reg     [23:0]      data2       ;   //当前是哪一个像素点
    reg                 data3       ;   //当前是哪一个bit              

    reg     [1:0]       cnt;    //图像计数器
    wire                add_cnt,end_cnt;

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
    assign add_cnt = end_cnt_rst;   //复位完成 下一帧图像
    assign end_cnt = add_cnt && cnt == 2 ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt_bit <= 0;
        end 
        else if(add_cnt_bit)begin 
            if(end_cnt_bit)begin 
                cnt_bit <= 0;
            end
            else begin 
                cnt_bit <= cnt_bit + 1;
            end 
        end
        else begin 
            cnt_bit <= cnt_bit;
        end 
    end 
    assign add_cnt_bit = state_c == DATA;   //处于发送数据状态下 开始发送数据
    assign end_cnt_bit = add_cnt_bit && cnt_bit == TIME_1200NS - 1 ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt_24 <= 0;
        end 
        else if(add_cnt_24)begin 
            if(end_cnt_24)begin 
                cnt_24 <= 0;
            end
            else begin 
                cnt_24 <= cnt_24 + 1;
            end 
        end
        else begin 
            cnt_24 <= cnt_24;
        end 
    end 
    assign add_cnt_24 = end_cnt_bit;    //1bit计数完成 24bit进行加一
    assign end_cnt_24 = add_cnt_24 && cnt_24 == 23 ;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt_64 <= 0;
        end 
        else if(add_cnt_64)begin 
            if(end_cnt_64)begin 
                cnt_64 <= 0;
            end
            else begin 
                cnt_64 <= cnt_64 + 1;
            end 
        end
        else begin 
            cnt_64 <= cnt_64;
        end 
    end 
    assign add_cnt_64 = end_cnt_24; //24bit(1个像素)计数器   64个像素点进行加一
    assign end_cnt_64 = add_cnt_64 && cnt_64 == 63;

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            cnt_rst <= 0;
        end 
        else if(add_cnt_rst)begin 
            if(end_cnt_rst)begin 
                cnt_rst <= 0;
            end
            else begin 
                cnt_rst <= cnt_rst + 1;
            end 
        end
        else begin 
            cnt_rst <= cnt_rst;
        end 
    end 
    assign add_cnt_rst = state_c == RST;    //状态机处于复位状态下进行计数
    assign end_cnt_rst = add_cnt_rst && cnt_rst == TIME_1S - 1 ;

    //第一段状态机 描述状态转移 
    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            state_c <= IDLE;
        end 
        else begin 
            state_c <= state_n;
        end 
    end

    //第二段状态机 判断状态转移条件 
    always @(*)begin 
        case(state_c)
            IDLE    :   if(idle2data)
                            state_n = DATA;
                        else 
                            state_n = state_c;
            DATA    :   if(data2rst)
                            state_n = RST;
                        else 
                            state_n = state_c;
            RST     :   if(rst2idle)
                            state_n = IDLE;
                        else 
                            state_n = state_c;
            default :   state_n = IDLE;
        endcase
    end

    assign idle2data = state_c == IDLE                ;   //直接跳转  
    assign data2rst  = state_c == DATA && end_cnt_64  ;   //一帧图像64个像素点发送完成 
    assign rst2idle  = state_c == RST  && end_cnt_rst ;   //复位时间结束 

    // assign data2 = data1[cnt_64 + cnt * 64];   //从64像素点  取出1个像素点数据 
    // assign data3 = data2[23 - cnt_24];   //从24bit数据 取出1个bit数据

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            data2 <= 0;
        end 
        else begin 
            data2 <= data1[cnt_64 + cnt * 64];
        end 
    end

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            data3 <= 0;
        end 
        else begin 
            data3 <= data2[23 - cnt_24];
        end 
    end

    always @(posedge clk or negedge rst_n)begin 
        if(!rst_n)begin
            MT_IN <= 0;
        end 
        else if(state_c == DATA)begin   //发送数据状态 
            if(data3 == 0)              //发送数据 0码
                if(cnt_bit < 15)        //先发送300ns高电平
                    MT_IN <= 1;
                else                    //剩下900ns 为电平
                    MT_IN <= 0;
            else                        //发送数据 1码 
                if(cnt_bit < 30)        //发送600ns 高电平
                    MT_IN <= 1;
                else                    //剩下600ns 为电平
                    MT_IN <= 0;
        end 
        else begin          //空闲状态 和 复位状态
            MT_IN <= 0;     //为低电平
        end 
    end

    //所有的像素数据 GRB888格式 先发送高位 
    assign data1[00] = {8'h11,8'h00,8'h00}; //第一行 第一个像素点 绿色
    assign data1[01] = {8'h11,8'h00,8'h00};
    assign data1[02] = {8'h11,8'h00,8'h00};
    assign data1[03] = {8'h11,8'h00,8'h00};
    assign data1[04] = {8'h11,8'h00,8'h00};
    assign data1[05] = {8'h11,8'h00,8'h00};
    assign data1[06] = {8'h11,8'h00,8'h00};
    assign data1[07] = {8'h11,8'h00,8'h00};
    assign data1[08] = {8'h00,8'h11,8'h00}; //第二行 第一个像素点 红色
    assign data1[09] = {8'h00,8'h11,8'h00};
    assign data1[10] = {8'h00,8'h11,8'h00};
    assign data1[11] = {8'h00,8'h11,8'h00};
    assign data1[12] = {8'h00,8'h11,8'h00};
    assign data1[13] = {8'h00,8'h11,8'h00};
    assign data1[14] = {8'h00,8'h11,8'h00};
    assign data1[15] = {8'h00,8'h11,8'h00};
    assign data1[16] = {8'h00,8'h00,8'h11}; //第三行 第一个像素点 蓝色
    assign data1[17] = {8'h00,8'h00,8'h11};
    assign data1[18] = {8'h00,8'h00,8'h11};
    assign data1[19] = {8'h00,8'h00,8'h11};
    assign data1[20] = {8'h00,8'h00,8'h11};
    assign data1[21] = {8'h00,8'h00,8'h11};
    assign data1[22] = {8'h00,8'h00,8'h11};
    assign data1[23] = {8'h00,8'h00,8'h11};
    assign data1[24] = {8'h11,8'h11,8'h11}; //第四行 第一个像素点 白色 1:1:1
    assign data1[25] = {8'h11,8'h11,8'h11};
    assign data1[26] = {8'h11,8'h11,8'h11};
    assign data1[27] = {8'h11,8'h11,8'h11};
    assign data1[28] = {8'h11,8'h11,8'h11};
    assign data1[29] = {8'h11,8'h11,8'h11};
    assign data1[30] = {8'h11,8'h11,8'h11};
    assign data1[31] = {8'h11,8'h11,8'h11};
    assign data1[32] = {8'h11,8'h00,8'h00}; //第五行 第一个像素点 绿色
    assign data1[33] = {8'h11,8'h00,8'h00};
    assign data1[34] = {8'h11,8'h00,8'h00};
    assign data1[35] = {8'h11,8'h00,8'h00};
    assign data1[36] = {8'h11,8'h00,8'h00};
    assign data1[37] = {8'h11,8'h00,8'h00};
    assign data1[38] = {8'h11,8'h00,8'h00};
    assign data1[39] = {8'h11,8'h00,8'h00};
    assign data1[40] = {8'h00,8'h11,8'h00}; //第六行 第一个像素点 红色
    assign data1[41] = {8'h00,8'h11,8'h00};
    assign data1[42] = {8'h00,8'h11,8'h00};
    assign data1[43] = {8'h00,8'h11,8'h00};
    assign data1[44] = {8'h00,8'h11,8'h00};
    assign data1[45] = {8'h00,8'h11,8'h00};
    assign data1[46] = {8'h00,8'h11,8'h00};
    assign data1[47] = {8'h00,8'h11,8'h00};
    assign data1[48] = {8'h00,8'h00,8'h11}; //第七行 第一个像素点 蓝色
    assign data1[49] = {8'h00,8'h00,8'h11};
    assign data1[50] = {8'h00,8'h00,8'h11};
    assign data1[51] = {8'h00,8'h00,8'h11};
    assign data1[52] = {8'h00,8'h00,8'h11};
    assign data1[53] = {8'h00,8'h00,8'h11};
    assign data1[54] = {8'h00,8'h00,8'h11};
    assign data1[55] = {8'h00,8'h00,8'h11};
    assign data1[56] = {8'h11,8'h11,8'h11}; //第八行 第一个像素点 白色 1:1:1
    assign data1[57] = {8'h11,8'h11,8'h11};
    assign data1[58] = {8'h11,8'h11,8'h11};
    assign data1[59] = {8'h11,8'h11,8'h11};
    assign data1[60] = {8'h11,8'h11,8'h11};
    assign data1[61] = {8'h11,8'h11,8'h11};
    assign data1[62] = {8'h11,8'h11,8'h11};
    assign data1[63] = {8'h11,8'h11,8'h11};
    assign data1[64] = {8'h11,8'h44,8'h00}; //第二张图像 第一行 第一个像素点 绿色
    assign data1[65] = {8'h11,8'h44,8'h00};
    assign data1[66] = {8'h11,8'h44,8'h00};
    assign data1[67] = {8'h11,8'h44,8'h00};
    assign data1[68] = {8'h11,8'h44,8'h00};
    assign data1[69] = {8'h11,8'h44,8'h00};
    assign data1[70] = {8'h11,8'h44,8'h00};
    assign data1[71] = {8'h11,8'h44,8'h00};
    assign data1[72] = {8'h00,8'h44,8'h00}; //第二行 第一个像素点 红色
    assign data1[73] = {8'h00,8'h44,8'h00};
    assign data1[74] = {8'h00,8'h44,8'h00};
    assign data1[75] = {8'h00,8'h44,8'h00};
    assign data1[76] = {8'h00,8'h44,8'h00};
    assign data1[77] = {8'h00,8'h44,8'h00};
    assign data1[78] = {8'h00,8'h44,8'h00};
    assign data1[79] = {8'h00,8'h44,8'h00};
    assign data1[80] = {8'h00,8'h44,8'h11}; //第三行 第一个像素点 蓝色
    assign data1[81] = {8'h00,8'h44,8'h11};
    assign data1[82] = {8'h00,8'h44,8'h11};
    assign data1[83] = {8'h00,8'h44,8'h11};
    assign data1[84] = {8'h00,8'h44,8'h11};
    assign data1[85] = {8'h00,8'h44,8'h11};
    assign data1[86] = {8'h00,8'h44,8'h11};
    assign data1[87] = {8'h00,8'h44,8'h11};
    assign data1[88] = {8'h11,8'h44,8'h11}; //第四行 第一个像素点 白色 1:1:1
    assign data1[89] = {8'h11,8'h44,8'h11};
    assign data1[90] = {8'h11,8'h44,8'h11};
    assign data1[91] = {8'h11,8'h44,8'h11};
    assign data1[92] = {8'h11,8'h44,8'h11};
    assign data1[93] = {8'h11,8'h44,8'h11};
    assign data1[94] = {8'h11,8'h44,8'h11};
    assign data1[95] = {8'h11,8'h44,8'h11};
    assign data1[96] = {8'h11,8'h00,8'h00}; //第五行 第一个像素点 绿色
    assign data1[97] = {8'h11,8'h00,8'h00};
    assign data1[98] = {8'h11,8'h00,8'h00};
    assign data1[99] = {8'h11,8'h00,8'h00};
    assign data1[100] = {8'h11,8'h00,8'h00};
    assign data1[101] = {8'h11,8'h00,8'h00};
    assign data1[102] = {8'h11,8'h00,8'h00};
    assign data1[103] = {8'h11,8'h00,8'h00};
    assign data1[104] = {8'h00,8'h11,8'h00}; //第六行 第一个像素点 红色
    assign data1[105] = {8'h00,8'h11,8'h00};
    assign data1[106] = {8'h00,8'h11,8'h00};
    assign data1[107] = {8'h00,8'h11,8'h00};
    assign data1[108] = {8'h00,8'h11,8'h00};
    assign data1[109] = {8'h00,8'h11,8'h00};
    assign data1[110] = {8'h00,8'h11,8'h00};
    assign data1[111] = {8'h00,8'h11,8'h00};
    assign data1[112] = {8'h00,8'h00,8'h11}; //第七行 第一个像素点 蓝色
    assign data1[113] = {8'h00,8'h00,8'h11};
    assign data1[114] = {8'h00,8'h00,8'h11};
    assign data1[115] = {8'h00,8'h00,8'h11};
    assign data1[116] = {8'h00,8'h00,8'h11};
    assign data1[117] = {8'h00,8'h00,8'h11};
    assign data1[118] = {8'h00,8'h00,8'h11};
    assign data1[119] = {8'h00,8'h00,8'h11};
    assign data1[120] = {8'h11,8'h11,8'h11}; //第八行 第一个像素点 白色 1:1:1
    assign data1[121] = {8'h11,8'h11,8'h11};
    assign data1[122] = {8'h11,8'h11,8'h11};
    assign data1[123] = {8'h11,8'h11,8'h11};
    assign data1[124] = {8'h11,8'h11,8'h11};
    assign data1[125] = {8'h11,8'h11,8'h11};
    assign data1[126] = {8'h11,8'h11,8'h11};
    assign data1[127] = {8'h11,8'h11,8'h11};
    assign data1[128] = {8'h44,8'h00,8'h00}; //第一行 第一个像素点 绿色
    assign data1[129] = {8'h44,8'h00,8'h00};
    assign data1[130] = {8'h44,8'h00,8'h00};
    assign data1[131] = {8'h44,8'h00,8'h00};
    assign data1[132] = {8'h44,8'h00,8'h00};
    assign data1[133] = {8'h44,8'h00,8'h00};
    assign data1[134] = {8'h44,8'h00,8'h00};
    assign data1[135] = {8'h44,8'h00,8'h00};
    assign data1[136] = {8'h44,8'h11,8'h00}; //第二行 第一个像素点 红色
    assign data1[137] = {8'h44,8'h11,8'h00};
    assign data1[138] = {8'h44,8'h11,8'h00};
    assign data1[139] = {8'h44,8'h11,8'h00};
    assign data1[140] = {8'h44,8'h11,8'h00};
    assign data1[141] = {8'h44,8'h11,8'h00};
    assign data1[142] = {8'h44,8'h11,8'h00};
    assign data1[143] = {8'h44,8'h11,8'h00};
    assign data1[144] = {8'h44,8'h00,8'h11}; //第三行 第一个像素点 蓝色
    assign data1[145] = {8'h44,8'h00,8'h11};
    assign data1[146] = {8'h44,8'h00,8'h11};
    assign data1[147] = {8'h44,8'h00,8'h11};
    assign data1[148] = {8'h44,8'h00,8'h11};
    assign data1[149] = {8'h44,8'h00,8'h11};
    assign data1[150] = {8'h44,8'h00,8'h11};
    assign data1[151] = {8'h44,8'h00,8'h11};
    assign data1[152] = {8'h44,8'h11,8'h11}; //第四行 第一个像素点 白色 1:1:1
    assign data1[153] = {8'h44,8'h11,8'h11};
    assign data1[154] = {8'h44,8'h11,8'h11};
    assign data1[155] = {8'h44,8'h11,8'h11};
    assign data1[156] = {8'h44,8'h11,8'h11};
    assign data1[157] = {8'h44,8'h11,8'h11};
    assign data1[158] = {8'h44,8'h11,8'h11};
    assign data1[159] = {8'h44,8'h11,8'h11};
    assign data1[160] = {8'h44,8'h00,8'h00}; //第五行 第一个像素点 绿色
    assign data1[161] = {8'h44,8'h00,8'h00};
    assign data1[162] = {8'h44,8'h00,8'h00};
    assign data1[163] = {8'h44,8'h00,8'h00};
    assign data1[164] = {8'h44,8'h00,8'h00};
    assign data1[165] = {8'h44,8'h00,8'h00};
    assign data1[166] = {8'h44,8'h00,8'h00};
    assign data1[167] = {8'h44,8'h00,8'h00};
    assign data1[168] = {8'h44,8'h11,8'h00}; //第六行 第一个像素点 红色
    assign data1[169] = {8'h44,8'h11,8'h00};
    assign data1[170] = {8'h44,8'h11,8'h00};
    assign data1[171] = {8'h44,8'h11,8'h00};
    assign data1[172] = {8'h44,8'h11,8'h00};
    assign data1[173] = {8'h44,8'h11,8'h00};
    assign data1[174] = {8'h44,8'h11,8'h00};
    assign data1[175] = {8'h44,8'h11,8'h00};
    assign data1[176] = {8'h00,8'h00,8'h11}; //第七行 第一个像素点 蓝色
    assign data1[177] = {8'h00,8'h00,8'h11};
    assign data1[178] = {8'h00,8'h00,8'h11};
    assign data1[179] = {8'h00,8'h00,8'h11};
    assign data1[180] = {8'h00,8'h00,8'h11};
    assign data1[181] = {8'h00,8'h00,8'h11};
    assign data1[182] = {8'h00,8'h00,8'h11};
    assign data1[183] = {8'h00,8'h00,8'h11};
    assign data1[184] = {8'h11,8'h11,8'h11}; //第八行 第一个像素点 白色 1:1:1
    assign data1[185] = {8'h11,8'h11,8'h11};
    assign data1[186] = {8'h11,8'h11,8'h11};
    assign data1[187] = {8'h11,8'h11,8'h11};
    assign data1[188] = {8'h11,8'h11,8'h11};
    assign data1[189] = {8'h11,8'h11,8'h11};
    assign data1[190] = {8'h11,8'h11,8'h11};
    assign data1[191] = {8'h11,8'h11,8'h11};


endmodule