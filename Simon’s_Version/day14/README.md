# Day14 按键与综合验收

从 [controls.v](rtl/controls.v) 开始阅读。按键双触发器同步，稳定 750000 拍后识别，等到场边界再提交模式与阈值。KEY2 循环五种视频模式，KEY3 加 8，KEY4 减 8，KEY5 回原图和阈值 96。

在包含 vision 的工程目录运行 `python vision/board.py 14 --load`。默认使用已验证的综合工程。单独编译见[操作说明](../vision/README.md)。

**验收**　先用 --mode keys 交还按键。检查长按只变化一次、切换无半屏，最后复查 ID 和帧计数。
