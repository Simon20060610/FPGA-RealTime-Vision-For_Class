from pathlib import Path
import re,os
os.chdir(Path(__file__).resolve().parent.parent)
base=Path('ov5640_video2')
q=(base/'prj/ov5640_video.qsf').read_text(errors='ignore')
def save(p,s): Path(p).write_text(s,encoding='utf8')
for day in range(5,15):
    prj=Path(f'day{day}/prj')
    lines=[]
    for l in q.splitlines():
        if not l.startswith('set_') or any(k in l for k in ['SIGNALTAP','TCL_SCRIPT','SIP_FILE','cmos_vysnc','pll_debug','VERILOG_FILE','NUM_PARALLEL']):continue
        if day==9 and any(x in l for x in ['fifo','cmos','vga_']):continue
        lines.append(l.replace('../ip/','../../ov5640_video2/ip/'))
    lines+=['set_global_assignment -name NUM_PARALLEL_PROCESSORS 2','set_global_assignment -name SDC_FILE clocks.sdc']
    clocks=['create_clock -name host -period 20 [get_ports sys_clk]','derive_pll_clocks','derive_clock_uncertainty']
    if day!=9:
        clocks+=['create_clock -name camera -period 11.90 [get_ports cmos_pclk]','set_clock_groups -asynchronous -group [get_clocks camera]']
        lines.append('set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to cmos_sda')
        for i,p in enumerate(['E16','M15','M16','F8']):
            lines.append(f'set_location_assignment PIN_{p} -to buttons[{i}]')
        lines.append(f'set_global_assignment -name VERILOG_MACRO "LESSON={day}"')
        files=['ov5640_video2/rtl/'+x+'.v' for x in ['param','vga_driver','ov5640/cfg_ctrl','ov5640/iic_intf','ov5640/cmos_capture','sdram/sdram_ctrl']]
        files+= [str(f).replace(chr(92),'/') for i in range(5,15) if i!=9 for f in Path(f'day{i}/rtl').glob('*.v')]
    else: files=['day9/rtl/sys_top.v']
    lines+=['set_global_assignment -name VERILOG_FILE ../../'+x for x in files]
    save(prj/'top.qsf','\n'.join(lines)+'\n')
    save(prj/'top.qpf','PROJECT_REVISION = "top"\n')
    save(prj/'clocks.sdc','\n'.join(clocks)+'\n')
