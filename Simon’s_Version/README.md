# FPGA Real-Time Vision · Simon 版

成都理工大学《信号处理算法综合实践》课程工程。Cyclone IV E 从 OV5640 采集 RGB565 视频，通过 SDRAM 乒乓缓存和 VGA 实时输出 **1280×720** 画面。图像处理在 FPGA 上完成，电脑用于编译、下载和读取状态。

[上板指南与每日实验](vision/README.md) · [Day14 综合工程](day14/prj/top.qpf) · [系统顶层](day11/rtl/sys_top.v) · [工程2依赖](ov5640_video2/README.md)

## 首次运行

使用 EP4CE6F17C8 开发板、OV5640、USB-BlasterII 和 VGA 显示器或采集卡。Windows 上安装 Python 3 和 Quartus Prime Lite 18.1。脚本默认工具目录为 `C:/intelFPGA_lite/18.1/quartus/bin64`，其他安装位置请同步修改 [build.py](vision/build.py) 和 [board.py](vision/board.py)。

在包含 `vision` 和 `day14` 的目录打开 PowerShell。使用 `main` 时先进入 `Simon’s_Version`，使用 `simon_branch` 时直接在仓库根目录执行。

```powershell
python vision/build.py 14
python vision/board.py 14 --load
python vision/board.py 14
```

仓库不含 SOF。首次编译成功后，下载命令通过 JTAG 临时配置 FPGA，断电后需重新下载。正常情况下可看到彩色实时画面，终端显示 `id 5640`、`pll 1`、`cfg 1`，多次采样的 `frames` 持续变化。

## 演示边缘检测

```powershell
python vision/board.py 14 --mode sobel
python vision/board.py 14 --mode keys
```

第一条命令显示轮廓，第二条交还按键控制。软件指定模式期间，KEY2 无法切换画面。

| 按键 | 功能 |
|---|---|
| KEY1 | 系统复位 |
| KEY2 | 原图 → 灰度 → 二值化 → Sobel → 高斯平滑 → 原图 |
| KEY3 / KEY4 | 阈值加 8 / 减 8，影响二值化和 Sobel |
| KEY5 | 恢复原图和默认阈值 96 |

## 从哪里读代码

| 数据流 | 关键实现 |
|---|---|
| 配置和采集 | [SCCB 读取芯片 ID](day7/rtl/id_reader.v) · [DVP 行宽与帧数监测](day8/rtl/health.v) |
| 跨时钟域与帧缓存 | [双 FIFO 和 SDRAM 接口](day10/rtl/sdram_top.v) · [读写仲裁与换帧](ov5640_video2/rtl/sdram/sdram_ctrl.v) |
| 显示与处理 | [模式和同步信号对齐](day11/rtl/view.v) · [灰度与滑动窗口](day12/rtl/window.v) · [Sobel 与高斯滤波](day13/rtl/edge_filter.v) |
| 交互 | [按键消抖和场边界切换](day14/rtl/controls.v) |

Day5–14 共享源文件和 IP，请保留目录结构。只复制 Day14 文件夹会缺少依赖。

## 已验证范围

- **Day14** 实板连续三次下载读到 `0x5640`，采集约 30 帧/秒。五种视频模式、动态彩条和字符山景均已抓图。采集卡保存的 640×480 图像只在本机归档。
- **Day9** 独立 SDRAM 测试覆盖 256 KiB，记录到 262 轮零错字。测试会占用 SDRAM 并中断视频，结束后重新下载 Day14。
- **ModelSim** 已验证按键逻辑、灰度、3×3 窗口、Sobel 和高斯计算。实体按键仍需逐键验收。Day6 山景由 RTL 生成，尚未验证 BMP 文件导入。
