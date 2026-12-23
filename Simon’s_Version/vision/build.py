from pathlib import Path
import sys,subprocess
for d in sys.argv[1:] or ['14']:
    p=Path(__file__).resolve().parents[1]/f'day{int(d)}/prj'
    with (p/'compile.log').open('wb') as log:
        rc=subprocess.call(['C:/intelFPGA_lite/18.1/quartus/bin64/quartus_sh.exe','--flow','compile','top'],cwd=p,stdout=log,stderr=subprocess.STDOUT)
    print(d,*[l for l in (p/'compile.log').read_text(errors='ignore').splitlines() if l.startswith(('Error','Critical Warning','Info (293000)'))][:8],flush=True)
    if rc:sys.exit(rc)
