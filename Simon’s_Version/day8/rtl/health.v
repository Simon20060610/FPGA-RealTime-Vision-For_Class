module health(input clk,rst_n,vs,href,vld,eop,output reg [7:0] frames,malformed);
reg old_h,old_v,armed,bad;
reg [12:0] bytes;
reg [10:0] rows;
always @(posedge clk or negedge rst_n)
 if(!rst_n) begin frames<=0;malformed<=0;bytes<=0;rows<=0;old_h<=0;old_v<=0;armed<=0;bad<=0;end
 else begin
  old_h<=href;old_v<=vs;
  if(vld && eop) frames<=frames+1'b1;
  if(vs && !old_v) begin
   if(armed && (bad || rows!=720)) malformed<=malformed+1'b1;
   armed<=1; rows<=0;bytes<=0;bad<=0;
  end else if(href) bytes<=bytes+1'b1;
  else if(old_h) begin
   if(bytes!=2560) bad<=1;
   rows<=rows+1'b1;bytes<=0;
  end
 end
endmodule
