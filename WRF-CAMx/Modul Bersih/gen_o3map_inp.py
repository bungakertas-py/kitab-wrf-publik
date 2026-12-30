#!/usr/bin/env python3
# gen_o3map_inp.py -- buat o3map.inp dari grid_values.txt + berkas OMI harian.
# O3MAP memakai grid INDUK (d01) dan satu berkas kolom ozon OMI per hari episode.
import os, datetime
CAMX_HOME = os.environ.get("CAMX_HOME", os.path.expanduser("~/CAMx"))
GRID = f"{CAMX_HOME}/run/grid_values.txt"

# ==================== KONFIGURASI (sesuaikan studi kasus) ====================
CASE   = "jakarta"
OMIDIR = f"{CAMX_HOME}/data/omi"     # berisi omi_<YYYYMMDD>.txt (dari Langkah 1.8)
OUTDIR = "."                          # tulis o3map.inp di folder saat ini (src O3MAP)
# ============================================================================

G = {}
for ln in open(GRID):
    ln = ln.strip()
    if ln and not ln.startswith("#") and ":" in ln:
        k, v = ln.split(":", 1); G[k.strip()] = v.strip()

def rec(label, val):  return f"{label:<19}|{val}\n"     # '|' TEPAT di kolom 20

# daftar berkas OMI per hari episode (START..END) yang tersedia
d  = datetime.datetime.strptime(G["START_YYYYMMDD"], "%Y%m%d")
d1 = datetime.datetime.strptime(G["END_YYYYMMDD"],   "%Y%m%d")
toms = []
while d <= d1:
    ymd, yy = d.strftime("%Y%m%d"), d.strftime("%y%m%d")
    f = f"{OMIDIR}/omi_{ymd}.txt"
    if os.path.exists(f):
        toms.append(rec("Bday,Eday,TOMS file", f"{yy},{yy},{f}"))
    else:
        print(f"  PERINGATAN: {f} tidak ada -- dilewati")
    d += datetime.timedelta(days=1)
if not toms:
    raise SystemExit(f"Tak ada berkas OMI di {OMIDIR} untuk periode ini (lihat Langkah 1.8).")

proj = (f'{G["D01_SW_X"]},{G["D01_SW_Y"]},{G["PROJ_LON0"]},'
        f'{G["PROJ_LAT0"]},{G["PROJ_TLAT1"]},{G["PROJ_TLAT2"]}')
job = (rec("Coordinate project", G["MAP_PROJ"]) +
       rec("xo,yo,cln,clt,t1,t2", proj) +
       rec("dx,dy", f'{G["D01_DX"]},{G["D01_DX"]}') +
       rec("nx,ny", f'{G["D01_NX"]},{G["D01_NY"]}') +
       rec("Output filename", f"o3map.{CASE}") +
       rec("Numbr of TOMS files", str(len(toms))) +
       "".join(toms))

open(f"{OUTDIR}/o3map.inp", "w").write(job)
print(f"tulis {OUTDIR}/o3map.inp  ({len(toms)} berkas OMI)")
