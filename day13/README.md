# Day13 Sobel 与二值化

从 [edge_filter.v](rtl/edge_filter.v) 开始阅读。分别计算左右、上下的 1、2、1 加权差。Sobel 用 |Gx|+|Gy| 对比两倍阈值，binary 直接比较灰度和阈值。另提供 3×3 高斯加权和，加 8 后右移 4 位。

在包含 vision 的工程目录运行 `python vision/board.py 13 --load`。默认使用已验证的综合工程。单独编译见[操作说明](../vision/README.md)。

**验收**　比较 sobel 和 binary，前者应保留文字轮廓，后者保留亮区。
