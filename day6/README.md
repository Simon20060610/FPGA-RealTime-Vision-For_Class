# Day6 图片与字符

从 [poster.v](rtl/poster.v) 开始阅读。用 16×16 像素块绘制山景，用 5×7 字模绘制 FPGA。距离平方与景物优先级分拍计算，view.v 在第二级接入图片。

在包含 vision 的工程目录运行 `python vision/board.py 6 --load`。默认使用已验证的综合工程。单独编译见[操作说明](../vision/README.md)。

**验收**　检查字母、太阳与山峰，切回原图后同步不能丢失。
