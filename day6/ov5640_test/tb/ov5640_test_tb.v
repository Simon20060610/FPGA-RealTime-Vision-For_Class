`timescale 1ns/1ps
`include "../rtl/param.v"
// ============================================================================
// OV5640 自检系统仿真 Testbench (内置 OV5640 SCCB 从机 + DVP 发生器模型)
// ============================================================================
module ov5640_test_tb();

    reg         clk;
    reg         rst_n;
    reg  [4:0]  sw;

    wire        cmos_scl;
    wire        cmos_sda;
    wire        cmos_xclk;
    reg         cmos_pclk;
    reg         cmos_vsync;
    reg         cmos_href;
    wire        cmos_resetb;
    wire        cmos_pwdn;
    reg  [7:0]  cmos_din;

    wire [3:0]  led;
    wire [5:0]  sel;
    wire [7:0]  dig;
    wire        vga_hsync;
    wire        vga_vsync;
    wire [15:0] vga_rgb;

    // 模拟外部 4.7k 上拉电阻 (开漏 SCL & SDA)
    pullup(cmos_scl);
    pullup(cmos_sda);

    // 缩短延时参数加速仿真 (其余逻辑与上板完全一致)
    ov5640_test_top #(
        .T_PWDN_MS   (22'd100    ),
        .T_RST_MS    (22'd100    ),
        .T_WAIT_MS   (22'd200    ),
        .T_SWRST     (22'd100    ),
        .T_GAP       (22'd20     ),
        .ONE_SEC_50M (26'd200_000),
        .PCLK_DIV_1M (20'd4_000  ),
        .SCAN_DIV    (16'd50     )
    ) dut (
        .clk        (clk        ),
        .rst_n      (rst_n      ),
        .sw         (sw         ),
        .cmos_scl   (cmos_scl   ),
        .cmos_sda   (cmos_sda   ),
        .cmos_xclk  (cmos_xclk  ),
        .cmos_pclk  (cmos_pclk  ),
        .cmos_vsync (cmos_vsync ),
        .cmos_href  (cmos_href  ),
        .cmos_resetb(cmos_resetb),
        .cmos_pwdn  (cmos_pwdn  ),
        .cmos_din   (cmos_din   ),
        .led        (led        ),
        .sel        (sel        ),
        .dig        (dig        ),
        .vga_hsync  (vga_hsync  ),
        .vga_vsync  (vga_vsync  ),
        .vga_rgb    (vga_rgb    )
    );

    // 加快仿真中的 IIC 速率 (用 50MHz / 5MHz = 10 周期, 保持完整 SCCB 状态机波形)
    defparam dut.u_iic_intf.IIC_CLOCK = 2_500_000;

    // 50MHz 系统时钟
    initial clk = 1'b0;
    always #10 clk = ~clk;

    // 84MHz 模拟 PCLK (周期 ~12ns)
    initial cmos_pclk = 1'b0;
    always #6 cmos_pclk = ~cmos_pclk;

    // ========================================================================
    // OV5640 SCCB 从机行为模型
    // ========================================================================
    reg         slave_sda_oe;
    reg         slave_sda_out;
    assign cmos_sda = slave_sda_oe ? slave_sda_out : 1'bz;

    reg         sccb_active;
    reg  [3:0]  bit_idx;
    reg  [7:0]  rx_shift;
    reg  [2:0]  byte_idx;
    reg         is_read_txn;
    reg  [15:0] reg_addr;
    reg  [7:0]  wr_data_lat;
    reg  [7:0]  tx_byte;

    integer     wr_reg_count;
    reg  [15:0] first_wr_addr, last_wr_addr;
    reg  [7:0]  first_wr_val,  last_wr_val;
    reg         colorbar_reg_seen;
    integer     bad_txn_count;

    initial begin
        slave_sda_oe      = 1'b0;
        slave_sda_out     = 1'b1;
        sccb_active       = 1'b0;
        bit_idx           = 4'd0;
        byte_idx          = 3'd0;
        is_read_txn       = 1'b0;
        reg_addr          = 16'h0000;
        wr_data_lat       = 8'h00;
        wr_reg_count      = 0;
        colorbar_reg_seen = 1'b0;
        bad_txn_count     = 0;
    end

    // 检测 START: SCL 为高时 SDA 下降沿
    always @(negedge cmos_sda) begin
        if (cmos_scl === 1'b1 && cmos_pwdn === 1'b0 && cmos_resetb === 1'b1) begin
            if (sccb_active) begin
                $display("[ERROR] Unexpected repeated START mid-transaction at %0t!", $time);
                bad_txn_count = bad_txn_count + 1;
            end
            sccb_active  = 1'b1;
            bit_idx      = 4'd0;
            byte_idx     = 3'd0;
            is_read_txn  = 1'b0;
            slave_sda_oe = 1'b0;
        end
    end

    // 检测 STOP: SCL 为高时 SDA 上升沿
    always @(posedge cmos_sda) begin
        if (cmos_scl === 1'b1 && sccb_active) begin
            sccb_active  = 1'b0;
            slave_sda_oe = 1'b0;
            // 验证完整写事务 (4字节: 0x78, addr_h, addr_l, data)
            if (!is_read_txn && byte_idx == 3'd4) begin
                wr_reg_count = wr_reg_count + 1;
                if (wr_reg_count == 1) begin
                    first_wr_addr = reg_addr;
                    first_wr_val  = wr_data_lat;
                end
                last_wr_addr = reg_addr;
                last_wr_val  = wr_data_lat;
                if (reg_addr == 16'h503D && wr_data_lat == 8'h80)
                    colorbar_reg_seen = 1'b1;
            end
        end
    end

    // SCL 上升沿采样主机发送的 bit (bit_idx: 0..7 为数据位, 8 为第9拍ACK/NACK)
    always @(posedge cmos_scl) begin
        if (sccb_active) begin
            if (bit_idx < 4'd8) begin
                if (!(is_read_txn && byte_idx == 3'd1)) begin
                    rx_shift = {rx_shift[6:0], cmos_sda};
                end
                bit_idx = bit_idx + 1'b1; // 采样完第8位后 bit_idx == 8
            end
            else if (bit_idx == 4'd8) begin
                // 第9拍 ACK/NACK
                if (is_read_txn && byte_idx == 3'd1) begin
                    if (cmos_sda !== 1'b1) begin
                        $display("[ERROR] Expected Master NACK on SCCB read at %0t!", $time);
                        bad_txn_count = bad_txn_count + 1;
                    end
                end
                bit_idx = 4'd9; // 第9拍结束标记
            end
        end
    end

    // SCL 下降沿驱动 ACK 或下一位读数据
    always @(negedge cmos_scl) begin
        if (sccb_active) begin
            if (bit_idx == 4'd0) begin
                // START 后第一个 SCL 下降沿, 主机即将发 bit7, 从机保持释放
                slave_sda_oe = 1'b0;
            end
            else if (bit_idx < 4'd8) begin
                if (is_read_txn && byte_idx == 3'd1) begin
                    slave_sda_oe  = 1'b1;
                    slave_sda_out = tx_byte[7 - bit_idx];
                end
            end
            else if (bit_idx == 4'd8) begin
                // 刚采完 8 bit, 进入第9拍 ACK
                if (is_read_txn && byte_idx == 3'd1) begin
                    // 读数据完成, 释放 SDA 等主机发 NACK
                    slave_sda_oe = 1'b0;
                end
                else begin
                    if (byte_idx == 3'd0) begin
                        if (rx_shift == 8'h78) begin
                            is_read_txn   = 1'b0;
                            slave_sda_oe  = 1'b1;
                            slave_sda_out = 1'b0; // ACK
                        end
                        else if (rx_shift == 8'h79) begin
                            is_read_txn   = 1'b1;
                            slave_sda_oe  = 1'b1;
                            slave_sda_out = 1'b0; // ACK
                            if (reg_addr == 16'h300A)      tx_byte = 8'h56;
                            else if (reg_addr == 16'h300B) tx_byte = 8'h40;
                            else                           tx_byte = 8'hAA;
                        end
                        else begin
                            slave_sda_oe = 1'b0; // NACK
                        end
                    end
                    else begin
                        if (byte_idx == 3'd1) reg_addr[15:8] = rx_shift;
                        if (byte_idx == 3'd2) reg_addr[7:0]  = rx_shift;
                        if (byte_idx == 3'd3) wr_data_lat    = rx_shift;
                        slave_sda_oe  = 1'b1;
                        slave_sda_out = 1'b0; // ACK
                    end
                end
            end
            else if (bit_idx == 4'd9) begin
                // ACK 拍结束, 准备下一字节
                bit_idx  = 4'd0;
                byte_idx = byte_idx + 1'b1;
                if (is_read_txn && byte_idx == 3'd1) begin
                    slave_sda_oe  = 1'b1;
                    slave_sda_out = tx_byte[7]; // 输出 MSB
                end
                else begin
                    slave_sda_oe = 1'b0;
                end
            end
        end
    end

    // ========================================================================
    // 激励与自动化检查
    // ========================================================================
    integer row, col;
    integer vld_cnt;
    integer eop_seen;
    reg [15:0] rgb565_px;

    always @(posedge cmos_pclk) begin
        if (dut.pixel_vld) vld_cnt = vld_cnt + 1;
        if (dut.eop)       eop_seen = eop_seen + 1;
    end

    initial begin
        rst_n      = 1'b0;
        sw         = 5'b00000; // 默认: ID模式, 正常252寄存器, XCLK高阻(适配自带晶振模块)
        cmos_vsync = 1'b0;
        cmos_href  = 1'b0;
        cmos_din   = 8'h00;
        vld_cnt    = 0;
        eop_seen   = 0;

        #200;
        rst_n = 1'b1;

        // 1. 等待 PLL 锁定与硬件上电序列
        wait(dut.pll_locked === 1'b1);
        $display("[PASS] PLL locked at %0t", $time);

        // 等待 ID 读取与全部 252 寄存器配置完成
        wait(dut.cfg_done === 1'b1);
        #500;
        $display("[INFO] cfg_done=1 at %0t | chip_id=0x%04h | id_ok=%b | ack_err=%b | wr_regs=%0d | bad_txns=%0d | led[0]=%b",
                 $time, dut.chip_id, dut.id_ok, dut.ack_err, wr_reg_count, bad_txn_count, led[0]);
        $display("[INFO] first_wr: 0x%04h=0x%02h | last_wr: 0x%04h=0x%02h",
                 first_wr_addr, first_wr_val, last_wr_addr, last_wr_val);

        if (dut.chip_id !== 16'h5640) begin
            $display("[FAIL] chip_id mismatch! expected 0x5640 got 0x%04h", dut.chip_id);
            $stop;
        end
        if (dut.ack_err !== 1'b0 || bad_txn_count != 0) begin
            $display("[FAIL] SCCB errors detected! ack_err=%b bad_txn_count=%0d", dut.ack_err, bad_txn_count);
            $stop;
        end
        if (wr_reg_count != 252) begin
            $display("[FAIL] Expected 252 register writes, got %0d", wr_reg_count);
            $stop;
        end
        if (first_wr_addr !== 16'h3103 || first_wr_val !== 8'h11 ||
            last_wr_addr  !== 16'h4740 || last_wr_val  !== 8'h20) begin
            $display("[FAIL] First/Last register values mismatch!");
            $stop;
        end
        if (led[0] !== 1'b1) begin
            $display("[FAIL] led[0] should be 1 after clean init!");
            $stop;
        end
        $display("[PASS] Stage 1 & 2: SCCB ID=0x5640 & 252-reg init exact match!");

        // 2. 切 SW[4]=1 (SCCB 全地址扫描模式) + 复位, 验证仅扫出 0x78 (1个器件)
        rst_n = 1'b0;
        sw    = 5'b10000;
        #200;
        rst_n = 1'b1;
        wait(dut.pll_locked === 1'b1);
        wait(dut.cfg_done   === 1'b1);
        #500;
        $display("[INFO] Bus scan mode: found=%0d | first_addr=0x%02h | led[0]=%b",
                 dut.scan_found_cnt, dut.scan_first_addr, led[0]);
        if (dut.scan_found_cnt != 8'd1 || dut.scan_first_addr !== 8'h78 || !led[0]) begin
            $display("[FAIL] Bus scan failed!");
            $stop;
        end
        $display("[PASS] Bus scan found OV5640 at 0x78!");

        // 3. 切 SW[2]=1 (彩条模式) + 复位, 验证写入 254 寄存器并包含 0x503D=0x80
        rst_n             = 1'b0;
        sw                = 5'b00100;
        wr_reg_count      = 0;
        colorbar_reg_seen = 1'b0;
        #200;
        rst_n = 1'b1;
        wait(dut.pll_locked === 1'b1);
        wait(dut.cfg_done   === 1'b1);
        #500;
        $display("[INFO] ColorBar mode: wr_regs=%0d | colorbar_0x503D_80=%b | last=0x%04h:0x%02h | ack_err=%b",
                 wr_reg_count, colorbar_reg_seen, last_wr_addr, last_wr_val, dut.ack_err);
        if (wr_reg_count != 254 || !colorbar_reg_seen || dut.ack_err || !led[0]) begin
            $display("[FAIL] ColorBar mode init check failed!");
            $stop;
        end
        $display("[PASS] ColorBar mode: 254 regs (incl 0x503D=0x80) clean!");

        // 3. 发送 4 行 1280 像素 DVP 时序快速验证 capture sop、meas_h_px 与 VGA 帧缓存首行写入
        @(negedge cmos_pclk);
        cmos_vsync = 1'b1;
        repeat (40) @(negedge cmos_pclk);
        cmos_vsync = 1'b0;
        repeat (40) @(negedge cmos_pclk);

        for (row = 0; row < 4; row = row + 1) begin
            for (col = 0; col < `H_AV; col = col + 1) begin
                case (col / (`H_AV / 4))
                    0: rgb565_px = 16'hF800; // 红 -> RGB332 0xE0
                    1: rgb565_px = 16'h07E0; // 绿 -> RGB332 0x1C
                    2: rgb565_px = 16'h001F; // 蓝 -> RGB332 0x03
                    default: rgb565_px = 16'hFFFF; // 白 -> RGB332 0xFF
                endcase
                @(negedge cmos_pclk);
                cmos_href = 1'b1;
                cmos_din  = rgb565_px[15:8];
                @(negedge cmos_pclk);
                cmos_din  = rgb565_px[7:0];
            end
            @(negedge cmos_pclk);
            cmos_href = 1'b0;
            cmos_din  = 8'h00;
            repeat (10) @(negedge cmos_pclk);
        end

        @(negedge cmos_pclk);
        cmos_vsync = 1'b1;
        repeat (20) @(negedge cmos_pclk);
        cmos_vsync = 1'b0;
        #2000;

        $display("[INFO] DVP quick check: vld_cnt=%0d (expected %0d) | meas_h_px=%0d | meas_v_lines=%0d",
                 vld_cnt, 4 * `H_AV, dut.meas_h_px, dut.meas_v_lines);
        $display("[INFO] VGA FB row0: fb[0]=0x%02h(E0) fb[40]=0x%02h(1C) fb[80]=0x%02h(03) fb[120]=0x%02h(FF)",
                 dut.u_vga_preview.fb_mem[0], dut.u_vga_preview.fb_mem[40],
                 dut.u_vga_preview.fb_mem[80], dut.u_vga_preview.fb_mem[120]);

        if (vld_cnt != 4 * `H_AV || dut.meas_h_px != `H_AV || dut.meas_v_lines != 4) begin
            $display("[FAIL] DVP capture/monitor mismatch!");
            $stop;
        end
        if (dut.u_vga_preview.fb_mem[0] !== 8'hE0 || dut.u_vga_preview.fb_mem[40] !== 8'h1C ||
            dut.u_vga_preview.fb_mem[80] !== 8'h03 || dut.u_vga_preview.fb_mem[120] !== 8'hFF) begin
            $display("[FAIL] VGA framebuffer RGB332 mismatch!");
            $stop;
        end

        $display("============================================================");
        $display("  ALL OV5640 SELF-TEST CHECKS PASSED!");
        $display("============================================================");
        $finish;
    end

endmodule
