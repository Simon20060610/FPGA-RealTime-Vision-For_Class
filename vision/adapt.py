"""Create instrumented wrappers from the unmodified second classroom project."""
from pathlib import Path
import os,re
os.chdir(Path(__file__).resolve().parent.parent)
def get(name):
    return (Path('ov5640_video2/rtl')/name).read_text(encoding='utf8',errors='replace')
def put(day,name,s):
    Path(f'day{day}/rtl/{name}').write_text(s,encoding='utf8')
s=get('ov5640/cfg_top.v')
s=s.replace('module cfg_top(', 'module cfg_top(output [15:0] id,')
a,b=s.split('iic_intf u_iic_intf')
a+="""
    wire [7:0] rx,tx;
    wire [3:0] op;
    wire read_id;
    id_reader reader(clk,rst_n,cfg_done,trans_done,rx,read_id,op,tx,id);
    iic_intf u_iic_intf"""
for k,v in [('start_en','start_en || read_id'),('cmd','read_id ? op : cmd'),('wr_data','read_id ? tx : wr_data'),('rd_data','rx')]:
    b=re.sub(r'\.'+k+r'\s*\([^)]*\)','.'+k+'('+v+')',b)
put(7,'cfg_top.v',a+b)
s=get('sdram/sdram_top.v').replace('module sdram_top(', 'module sdram_top(output reg [7:0] writes,reads,')
s=s.replace('endmodule',"""
    // Count completed 512-word groups, modulo 256.
    reg [8:0] wc,rc;
    always @(posedge clk or negedge rst_n)
      if(!rst_n) begin wc<=0;rc<=0;writes<=0;reads<=0;end
      else begin
        if(!avs_write_n && avs_chipselect && !avs_waitrequest) begin
            wc<=wc+1'b1;if(&wc) writes<=writes+1'b1;
        end
        if(avs_readdatavalid) begin rc<=rc+1'b1;if(&rc) reads<=reads+1'b1;end
      end
endmodule""")
put(10,'sdram_top.v',s)
s=get('sys_top.v').replace('module sys_top(', 'module sys_top(input [3:0] buttons,')
s=s.replace('    //pll','''    wire [15:0] id,raw;
    wire [7:0] writes,reads,frames,bad,cmd,level;
    wire [2:0] mode;
    wire hs,vs,de;
    //pll''',1)
s=re.sub(r'(cfg_top\s+u_cfg_top\s*\()',r'\1.id(id),',s)
s=re.sub(r'(sdram_top\s+u_sdram_top\s*\()',r'\1.writes(writes),.reads(reads),',s)
for k,v in [('vga_hsync','hs'),('vga_vsync','vs'),('vga_rgb','raw'),('vga_de','de'),('pixel_doutvld','pixel_doutvld')]:
    s=re.sub(r'\.'+k+r'\s*\([^)]*\)','.'+k+'('+v+')',s)
s=s.replace('endmodule',"""
    health monitor(cmos_pclk,sys_rst_n,cmos_vsync,cmos_href,pixel_vld,eop,frames,bad);
    view display(clk_75m,sys_rst_n & locked,hs,vs,de,raw,buttons,cmd,
                 vga_hsync,vga_vsync,vga_rgb,mode,level);
    reg [2:0] under=0;
    reg missed=0;
    always @(posedge clk_75m) begin
      if(!vs) missed<=0;
      if(rdreq && !pixel_doutvld && !missed) begin under<=under+1'b1;missed<=1;end
    end
    wire [63:0] status={id,locked,cfg_done,mode,under,level,frames,bad,writes,reads};
    altsource_probe #(.instance_id("LIVE"),.probe_width(64),.source_width(8),
        .source_initial_value("0")) watch(.probe(status),.source(cmd));
endmodule""")
put(11,'sys_top.v',s)
