import argparse, subprocess, time, os
from pathlib import Path
from paths import project_root
os.chdir(project_root())
q=Path('C:/intelFPGA_lite/18.1/quartus/bin64')
modes=['raw','gray','binary','sobel','blur','bars','poster']
p=argparse.ArgumentParser()
p.add_argument('day',choices=['base']+list(map(str,range(5,15))))
p.add_argument('--load',action='store_true')
p.add_argument('--own',action='store_true',help='Use separately compiled daily project')
p.add_argument('--mode',choices=modes+['keys'])
a=p.parse_args()
d=a.day
if d in ('base','9') and a.mode:p.error('no modes')
if a.load:
    target=d if a.own or d=='9' else '14'
    sof='ov5640_video2/prj/output_files/ov5640_video.sof' if d=='base' else f'day{target}/prj/output_files/top.sof'
    if not Path(sof).exists():p.error('Missing '+sof)
    subprocess.run([q/'quartus_pgm.exe','-c','USB-BlasterII','-m','jtag','-o','p;'+sof+'@1'],check=True)
    time.sleep(6)
    if target!=d and not a.mode and d!='base':
        a.mode={'5':'bars','6':'poster','12':'gray','13':'sobel'}.get(d,'raw')
if d=='base':quit()
args=[q/'quartus_stp.exe','-t','vision/read.tcl','RAM9' if d=='9' else 'LIVE']
if a.mode:args.append('00000000' if a.mode=='keys' else format(128+modes.index(a.mode),'08b'))
r=subprocess.run(args,stdout=subprocess.PIPE)
lines=[s.split()[1] for s in r.stdout.decode(errors='replace').splitlines() if s.startswith('SAMPLE ')]
if r.returncode or not lines:raise SystemExit(r.stdout.decode(errors='replace'))
for s in lines:
    if d=='9':
        print(s,'passes errors expected actual',*[int(s[i:i+4],16) for i in range(0,16,4)])
    else:
        flags,t,f,b,w,rd=bytes.fromhex(s[4:])
        print(s,'id',s[:4],'pll',flags>>7,'cfg',flags>>6&1,'mode',(modes+['reserved'])[flags>>3&7],'threshold',t,'frames',f,'bad',b,'under',flags&7,'wr',w,'rd',rd)
