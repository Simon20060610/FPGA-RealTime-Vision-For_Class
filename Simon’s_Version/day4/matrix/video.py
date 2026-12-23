"""将本地视频转换为 10 fps 黑白点阵，保留前三张彩色图标。"""
from pathlib import Path
import argparse
import subprocess

def decode(path):
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(path), "-an",
        "-vf", "fps=10,scale=8:8:flags=area,format=gray",
        "-frames:v", "2561", "-f", "rawvideo", "pipe:1"])
    if not raw or len(raw) % 64:
        raise ValueError("视频没有可用的完整帧")
    if len(raw) > 2560 * 64:
        raise ValueError("视频超过 256 秒，请先截取片段")
    frames = []
    for i in range(0, len(raw), 64):
        bits = ''.join('1' if v >= 128 else '0' for v in raw[i:i+64])
        frames.append(f"{int(bits, 2):016x}")
    return frames

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", type=Path)
    parser.add_argument("--check", action="store_true", help="仅测试转换，不写入工程")
    args = parser.parse_args()
    root = Path(__file__).resolve().parent / "prj"
    target = root / "frames.hex"
    frames = target.read_text(encoding="ascii").splitlines()[:3] + decode(args.video)
    print(f"{len(frames)-3} video frames, {(len(frames)-3)/10:.1f} s")
    if not args.check:
        target.write_text("\n".join(frames)+"\n", encoding="ascii")
        (root/"length.vh").write_text(
            f"localparam integer FRAMES = {len(frames)};\n", encoding="ascii")
        print("Recompile matrix.qpf to update matrix.sof.")
