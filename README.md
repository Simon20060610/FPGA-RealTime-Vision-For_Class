# FPGA Real-Time Vision

成都理工大学《信号处理算法综合实践》课程仓库。项目使用 Cyclone IV FPGA 实现 OV5640 实时视频采集、SDRAM 帧缓存、图像处理和 VGA 显示。

## 工程入口

| 目录 | 内容 |
|---|---|
| [Simon’s_Version](Simon’s_Version/README.md) | 1280×720 实时视频系统、Sobel 边缘检测、灰度、二值化和高斯平滑 |
| [实验与上板指南](Simon’s_Version/vision/README.md) | Day5–14 实验索引、编译下载、JTAG 状态解读和仿真 |
| [day1](day1/) | 初始环境与驱动资料 |

## 运行 Simon 版

准备 EP4CE6F17C8 开发板、OV5640、USB-BlasterII 和 VGA 显示设备。使用 Windows、Python 3、Quartus Prime Lite 18.1。在仓库根目录执行以下 PowerShell 命令。

```powershell
Set-Location -LiteralPath "Simon’s_Version"
python vision/build.py 14
python vision/board.py 14 --load
```

首次运行需要编译生成 SOF。脚本会为含特殊字符的目录临时映射盘符，退出后解除映射。下载后默认显示彩色实时画面，运行 `python vision/board.py 14 --mode sobel` 可观察边缘，运行 `python vision/board.py 14 --mode keys` 可恢复按键控制。

Simon 版已完成 Day14 摄像头与图像处理实板验证，以及 Day9 独立 SDRAM 读写校验。具体测试范围和待验收项见[项目说明](Simon’s_Version/README.md)。
