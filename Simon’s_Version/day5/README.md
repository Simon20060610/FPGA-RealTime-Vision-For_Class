# Day5 VGA 时序与动态彩条

从 [bars.v](rtl/bars.v) 开始阅读。沿用工程2的 75 MHz 显示时钟和 vga_driver。在有效区用 x[9:7] 划分 128 像素色带，每 32 帧平移一个色带。

在包含 vision 的工程目录运行 `python vision/board.py 5 --load`。默认使用已验证的综合工程。单独编译见[操作说明](../vision/README.md)。

**验收**　连续观察两秒，彩条应移动，消隐区无彩色拖尾。
