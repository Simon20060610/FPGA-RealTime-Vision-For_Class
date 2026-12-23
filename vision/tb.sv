module tb;
bit clk=0,rst=0,frame=0;
always #5 clk=!clk;
reg [3:0] keys=15;
wire [2:0] mode;
wire [7:0] level;
controls #(6,3) dut(clk,rst,frame,keys,8'd0,mode,level);
reg [10:0] x,y;
reg [7:0] din;
wire [7:0] a,b,c,d,e,f,g,h,i,blur,gray;
wire ok,valid;
wire [10:0] mag;
luminance lum(16'hf800,gray);
window win(clk,1'b1,x,y,din,ok,a,b,c,d,e,f,g,h,i);
edge_filter filt(clk,ok,a,b,c,d,e,f,g,h,i,mag,blur,valid);
task tick; @(negedge clk);endtask
initial begin
 tick();rst=1;keys=14;repeat(8) tick();
 if(mode!==6 || gray!==76)$fatal;
 frame=1;tick();frame=0;if(mode!==0)$fatal;
 keys=15;repeat(8) tick();keys=13;repeat(8) tick();
 if(level!==96)$fatal;
 frame=1;tick();if(level!==104)$fatal;
 for(integer k=0;k<9;k++) begin
 x=k%3;y=k/3;din=k;tick();
 end
 x=0;tick();
 if({a,b,c,d,e,f,g,h,i}!==72'h000102030405060708 || ok!==1)$fatal;
 repeat(2)tick();
 if(valid!==1 || mag!==32 || blur!==4)$fatal;
 $display("PASS controls gray window sobel blur");
 $finish;
end
endmodule
