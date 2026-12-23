# Day8 DVP 采集

从 [health.v](rtl/health.v) 开始阅读。在 PCLK 域旁路观察 HREF 和 VSYNC。每行应有 2560 字节，每帧 720 行。有效 EOP 递增 frames，行宽或行数异常递增 bad。

在包含 vision 的工程目录运行 `python vision/board.py 8 --load`。默认使用已验证的综合工程。单独编译见[操作说明](../vision/README.md)。

**验收**　对比多次采样，frames 应前进，稳定后 bad 不应持续增加。
