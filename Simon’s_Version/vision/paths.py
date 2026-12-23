"""Give Quartus 18.1 an ASCII working directory on Windows."""
import atexit
import os
from pathlib import Path
import subprocess


def project_root():
    root = Path(__file__).resolve().parents[1]
    if os.name != 'nt' or str(root).isascii():
        return root
    for letter in 'ZYXWVUTSRQPONMLKJIHGFED':
        drive = letter + ':'
        if os.path.exists(drive + '/'):
            continue
        if subprocess.run(['subst', drive, str(root)]).returncode == 0:
            def release():
                os.chdir(root)
                subprocess.run(['subst', drive, '/D'], check=True)
            atexit.register(release)
            return Path(drive + '/')
    raise RuntimeError('Quartus needs an ASCII path or an available drive letter.')
