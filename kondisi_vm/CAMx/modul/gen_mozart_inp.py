#!/usr/bin/env python3
# gen_mozart_inp.py -- buat mozart.inp (berkas masukan MOZART2CAMx) dari
# grid_values.txt + berkas WACCM & met CAMx (d01). Menghasilkan kondisi awal
# (IC), batas (BC), dan puncak (TC) untuk grid INDUK d01. ProcessDate = hari
# pertama; SATU run meng-cover seluruh periode simulasi.
import os
CAMX_HOME = os.environ.get("CAMX_HOME", os.path.expanduser("~/CAMx"))
GRID = f"{CAMX_HOME}/run/grid_values.txt"

# ==================== KONFIGURASI (sesuaikan studi kasus) ====================
# Ganti WACCM_FILE dengan nama berkas subset WACCM Anda (Langkah 1.7):
WACCM_FILE = f"{CAMX_HOME}/data/waccm/waccm.nc"
MET_3D     = f"{CAMX_HOME}/run/met/camx.3d.d01.nc"   # dari WRFCAMx (Langkah 3.2)
MET_2D     = f"{CAMX_HOME}/run/met/camx.2d.d01.nc"
OUTDIR     = "."
# ============================================================================

G = {}
for ln in open(GRID):
    ln = ln.strip()
    if ln and not ln.startswith("#") and ":" in ln:
        k, v = ln.split(":", 1); G[k.strip()] = v.strip()

def rec(label, val):  return f"{label:<19}|{val}\n"     # '|' TEPAT di kolom 20

inp = (rec("NetCDF output files", ".true.") +
       rec("First MOZART file", WACCM_FILE) +
       rec("Second MOZART file", "") +
       rec("CAMx 3D met file", MET_3D) +
       rec("CAMx 2D met file", MET_2D) +
       rec("ProcessDateYYYYMMDD", G["START_YYYYMMDD"]) +
       rec("Output BC file?", "bc.d01.nc") +
       rec("Output IC file?", "ic.d01.nc") +
       rec("Output TC file?", "tc.d01.nc"))

open(f"{OUTDIR}/mozart.inp", "w").write(inp)
print(f"tulis {OUTDIR}/mozart.inp")
