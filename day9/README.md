# Day9 SDRAM 读写校验

从 [sys_top.v](rtl/sys_top.v) 开始阅读。PLL 锁定后再等 262143 个 100 MHz 周期。对 131072 个 16 位字写入与地址相关的图案，逐字读回，下一轮反相。此测试覆盖 256 KiB，会覆盖帧区数据。

在包含 vision 的工程目录运行 `python vision/board.py 9 --load`。该工程独占 SDRAM，测试期间无视频。

**验收**　passes 增加且 errors 为零。首次启动曾出现 3 个错字，增加等待后记录到 262 轮零错字。测试后用 Day14 恢复视频。
