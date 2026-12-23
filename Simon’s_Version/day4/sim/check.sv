`timescale 1ns/1ns
// 一天加速为 86400 * 40 拍。每秒覆盖一整轮扫描。
module check_day;
    reg clk = 0, rst_n = 1;
    wire [5:0] sel;
    wire [7:0] dig;
    top dut(.clk(clk), .rst_n(rst_n), .sel(sel), .dig(dig));
    defparam dut.inst_counter.TIME_1S = 40,
             dut.inst_sel_driver.TIME_20US = 6;
    always #10 clk = ~clk;

    integer tick, t, pos, value;
    reg [6:0] code_table [0:9];
    reg [7:0] expected;
    initial begin
        // 独立参考表，按十六进制记录低有效段码。
        $readmemh("digits.hex", code_table);
        #3 rst_n = 0;
        #1;
        if ({dut.cnt_h,dut.cnt_m,dut.cnt_s} !== 0 || sel !== 6'b011111 || dig !== 0)
            $fatal(1,"reset");
        #2 rst_n = 1;
        for (tick=1; tick<=86400*40; tick=tick+1) begin
            @(negedge clk);
            t = (tick/40) % 86400;
            if (dut.cnt_h !== t/3600 || dut.cnt_m !== (t/60)%60 || dut.cnt_s !== t%60)
                $fatal(1,"time tick=%0d",tick);
            pos = (tick/6)%6;
            if (sel !== (6'b111111 ^ (32 >> pos)))
                $fatal(1,"scan tick=%0d",tick);
            // 第 tick 拍输出对应两拍前的位选和时间，包括切换瞬间。
            if (tick >= 2) begin
                pos = ((tick-2)/6)%6;
                t = ((tick-2)/40)%86400;
                case (pos/2)
                    0: value = t%60;
                    1: value = (t/60)%60;
                    2: value = t/3600;
                endcase
                value = (pos%2) ? value/10 : value%10;
                expected = {(pos!=2 && pos!=4),code_table[value]};
                if (dig !== expected)
                    $fatal(1,"display tick=%0d got=%h expected=%h",tick,dig,expected);
            end
        end
        $display("PASS 86400 seconds, rollover, scan, digits and dots");
        $finish;
    end
endmodule
