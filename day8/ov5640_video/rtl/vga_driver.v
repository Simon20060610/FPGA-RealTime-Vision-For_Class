`include "param.v"
module vga_driver( 
    //----User-------------------------------------------
    input               clk      ,//pclk
    input               rst_n    ,
    input       [15:0]  rgb_din  ,//输入的像素数据：RGB565
    output              tx_req   ,//获取像素数据的请求信号
    output      [10:0]  pos_x    ,//当前扫描的像素点的x坐标
    output      [10:0]  pos_y    ,//当前扫描的像素点的y坐标
    //----VGA接口----------------------------------------
    output              vga_hsync,//输出行同步信号
    output              vga_vsync,//输出场同步信号
    output      [15:0]  vga_rgb  ,//输出像素数据：RGB565
    output              vga_de    //输出像素数据有效信号
);

reg     [10:0]  cnt_h;//行同步计数器
reg     [10:0]  cnt_v;//场同步计数器
reg             hsync;
reg             vsync;
reg     [15:0]  rgb_data;
reg             vde;

//cnt_h
always @(posedge clk or negedge rst_n)begin
    if(~rst_n)
        cnt_h <= 'd0;
    else if(cnt_h == `H_TOTAL - 1)//结束计数条件 
        cnt_h <= 'd0;
    else 
        cnt_h <= cnt_h + 1'b1;
end
    
//cnt_v
always @(posedge clk or negedge rst_n)begin
    if(~rst_n)
        cnt_v <= 'd0;
    else if(cnt_h == `H_TOTAL - 1) begin
        if(cnt_v == `V_TOTAL - 1)
            cnt_v <= 'd0;
        else 
            cnt_v <= cnt_v + 1'b1;
    end
end

//hsync
always @(posedge clk or negedge rst_n)begin 
    if(!rst_n)
        hsync <= 1'b0;
    else if(cnt_h < `H_SP)
        hsync <= 1'b0;
    else 
        hsync <= 1'b1;
end

//vsync
always @(posedge clk or negedge rst_n)begin 
    if(!rst_n)
        vsync <= 1'b0;
    else
        vsync <= (cnt_v < `V_SP) ? 1'b0 : 1'b1;
end

wire        h_vld;//行有效信号
wire        v_vld;//场有效信号

assign h_vld = (cnt_h >= `H_SP + `H_BP) && (cnt_h < `H_TOTAL - `H_FP);
assign v_vld = (cnt_v >= `V_SP + `V_BP) && (cnt_v <`V_TOTAL - `V_FP);

//rgb_data
always @(posedge clk or negedge rst_n)begin 
    if(!rst_n)
        rgb_data <= 16'd0;
    else if(h_vld & v_vld)
        rgb_data <= rgb_din;
    else 
        rgb_data <= 16'd0;
end

//vde
always @(posedge clk or negedge rst_n)begin 
    if(!rst_n)
        vde <= 1'b0;
    else 
        vde <= h_vld & v_vld;
end 

//输出
assign vga_hsync = hsync;
assign vga_vsync = vsync;
assign vga_rgb = rgb_data;
assign vga_de = vde;
assign tx_req = (cnt_h >= `H_SP + `H_BP - 1) && (cnt_h < `H_TOTAL - `H_FP - 1) &&  v_vld;//请求会提前一拍产生
// assign tx_req = h_vld && v_vld;

assign pos_x = (h_vld & v_vld) ? (cnt_h - `H_SP - `H_BP) : 'd0;
assign pos_y = (h_vld & v_vld) ? (cnt_v - `V_SP - `V_BP) : 'd0;

    
endmodule