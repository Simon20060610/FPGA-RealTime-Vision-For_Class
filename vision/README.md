# OV5640 实验指南

保留 Day1–4 和老师的 ov5640_video2。Day5–14 按课题分目录，共享工程2的引脚、PLL、配置表、采集、SDRAM 控制与 VGA 时序。每个 prj/top.qpf 使用相对路径，请保留仓库结构。

- [Day5 VGA 时序与动态彩条](../day5/README.md)
- [Day6 图片与字符](../day6/README.md)
- [Day7 SCCB 与芯片识别](../day7/README.md)
- [Day8 DVP 采集](../day8/README.md)
- [Day9 SDRAM 读写校验](../day9/README.md)
- [Day10 双 FIFO 与乒乓缓存](../day10/README.md)
- [Day11 实时系统联调](../day11/README.md)
- [Day12 灰度与滑动窗口](../day12/README.md)
- [Day13 Sobel 与二值化](../day13/README.md)
- [Day14 按键与综合验收](../day14/README.md)

## 操作

Windows，Quartus Lite 18.1，USB-BlasterII，EP4CE6F17C8。在包含 vision 的工程目录执行。--load 只下载到 FPGA 易失配置，断电失效。

```powershell
python vision/build.py 14
python vision/board.py 14 --load
python vision/board.py 14
python vision/board.py 14 --mode sobel
python vision/board.py 14 --mode keys
```

模式支持 raw、gray、binary、sobel、blur、bars、poster。指定模式会覆盖实体按键，keys 解除覆盖。KEY1 系统复位。本机保留老师原版 SOF 时可运行 `python vision/board.py base --load`。

默认下载 Day14 并选择对应课程模式，Day9 使用独立自测。首次克隆不含 SOF，请先执行 `python vision/build.py 9 14`。如需单独编译某天，例如 `python vision/build.py 12` 后执行 `python vision/board.py 12 --own --load`。仅 Day9 和 Day14 的编译产物经过本轮板测。setup.py 会重建工程配置，adapt.py 会覆盖从老师工程派生的三个封装，日常编译无需执行。

## 实测记录

- Day14 占用 2772/6272 个逻辑单元。图片逻辑分拍后当前约束下最差建立裕量 1.052 ns。未做外部引脚板级延迟全覆盖验证。
- 首版能出图但 ID 为 0000。加入 SDA 弱上拉及显示流水线修改后连续三次下载均读到 5640。未单独隔离弱上拉的影响。
- 按键模式采样中，约 1.11 秒内 frames 从 134 到 168，bad 保持 1，under 保持 0。启动时观察到 1–2 个异常帧。JTAG 跨域抽样只看趋势，帧数、异常帧、读写组数均按 256 回卷，欠读帧按 8 回卷。bad 不统计主动跳过的帧。
- VGA 为 1280×720，USB 采集卡以 640×480 抓取并缩为 320×240，缩略图比例与显示器不同。窗口输出中心相对当前坐标偏左上各一像素。
- 在 vision 目录用 ModelSim 执行 `vsim -c -do run.do`，检查 PASS。测试包含按键去抖、场边界、纯红灰度、3×3 排列、Sobel 和高斯结果。实体键仍需人工按压验收。


采集画面和板测日志仅在本机归档。Windows 下 build.py 和 board.py 遇到非 ASCII 路径时会通过 subst 临时映射空闲盘符，退出后解除。直接用 Quartus 18.1 图形界面时请使用纯英文路径。
