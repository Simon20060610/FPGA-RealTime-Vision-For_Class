# Day12 灰度与滑动窗口

从 [window.v](rtl/window.v) 开始阅读。将 RGB565 扩展为 8 位分量，按 (77R+150G+29B) >> 8 计算亮度。奇偶两行交替存储，配合移位形成 3×3 窗口。

在包含 vision 的工程目录运行 `python vision/board.py 12 --load`。默认使用已验证的综合工程。单独编译见[操作说明](../vision/README.md)。

**验收**　gray 应保留亮度层次。切到 blur 检查高斯平滑，窗口未填满的前两行和前两列置黑。
