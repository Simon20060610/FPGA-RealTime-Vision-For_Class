module controls #(parameter INITIAL=0,DEBOUNCE=750000)(
input clk,reset_n,boundary,input [3:0] keys_n,input [7:0] command,
output reg [2:0] mode,output reg [7:0] threshold);
reg [3:0] a,b,stable;
reg [19:0] count;
reg [7:0] sync,held;
reg [2:0] pending;
reg [7:0] level;
wire [3:0] pressed=b & ~stable;
always @(posedge clk or negedge reset_n)
 if(!reset_n) begin
  a<=0;b<=0;stable<=0;count<=0;sync<=0;held<=0;
  mode<=INITIAL;pending<=INITIAL;level<=96;threshold<=96;
 end else begin
  a<=~keys_n;b<=a;sync<=command;held<=sync;
  if(stable==b) count<=0;
  else if(count==DEBOUNCE-1) begin
   count<=0;stable<=b;
   if(pressed[3]) begin pending<=0;level<=96;end
   else begin
    if(pressed[0]) pending<=pending>=4?0:pending+1'b1;
    if(pressed[1] && level<=232) level<=level+8'd8;
    if(pressed[2] && level>=16) level<=level-8'd8;
   end
  end else count<=count+1'b1;
  if(boundary && sync==held) begin
   mode<=held[7]?held[2:0]:pending;
   threshold<=held[7] && held[6:3]!=0?{held[6:3],4'b0}:level;
  end
 end
endmodule
