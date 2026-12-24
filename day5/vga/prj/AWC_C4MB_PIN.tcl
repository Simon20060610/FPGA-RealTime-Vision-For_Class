set_global_assignment -name FAMILY "Cyclone IV E"

set_global_assignment -name RESERVE_ALL_UNUSED_PINS_WEAK_PULLUP "AS INPUT TRI-STATED"
set_global_assignment -name STRATIX_DEVICE_IO_STANDARD "3.3-V LVTTL"
set_global_assignment -name CYCLONEII_RESERVE_NCEO_AFTER_CONFIGURATION "USE AS REGULAR IO"
set_global_assignment -name RESERVE_DATA0_AFTER_CONFIGURATION "USE AS REGULAR IO"
set_global_assignment -name RESERVE_DATA1_AFTER_CONFIGURATION "USE AS REGULAR IO"
set_global_assignment -name RESERVE_FLASH_NCE_AFTER_CONFIGURATION "USE AS REGULAR IO"
set_global_assignment -name RESERVE_DCLK_AFTER_CONFIGURATION "USE AS REGULAR IO"
set_global_assignment -name NUM_PARALLEL_PROCESSORS 4

#引脚参数导入脚本
#时钟、复位
set_location_assignment PIN_E1 -to clk
set_location_assignment PIN_E15 -to rst_n

#LED
#set_location_assignment PIN_D16 -to led[3]
#set_location_assignment PIN_F15 -to led[2]
#set_location_assignment PIN_F16 -to led[1]
#set_location_assignment PIN_G15 -to led_out

#独立按键
#set_location_assignment PIN_F8 -to key_in[3]
#set_location_assignment PIN_M16 -to key_in[2]
#set_location_assignment PIN_M15 -to key_in[1]
#set_location_assignment PIN_E16 -to key_in

#数码管位选
#set_location_assignment PIN_A4 -to seg_sel[5]
#set_location_assignment PIN_B4 -to seg_sel[4]
#set_location_assignment PIN_A3 -to seg_sel[3]
#set_location_assignment PIN_B3 -to seg_sel[2]
#set_location_assignment PIN_A2 -to seg_sel[1]
#set_location_assignment PIN_B1 -to seg_sel[0]

#数码管段选
#set_location_assignment PIN_A5 -to seg_dig[7]
#set_location_assignment PIN_B8 -to seg_dig[6]
#set_location_assignment PIN_A7 -to seg_dig[5]
#set_location_assignment PIN_B6 -to seg_dig[4]
#set_location_assignment PIN_B5 -to seg_dig[3]
#set_location_assignment PIN_A6 -to seg_dig[2]
#set_location_assignment PIN_A8 -to seg_dig[1]
#set_location_assignment PIN_B7 -to seg_dig[0]

#蜂鸣器
#set_location_assignment PIN_J1 -to beep

#UART
#set_location_assignment PIN_M2 -to uart_rxd
#set_location_assignment PIN_G1 -to uart_txd

#温度传感器
#set_location_assignment PIN_E6 -to dq

#EEPROM
#set_location_assignment PIN_L1 -to iic_scl
#set_location_assignment PIN_L2 -to iic_sda

#SPI-FLASH
# set_location_assignment PIN_C1 -to spi_mosi 
# set_location_assignment PIN_H2 -to spi_miso 
# set_location_assignment PIN_D2 -to spi_cs_n 
# set_location_assignment PIN_H1 -to spi_sclk

# VGA
set_location_assignment PIN_C16 -to hsync
set_location_assignment PIN_D15 -to vsync
set_location_assignment PIN_C15 -to rgb_data[ 0]
set_location_assignment PIN_B16 -to rgb_data[ 1]
set_location_assignment PIN_A15 -to rgb_data[ 2]
set_location_assignment PIN_B14 -to rgb_data[ 3]
set_location_assignment PIN_A14 -to rgb_data[ 4]
set_location_assignment PIN_B13 -to rgb_data[ 5]
set_location_assignment PIN_A13 -to rgb_data[ 6]
set_location_assignment PIN_B12 -to rgb_data[ 7]
set_location_assignment PIN_A12 -to rgb_data[ 8]
set_location_assignment PIN_B11 -to rgb_data[ 9]
set_location_assignment PIN_A11 -to rgb_data[10]
set_location_assignment PIN_B10 -to rgb_data[11]
set_location_assignment PIN_A10 -to rgb_data[12]
set_location_assignment PIN_B9  -to rgb_data[13]
set_location_assignment PIN_A9  -to rgb_data[14]
set_location_assignment PIN_C8  -to rgb_data[15]

