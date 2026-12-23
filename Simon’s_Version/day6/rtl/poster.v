// Pixel-art mountain scene and a 5x7 ROM title: FPGA.
module poster(input clk,input [10:0] x,y,output [15:0] color);
wire [6:0] u=x[10:4],v=y[10:4];
reg [19:0] row;
always @* case(v[2:0])
 0:row=20'b11110111000111001100;
 1:row=20'b10000100101000010010;
 2:row=20'b10000100101000010010;
 3:row=20'b11100111001011011110;
 4,5:row=20'b10000100001001010010;
 6:row=20'b10000100000111010010;
 default:row=0;
endcase
wire title=u>=8 && u<28 && v>=8 && v<15 && row[27-u];
wire [6:0] dx=u>58 ? u-58 : 58-u;
wire [6:0] dy=v>12 ? v-12 : 12-v;
wire [6:0] a=u>23 ? u-23 : 23-u;
wire [6:0] b=u>49 ? u-49 : 49-u;
reg [13:0] radius;
reg text_on,sea,shine,near_peak,far_peak;
reg [15:0] sky;
always @(posedge clk) begin
 radius<=dx*dx+dy*dy;
 text_on<=title;sea<=v>=36;shine<=dx<9 && v[0];
 near_peak<=v>=24+(a>>1);far_peak<=v>=17+(b>>1);
 sky<={5'd10+v[5:1],6'd10+v[5:0],5'd21};
end
assign color=text_on ? 16'hffff : sea ? (shine ? 16'hfda8 : 16'h122e) :
 near_peak ? 16'h112c : far_peak ? 16'h3a56 :
 radius<49 ? 16'hfe89 : sky;
endmodule
