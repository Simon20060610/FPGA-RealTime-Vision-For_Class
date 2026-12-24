// ============================================================================
// Multi-Channel Key Debouncer (20ms @ 50MHz, active-low) + Switch Synchronizer
// ============================================================================
module key_sw_ctrl #(
    parameter KEY_NUM    = 4          ,
    parameter SW_NUM     = 6          ,
    parameter DB_CYCLES  = 20'd1000_000   // 20ms @ 50MHz (override in sim)
)(
    input                       clk         ,
    input                       rst_n       ,
    input       [KEY_NUM-1:0]   key_in_n    ,   // active-low mechanical keys
    input       [SW_NUM-1:0]    sw_in       ,   // raw slide switches
    output reg  [KEY_NUM-1:0]   key_pulse   ,   // 1-cycle active-high press pulse
    output reg  [SW_NUM-1:0]    sw_sync         // 2-FF synchronized switch states
);

    reg [KEY_NUM-1:0] key_s0, key_s1, key_stable, key_stable_d;
    reg [19:0]        db_cnt [0:KEY_NUM-1];
    reg [SW_NUM-1:0]  sw_s0;

    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_s0       <= {KEY_NUM{1'b1}};
            key_s1       <= {KEY_NUM{1'b1}};
            key_stable   <= {KEY_NUM{1'b1}};
            key_stable_d <= {KEY_NUM{1'b1}};
            key_pulse    <= {KEY_NUM{1'b0}};
            sw_s0        <= {SW_NUM{1'b0}};
            sw_sync      <= {SW_NUM{1'b0}};
            for (i = 0; i < KEY_NUM; i = i + 1)
                db_cnt[i] <= 20'd0;
        end
        else begin
            key_s0       <= key_in_n;
            key_s1       <= key_s0;
            key_stable_d <= key_stable;
            sw_s0        <= sw_in;
            sw_sync      <= sw_s0;

            for (i = 0; i < KEY_NUM; i = i + 1) begin
                if (key_s1[i] == key_stable[i]) begin
                    db_cnt[i] <= 20'd0;
                end
                else if (db_cnt[i] >= DB_CYCLES - 1) begin
                    db_cnt[i]     <= 20'd0;
                    key_stable[i] <= key_s1[i];
                end
                else begin
                    db_cnt[i] <= db_cnt[i] + 20'd1;
                end
                // Falling edge of debounced active-low key -> 1-cycle press pulse
                key_pulse[i] <= key_stable_d[i] & ~key_stable[i];
            end
        end
    end

endmodule
