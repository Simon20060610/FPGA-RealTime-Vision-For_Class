// Issue only after the original table completes. Each read is STOP-separated.
module id_reader(input clk,rst_n,done,step,input [7:0] rx,
 output active,output reg [3:0] cmd,output reg [7:0] tx,output reg [15:0] id);
reg [17:0] delay_count;
reg [3:0] phase;
assign active=done && (&delay_count) && phase<10;
always @(posedge clk or negedge rst_n)
 if(!rst_n) begin delay_count<=0;phase<=0;id<=0;end
 else if(done) begin
  if(!(&delay_count)) delay_count<=delay_count+1'b1;
  if(active && step) begin
   if(phase==4 || phase==9) id<={id[7:0],rx};
   phase<=phase+1'b1;
  end
 end
always @* begin
 cmd=2;tx=0;
 case(phase)
  0,5: begin cmd=3;tx=8'h78;end
  1,6: tx=8'h30;
  2,7: begin cmd=10;tx=phase==2 ? 8'h0a : 8'h0b;end
  3,8: begin cmd=3;tx=8'h79;end
  4,9: cmd=12;
 endcase
end
endmodule
