`timescale 1ns/1ns
`include "../rtl/param.v"
module capture_tb();
    //输入
    reg                 rst_n       ;
    reg                 cfg_done    ;
    reg                 clk         ;
    reg                 vsync       ;
    reg                 href        ;
    reg         [7:0]   din         ;
    //输出
    wire        [15:0]  pixel_data  ;
    wire                pixel_vld   ;
    wire                sop         ;
    wire                eop         ;

    capture         inst_capture(
        .rst_n      (rst_n      ),
        .cfg_done   (cfg_done   ),
        .clk        (clk        ),
        .vsync      (vsync      ),
        .href       (href       ),
        .din        (din        ),
        .pixel_data (pixel_data ),
        .pixel_vld  (pixel_vld  ),
        .sop        (sop        ),
        .eop        (eop        )
    );

    parameter cycle = 10;
    always #(cycle/2) clk = ~clk;

    integer i,j;

    initial begin
        rst_n = 0;      //开始复位
        cfg_done = 1;   //默认配置完成
        clk = 0;
        vsync = 0;
        href = 0;
        din = 0;
        #60;
        rst_n = 1;      //停止复位
        #200;

        repeat(3)begin          //产生3帧图像数据
            //产生一帧DVP时序
            vsync = 1;
            #(cycle * 500);
            vsync = 0;
            repeat(1500)@(posedge clk);
            for(j=0;j<`V_AV;j=j+1)begin             //720行    一帧像素数据
                for(i=0;i<(`H_AV*2);i=i+1)begin     //1280 * 2 一行的像素数据
                    #1;
                    href = 1;               //行有效信号拉高
                    din = $random;          //产生随机数
                    @(posedge clk);         //产生一个时钟周期
                end
                href = 0;
                din = 0;
                #(cycle * 300);             //行与行之间的间隔
            end
            #(cycle * 1500);                //帧和帧之间的间隔
        end
        $stop;
    end

endmodule