#CAMERA
#set_location_assignment PIN_C6 -to cmos_scl
#set_location_assignment PIN_D6 -to cmos_sda
#set_location_assignment PIN_D5 -to cmos_pclk
#set_location_assignment PIN_D3 -to cmos_xclk
#set_location_assignment PIN_F1 -to cmos_resetb
#set_location_assignment PIN_F6 -to cmos_vsync
#set_location_assignment PIN_D1 -to cmos_href
#set_location_assignment PIN_G2 -to cmos_pwdn
#set_location_assignment PIN_F5 -to cmos_din[0]
#set_location_assignment PIN_G5 -to cmos_din[1]
#set_location_assignment PIN_D4 -to cmos_din[2]
#set_location_assignment PIN_M1 -to cmos_din[3]
#set_location_assignment PIN_F3 -to cmos_din[4]
#set_location_assignment PIN_F2 -to cmos_din[5]
#set_location_assignment PIN_E5 -to cmos_din[6]
#set_location_assignment PIN_C3 -to cmos_din[7]

#SDRAM
#set_location_assignment PIN_T8  -to mem_addr[0 ]
#set_location_assignment PIN_P9  -to mem_addr[1 ]
#set_location_assignment PIN_T9  -to mem_addr[2 ]
#set_location_assignment PIN_R9  -to mem_addr[3 ]
#set_location_assignment PIN_L16 -to mem_addr[4 ]
#set_location_assignment PIN_L15 -to mem_addr[5 ]
#set_location_assignment PIN_N16 -to mem_addr[6 ]
#set_location_assignment PIN_N15 -to mem_addr[7 ]
#set_location_assignment PIN_P16 -to mem_addr[8 ]
#set_location_assignment PIN_P15 -to mem_addr[9 ]
#set_location_assignment PIN_R8  -to mem_addr[10]
#set_location_assignment PIN_R16 -to mem_addr[11]
#set_location_assignment PIN_T15 -to mem_addr[12]
#
#set_location_assignment PIN_R4  -to  mem_clk
#set_location_assignment PIN_R7  -to  mem_ba[0]
#set_location_assignment PIN_T7  -to  mem_ba[1]
#set_location_assignment PIN_T5  -to  mem_cas_n
#set_location_assignment PIN_R14 -to  mem_cke
#set_location_assignment PIN_R6  -to  mem_ras_n
#set_location_assignment PIN_N1  -to  mem_we_n
#set_location_assignment PIN_T6  -to  mem_cs_n

#set_location_assignment PIN_R5  -to  mem_dq[0 ]
#set_location_assignment PIN_T4  -to  mem_dq[1 ]
#set_location_assignment PIN_T3  -to  mem_dq[2 ]
#set_location_assignment PIN_R3  -to  mem_dq[3 ]
#set_location_assignment PIN_T2  -to  mem_dq[4 ]
#set_location_assignment PIN_R1  -to  mem_dq[5 ]
#set_location_assignment PIN_P2  -to  mem_dq[6 ]
#set_location_assignment PIN_P1  -to  mem_dq[7 ]
#set_location_assignment PIN_R13 -to  mem_dq[8 ]
#set_location_assignment PIN_T13 -to  mem_dq[9 ]
#set_location_assignment PIN_R12 -to  mem_dq[10]
#set_location_assignment PIN_T12 -to  mem_dq[11]
#set_location_assignment PIN_T10 -to  mem_dq[12]
#set_location_assignment PIN_R10 -to  mem_dq[13]
#set_location_assignment PIN_T11 -to  mem_dq[14]
#set_location_assignment PIN_R11 -to  mem_dq[15]

# 设置弱上拉
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[0 ]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[1 ]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[2 ]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[3 ]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[4 ]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[5 ]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[6 ]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[7 ]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[8 ]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[9 ]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[10]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[11]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[12]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[13]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[14]
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to sdram_dq[15]

#set_location_assignment PIN_N2  -to  mem_dqm[0]
#set_location_assignment PIN_T14 -to  mem_dqm[1]


# 40-PIN USER IO
# set_location_assignment PIN_E7  -to 
# set_location_assignment PIN_E8  -to 
# set_location_assignment PIN_F9  -to 
# set_location_assignment PIN_C9  -to 
# set_location_assignment PIN_E10 -to 
# set_location_assignment PIN_D11 -to 
# set_location_assignment PIN_E11 -to 
# set_location_assignment PIN_F10 -to 
# set_location_assignment PIN_F11 -to 
# set_location_assignment PIN_F14 -to 
# set_location_assignment PIN_K9  -to 
# set_location_assignment PIN_G16 -to 
# set_location_assignment PIN_J12 -to 
# set_location_assignment PIN_J14 -to 
# set_location_assignment PIN_K12 -to 
# set_location_assignment PIN_L13 -to 
# set_location_assignment PIN_N14 -to 


