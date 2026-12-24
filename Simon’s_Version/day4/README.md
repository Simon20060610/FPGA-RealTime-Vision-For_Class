# Day 4 · 六位数码管电子时钟

从 00.00.00 开始，经过 23.59.59 后归零。默认按课堂速度运行，现实 12 秒对应显示 1 分钟。复位后重新计时，没有校时或掉电保存功能。

## 对照截图读代码

1. 图一对应 [counter.v](rtl/counter.v)。先找四对 `add_cnt` 和 `end_cnt`。例如秒值为 59 时，只有基础计数器也到末值，分钟才会进位。所有寄存器共用 50 MHz 时钟。
2. 图二、三合在 [sel_driver.v](rtl/sel_driver.v)。每 1000 拍切换一次，从秒个位向时十位循环。按显示顺序，时个位和分个位的小数点点亮。段选位序为 DP、G、F、E、D、C、B、A，低电平点亮。
3. 图四对应 [top.v](rtl/top.v)。从 `inst_counter` 输出的三条总线接入 `inst_sel_driver`。两个子模块内的 cnt 各自独立。
4. 图五对应 [tb.v](sim/tb.v)。这里覆盖的参数仅用于课堂仿真，不影响下载文件。

## 在 ModelSim 中观察进位

在 ModelSim 的 File → Change Directory 选择本项目的 sim 目录，在 Transcript 输入 `do run.do`。若已打开其他仿真，先结束该仿真。脚本编译源码，加载 tb，添加波形，运行到 $stop。

| 观察位置 | 预期结果 |
| --- | --- |
| 0～60 ns | rst_n 为低，计数清零 |
| 约 10.05 µs | 500 拍后秒值变成 1 |
| 约 600.05 µs | cnt_s 从 59 回到 0，cnt_m 同时变成 1 |
| 1200.06 µs | 控制台打印 PASS classroom 00:02:00 |

在波形中放大一次 sel 跳变。课堂版每 100 拍切位，下一拍 data 和 dot 更新，再过一拍 dig 更新。这个 40 ns 的错位可能导致轻微重影。复位期间 dig 为 0，选中位会全亮，松开后才正常显示。

## 全天自动检查

在 sim 目录另开 PowerShell，运行以下命令。check.do 结束时会退出当前仿真进程。

```powershell
vsim -c -do "do check.do"
```

[check.sv](sim/check.sv) 将一秒缩短至 40 拍，每 6 拍切位。它逐拍对照独立计算的时间、位选和 [段码表](sim/digits.hex)，按课堂电路的两拍延迟检查输出。完整通过时能看到 `PASS 86400 seconds, rollover, scan, digits and dots`。出现 Fatal 时按 tick 定位出错拍。

## Quartus 与开发板

用 Quartus Prime Lite 18.1 打开 [top.qpf](prj/top.qpf)，选择 Processing → Start Compilation。目标为 AWC_C4 DVK 的 EP4CE6F17C8。时钟 E1、低有效复位 E15 沿用 day3，数码管引脚来自[AWC_C4 DVK 用户手册](../../fangshengmaocontact/docs/AWC_C4%20DVK用户手册.pdf)第 17 页表 3-12-1。

| 信号（从下标 0 开始） | 引脚 |
| --- | --- |
| sel | A4、B4、B3、A3、A2、B1 |
| dig | B7、A8、A6、B5、B6、A7、B8、A5 |

确认实物板卡型号和接线一致后，在 Tools → Programmer 选择 USB-Blaster 和 JTAG，加载 `prj/output_files/top.sof`，勾选 Program/Configure，点击 Start。SOF 配置断电后失效。按复位再松开，观察最右位每 0.2 秒加一，约 12 秒后显示 00.01.00。检查左右顺序、两个小数点和切位重影。

正常计时请将 counter.v 中 TIME_1S 改为 `26'd50_000_000`，重新编译并下载。扫描周期保持不变。

本次完整编译 0 错误、13 条警告，无严重警告。50 MHz 内部时钟最差建立和保持裕量分别为 7.713 ns、0.204 ns。十进制拆位结果只需 0～9，故保留课堂写法的 4 位截断。输出驱动强度沿用器件默认值，3.3 V 接口要求和实际亮度需结合实板核对。未进行硬件下载。编译产物由仓库忽略，换电脑后请重新生成。

## VS Code 模板

原始 vscode脚本.txt 保留不变。[verilog.json](verilog.json) 是整理后的 9 个模板。打开“代码片段：配置用户代码片段”，选择 Verilog，将对象内容合并到已有配置，避免覆盖原有片段。输入前缀后按 Ctrl+Space 选择，Tab 跳到下一处。Jsq 和 Jsq2 需要自行声明计数寄存器和使能线。Shixu、Shixu2、Zuhe 用于逻辑块，Module、Tb、Zhushi 用于文件框架和注释。Do 生成 ModelSim 命令，可单独放入 Tcl 的片段配置。本工程已提供可直接运行的 .do 文件。

