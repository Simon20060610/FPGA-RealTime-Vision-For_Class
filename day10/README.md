# Day10 双 FIFO 与乒乓缓存

从 [sdram_top.v](rtl/sdram_top.v) 开始阅读。写 FIFO 从 PCLK 到 100 MHz，读 FIFO 从 100 MHz 到 75 MHz。对照 ov5640_video2/rtl/sdram/sdram_ctrl.v，写侧够 512 字才申请，读侧使用 wrusedw 和 600、1400 水位，冲突时参考上一次操作轮换。写完等读帧结束才交换 bank，忙时跳过新帧。

在包含 vision 的工程目录运行 `python vision/board.py 10 --load`。默认使用已验证的综合工程。单独编译见[操作说明](../vision/README.md)。

**验收**　wr 按被接受的写请求计数，rd 按 readdatavalid 计数，每 512 字加一。观察两者都变化，under 不持续增加。
