#!/usr/bin/env python3
# Gabungkan frame 3 metode jadi 1 GIF berdampingan:
#   KIRI = Kontrol (non-asimilasi) | TENGAH = DA-cv3 | KANAN = DA-cv7
# shape: land = tiap panel 4:3 (landscape) | port = tiap panel 3:4 (potret)
# Pakai: python3 combine_gif.py <field> <land|port> [output.gif] [durasi_ms] [tinggi_px]
import sys, glob, os, re

try:
    from PIL import Image, ImageChops
except ImportError:
    sys.exit("Pillow belum ada -> sudo apt-get install -y python3-pil")

field = sys.argv[1] if len(sys.argv) > 1 else "wspd"
shape = sys.argv[2] if len(sys.argv) > 2 else "land"
out   = sys.argv[3] if len(sys.argv) > 3 else "senyar_3metode_" + field + "_" + shape + ".gif"
dur   = int(sys.argv[4]) if len(sys.argv) > 4 else 1000
H     = int(sys.argv[5]) if len(sys.argv) > 5 else 1000   # tinggi tiap panel (px)

target = 4.0 / 3.0 if shape == "land" else 3.0 / 4.0      # lebar/tinggi
crop_margins = (shape == "port")                          # potret: buang margin putih dulu

tags = ["kontrol", "cv3", "cv7"]                          # urutan kiri -> kanan
dirs = ["frames/" + t + "_" + field for t in tags]
for d in dirs:
    if not os.path.isdir(d):
        sys.exit("Folder tak ada: " + d + "  (jalankan: bash make_frames.sh " + field + ")")

def idxs(d):
    s = set()
    for f in glob.glob(os.path.join(d, "frame_*.png")):
        m = re.search(r"_(\d+)\.png$", f)
        if m: s.add(int(m.group(1)))
    return s

common = idxs(dirs[0])
for d in dirs[1:]:
    common &= idxs(d)
ts = sorted(common)
if not ts:
    sys.exit("Tak ada frame yang sama di ketiga folder.")

def fit(im):
    if crop_margins:                                      # buang bingkai putih -> mendekati persegi/potret
        bb = ImageChops.difference(im, Image.new("RGB", im.size, (255, 255, 255))).getbbox()
        if bb: im = im.crop(bb)
    w, h = im.size
    ar = w / h
    if ar > target:                                       # terlalu lebar -> tambah tinggi (pad atas-bawah)
        nh = round(w / target)
        c = Image.new("RGB", (w, nh), "white"); c.paste(im, (0, (nh - h) // 2)); im = c
    elif ar < target:                                     # terlalu sempit -> tambah lebar (pad kiri-kanan)
        nw = round(h * target)
        c = Image.new("RGB", (nw, h), "white"); c.paste(im, ((nw - w) // 2, 0)); im = c
    w, h = im.size
    return im.resize((round(w * H / h), H))               # perbesar ke tinggi H

frames = []
for t in ts:
    panels = [fit(Image.open(d + "/frame_" + str(t) + ".png").convert("RGB")) for d in dirs]
    W = sum(p.width for p in panels)
    canvas = Image.new("RGB", (W, H), "white")
    x = 0
    for p in panels:
        canvas.paste(p, (x, 0)); x += p.width
    frames.append(canvas)

frames[0].save(out, save_all=True, append_images=frames[1:],
               duration=dur, loop=0, disposal=2, optimize=True)
print("OK -> {}  ({} frame, shape={}, panel {}px)".format(out, len(frames), shape, H))
