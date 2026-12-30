#!/usr/bin/env python3
# Gabungkan frame PNG (hasil printim GrADS) menjadi GIF animasi.
# Sumber bisa FOLDER (berisi frame_*.png) atau prefix.
# Pakai:  python3 frames_to_gif.py <folder|prefix> [output.gif] [durasi_ms]
# Contoh: python3 frames_to_gif.py frames/cv7 senyar_cv7_wspd.gif 400
import sys, glob, os, re

try:
    from PIL import Image
except ImportError:
    sys.exit("Pillow belum ada -> jalankan: sudo apt-get install -y python3-pil")

if len(sys.argv) < 2:
    sys.exit("Pakai: python3 frames_to_gif.py <folder|prefix> [output.gif] [durasi_ms]")

src = sys.argv[1].rstrip("/")
out = sys.argv[2] if len(sys.argv) > 2 else os.path.basename(src) + ".gif"
dur = int(sys.argv[3]) if len(sys.argv) > 3 else 400

if os.path.isdir(src):
    files = glob.glob(os.path.join(src, "*.png"))
else:
    files = glob.glob(src + "_*.png")

def num(f):
    m = re.search(r"(\d+)\.png$", f)
    return int(m.group(1)) if m else 0

files.sort(key=num)
if not files:
    sys.exit("Tidak ada frame PNG di: " + src)

frames = [Image.open(f).convert("RGB") for f in files]
frames[0].save(out, save_all=True, append_images=frames[1:],
               duration=dur, loop=0, disposal=2, optimize=True)
print("OK -> {}  ({} frame, {} ms/frame)".format(out, len(files), dur))
