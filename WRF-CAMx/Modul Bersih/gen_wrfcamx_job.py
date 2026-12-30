#!/usr/bin/env python3
# gen_wrfcamx_job.py -- buat wrfcamx_d01.job (dan wrfcamx_d02.job bila 2 domain)
# dari grid_values.txt. WRFCAMx membaca job ini via stdin dan menghasilkan
# berkas meteorologi CAMx (camx.3d/2d/lu/kv.d0x.nc).
import os
CAMX_HOME = os.environ.get("CAMX_HOME", os.path.expanduser("~/CAMx"))
GRID      = f"{CAMX_HOME}/run/grid_values.txt"

# ==================== KONFIGURASI (sesuaikan studi kasus) ====================
CASE       = "jakarta"
D01_WRFOUT = f"{CAMX_HOME}/data/wrfout/wrfout_d01"
D02_WRFOUT = f"{CAMX_HOME}/data/wrfout/wrfout_d02"
OUTDIR     = "."          # tulis job di folder saat ini (folder src WRFCAMx)
# ============================================================================

# baca grid_values.txt -> dict G
G = {}
for ln in open(GRID):
    ln = ln.strip()
    if ln and not ln.startswith("#") and ":" in ln:
        k, v = ln.split(":", 1); G[k.strip()] = v.strip()

N_DOMAINS = 2 if "D02B_SW_X" in G else 1
WC_START  = G["START_YYYYMMDD"][2:] + "00"          # YYMMDDHH
WC_END    = G["END_YYYYMMDD"][2:] + G["END_HH"]
PROJ      = f'{G["PROJ_LON0"]}, {G["PROJ_LAT0"]}, {G["PROJ_TLAT1"]}, {G["PROJ_TLAT2"]}'

def rec(label, val):  return f"{label:<19}|{val}\n"     # '|' TEPAT di kolom 20

def job(nx, ny, dx, swx, swy, wrf, pfx, freq):
    return (
        rec("Run note", f"CAMx {pfx} {CASE}") + rec("CAMx nested grid", "F") +
        rec("Diagnostic fields", "T") + rec("Seaice adjustment", "F") +
        rec("KV Method", G["KV_METHOD"]) + rec("Minimum Kv", "0.1") +
        rec("Projection", G["MAP_PROJ"]) + rec("Subgrid Convection", "DIAG") +
        rec("Subgrid Stratiform", "T") + rec("Start/end date", f"{WC_START} {WC_END}") +
        rec("WRF output freq", freq) + rec("Grid time zone", G["TIME_ZONE"]) +
        rec("CAMx grid size", f'{nx}, {ny}, {G["NLAYERS"]}') + rec("CAMx Dx, Dy", f"{dx} {dx}") +
        rec("CAMx orig & params", f"{swx}, {swy}, {PROJ}") +
        rec("Layer mapping", G["LAYER_MAP"]) +
        rec("CAMx LU file", f"./camx.lu.{pfx}.nc") + rec("CAMx 3D file", f"./camx.3d.{pfx}.nc") +
        rec("CAMx 2D file", f"./camx.2d.{pfx}.nc") + rec("CAMx Kv file", f"./camx.kv.{pfx}.nc") +
        rec("Input snow age", "") + rec("Initial snow age", "0") +
        rec("Output snow age", "") + rec("WRF filename", wrf)
    )

# d01 (grid interior)
open(f"{OUTDIR}/wrfcamx_d01.job", "w").write(
    job(G["D01_NX"], G["D01_NY"], G["D01_DX"], G["D01_SW_X"], G["D01_SW_Y"],
        D01_WRFOUT, "d01", G["D01_FREQ"]))
print(f"tulis {OUTDIR}/wrfcamx_d01.job")

# d02 (grid BUFFERED: +1 sel halus tiap sisi, origin digeser -D02_DX)
if N_DOMAINS >= 2:
    open(f"{OUTDIR}/wrfcamx_d02.job", "w").write(
        job(G["D02B_NX"], G["D02B_NY"], G["D02_DX"], G["D02B_SW_X"], G["D02B_SW_Y"],
            D02_WRFOUT, "d02", G["D02_FREQ"]))
    print(f"tulis {OUTDIR}/wrfcamx_d02.job")
