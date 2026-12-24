`timescale 1ns/1ps
`include "../rtl/param.v"

module sdram_ctrl_tb;

    localparam BURST_LEN  = 512;
    localparam FRAME_SIZE = 1024;   // 2 个 512 突发 = 1 帧, 加速仿真验证完整多帧流程

    // 三路异步时钟: 100MHz SDRAM / ~83.3MHz PCLK / ~74.6MHz VGA
    reg         clk;
    reg         clk_in;
    reg         clk_out;
    reg         rst_n;

    // capture 侧激励
    reg  [15:0] pixel_data;
    reg         pixel_vld;
    reg         sop;
    reg         eop;

    // vga 侧激励与输出
    reg         vga_rdreq;
    wire [15:0] vga_data;
    wire        vga_vld;

    // Avalon-MM 接口
    wire [23:0] avs_address;
    wire [1:0]  avs_byteenable_n;
    wire        avs_chipselect;
    wire [15:0] avs_writedata;
    wire        avs_read_n;
    wire        avs_write_n;
    reg  [15:0] avs_readdata;
    reg         avs_readdatavalid;
    reg         avs_waitrequest;

    sdram_ctrl #(
        .BURST_LENTH (BURST_LEN ),
        .UP_VALUE    (1400      ),
        .LOW_VALUE   (600       ),
        .FRAME_SIZE  (FRAME_SIZE)
    ) dut (
        .clk               (clk               ),
        .clk_in            (clk_in            ),
        .clk_out           (clk_out           ),
        .rst_n             (rst_n             ),
        .pixel_data        (pixel_data        ),
        .pixel_vld         (pixel_vld         ),
        .sop               (sop               ),
        .eop               (eop               ),
        .vga_rdreq         (vga_rdreq         ),
        .vga_data          (vga_data          ),
        .vga_vld           (vga_vld           ),
        .avs_address       (avs_address       ),
        .avs_byteenable_n  (avs_byteenable_n  ),
        .avs_chipselect    (avs_chipselect    ),
        .avs_writedata     (avs_writedata     ),
        .avs_read_n        (avs_read_n        ),
        .avs_write_n       (avs_write_n       ),
        .avs_readdata      (avs_readdata      ),
        .avs_readdatavalid (avs_readdatavalid ),
        .avs_waitrequest   (avs_waitrequest   )
    );

    initial clk     = 1'b0;
    initial clk_in  = 1'b0;
    initial clk_out = 1'b0;
    always #5.0  clk     = ~clk;        // 100.0 MHz
    always #6.0  clk_in  = ~clk_in;     //  83.3 MHz
    always #6.7  clk_out = ~clk_out;    //  74.6 MHz

    // ========================================================================
    // Avalon-MM SDRAM 行为模型 (严格匹配 sdram_ip_SDRAM_IP.v 的地址映射)
    //   bank = {avs_address[23], avs_address[9]}
    //   row  = avs_address[22:10]
    //   col  = avs_address[8:0]
    //   带周期性 waitrequest 停顿与 4 拍 CAS 读延迟流水线
    // ========================================================================
    reg [15:0] sdram_mem [0:3][0:FRAME_SIZE-1];
    wire [1:0]  avs_bank = {avs_address[23], avs_address[9]};
    wire [21:0] avs_lin  = {avs_address[22:10], avs_address[8:0]};

    reg  [3:0]  rd_pipe_vld;
    reg  [15:0] rd_pipe_dat [0:3];
    reg  [3:0]  wait_cnt;

    integer wr_txn_cnt;
    integer rd_txn_cnt;
    integer wait_stall_cnt;
    integer bank_swap_cnt;
    integer err_cnt;

    integer b_idx, a_idx;
    initial begin
        for (b_idx = 0; b_idx < 4; b_idx = b_idx + 1)
            for (a_idx = 0; a_idx < FRAME_SIZE; a_idx = a_idx + 1)
                sdram_mem[b_idx][a_idx] = (16'hA000 | (b_idx << 12)) + a_idx[15:0];
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wait_cnt          <= 4'd0;
            avs_waitrequest   <= 1'b0;
            rd_pipe_vld       <= 4'd0;
            avs_readdatavalid <= 1'b0;
            avs_readdata      <= 16'd0;
            wr_txn_cnt        <= 0;
            rd_txn_cnt        <= 0;
            wait_stall_cnt    <= 0;
        end
        else begin
            // 每 8 拍插入 2 拍 waitrequest 反压, 检验 AVS 握手与突发计数稳定性
            wait_cnt <= wait_cnt + 4'd1;
            avs_waitrequest <= (wait_cnt == 4'd5 || wait_cnt == 4'd6);

            if ((~avs_write_n || ~avs_read_n) && avs_waitrequest)
                wait_stall_cnt <= wait_stall_cnt + 1;

            // 写接收
            if (avs_chipselect && ~avs_write_n && ~avs_waitrequest) begin
                if (avs_lin < FRAME_SIZE)
                    sdram_mem[avs_bank][avs_lin] <= avs_writedata;
                wr_txn_cnt <= wr_txn_cnt + 1;
            end

            // 读命令进入 4 拍 CAS 延迟流水线
            rd_pipe_vld[0] <= (avs_chipselect && ~avs_read_n && ~avs_waitrequest);
            rd_pipe_dat[0] <= (avs_lin < FRAME_SIZE) ? sdram_mem[avs_bank][avs_lin] : 16'hDEAD;
            if (avs_chipselect && ~avs_read_n && ~avs_waitrequest)
                rd_txn_cnt <= rd_txn_cnt + 1;

            rd_pipe_vld[1] <= rd_pipe_vld[0]; rd_pipe_dat[1] <= rd_pipe_dat[0];
            rd_pipe_vld[2] <= rd_pipe_vld[1]; rd_pipe_dat[2] <= rd_pipe_dat[1];
            rd_pipe_vld[3] <= rd_pipe_vld[2]; rd_pipe_dat[3] <= rd_pipe_dat[2];

            avs_readdatavalid <= rd_pipe_vld[3];
            avs_readdata      <= rd_pipe_dat[3];
        end
    end

    // 监控乒乓切换与读写仲裁交替
    reg [1:0] prev_wr_bank;
    integer   wr_burst_cnt, rd_burst_cnt, alt_arb_cnt;
    reg       prev_op; // 0=W, 1=R
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            prev_wr_bank  <= 2'b01;
            bank_swap_cnt <= 0;
            wr_burst_cnt  <= 0;
            rd_burst_cnt  <= 0;
            alt_arb_cnt   <= 0;
            prev_op       <= 1'b0;
        end
        else begin
            if (dut.wr_bank !== prev_wr_bank) begin
                bank_swap_cnt <= bank_swap_cnt + 1;
                $display("[INFO] %0t ns: Bank swapped! wr_bank=%b rd_bank=%b",
                         $time, dut.wr_bank, dut.rd_bank);
                prev_wr_bank <= dut.wr_bank;
            end
            if (dut.idle2write) begin
                wr_burst_cnt <= wr_burst_cnt + 1;
                if (prev_op == 1'b1) alt_arb_cnt <= alt_arb_cnt + 1;
                prev_op <= 1'b0;
            end
            else if (dut.idle2read) begin
                rd_burst_cnt <= rd_burst_cnt + 1;
                if (prev_op == 1'b0 && wr_burst_cnt > 0) alt_arb_cnt <= alt_arb_cnt + 1;
                prev_op <= 1'b1;
            end
        end
    end

    // ========================================================================
    // 任务: 模拟 capture 输出一整帧像素 (每 2 个 pclk 产生 1 个有效像素)
    // ========================================================================
    task send_frame;
        input [15:0] frame_base;
        integer p;
        begin
            for (p = 0; p < FRAME_SIZE; p = p + 1) begin
                @(posedge clk_in);
                pixel_vld  <= 1'b0;
                sop        <= 1'b0;
                eop        <= 1'b0;
                @(posedge clk_in);
                pixel_data <= frame_base + p[15:0];
                pixel_vld  <= 1'b1;
                sop        <= (p == 0);
                eop        <= (p == FRAME_SIZE - 1);
            end
            @(posedge clk_in);
            pixel_vld <= 1'b0;
            sop       <= 1'b0;
            eop       <= 1'b0;
        end
    endtask

    // ========================================================================
    // 任务: 在 VGA 时钟域等待并校验一整帧预期像素
    // ========================================================================
    task expect_vga_frame;
        input [15:0] expected_base;
        input [8*24-1:0] tag;
        integer matched;
        integer guard;
        begin
            matched = 0;
            guard   = 0;
            vga_rdreq = 1'b1;
            // 先跳过上一帧残留在 rd_fifo 里的旧数据, 对齐到新帧头像素 expected_base
            while (matched == 0 && guard < FRAME_SIZE * 10) begin
                @(posedge clk_out);
                guard = guard + 1;
                if (vga_vld) begin
                    if (vga_data === expected_base) begin
                        matched = 1;
                    end
                end
            end
            if (matched == 0) begin
                $display("[FAIL] %0s: Never saw frame start pixel 0x%04h!", tag, expected_base);
                err_cnt = err_cnt + 1;
            end
            else begin
                while (matched < FRAME_SIZE && guard < FRAME_SIZE * 16) begin
                    @(posedge clk_out);
                    guard = guard + 1;
                    if (vga_vld) begin
                        if (vga_data !== (expected_base + matched[15:0])) begin
                            if (err_cnt < 10)
                                $display("[FAIL] %0s px[%0d]: got 0x%04h, expected 0x%04h",
                                         tag, matched, vga_data, expected_base + matched[15:0]);
                            err_cnt = err_cnt + 1;
                        end
                        matched = matched + 1;
                    end
                end
                if (matched == FRAME_SIZE)
                    $display("[PASS] %0s: All %0d pixels matched (0x%04h..0x%04h)!",
                             tag, FRAME_SIZE, expected_base, expected_base + FRAME_SIZE - 1);
                else begin
                    $display("[FAIL] %0s: Only received %0d/%0d pixels!", tag, matched, FRAME_SIZE);
                    err_cnt = err_cnt + 1;
                end
            end
            vga_rdreq = 1'b0;
        end
    endtask

    // ========================================================================
    // 主测试流程: 覆盖 5 大知识点
    // ========================================================================
    integer i;
    integer mem_err;
    initial begin
        rst_n      = 1'b0;
        pixel_data = 16'd0;
        pixel_vld  = 1'b0;
        sop        = 1'b0;
        eop        = 1'b0;
        vga_rdreq  = 1'b0;
        err_cnt    = 0;

        #100;
        rst_n = 1'b1;
        #200;

        // --------------------------------------------------------------------
        // 测试 1: 写入 Frame 1 (0x1000..0x13FF) 到 Bank 01, 期间保持 VGA 暂停
        //         验证 AVS 写突发、waitrequest 反压与地址映射
        // --------------------------------------------------------------------
        $display("=== Test 1: Write Frame 1 to Bank 01 (with AVS waitrequest) ===");
        // 保持 vga_rdreq=0 -> rd_fifo 会先预读填充到 >UP_VALUE (1400), 覆盖初始读仲裁
        // 等待 rd_fifo 至少触发一次读突发后, 同时发起 Frame 1 写入测试读写并发仲裁
        send_frame(16'h1000);
        wait (dut.wr_finish_flag == 1'b1);
        repeat (10) @(posedge clk_in);

        mem_err = 0;
        for (i = 0; i < FRAME_SIZE; i = i + 1) begin
            if (sdram_mem[1][i] !== (16'h1000 + i[15:0]))
                mem_err = mem_err + 1;
        end
        if (mem_err == 0)
            $display("[PASS] Frame 1 stored cleanly in SDRAM Bank 01 (1024/1024 words)!");
        else begin
            $display("[FAIL] Frame 1 Bank 01 mismatch count = %0d", mem_err);
            err_cnt = err_cnt + 1;
        end

        // --------------------------------------------------------------------
        // 测试 2: 丢帧测试 —— 此时 wr_finish_flag==1 (写完未读完),
        //         送入 Frame 2 (0x2000..0x23FF), 必须整帧丢弃且不破坏 Bank 01
        // --------------------------------------------------------------------
        $display("=== Test 2: Drop Frame 2 while wr_finish_flag==1 ===");
        if (dut.wr_finish_flag_r[1] !== 1'b1) begin
            $display("[FAIL] Expected wr_finish_flag_r[1]==1 before Frame 2!");
            err_cnt = err_cnt + 1;
        end
        send_frame(16'h2000);
        repeat (30) @(posedge clk);

        mem_err = 0;
        for (i = 0; i < FRAME_SIZE; i = i + 1) begin
            if (sdram_mem[1][i] !== (16'h1000 + i[15:0]))
                mem_err = mem_err + 1;
        end
        if (mem_err == 0 && dut.wrfifo_rdusedw == 0)
            $display("[PASS] Frame 2 dropped cleanly! Bank 01 intact & wr_fifo empty.");
        else begin
            $display("[FAIL] Frame 2 leaked! mem_err=%0d wrfifo_rdusedw=%0d",
                     mem_err, dut.wrfifo_rdusedw);
            err_cnt = err_cnt + 1;
        end

        // --------------------------------------------------------------------
        // 测试 3: 乒乓切换 —— 启动 VGA 消费 rd_fifo, 触发 Bank 01 <-> Bank 10 互换,
        //         并验证 VGA 侧读出完整的 Frame 1 (0x1000..0x13FF)
        // --------------------------------------------------------------------
        $display("=== Test 3: Ping-Pong Bank Swap & VGA Readback of Frame 1 ===");
        expect_vga_frame(16'h1000, "VGA Frame 1");

        // --------------------------------------------------------------------
        // 测试 4: 并发读写仲裁 + 二次乒乓切换 —— 边读 Frame 1 边写 Frame 3 到 Bank 10,
        //         切换后 VGA 校验完整的 Frame 3 (0x3000..0x33FF)
        // --------------------------------------------------------------------
        $display("=== Test 4: Concurrent R/W Arbitration & Frame 3 to Bank 10 ===");
        fork
            begin
                // 持续 VGA 读以产生并发读请求
                vga_rdreq = 1'b1;
                wait (dut.wr_finish_flag == 1'b1);
                repeat (200) @(posedge clk_out);
                vga_rdreq = 1'b0;
            end
            begin
                // 等待上一次切换后的 wr_finish_flag_r[1] 同步清零再发 Frame 3
                wait (dut.wr_finish_flag_r[1] == 1'b0);
                repeat (5) @(posedge clk_in);
                send_frame(16'h3000);
            end
        join

        expect_vga_frame(16'h3000, "VGA Frame 3");

        // --------------------------------------------------------------------
        // 汇总检查
        // --------------------------------------------------------------------
        $display("------------------------------------------------------------");
        $display("[SUMMARY] wr_bursts=%0d rd_bursts=%0d r/w_alternations=%0d wait_stalls=%0d bank_swaps=%0d",
                 wr_burst_cnt, rd_burst_cnt, alt_arb_cnt, wait_stall_cnt, bank_swap_cnt);
        if (bank_swap_cnt < 2) begin
            $display("[FAIL] Expected at least 2 ping-pong bank swaps, got %0d", bank_swap_cnt);
            err_cnt = err_cnt + 1;
        end
        if (wait_stall_cnt == 0) begin
            $display("[FAIL] waitrequest backpressure was never exercised!");
            err_cnt = err_cnt + 1;
        end
        if (err_cnt == 0) begin
            $display("============================================================");
            $display("  ALL DAY7 SDRAM_CTRL CHECKS PASSED!");
            $display("============================================================");
        end
        else begin
            $display("============================================================");
            $display("  SDRAM_CTRL CHECKS FAILED: %0d error(s)!", err_cnt);
            $display("============================================================");
        end
        $finish;
    end

endmodule
