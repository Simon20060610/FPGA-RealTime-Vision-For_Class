`include "../param.v"
// ============================================================================
// OV5640 自检初始化控制器
// 功能:
//   1. 严格按 OV5640 手册 2.7.1 上电时序控制 PWDN / RESETB (6ms -> 4ms -> 25ms)
//   2. 先通过 SCCB 两阶段读操作读取芯片 ID: 0x300A (0x56), 0x300B (0x40)
//   3. 随后写入 252 个(普通模式) 或 254 个(彩条模式) 配置寄存器
//   4. 写完软复位寄存器 0x3008=0x82 后等待 5ms 确保芯片恢复
//   5. 采用严格单周期 start_en 握手, 彻底避免与 iic_intf 差一拍错位
//   6. 全程监控 slave_ack, 记录 NACK 标志与错误计数
// ============================================================================
module ov5640_init_ctrl #(
    parameter T_PWDN_MS = 22'd300_000,   // 6ms  @ 50MHz (手册要求 >= 5ms)
    parameter T_RST_MS  = 22'd200_000,   // 4ms  @ 50MHz (手册要求 >= 1ms)
    parameter T_WAIT_MS = 22'd2_500_000, // 50ms @ 50MHz (手册要求 >= 20ms, 留足RC复位余量)
    parameter T_SWRST   = 22'd250_000,   // 5ms  @ 50MHz (写0x3008=0x82软复位后等待)
    parameter T_GAP     = 22'd500        // 10us @ 50MHz (STOP 到下次 START 间隔 >= 1.3us)
)(
    input               clk             ,
    input               rst_n           ,
    input               colorbar_en     ,   // 0: 正常模式(252)  1: 8色彩条测试模式(254)
    input               scan_en         ,   // 1: 扫描 0x02~0xFE 全部 SCCB/I2C 地址
    // iic_intf 接口
    input               trans_done      ,
    input       [7:0]   rd_data         ,
    input               slave_ack       ,
    output reg          start_en        ,
    output reg  [3:0]   cmd             ,
    output reg  [7:0]   wr_data         ,
    // OV5640 硬件控制脚
    output reg          cmos_pwdn       ,
    output reg          cmos_resetb     ,
    // 自检状态输出
    output reg  [15:0]  chip_id         ,   // 读出的芯片 ID, 正常为 16'h5640
    output reg          id_valid        ,   // ID 读取完成标志
    output              id_ok           ,   // chip_id == 16'h5640
    output reg          ack_err         ,   // 写字节期间是否出现过 NACK
    output reg  [7:0]   ack_err_cnt     ,   // NACK 累计次数
    output reg  [7:0]   scan_found_cnt  ,   // 总线扫描发现的应答器件个数
    output reg  [7:0]   scan_first_addr ,   // 第一个应答器件的 8 位写地址 (OV5640 应为 0x78)
    output              cfg_done            // 配置/扫描完成
);

    localparam  CMD_START = 4'b0001,
                CMD_WRITE = 4'b0010,
                CMD_READ  = 4'b0100,
                CMD_STOP  = 4'b1000;

    localparam  S_PWR_PWDN = 4'd0,
                S_PWR_RST  = 4'd1,
                S_PWR_WAIT = 4'd2,
                S_ID_H_LAU = 4'd3,
                S_ID_H_WAI = 4'd4,
                S_ID_L_LAU = 4'd5,
                S_ID_L_WAI = 4'd6,
                S_REG_LAU  = 4'd7,
                S_REG_WAI  = 4'd8,
                S_GAP      = 4'd9,
                S_SCAN_LAU = 4'd10,
                S_SCAN_WAI = 4'd11,
                S_DONE     = 4'd12;

    reg  [3:0]  state_c;
    reg  [3:0]  next_after_gap;
    reg  [21:0] cnt_delay;
    reg  [21:0] gap_target;
    reg  [2:0]  cnt_step;       // 读ID用0~4(5字节), 写寄存器用0~3(4字节)
    reg  [7:0]  cnt_reg;
    reg  [6:0]  scan_addr;      // 7位地址 1..127 -> 8位写地址 0x02..0xFE
    reg  [23:0] lut_data;

    wire [7:0]  max_reg = colorbar_en ? 8'd253 : 8'd251;

    assign id_ok    = id_valid && (chip_id == 16'h5640);
    assign cfg_done = (state_c == S_DONE);

    // 主状态机 + 单周期 start_en 握手
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_c         <= S_PWR_PWDN;
            next_after_gap  <= S_ID_H_LAU;
            cnt_delay       <= 22'd0;
            gap_target      <= T_GAP;
            cnt_step        <= 3'd0;
            cnt_reg         <= 8'd0;
            scan_addr       <= 7'd1;
            start_en        <= 1'b0;
            cmd             <= 4'b0;
            wr_data         <= 8'd0;
            cmos_pwdn       <= 1'b1;
            cmos_resetb     <= 1'b0;
            chip_id         <= 16'h0000;
            id_valid        <= 1'b0;
            ack_err         <= 1'b0;
            ack_err_cnt     <= 8'd0;
            scan_found_cnt  <= 8'd0;
            scan_first_addr <= 8'h00;
        end
        else begin
            start_en <= 1'b0; // 默认拉低, 仅在 LAUNCH 拍产生单周期脉冲

            case (state_c)
                // 阶段1: 上电保持 PWDN=1, RESETB=0 (>= 5ms)
                S_PWR_PWDN: begin
                    cmos_pwdn   <= 1'b1;
                    cmos_resetb <= 1'b0;
                    if (cnt_delay >= T_PWDN_MS - 1) begin
                        cnt_delay <= 22'd0;
                        state_c   <= S_PWR_RST;
                    end
                    else begin
                        cnt_delay <= cnt_delay + 1'b1;
                    end
                end

                // 阶段2: 拉低 PWDN=0, 保持 RESETB=0 硬复位 (>= 1ms)
                S_PWR_RST: begin
                    cmos_pwdn   <= 1'b0;
                    cmos_resetb <= 1'b0;
                    if (cnt_delay >= T_RST_MS - 1) begin
                        cnt_delay <= 22'd0;
                        state_c   <= S_PWR_WAIT;
                    end
                    else begin
                        cnt_delay <= cnt_delay + 1'b1;
                    end
                end

                // 阶段3: 释放 RESETB=1, 等待 >= 20ms 后再访问 SCCB
                S_PWR_WAIT: begin
                    cmos_pwdn   <= 1'b0;
                    cmos_resetb <= 1'b1;
                    if (cnt_delay >= T_WAIT_MS - 1) begin
                        cnt_delay <= 22'd0;
                        cnt_step  <= 3'd0;
                        scan_addr <= 7'd1;
                        state_c   <= scan_en ? S_SCAN_LAU : S_ID_H_LAU;
                    end
                    else begin
                        cnt_delay <= cnt_delay + 1'b1;
                    end
                end

                // 可选阶段: SCCB/I2C 全地址扫描 (0x02 ~ 0xFE)
                S_SCAN_LAU: begin
                    start_en <= 1'b1;
                    cmd      <= CMD_START | CMD_WRITE | CMD_STOP;
                    wr_data  <= {scan_addr, 1'b0};
                    state_c  <= S_SCAN_WAI;
                end

                S_SCAN_WAI: begin
                    if (trans_done) begin
                        if (!slave_ack) begin
                            if (scan_found_cnt == 8'd0)
                                scan_first_addr <= {scan_addr, 1'b0};
                            if (scan_found_cnt != 8'hFF)
                                scan_found_cnt <= scan_found_cnt + 1'b1;
                        end
                        if (scan_addr == 7'd127) begin
                            state_c <= S_DONE;
                        end
                        else begin
                            scan_addr      <= scan_addr + 1'b1;
                            cnt_delay      <= 22'd0;
                            gap_target     <= T_GAP;
                            next_after_gap <= S_SCAN_LAU;
                            state_c        <= S_GAP;
                        end
                    end
                end

                // 阶段4: 读 0x300A (Chip ID High, 正常 = 0x56)
                // SCCB 2-phase read: [START+0x78, 0x30, 0x0A+STOP] -> gap -> [START+0x79, READ+STOP]
                S_ID_H_LAU: begin
                    start_en <= 1'b1;
                    case (cnt_step)
                        3'd0: begin cmd <= CMD_START | CMD_WRITE; wr_data <= `CMOS_WR_ID; end
                        3'd1: begin cmd <= CMD_WRITE;             wr_data <= 8'h30;       end
                        3'd2: begin cmd <= CMD_STOP  | CMD_WRITE; wr_data <= 8'h0A;       end
                        3'd3: begin cmd <= CMD_START | CMD_WRITE; wr_data <= `CMOS_RD_ID; end
                        3'd4: begin cmd <= CMD_STOP  | CMD_READ;  wr_data <= 8'h00;       end
                        default: begin start_en <= 1'b0; cmd <= 4'b0; wr_data <= 8'h00;   end
                    endcase
                    state_c <= S_ID_H_WAI;
                end

                S_ID_H_WAI: begin
                    if (trans_done) begin
                        if (cmd[1] && slave_ack) begin
                            ack_err <= 1'b1;
                            if (ack_err_cnt != 8'hFF)
                                ack_err_cnt <= ack_err_cnt + 1'b1;
                        end
                        if (cnt_step == 3'd2) begin
                            cnt_step       <= 3'd3;
                            cnt_delay      <= 22'd0;
                            gap_target     <= T_GAP;
                            next_after_gap <= S_ID_H_LAU;
                            state_c        <= S_GAP;
                        end
                        else if (cnt_step == 3'd4) begin
                            chip_id[15:8]  <= rd_data;
                            cnt_step       <= 3'd0;
                            cnt_delay      <= 22'd0;
                            gap_target     <= T_GAP;
                            next_after_gap <= S_ID_L_LAU;
                            state_c        <= S_GAP;
                        end
                        else begin
                            cnt_step <= cnt_step + 1'b1;
                            state_c  <= S_ID_H_LAU;
                        end
                    end
                end

                // 阶段5: 读 0x300B (Chip ID Low, 正常 = 0x40)
                S_ID_L_LAU: begin
                    start_en <= 1'b1;
                    case (cnt_step)
                        3'd0: begin cmd <= CMD_START | CMD_WRITE; wr_data <= `CMOS_WR_ID; end
                        3'd1: begin cmd <= CMD_WRITE;             wr_data <= 8'h30;       end
                        3'd2: begin cmd <= CMD_STOP  | CMD_WRITE; wr_data <= 8'h0B;       end
                        3'd3: begin cmd <= CMD_START | CMD_WRITE; wr_data <= `CMOS_RD_ID; end
                        3'd4: begin cmd <= CMD_STOP  | CMD_READ;  wr_data <= 8'h00;       end
                        default: begin start_en <= 1'b0; cmd <= 4'b0; wr_data <= 8'h00;   end
                    endcase
                    state_c <= S_ID_L_WAI;
                end

                S_ID_L_WAI: begin
                    if (trans_done) begin
                        if (cmd[1] && slave_ack) begin
                            ack_err <= 1'b1;
                            if (ack_err_cnt != 8'hFF)
                                ack_err_cnt <= ack_err_cnt + 1'b1;
                        end
                        if (cnt_step == 3'd2) begin
                            cnt_step       <= 3'd3;
                            cnt_delay      <= 22'd0;
                            gap_target     <= T_GAP;
                            next_after_gap <= S_ID_L_LAU;
                            state_c        <= S_GAP;
                        end
                        else if (cnt_step == 3'd4) begin
                            chip_id[7:0]   <= rd_data;
                            id_valid       <= 1'b1;
                            cnt_step       <= 3'd0;
                            cnt_reg        <= 8'd0;
                            cnt_delay      <= 22'd0;
                            gap_target     <= T_GAP;
                            next_after_gap <= S_REG_LAU;
                            state_c        <= S_GAP;
                        end
                        else begin
                            cnt_step <= cnt_step + 1'b1;
                            state_c  <= S_ID_L_LAU;
                        end
                    end
                end

                // 阶段6: 依次写入所有初始化寄存器 (0..251 或 0..253)
                S_REG_LAU: begin
                    start_en <= 1'b1;
                    case (cnt_step)
                        3'd0: begin cmd <= CMD_START | CMD_WRITE; wr_data <= `CMOS_WR_ID;     end
                        3'd1: begin cmd <= CMD_WRITE;             wr_data <= lut_data[23:16]; end
                        3'd2: begin cmd <= CMD_WRITE;             wr_data <= lut_data[15:8];  end
                        3'd3: begin cmd <= CMD_STOP  | CMD_WRITE; wr_data <= lut_data[7:0];   end
                        default: begin start_en <= 1'b0; cmd <= 4'b0; wr_data <= 8'h00;       end
                    endcase
                    state_c <= S_REG_WAI;
                end

                S_REG_WAI: begin
                    if (trans_done) begin
                        if (slave_ack) begin
                            ack_err <= 1'b1;
                            if (ack_err_cnt != 8'hFF)
                                ack_err_cnt <= ack_err_cnt + 1'b1;
                        end
                        if (cnt_step == 3'd3) begin
                            cnt_step  <= 3'd0;
                            cnt_delay <= 22'd0;
                            if (cnt_reg == max_reg) begin
                                state_c <= S_DONE;
                            end
                            else begin
                                // 写完第1项 0x3008=0x82(软复位) 后多等 5ms 再写后续寄存器
                                gap_target     <= (cnt_reg == 8'd1) ? T_SWRST : T_GAP;
                                cnt_reg        <= cnt_reg + 1'b1;
                                next_after_gap <= S_REG_LAU;
                                state_c        <= S_GAP;
                            end
                        end
                        else begin
                            cnt_step <= cnt_step + 1'b1;
                            state_c  <= S_REG_LAU;
                        end
                    end
                end

                // STOP 后的总线空闲间隔 / 软复位等待
                S_GAP: begin
                    if (cnt_delay >= gap_target - 1) begin
                        cnt_delay <= 22'd0;
                        state_c   <= next_after_gap;
                    end
                    else begin
                        cnt_delay <= cnt_delay + 1'b1;
                    end
                end

                S_DONE: begin
                    state_c <= S_DONE;
                end

                default: state_c <= S_PWR_PWDN;
            endcase
        end
    end

// lut_data (来自 rtl/ov5640配置参数--VGAor720P.txt)
    always @(*) begin
        case (cnt_reg)
         // 30fps RGB565 output
         // 24MHz input clock, 84MHz PCLK
         0  :  lut_data = 24'h3103_11; // system clock from pad, bit[1]
         1  :  lut_data = 24'h3008_82; // software reset, bit[7]
         2  :  lut_data = 24'h3008_42; // software power down, bit[6]
         3  :  lut_data = 24'h3103_03; // system clock from PLL, bit[1]
         4  :  lut_data = 24'h3017_ff; // FREX, Vsync, HREF, PCLK, D[9:6] output enable
         5  :  lut_data = 24'h3018_ff; // D[5:0], GPIO[1:0] output enable
         6  :  lut_data = 24'h3034_1a; // MIPI 10-bit
         7  :  lut_data = 24'h3037_13; // PLL root divider, bit[4], PLL pre-divider, bit[3:0]
         8  :  lut_data = 24'h3108_01; // PCLK root divider, bit[5:4], SCLK2x root divider, bit[3:2]
         9  :  lut_data = 24'h3630_36; // SCLK root divider, bit[1:0]
         10 :  lut_data = 24'h3631_0e;
         11 :  lut_data = 24'h3632_e2;
         12 :  lut_data = 24'h3633_12;
         13 :  lut_data = 24'h3621_e0;
         14 :  lut_data = 24'h3704_a0;
         15 :  lut_data = 24'h3703_5a;
         16 :  lut_data = 24'h3715_78;
         17 :  lut_data = 24'h3717_01;
         18 :  lut_data = 24'h370b_60;
         19 :  lut_data = 24'h3705_1a;
         20 :  lut_data = 24'h3905_02;
         21 :  lut_data = 24'h3906_10;
         22 :  lut_data = 24'h3901_0a;
         23 :  lut_data = 24'h3731_12;
         24 :  lut_data = 24'h3600_08; // VCM control
         25 :  lut_data = 24'h3601_33; // VCM control
         26 :  lut_data = 24'h302d_60; // system control
         27 :  lut_data = 24'h3620_52;
         28 :  lut_data = 24'h371b_20;
         29 :  lut_data = 24'h471c_50;
         30 :  lut_data = 24'h3a13_43; // pre-gain = 1.047x
         31 :  lut_data = 24'h3a18_00; // gain ceiling
         32 :  lut_data = 24'h3a19_f8; // gain ceiling = 15.5x
         33 :  lut_data = 24'h3635_13;
         34 :  lut_data = 24'h3636_03;
         35 :  lut_data = 24'h3634_40;
         36 :  lut_data = 24'h3622_01;
         // 50/60Hz detection
         37 :  lut_data = 24'h3c01_34;
         38 :  lut_data = 24'h3c04_28;
         39 :  lut_data = 24'h3c05_98;
         40 :  lut_data = 24'h3c06_00;
         41 :  lut_data = 24'h3c07_08;
         42 :  lut_data = 24'h3c08_00;
         43 :  lut_data = 24'h3c09_1c;
         44 :  lut_data = 24'h3c0a_9c;
         45 :  lut_data = 24'h3c0b_40;
         46 :  lut_data = 24'h3810_00;
         47 :  lut_data = 24'h3811_10;
         48 :  lut_data = 24'h3812_00;
         49 :  lut_data = 24'h3708_64;
         50 :  lut_data = 24'h4001_02;
         51 :  lut_data = 24'h4005_1a;
         52 :  lut_data = 24'h3000_00;
         53 :  lut_data = 24'h3004_ff;
         54 :  lut_data = 24'h300e_58;
         55 :  lut_data = 24'h302e_00;
         56 :  lut_data = 24'h4300_61; // RGB565
         57 :  lut_data = 24'h501f_01; // ISP RGB
         58 :  lut_data = 24'h440e_00;
         59 :  lut_data = 24'h5000_a7;
         // AEC target
         60 :  lut_data = 24'h3a0f_30;
         61 :  lut_data = 24'h3a10_28;
         62 :  lut_data = 24'h3a1b_30;
         63 :  lut_data = 24'h3a1e_26;
         64 :  lut_data = 24'h3a11_60;
         65 :  lut_data = 24'h3a1f_14;
         // Lens correction
         66 :  lut_data = 24'h5800_23;
         67 :  lut_data = 24'h5801_14;
         68 :  lut_data = 24'h5802_0f;
         69 :  lut_data = 24'h5803_0f;
         70 :  lut_data = 24'h5804_12;
         71 :  lut_data = 24'h5805_26;
         72 :  lut_data = 24'h5806_0c;
         73 :  lut_data = 24'h5807_08;
         74 :  lut_data = 24'h5808_05;
         75 :  lut_data = 24'h5809_05;
         76 :  lut_data = 24'h580a_08;
         77 :  lut_data = 24'h580b_0d;
         78 :  lut_data = 24'h580c_08;
         79 :  lut_data = 24'h580d_03;
         80 :  lut_data = 24'h580e_00;
         81 :  lut_data = 24'h580f_00;
         82 :  lut_data = 24'h5810_03;
         83 :  lut_data = 24'h5811_09;
         84 :  lut_data = 24'h5812_07;
         85 :  lut_data = 24'h5813_03;
         86 :  lut_data = 24'h5814_00;
         87 :  lut_data = 24'h5815_01;
         88 :  lut_data = 24'h5816_03;
         89 :  lut_data = 24'h5817_08;
         90 :  lut_data = 24'h5818_0d;
         91 :  lut_data = 24'h5819_08;
         92 :  lut_data = 24'h581a_05;
         93 :  lut_data = 24'h581b_06;
         94 :  lut_data = 24'h581c_08;
         95 :  lut_data = 24'h581d_0e;
         96 :  lut_data = 24'h581e_29;
         97 :  lut_data = 24'h581f_17;
         98 :  lut_data = 24'h5820_11;
         99 :  lut_data = 24'h5821_11;
         100:  lut_data = 24'h5822_15;
         101:  lut_data = 24'h5823_28;
         102:  lut_data = 24'h5824_46;
         103:  lut_data = 24'h5825_26;
         104:  lut_data = 24'h5826_08;
         105:  lut_data = 24'h5827_26;
         106:  lut_data = 24'h5828_64;
         107:  lut_data = 24'h5829_26;
         108:  lut_data = 24'h582a_24;
         109:  lut_data = 24'h582b_22;
         110:  lut_data = 24'h582c_24;
         111:  lut_data = 24'h582d_24;
         112:  lut_data = 24'h582e_06;
         113:  lut_data = 24'h582f_22;
         114:  lut_data = 24'h5830_40;
         115:  lut_data = 24'h5831_42;
         116:  lut_data = 24'h5832_24;
         117:  lut_data = 24'h5833_26;
         118:  lut_data = 24'h5834_24;
         119:  lut_data = 24'h5835_22;
         120:  lut_data = 24'h5836_22;
         121:  lut_data = 24'h5837_26;
         122:  lut_data = 24'h5838_44;
         123:  lut_data = 24'h5839_24;
         124:  lut_data = 24'h583a_26;
         125:  lut_data = 24'h583b_28;
         126:  lut_data = 24'h583c_42;
         127:  lut_data = 24'h583d_ce;
         // AWB
         128:  lut_data = 24'h5180_ff;
         129:  lut_data = 24'h5181_f2;
         130:  lut_data = 24'h5182_00;
         131:  lut_data = 24'h5183_14;
         132:  lut_data = 24'h5184_25;
         133:  lut_data = 24'h5185_24;
         134:  lut_data = 24'h5186_09;
         135:  lut_data = 24'h5187_09;
         136:  lut_data = 24'h5188_09;
         137:  lut_data = 24'h5189_75;
         138:  lut_data = 24'h518a_54;
         139:  lut_data = 24'h518b_e0;
         140:  lut_data = 24'h518c_b2;
         141:  lut_data = 24'h518d_42;
         142:  lut_data = 24'h518e_3d;
         143:  lut_data = 24'h518f_56;
         144:  lut_data = 24'h5190_46;
         145:  lut_data = 24'h5191_f8;
         146:  lut_data = 24'h5192_04;
         147:  lut_data = 24'h5193_70;
         148:  lut_data = 24'h5194_f0;
         149:  lut_data = 24'h5195_f0;
         150:  lut_data = 24'h5196_03;
         151:  lut_data = 24'h5197_01;
         152:  lut_data = 24'h5198_04;
         153:  lut_data = 24'h5199_12;
         154:  lut_data = 24'h519a_04;
         155:  lut_data = 24'h519b_00;
         156:  lut_data = 24'h519c_06;
         157:  lut_data = 24'h519d_82;
         158:  lut_data = 24'h519e_38;
         // Gamma
         159:  lut_data = 24'h5480_01;
         160:  lut_data = 24'h5481_08;
         161:  lut_data = 24'h5482_14;
         162:  lut_data = 24'h5483_28;
         163:  lut_data = 24'h5484_51;
         164:  lut_data = 24'h5485_65;
         165:  lut_data = 24'h5486_71;
         166:  lut_data = 24'h5487_7d;
         167:  lut_data = 24'h5488_87;
         168:  lut_data = 24'h5489_91;
         169:  lut_data = 24'h548a_9a;
         170:  lut_data = 24'h548b_aa;
         171:  lut_data = 24'h548c_b8;
         172:  lut_data = 24'h548d_cd;
         173:  lut_data = 24'h548e_dd;
         174:  lut_data = 24'h548f_ea;
         175:  lut_data = 24'h5490_1d;
         // Color matrix
         176:  lut_data = 24'h5381_1e;
         177:  lut_data = 24'h5382_5b;
         178:  lut_data = 24'h5383_08;
         179:  lut_data = 24'h5384_0a;
         180:  lut_data = 24'h5385_7e;
         181:  lut_data = 24'h5386_88;
         182:  lut_data = 24'h5387_7c;
         183:  lut_data = 24'h5388_6c;
         184:  lut_data = 24'h5389_10;
         185:  lut_data = 24'h538a_01;
         186:  lut_data = 24'h538b_98;
         // UV adjust
         187:  lut_data = 24'h5580_06;
         188:  lut_data = 24'h5583_40;
         189:  lut_data = 24'h5584_10;
         190:  lut_data = 24'h5589_10;
         191:  lut_data = 24'h558a_00;
         192:  lut_data = 24'h558b_f8;
         193:  lut_data = 24'h501d_40;
         // CIP
         194:  lut_data = 24'h5300_08;
         195:  lut_data = 24'h5301_30;
         196:  lut_data = 24'h5302_10;
         197:  lut_data = 24'h5303_00;
         198:  lut_data = 24'h5304_08;
         199:  lut_data = 24'h5305_30;
         200:  lut_data = 24'h5306_08;
         201:  lut_data = 24'h5307_16;
         202:  lut_data = 24'h5309_08;
         203:  lut_data = 24'h530a_30;
         204:  lut_data = 24'h530b_04;
         205:  lut_data = 24'h530c_06;
         206:  lut_data = 24'h5025_00;
         207:  lut_data = 24'h3008_02; // wake up from standby
         // PLL & timing (24MHz -> 84MHz PCLK)
         208:  lut_data = 24'h3035_21;
         209:  lut_data = 24'h3036_69;
         210:  lut_data = 24'h3c07_07;
         211:  lut_data = 24'h3820_47;
         212:  lut_data = 24'h3821_01;
         213:  lut_data = 24'h3814_31;
         214:  lut_data = 24'h3815_31;
         215:  lut_data = 24'h3800_00;
         216:  lut_data = 24'h3801_00;
         217:  lut_data = 24'h3802_00;
         218:  lut_data = 24'h3803_fa;
         219:  lut_data = 24'h3804_0a;
         220:  lut_data = 24'h3805_3f;
         221:  lut_data = 24'h3806_06;
         222:  lut_data = 24'h3807_a9;
        `ifdef PIXEL_1280x720
         223:  lut_data = 24'h3808_05; // DVPHO 1280
         224:  lut_data = 24'h3809_00;
         225:  lut_data = 24'h380a_02; // DVPVO 720
         226:  lut_data = 24'h380b_d0;
        `elsif PIXEL_640x480
         223:  lut_data = 24'h3808_02; // DVPHO 640
         224:  lut_data = 24'h3809_80;
         225:  lut_data = 24'h380a_01; // DVPVO 480
         226:  lut_data = 24'h380b_e0;
        `endif
         227:  lut_data = 24'h380c_07; // HTS 1892
         228:  lut_data = 24'h380d_64;
         229:  lut_data = 24'h380e_02; // VTS 740
         230:  lut_data = 24'h380f_e4;
         231:  lut_data = 24'h3813_04;
         232:  lut_data = 24'h3618_00;
         233:  lut_data = 24'h3612_29;
         234:  lut_data = 24'h3709_52;
         235:  lut_data = 24'h370c_03;
         236:  lut_data = 24'h3a02_02;
         237:  lut_data = 24'h3a03_e0;
         238:  lut_data = 24'h3a14_02;
         239:  lut_data = 24'h3a15_e0;
         240:  lut_data = 24'h4004_02;
         241:  lut_data = 24'h3002_1c;
         242:  lut_data = 24'h3006_c3;
         243:  lut_data = 24'h4713_03;
         244:  lut_data = 24'h4407_04;
         245:  lut_data = 24'h460b_37;
         246:  lut_data = 24'h460c_20;
         247:  lut_data = 24'h4837_16;
         248:  lut_data = 24'h3824_04;
         249:  lut_data = 24'h5001_83;
         250:  lut_data = 24'h3503_00;
         251:  lut_data = 24'h4740_20;
         252:  lut_data = 24'h503d_80; // standard 8 color bar
         253:  lut_data = 24'h4741_00;
        default: lut_data = 24'h0000_00;
        endcase
    end

endmodule
