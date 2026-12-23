module sys_top(input sys_clk,sys_rst_n,output mem_clk,mem_cas_n,mem_cke,mem_cs_n,mem_ras_n,mem_we_n,
output [12:0] mem_addr,output [1:0] mem_ba,mem_dqm,inout [15:0] mem_dq);
wire clk,locked,stall,valid;
wire [15:0] data;
pll_1 pll(.inclk0(sys_clk),.areset(!sys_rst_n),.c1(clk),.c2(mem_clk),.locked(locked));
reg [17:0] settle=0;
always @(posedge clk or negedge sys_rst_n)
 if(!sys_rst_n) settle<=0; else if(!locked) settle<=0;
 else if(!(&settle)) settle<=settle+1'b1;
wire run=locked && sys_rst_n && (&settle);
reg [1:0] state;
reg [16:0] addr;
reg [15:0] errors,passes,actual,expectation;
wire [15:0] pattern=addr[15:0] ^ {16{addr[16]^passes[0]}} ^ 16'h5a39;
always @(posedge clk or negedge run)
 if(!run) begin state<=0; addr<=0; passes<=0; errors<=0;actual<=0;expectation<=0; end
 else case(state)
  0: if(!stall) begin addr<=addr+1'b1;if(&addr) state<=1; end
  1: if(!stall) state<=2;
  2: if(valid) begin
    if(data!=pattern) begin
     if(!(&errors)) errors<=errors+1'b1;
     if(!errors) begin actual<=data;expectation<=pattern;end
    end
    addr<=addr+1'b1;
    if(&addr) begin state<=0;passes<=passes+1'b1; end else state<=1;
  end
 endcase
sdram ram(.clk_clk(clk),.reset_reset_n(locked && sys_rst_n),.avs_chipselect(run && state!=2),.avs_address({7'b0,addr}),
.avs_byteenable_n(2'b0),.avs_read_n(state!=1),.avs_write_n(!run || state!=0),.avs_writedata(pattern),
.avs_waitrequest(stall),.avs_readdatavalid(valid),.avs_readdata(data),
.mem_addr(mem_addr),.mem_ba(mem_ba),.mem_cas_n(mem_cas_n),.mem_cke(mem_cke),.mem_cs_n(mem_cs_n),
.mem_ras_n(mem_ras_n),.mem_we_n(mem_we_n),.mem_dq(mem_dq),.mem_dqm(mem_dqm));
altsource_probe #(.instance_id("RAM9"),.probe_width(64),.source_width(1)) watch(.probe({passes,errors,expectation,actual}));
endmodule
