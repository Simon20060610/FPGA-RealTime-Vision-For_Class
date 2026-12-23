module bars(input [10:0] x,input [7:0] phase,output reg [15:0] color);
wire [2:0] band=x[9:7]+phase[7:5];
always @* case(band)
 0:color=16'hffff;1:color=16'hffe0;2:color=16'h07ff;3:color=16'h07e0;
 4:color=16'hf81f;5:color=16'hf800;6:color=16'h001f;default:color=0;
endcase
endmodule
