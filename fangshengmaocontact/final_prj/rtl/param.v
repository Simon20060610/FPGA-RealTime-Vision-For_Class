`define PIXEL_1280x720
// `define PIXEL_640x480

// `define ISP_MODE    //图像处理模式
// `define NATIVE_MODE //普通视频显示模式

//摄像头配置相关参数
// `define NUM_REGS 256    //彩条测试模式
`define NUM_REGS 254     //普通模式(含50Hz防闪烁+增强降噪配置)

`define CMOS_WR_ID 8'h78
`define CMOS_RD_ID 8'h79

`define IMG_SIZE    `H_AV*`V_AV //单帧图像的像素个数

//VGA的时序参数
`ifdef PIXEL_1280x720
    `define H_SP  40   //行同步脉冲
    `define H_BP  220  //行显示后沿
    `define H_AV  1280 //行有效区域
    `define H_FP  110  //行显示前沿
    `define H_TOTAL `H_SP + `H_BP + `H_AV + `H_FP//扫描一行的总像素
    `define V_SP  5    //场同步脉冲
    `define V_BP  20   //场显示后沿
    `define V_AV  720  //场有效区域
    `define V_FP  5    //场显示前沿
    `define V_TOTAL  `V_SP + `V_BP + `V_AV + `V_FP//扫描一帧的总行数  
`elsif PIXEL_640x480
    `define H_SP  96   //行同步脉冲
    `define H_BP  48  //行显示后沿
    `define H_AV  640 //行有效区域
    `define H_FP  16  //行显示前沿
    `define H_TOTAL `H_SP + `H_BP + `H_AV + `H_FP//扫描一行的总像素
    `define V_SP  2    //场同步脉冲
    `define V_BP  33   //场显示后沿
    `define V_AV  480  //场有效区域
    `define V_FP  10    //场显示前沿
    `define V_TOTAL  `V_SP + `V_BP + `V_AV + `V_FP//扫描一帧的总行数  
`endif