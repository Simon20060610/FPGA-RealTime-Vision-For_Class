// ============================================================================
// Multi-Mode Passive Buzzer Controller (AWC_C4MB PIN_J1, idle = HIGH)
//   - Calib OK : pleasant double high-pitch chirp (1046Hz + 1318Hz)
//   - WARN     : slow gentle beep (880Hz, 120ms ON / 880ms OFF)
//   - ALARM    : urgent dual-tone security siren (1250Hz / 833Hz alternating)
//   - Mute     : forces buzzer = 1'b1 (silent, no current draw)
// ============================================================================
module beep_ctrl #(
    parameter CLK_FREQ = 50_000_000 ,
    parameter MS_DIV   = 50_000        // 1ms @ 50MHz (override in sim)
)(
    input               clk             ,
    input               rst_n           ,
    input       [2:0]   sys_state       ,   // 3=WARN, 4=ALARM
    input               calib_beep_pulse,   // 1-cycle trigger on calibration done
    input               mute            ,   // SW2: 1=silent
    output reg          buzzer              // PIN_J1 (idle HIGH)
);

    localparam ST_WARN  = 3'd3,
               ST_ALARM = 3'd4;

    // Half-period counts @ 50MHz (50% duty square wave)
    localparam [15:0] HALF_1318 = 16'd18_968,
                      HALF_1250 = 16'd20_000,
                      HALF_1046 = 16'd23_900,
                      HALF_880  = 16'd28_409,
                      HALF_833  = 16'd30_012;

    // 1ms tick generator
    reg [15:0] ms_cnt;
    wire ms_tick = (ms_cnt == MS_DIV - 1);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            ms_cnt <= 16'd0;
        else if (ms_tick)
            ms_cnt <= 16'd0;
        else
            ms_cnt <= ms_cnt + 16'd1;
    end

    // Calibration double-chirp sequencer (0..250ms)
    reg       chirp_active;
    reg [8:0] chirp_ms;
    // Periodic rhythm timer (0..999ms)
    reg [9:0] rhythm_ms;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            chirp_active <= 1'b0;
            chirp_ms     <= 9'd0;
            rhythm_ms    <= 10'd0;
        end
        else begin
            if (calib_beep_pulse) begin
                chirp_active <= 1'b1;
                chirp_ms     <= 9'd0;
            end
            else if (chirp_active && ms_tick) begin
                if (chirp_ms >= 9'd240) begin
                    chirp_active <= 1'b0;
                    chirp_ms     <= 9'd0;
                end
                else begin
                    chirp_ms <= chirp_ms + 9'd1;
                end
            end

            if (ms_tick)
                rhythm_ms <= (rhythm_ms >= 10'd999) ? 10'd0 : (rhythm_ms + 10'd1);
        end
    end

    // Determine active tone enable and half-period
    reg        tone_en;
    reg [15:0] tone_half;

    always @(*) begin
        tone_en   = 1'b0;
        tone_half = HALF_1046;
        if (mute) begin
            tone_en = 1'b0;
        end
        else if (chirp_active) begin
            if (chirp_ms < 9'd80) begin
                tone_en   = 1'b1;
                tone_half = HALF_1046;
            end
            else if (chirp_ms >= 9'd130 && chirp_ms < 9'd230) begin
                tone_en   = 1'b1;
                tone_half = HALF_1318;
            end
        end
        else if (sys_state == ST_ALARM) begin
            tone_en   = 1'b1;
            tone_half = (rhythm_ms < 10'd200 || (rhythm_ms >= 10'd400 && rhythm_ms < 10'd600) || rhythm_ms >= 10'd800)
                        ? HALF_1250 : HALF_833;
        end
        else if (sys_state == ST_WARN) begin
            tone_en   = (rhythm_ms < 10'd120);
            tone_half = HALF_880;
        end
    end

    // Square-wave oscillator
    reg [15:0] wave_cnt;
    reg        wave_sq;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wave_cnt <= 16'd0;
            wave_sq  <= 1'b1;
            buzzer   <= 1'b1;
        end
        else if (!tone_en) begin
            wave_cnt <= 16'd0;
            wave_sq  <= 1'b1;
            buzzer   <= 1'b1;
        end
        else begin
            if (wave_cnt >= tone_half) begin
                wave_cnt <= 16'd0;
                wave_sq  <= ~wave_sq;
            end
            else begin
                wave_cnt <= wave_cnt + 16'd1;
            end
            buzzer <= wave_sq;
        end
    end

endmodule
