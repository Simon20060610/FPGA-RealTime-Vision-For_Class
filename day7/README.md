# Day7 SCCB 与芯片识别

从 [id_reader.v](rtl/id_reader.v) 开始阅读。cfg_top.v 复用老师的寄存器表和 iic_intf。配置结束约 5.24 ms 后，分别写入地址 300A、300B，再以 79 读回两个字节。SDA 在 QSF 中启用弱上拉。

在包含 vision 的工程目录运行 `python vision/board.py 7 --load`。默认使用已验证的综合工程。单独编译见[操作说明](../vision/README.md)。

**验收**　查 id 5640。cfg 1 仅表示配置流程结束。ID 读取失败时保留视频以便定位。
