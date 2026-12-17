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

    wire    [23:0]      data1[191:0] ;   //3张8x8图像(每张64像素)的24位颜色数据 GRB格式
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
    //--------------------------------------------------------------
    // 图像 0：ChatGPT / OpenAI（8x8 像素，行优先，索引 = 行*8+列）
    //--------------------------------------------------------------
    assign data1[000] = {8'h00,8'h00,8'h00};
    assign data1[001] = {8'h00,8'h00,8'h00};
    assign data1[002] = {8'h30,8'h05,8'h25};
    assign data1[003] = {8'h30,8'h05,8'h25};
    assign data1[004] = {8'h30,8'h05,8'h25};
    assign data1[005] = {8'h30,8'h05,8'h25};
    assign data1[006] = {8'h00,8'h00,8'h00};
    assign data1[007] = {8'h00,8'h00,8'h00};
    assign data1[008] = {8'h00,8'h00,8'h00};
    assign data1[009] = {8'h30,8'h05,8'h25};
    assign data1[010] = {8'h00,8'h00,8'h00};
    assign data1[011] = {8'h30,8'h05,8'h25};
    assign data1[012] = {8'h30,8'h05,8'h25};
    assign data1[013] = {8'h00,8'h00,8'h00};
    assign data1[014] = {8'h30,8'h05,8'h25};
    assign data1[015] = {8'h00,8'h00,8'h00};
    assign data1[016] = {8'h30,8'h05,8'h25};
    assign data1[017] = {8'h00,8'h00,8'h00};
    assign data1[018] = {8'h30,8'h05,8'h25};
    assign data1[019] = {8'h00,8'h00,8'h00};
    assign data1[020] = {8'h00,8'h00,8'h00};
    assign data1[021] = {8'h30,8'h05,8'h25};
    assign data1[022] = {8'h00,8'h00,8'h00};
    assign data1[023] = {8'h30,8'h05,8'h25};
    assign data1[024] = {8'h30,8'h05,8'h25};
    assign data1[025] = {8'h00,8'h00,8'h00};
    assign data1[026] = {8'h30,8'h05,8'h25};
    assign data1[027] = {8'h00,8'h00,8'h00};
    assign data1[028] = {8'h00,8'h00,8'h00};
    assign data1[029] = {8'h30,8'h05,8'h25};
    assign data1[030] = {8'h00,8'h00,8'h00};
    assign data1[031] = {8'h30,8'h05,8'h25};
    assign data1[032] = {8'h30,8'h05,8'h25};
    assign data1[033] = {8'h00,8'h00,8'h00};
    assign data1[034] = {8'h30,8'h05,8'h25};
    assign data1[035] = {8'h00,8'h00,8'h00};
    assign data1[036] = {8'h00,8'h00,8'h00};
    assign data1[037] = {8'h30,8'h05,8'h25};
    assign data1[038] = {8'h00,8'h00,8'h00};
    assign data1[039] = {8'h30,8'h05,8'h25};
    assign data1[040] = {8'h30,8'h05,8'h25};
    assign data1[041] = {8'h00,8'h00,8'h00};
    assign data1[042] = {8'h30,8'h05,8'h25};
    assign data1[043] = {8'h00,8'h00,8'h00};
    assign data1[044] = {8'h00,8'h00,8'h00};
    assign data1[045] = {8'h30,8'h05,8'h25};
    assign data1[046] = {8'h00,8'h00,8'h00};
    assign data1[047] = {8'h30,8'h05,8'h25};
    assign data1[048] = {8'h00,8'h00,8'h00};
    assign data1[049] = {8'h30,8'h05,8'h25};
    assign data1[050] = {8'h00,8'h00,8'h00};
    assign data1[051] = {8'h30,8'h05,8'h25};
    assign data1[052] = {8'h30,8'h05,8'h25};
    assign data1[053] = {8'h00,8'h00,8'h00};
    assign data1[054] = {8'h30,8'h05,8'h25};
    assign data1[055] = {8'h00,8'h00,8'h00};
    assign data1[056] = {8'h00,8'h00,8'h00};
    assign data1[057] = {8'h00,8'h00,8'h00};
    assign data1[058] = {8'h30,8'h05,8'h25};
    assign data1[059] = {8'h30,8'h05,8'h25};
    assign data1[060] = {8'h30,8'h05,8'h25};
    assign data1[061] = {8'h30,8'h05,8'h25};
    assign data1[062] = {8'h00,8'h00,8'h00};
    assign data1[063] = {8'h00,8'h00,8'h00};
    //--------------------------------------------------------------
    // 图像 1：Claude / Anthropic（8x8 像素，行优先，索引 = 行*8+列）
    //--------------------------------------------------------------
    assign data1[064] = {8'h00,8'h00,8'h00};
    assign data1[065] = {8'h00,8'h00,8'h00};
    assign data1[066] = {8'h1A,8'h30,8'h13};
    assign data1[067] = {8'h00,8'h00,8'h00};
    assign data1[068] = {8'h1A,8'h30,8'h13};
    assign data1[069] = {8'h00,8'h00,8'h00};
    assign data1[070] = {8'h00,8'h00,8'h00};
    assign data1[071] = {8'h00,8'h00,8'h00};
    assign data1[072] = {8'h00,8'h00,8'h00};
    assign data1[073] = {8'h00,8'h00,8'h00};
    assign data1[074] = {8'h1A,8'h30,8'h13};
    assign data1[075] = {8'h1A,8'h30,8'h13};
    assign data1[076] = {8'h1A,8'h30,8'h13};
    assign data1[077] = {8'h1A,8'h30,8'h13};
    assign data1[078] = {8'h1A,8'h30,8'h13};
    assign data1[079] = {8'h00,8'h00,8'h00};
    assign data1[080] = {8'h00,8'h00,8'h00};
    assign data1[081] = {8'h1A,8'h30,8'h13};
    assign data1[082] = {8'h1A,8'h30,8'h13};
    assign data1[083] = {8'h1A,8'h30,8'h13};
    assign data1[084] = {8'h1A,8'h30,8'h13};
    assign data1[085] = {8'h1A,8'h30,8'h13};
    assign data1[086] = {8'h00,8'h00,8'h00};
    assign data1[087] = {8'h00,8'h00,8'h00};
    assign data1[088] = {8'h00,8'h00,8'h00};
    assign data1[089] = {8'h00,8'h00,8'h00};
    assign data1[090] = {8'h1A,8'h30,8'h13};
    assign data1[091] = {8'h1A,8'h30,8'h13};
    assign data1[092] = {8'h1A,8'h30,8'h13};
    assign data1[093] = {8'h1A,8'h30,8'h13};
    assign data1[094] = {8'h1A,8'h30,8'h13};
    assign data1[095] = {8'h1A,8'h30,8'h13};
    assign data1[096] = {8'h00,8'h00,8'h00};
    assign data1[097] = {8'h00,8'h00,8'h00};
    assign data1[098] = {8'h1A,8'h30,8'h13};
    assign data1[099] = {8'h1A,8'h30,8'h13};
    assign data1[100] = {8'h1A,8'h30,8'h13};
    assign data1[101] = {8'h1A,8'h30,8'h13};
    assign data1[102] = {8'h1A,8'h30,8'h13};
    assign data1[103] = {8'h1A,8'h30,8'h13};
    assign data1[104] = {8'h00,8'h00,8'h00};
    assign data1[105] = {8'h1A,8'h30,8'h13};
    assign data1[106] = {8'h1A,8'h30,8'h13};
    assign data1[107] = {8'h1A,8'h30,8'h13};
    assign data1[108] = {8'h1A,8'h30,8'h13};
    assign data1[109] = {8'h1A,8'h30,8'h13};
    assign data1[110] = {8'h00,8'h00,8'h00};
    assign data1[111] = {8'h00,8'h00,8'h00};
    assign data1[112] = {8'h00,8'h00,8'h00};
    assign data1[113] = {8'h00,8'h00,8'h00};
    assign data1[114] = {8'h1A,8'h30,8'h13};
    assign data1[115] = {8'h1A,8'h30,8'h13};
    assign data1[116] = {8'h1A,8'h30,8'h13};
    assign data1[117] = {8'h1A,8'h30,8'h13};
    assign data1[118] = {8'h1A,8'h30,8'h13};
    assign data1[119] = {8'h00,8'h00,8'h00};
    assign data1[120] = {8'h00,8'h00,8'h00};
    assign data1[121] = {8'h00,8'h00,8'h00};
    assign data1[122] = {8'h00,8'h00,8'h00};
    assign data1[123] = {8'h1A,8'h30,8'h13};
    assign data1[124] = {8'h00,8'h00,8'h00};
    assign data1[125] = {8'h00,8'h00,8'h00};
    assign data1[126] = {8'h00,8'h00,8'h00};
    assign data1[127] = {8'h00,8'h00,8'h00};
    //--------------------------------------------------------------
    // 图像 2：Gemini / Google（8x8 像素，行优先，索引 = 行*8+列）
    //--------------------------------------------------------------
    assign data1[128] = {8'h00,8'h00,8'h00};
    assign data1[129] = {8'h00,8'h00,8'h00};
    assign data1[130] = {8'h00,8'h00,8'h00};
    assign data1[131] = {8'h00,8'h00,8'h00};
    assign data1[132] = {8'h00,8'h00,8'h00};
    assign data1[133] = {8'h00,8'h00,8'h00};
    assign data1[134] = {8'h00,8'h00,8'h00};
    assign data1[135] = {8'h00,8'h00,8'h00};
    assign data1[136] = {8'h00,8'h00,8'h00};
    assign data1[137] = {8'h00,8'h00,8'h00};
    assign data1[138] = {8'h00,8'h00,8'h00};
    assign data1[139] = {8'h10,8'h30,8'h12};
    assign data1[140] = {8'h19,8'h30,8'h21};
    assign data1[141] = {8'h00,8'h00,8'h00};
    assign data1[142] = {8'h00,8'h00,8'h00};
    assign data1[143] = {8'h00,8'h00,8'h00};
    assign data1[144] = {8'h00,8'h00,8'h00};
    assign data1[145] = {8'h00,8'h00,8'h00};
    assign data1[146] = {8'h17,8'h30,8'h13};
    assign data1[147] = {8'h1B,8'h30,8'h23};
    assign data1[148] = {8'h1C,8'h19,8'h30};
    assign data1[149] = {8'h1A,8'h0D,8'h30};
    assign data1[150] = {8'h00,8'h00,8'h00};
    assign data1[151] = {8'h00,8'h00,8'h00};
    assign data1[152] = {8'h00,8'h00,8'h00};
    assign data1[153] = {8'h22,8'h30,8'h07};
    assign data1[154] = {8'h28,8'h30,8'h19};
    assign data1[155] = {8'h22,8'h19,8'h30};
    assign data1[156] = {8'h1A,8'h0C,8'h30};
    assign data1[157] = {8'h19,8'h09,8'h30};
    assign data1[158] = {8'h19,8'h09,8'h30};
    assign data1[159] = {8'h00,8'h00,8'h00};
    assign data1[160] = {8'h00,8'h00,8'h00};
    assign data1[161] = {8'h2C,8'h30,8'h0A};
    assign data1[162] = {8'h30,8'h22,8'h19};
    assign data1[163] = {8'h28,8'h11,8'h2F};
    assign data1[164] = {8'h1B,8'h0A,8'h30};
    assign data1[165] = {8'h19,8'h09,8'h30};
    assign data1[166] = {8'h19,8'h09,8'h30};
    assign data1[167] = {8'h00,8'h00,8'h00};
    assign data1[168] = {8'h00,8'h00,8'h00};
    assign data1[169] = {8'h00,8'h00,8'h00};
    assign data1[170] = {8'h30,8'h21,8'h16};
    assign data1[171] = {8'h30,8'h16,8'h25};
    assign data1[172] = {8'h22,8'h0C,8'h30};
    assign data1[173] = {8'h1A,8'h0A,8'h30};
    assign data1[174] = {8'h00,8'h00,8'h00};
    assign data1[175] = {8'h00,8'h00,8'h00};
    assign data1[176] = {8'h00,8'h00,8'h00};
    assign data1[177] = {8'h00,8'h00,8'h00};
    assign data1[178] = {8'h00,8'h00,8'h00};
    assign data1[179] = {8'h30,8'h0F,8'h1E};
    assign data1[180] = {8'h30,8'h0B,8'h2A};
    assign data1[181] = {8'h00,8'h00,8'h00};
    assign data1[182] = {8'h00,8'h00,8'h00};
    assign data1[183] = {8'h00,8'h00,8'h00};
    assign data1[184] = {8'h00,8'h00,8'h00};
    assign data1[185] = {8'h00,8'h00,8'h00};
    assign data1[186] = {8'h00,8'h00,8'h00};
    assign data1[187] = {8'h00,8'h00,8'h00};
    assign data1[188] = {8'h00,8'h00,8'h00};
    assign data1[189] = {8'h00,8'h00,8'h00};
    assign data1[190] = {8'h00,8'h00,8'h00};
    assign data1[191] = {8'h00,8'h00,8'h00};

endmodule