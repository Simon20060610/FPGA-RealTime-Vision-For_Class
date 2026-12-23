# Run after Quartus NativeLink has loaded test1_led_tb.
view wave
# Reuse the recorded data when the simulation has already run.
set ::PrefWave(waveBackground) White
set ::PrefWave(waveForeground) Black
set ::PrefWave(vectorColor) Black
set ::PrefWave(cursorColor) grey40
delete wave *
add wave -label tb_clk sim:/test1_led_tb/tb_clk
add wave -label tb_rst_n sim:/test1_led_tb/tb_rst_n
add wave -label tb_led -radix binary sim:/test1_led_tb/tb_led
add wave -label clk sim:/test1_led_tb/inst_led/clk
add wave -label rst_n sim:/test1_led_tb/inst_led/rst_n
add wave -label led -radix binary sim:/test1_led_tb/inst_led/led
add wave -label cnt -radix unsigned sim:/test1_led_tb/inst_led/cnt
configure wave -timelineunits ps
configure wave -namecolwidth 145
configure wave -valuecolwidth 85
update
WaveRestoreZoom {9626 ns} {10284 ns}
