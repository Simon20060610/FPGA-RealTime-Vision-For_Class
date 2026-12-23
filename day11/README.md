# Day11 实时系统联调

从 [sys_top.v](rtl/sys_top.v) 开始阅读。对照 view.v 跟踪摄像头、帧缓存、显示链路。RGB、行同步、场同步和有效区对齐输出。JTAG 旁路观察各级活动。

在包含 vision 的工程目录运行 `python vision/board.py 11 --load`。默认使用已验证的综合工程。单独编译见[操作说明](../vision/README.md)。

**验收**　移动镜头前的物体，确认画面跟随。若 frames 停止先查采集，若只有 rd 停止再查读仲裁。
