# 三图按键版

用 Quartus 18.1 打开 [shapes.qpf](prj/shapes.qpf)。Programmer 选择 USB-Blaster、JTAG，添加 [shapes.sof](prj/output_files/shapes.sof)，勾选 Program/Configure 后点 Start。此工程独立于 matrix，不读取视频或帧文件。

| 数码管 | 图形 |
|---|---|
| 1 | 金色星星 |
| 2 | 红心 |
| 3 | 青蓝方框 |

上电为手动。按 KEY3 两次依次看到 2、3，再按一次回到 1。按 KEY4 反向切换。按 KEY2 小数点点亮，从当前图开始每 2 秒前进一张。再按 KEY2 小数点熄灭，保留当前图。自动时忽略 KEY3、KEY4。KEY1 随时复位，松开后回到手动 1。

按键引脚见 AWC_C4 DVK 手册第 20 页。KEY1 至 KEY4 依次为 E15、E16、M15、M16，低有效。KEY2 至 KEY4 经双触发器同步和 20 ms 消抖，长按不重复。时钟 E1 为 50 MHz，矩阵灯数据从 K6 输出。

[源码](rtl/shapes.v) 中 requested 是目标图，frame 是正在发送的图，shown 是已发完并锁存的图。每帧 64 × 24 位，发送 1.8432 ms，随后拉低 300 µs。数码管只用个位，另外五个位选恒高。自动间隔由 PERIOD 决定，改为 50_000_000 即为 1 秒，改完需重新编译。

在 sim 目录运行 `vsim -c -do "do run.do"`，以 PASS all 为准。仿真缩短了消抖和轮播等待，保留真实串行时序。实板需检查图形方向、按键和编号。