# set_location_assignment PIN_D8  -to 
# set_location_assignment PIN_F7  -to 
# set_location_assignment PIN_E9  -to 
# set_location_assignment PIN_D9  -to 
# set_location_assignment PIN_C11 -to 
# set_location_assignment PIN_D12 -to 
# set_location_assignment PIN_C14 -to 
# set_location_assignment PIN_D14 -to 
# set_location_assignment PIN_F13 -to 
# set_location_assignment PIN_G11 -to 
# set_location_assignment PIN_K10 -to 
# set_location_assignment PIN_J11 -to 
# set_location_assignment PIN_J13 -to 
# set_location_assignment PIN_K11 -to 
# set_location_assignment PIN_L14 -to 
# set_location_assignment PIN_L12 -to 
# set_location_assignment PIN_M12 -to 

# DAC
# set_location_assignment PIN_L11 -to da_clk
# set_location_assignment PIN_L9  -to da_sel
# set_location_assignment PIN_M11 -to da_in

# ADC
# set_location_assignment PIN_L10 -to ad_clk
# set_location_assignment PIN_K8  -to ad_sel
# set_location_assignment PIN_C2  -to ad_out

# TF CARD
# set_location_assignment PIN_J15 -to sd_clk
# set_location_assignment PIN_K15 -to sd_cs_n
# set_location_assignment PIN_K16 -to sd_din
# set_location_assignment PIN_J16 -to sd_dout

# 20-PIN OSC IO
# 这个不需要连线

# DS18B20
# set_location_assignment PIN_E6 -to tmp

# IIC-EEPROM Address:1,0,1,0,x,x,x,W0/R1
# set_location_assignment PIN_L1 -to iic_scl
# set_location_assignment PIN_L2 -to iic_sda

# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to iic_scl
# set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to iic_sda

# OLED  Address:0,1,1,1,0,0,0,W0/R1 
# set_location_assignment PIN_L1 -to iic_scl
# set_location_assignment PIN_L2 -to iic_sda

# RTC Address:1,0/1,x,x,x,x,x,W0/R1
# set_location_assignment PIN_L1 -to rtc_sclk
# set_location_assignment PIN_L2 -to rtc_sda
# set_location_assignment PIN_K2 -to rtc_ce

# AHT20  Address:0,1,1,1,0,0,0,W0/R1 
# set_location_assignment PIN_L1 -to iic_scl
# set_location_assignment PIN_L2 -to iic_sda

# SWITCH 
# set_location_assignment PIN_M9  -to sw[0]
# set_location_assignment PIN_N12 -to sw[1]
# set_location_assignment PIN_N9  -to sw[2]
# set_location_assignment PIN_P14 -to sw[3]
# set_location_assignment PIN_P11 -to sw[4]
# set_location_assignment PIN_P6  -to sw[5]
# set_location_assignment PIN_L3  -to sw[6]
# set_location_assignment PIN_N13 -to sw[7]
# set_location_assignment PIN_M10 -to sw[8]
# set_location_assignment PIN_N11 -to sw[9]

# IR Rx-Tx
# set_location_assignment PIN_K5 -to ir_rxd
# set_location_assignment PIN_L4 -to ir_txd

# WS2812 
# set_location_assignment PIN_K6 -to rgb_led

# ETHERNET PHY RJ45
# set_location_assignment PIN_J2 -to e_mdc
# set_location_assignment PIN_J6 -to e_mdio
# set_location_assignment PIN_K1 -to e_gtxc
# set_location_assignment PIN_L6 -to e_txc
# set_location_assignment PIN_L7 -to e_txen
# set_location_assignment PIN_L8 -to e_txd0
# set_location_assignment PIN_M6 -to e_txd1
# set_location_assignment PIN_M7 -to e_txd2
# set_location_assignment PIN_M8 -to e_txd3
# set_location_assignment PIN_N3 -to e_rxc
# set_location_assignment PIN_N5 -to e_rxdv
# set_location_assignment PIN_N6 -to e_rxd0
# set_location_assignment PIN_N8 -to e_rxd1
# set_location_assignment PIN_P3 -to e_rxd2
# set_location_assignment PIN_P8 -to e_rxd3







