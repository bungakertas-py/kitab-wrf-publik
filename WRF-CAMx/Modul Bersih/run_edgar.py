#!/usr/bin/env python3
# run_edgar.py -- pengatur untuk edgar_to_camx.py: baca grid_values.txt,
# set variabel lingkungan EDG_*, lalu jalankan mesin konversi. Hasil:
# run/emiss/emiss.d01.nc (dan emiss.d02.nc bila 2 domain).
import os, sys, subprocess
CAMX_HOME = os.environ.get("CAMX_HOME", os.path.expanduser("~/CAMx"))
GRID = f"{CAMX_HOME}/run/grid_values.txt"

# ==================== KONFIGURASI (sesuaikan studi kasus) ====================
EDGAR_DIR   = f"{CAMX_HOME}/data/edgar"          # 9 subfolder substansi (Langkah 1.6)
EDGAR_YEAR  = "2022"
EDGAR_MONTH = "11"                                # bulan episode (Nov = 11)
OM_OC       = "1.4"                               # rasio OM/OC (OC -> POA)
NOX_NO      = "0.9"                               # split molar NOx -> NO(0.9)/NO2(0.1)
ENGINE      = f"{CAMX_HOME}/run/edgar_to_camx.py" # mesin konversi (dari kit)
# ============================================================================

G = {}
for ln in open(GRID):
    ln = ln.strip()
    if ln and not ln.startswith("#") and ":" in ln:
        k, v = ln.split(":", 1); G[k.strip()] = v.strip()

NDOM = "2" if "D02B_SW_X" in G else "1"

env = dict(os.environ)
env.update({
    "EDG_ROOT":       CAMX_HOME,
    "EDG_EDGAR_DIR":  EDGAR_DIR,
    "EDG_YEAR":       EDGAR_YEAR,
    "EDG_MONTH":      EDGAR_MONTH,
    "EDG_START":      G["START_YYYYMMDD"],
    "EDG_OM_OC":      OM_OC,
    "EDG_NOX_NO":     NOX_NO,
    "EDG_NDOM":       NDOM,
    "EDG_MAP_PROJ":   G["MAP_PROJ"],
    "EDG_PROJ":       f'{G["PROJ_LON0"]},{G["PROJ_LAT0"]},{G["PROJ_TLAT1"]},{G["PROJ_TLAT2"]}',
    "EDG_MET":        f"{CAMX_HOME}/run/met/camx.3d.d01.nc",
    "EDG_D01":        f'{G["D01_SW_X"]},{G["D01_SW_Y"]},{G["D01_DX"]},{G["D01_NX"]},{G["D01_NY"]}',
    "EDG_OUT":        f"{CAMX_HOME}/run/emiss",
})
if NDOM == "2":
    env["EDG_D02"] = f'{G["D02B_SW_X"]},{G["D02B_SW_Y"]},{G["D02_DX"]},{G["D02B_NX"]},{G["D02B_NY"]}'

os.makedirs(env["EDG_OUT"], exist_ok=True)
subprocess.run([sys.executable, ENGINE], env=env, check=True)
