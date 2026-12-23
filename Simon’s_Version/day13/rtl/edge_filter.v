module edge_filter(input clk,ok,input [7:0] a,b,c,d,e,f,g,h,i,
output [10:0] magnitude,output reg [7:0] filtered,output reg valid);
reg [9:0] left,right,top,bottom;
reg [11:0] blur;
reg [9:0] gx,gy;
reg good;
always @(posedge clk) begin
 left<=a+d+d+g;right<=c+f+f+i;
 top<=a+b+b+c;bottom<=g+h+h+i;
 blur<=a+c+g+i+((b+d+f+h)<<1)+(e<<2)+8;
 filtered<=blur[11:4];
 gx<=left>right?left-right:right-left;
 gy<=top>bottom?top-bottom:bottom-top;
 good<=ok;valid<=good;
end
assign magnitude={1'b0,gx}+{1'b0,gy};
endmodule
