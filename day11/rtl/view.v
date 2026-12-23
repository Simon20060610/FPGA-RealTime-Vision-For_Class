module view(input clk,reset_n,hs,vs,de,input [15:0] rgb,input [3:0] keys_n,input [7:0] cmd,
output reg oh,ov,output reg [15:0] pixel,output [2:0] mode,output [7:0] level);
reg [10:0] x=0,y=0;
reg prev=0,oldvs=0;
reg [7:0] phase=0;
wire boundary=oldvs && !vs;
always @(posedge clk) begin
 oldvs<=vs;prev<=de;
 if(de) x<=x+1'b1; else x<=0;
 if(!vs) y<=0;else if(prev && !de) y<=y+1'b1;
 if(boundary) phase<=phase+1'b1;
end
localparam INIT=(`LESSON == 5)?5:(`LESSON == 6)?6:(`LESSON == 12)?1:(`LESSON == 13)?3:0;
controls #(.INITIAL(INIT)) control(clk,reset_n,boundary,keys_n,cmd,mode,level);
wire [7:0] gray,a,b,c,d,e,f,g,h,i,blur;
wire ok,valid;
wire [10:0] mag;
luminance lum(rgb,gray);
window win(clk,de,x,y,gray,ok,a,b,c,d,e,f,g,h,i);
edge_filter filter(clk,ok,a,b,c,d,e,f,g,h,i,mag,blur,valid);
wire [15:0] stripe,picture;
bars testbars(x,phase,stripe);
poster scene(clk,x,y,picture);
wire [15:0] mono={gray[7:3],gray[7:2],gray[7:3]};
reg [15:0] p0,p1,p2,p3;
reg [3:0] hp,vp,dp;
always @(posedge clk) begin
 case(mode)
  1:p0<=mono;
  2:p0<=gray>=level?16'hffff:0;
  5:p0<=stripe;

  default:p0<=rgb;
 endcase
 p1<=mode==6 ? picture : p0;p2<=p1;p3<=p2;
 hp<={hp[2:0],hs};vp<={vp[2:0],vs};dp<={dp[2:0],de};
 oh<=hp[3];ov<=vp[3];
 if(!dp[3]) pixel<=0;
 else case(mode)
  3:pixel<=valid && mag>={2'b00,level,1'b0}?16'hffff:0;
  4:pixel<=valid?{blur[7:3],blur[7:2],blur[7:3]}:0;
  default:pixel<=p3;
 endcase
end
endmodule
