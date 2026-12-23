// Brightness approximation 77R + 150G + 29B, normalized to eight bits.
module luminance(input [15:0] rgb,output [7:0] gray);
wire [7:0] r={rgb[15:11],rgb[15:13]},g={rgb[10:5],rgb[10:9]},b={rgb[4:0],rgb[4:2]};
wire [15:0] y=r*8'd77+g*8'd150+b*8'd29;
assign gray=y[15:8];
endmodule

// Alternate banks. Synchronous old-data reads give rows y-2 and y-1.
module window(input clk,de,input [10:0] x,y,input [7:0] gray,
output reg valid,output reg [7:0] a,b,c,d,e,f,g,h,i);
reg [7:0] even[0:1279],odd[0:1279];
reg [7:0] u,v,w;
reg parity,ok,en;
always @(posedge clk) begin
 if(de) begin
  u<=even[x];v<=odd[x];
  if(y[0]) odd[x]<=gray; else even[x]<=gray;
 end
 parity<=y[0];w<=gray;en<=de;ok<=de && x>=2 && y>=2;
 valid<=ok;
 if(en) begin
  a<=b;b<=c;c<=parity?v:u;
  d<=e;e<=f;f<=parity?u:v;
  g<=h;h<=i;i<=w;
 end
end
endmodule
