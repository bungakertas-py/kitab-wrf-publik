#!/usr/bin/env python3
# =====================================================================
# camx_grid.py -- turunkan definisi grid CAMx dari wrfout (probe WRFCAMx)
#                 lalu tulis grid_values.txt sebagai ACUAN nilai untuk
#                 semua job file (.job/.inp) dan CAMx.in.
#
# CARA KERJA: WRFCAMx dijalankan dengan grid dummy tak-selaras. WRFCAMx
# mencetak ORIGIN (pojok barat-daya) dan ukuran grid WRF pada proyeksinya
# SENDIRI, lalu berhenti di cek keselarasan. Origin itu dipakai menghitung
# grid CAMx (disisip 'margin' sel dari tepi) sehingga PASTI selaras --
# menghindari galat proyeksi bila SW dihitung manual (sumber gagal nest 31 m).
#
# JALANKAN:  export CAMX_HOME=$HOME/CAMx ; python3 camx_grid.py
# Sesuaikan blok KONFIGURASI di bawah dengan studi kasus Anda.
# =====================================================================
import os, subprocess, tempfile
import netCDF4 as nc

# ================= KONFIGURASI (sesuaikan studi kasus) =================
CAMX_HOME  = os.environ.get("CAMX_HOME", os.path.expanduser("~/CAMx"))
WRFCAMX    = f"{CAMX_HOME}/src/wrfcamx_v5.2/src/wrfcamx"

D01_WRFOUT = f"{CAMX_HOME}/data/wrfout/wrfout_d01"   # wrfout domain 1
D02_WRFOUT = f"{CAMX_HOME}/data/wrfout/wrfout_d02"   # wrfout domain 2 (bila 2 domain)
N_DOMAINS  = 2                    # 1 atau 2

D01_DX     = 9.0                  # km  = namelist.wps dx(1)/1000
D02_DX     = 3.0                  # km  = D01_DX / NEST_RATIO
NEST_RATIO = 3                    # = parent_grid_ratio(2)   (3 atau 5)
D01_MARGIN = 2                    # sel disisip dari tepi WRF
D02_MARGIN = 3                    # KELIPATAN NEST_RATIO

NLAYERS    = 16
LAYER_MAP  = "1,2,3,4,5,6,7,8,9,10,12,14,16,20,24,28"
KV_METHOD  = "YSU"                # = bl_pbl_physics (YSU/MYJ/MYNN2/...)
TIME_ZONE  = 0                    # WRF selalu UTC -> WAJIB 0

START_YYYYMMDD = "20251124"       # = namelist.input start (00Z)
END_YYYYMMDD   = "20251127"       # = namelist.input end
END_HH         = "00"
D01_FREQ   = 60                   # menit = history_interval(1)
D02_FREQ   = 60                   # menit = history_interval(2)

OUT_FILE   = f"{CAMX_HOME}/run/grid_values.txt"
# =======================================================================

# ---- proyeksi dari atribut wrfout d01 ----
ds = nc.Dataset(D01_WRFOUT)
mp = int(ds.MAP_PROJ)
MAP_PROJ = {1: "LAMBERT", 2: "POLAR", 3: "MERCATOR"}.get(mp, f"PROJ{mp}")
PROJ_LON0  = float(ds.STAND_LON)      # PENTING: STAND_LON, bukan CEN_LON
PROJ_LAT0  = float(ds.MOAD_CEN_LAT)
PROJ_TLAT1 = float(ds.TRUELAT1)
PROJ_TLAT2 = float(ds.TRUELAT2)
ds.close()

WC_START = START_YYYYMMDD[2:] + "00"      # YYMMDDHH untuk WRFCAMx
WC_END   = END_YYYYMMDD[2:] + END_HH

def rec(label, val):                      # '|' TEPAT di kolom 20
    return f"{label:<19}|{val}\n"

def wrf_input(nx, ny, dx, swx, swy, wrf, pfx, note, freq):
    return (
        rec("Run note", note) + rec("CAMx nested grid", "F") +
        rec("Diagnostic fields", "T") + rec("Seaice adjustment", "F") +
        rec("KV Method", KV_METHOD) + rec("Minimum Kv", "0.1") +
        rec("Projection", MAP_PROJ) + rec("Subgrid Convection", "DIAG") +
        rec("Subgrid Stratiform", "T") + rec("Start/end date", f"{WC_START} {WC_END}") +
        rec("WRF output freq", str(freq)) + rec("Grid time zone", str(TIME_ZONE)) +
        rec("CAMx grid size", f"{nx}, {ny}, {NLAYERS}") + rec("CAMx Dx, Dy", f"{dx} {dx}") +
        rec("CAMx orig & params",
            f"{swx}, {swy}, {PROJ_LON0}, {PROJ_LAT0}, {PROJ_TLAT1}, {PROJ_TLAT2}") +
        rec("Layer mapping", LAYER_MAP) +
        rec("CAMx LU file", f"./camx.lu.{pfx}.nc") + rec("CAMx 3D file", f"./camx.3d.{pfx}.nc") +
        rec("CAMx 2D file", f"./camx.2d.{pfx}.nc") + rec("CAMx Kv file", f"./camx.kv.{pfx}.nc") +
        rec("Input snow age", "") + rec("Initial snow age", "0") +
        rec("Output snow age", "") + rec("WRF filename", wrf)
    )

def probe(wrf, dx, freq):
    """Jalankan WRFCAMx grid dummy -> kembalikan (x0,y0,nx,ny) grid WRF."""
    inp = wrf_input(20, 20, dx, 0.123, 0.123, wrf, "probe", "PROBE", freq)
    with tempfile.TemporaryDirectory() as td:
        p = subprocess.run([WRFCAMX], input=inp, cwd=td,
                           capture_output=True, text=True)
    out = p.stdout + p.stderr
    x0 = y0 = nx = ny = None
    for ln in out.splitlines():
        if "SW x/y corner" in ln:
            f = ln.split(); x0, y0 = float(f[-2]), float(f[-1])
        if "NX,NY,NZ" in ln:
            f = ln.split(); nx, ny = int(f[-3]), int(f[-2])
    if x0 is None or nx is None:
        raise SystemExit("Probe GAGAL membaca origin/NX dari WRFCAMx:\n" + out[-1500:])
    return x0, y0, nx, ny

rnd = lambda x: int(round(x))
f6  = lambda x: f"{x:.6f}"

# ---- d01 ----
x0, y0, pnx, pny = probe(D01_WRFOUT, D01_DX, D01_FREQ)
D01_SW_X = x0 + D01_MARGIN * D01_DX
D01_SW_Y = y0 + D01_MARGIN * D01_DX
D01_NX   = pnx - 2 * D01_MARGIN
D01_NY   = pny - 2 * D01_MARGIN

# ---- d02 (snap ke grid d01) ----
if N_DOMAINS >= 2:
    xb, yb, pnxb, pnyb = probe(D02_WRFOUT, D02_DX, D02_FREQ)
    KX = rnd((xb + D02_MARGIN * D02_DX - D01_SW_X) / D01_DX)
    KY = rnd((yb + D02_MARGIN * D02_DX - D01_SW_Y) / D01_DX)
    D02_SW_X = D01_SW_X + KX * D01_DX
    D02_SW_Y = D01_SW_Y + KY * D01_DX
    D02_NX   = (pnxb - 2 * D02_MARGIN) // NEST_RATIO * NEST_RATIO
    D02_NY   = (pnyb - 2 * D02_MARGIN) // NEST_RATIO * NEST_RATIO
    # buffered (utk berkas met & emisi grid-2 = interior + 1 sel halus tiap sisi)
    D02B_SW_X, D02B_SW_Y = D02_SW_X - D02_DX, D02_SW_Y - D02_DX
    D02B_NX,   D02B_NY   = D02_NX + 2, D02_NY + 2
    # indeks nest untuk CAMx.in
    NBI = rnd((D02_SW_X - D01_SW_X) / D01_DX + 1)
    NBJ = rnd((D02_SW_Y - D01_SW_Y) / D01_DX + 1)
    NEI = NBI + D02_NX // NEST_RATIO - 1
    NEJ = NBJ + D02_NY // NEST_RATIO - 1
    offx = (D02_SW_X - D01_SW_X) / D01_DX
    offy = (D02_SW_Y - D01_SW_Y) / D01_DX
    assert abs(offx - round(offx)) < 1e-3 and abs(offy - round(offy)) < 1e-3, \
        "NEST tak selaras (offset bukan integer) -- cek margin d02 (kelipatan NEST_RATIO)."

# ---- tulis grid_values.txt (SATU nilai per baris -> mudah dibaca skrip generator) ----
L = ["# ===== NILAI GRID CAMx (camx_grid.py) -- acuan job file & CAMx.in ====="]
def add(k, v): L.append(f"{k} : {v}")

L.append("")
add("MAP_PROJ",       MAP_PROJ)
add("PROJ_LON0",      PROJ_LON0)      # STAND_LON
add("PROJ_LAT0",      PROJ_LAT0)      # MOAD_CEN_LAT
add("PROJ_TLAT1",     PROJ_TLAT1)
add("PROJ_TLAT2",     PROJ_TLAT2)
add("START_YYYYMMDD", START_YYYYMMDD)
add("END_YYYYMMDD",   END_YYYYMMDD)
add("END_HH",         END_HH)
add("NLAYERS",        NLAYERS)
add("LAYER_MAP",      LAYER_MAP)
add("KV_METHOD",      KV_METHOD)
add("TIME_ZONE",      TIME_ZONE)
add("D01_FREQ",       D01_FREQ)
add("D02_FREQ",       D02_FREQ)

L.append("")
L.append("# --- d01 ---")
add("D01_SW_X", f6(D01_SW_X))
add("D01_SW_Y", f6(D01_SW_Y))
add("D01_NX",   D01_NX)
add("D01_NY",   D01_NY)
add("D01_DX",   D01_DX)

if N_DOMAINS >= 2:
    L.append("")
    L.append("# --- d02 interior (gerbang keselarasan & indeks nest) ---")
    add("D02_SW_X", f6(D02_SW_X)); add("D02_SW_Y", f6(D02_SW_Y))
    add("D02_NX",   D02_NX);       add("D02_NY",   D02_NY); add("D02_DX", D02_DX)
    L.append("")
    L.append("# --- d02 buffered (berkas met & emisi grid-2) ---")
    add("D02B_SW_X", f6(D02B_SW_X)); add("D02B_SW_Y", f6(D02B_SW_Y))
    add("D02B_NX",   D02B_NX);       add("D02B_NY",   D02B_NY)
    L.append("")
    L.append("# --- nest -> CAMx.in ---")
    add("NEST_RATIO", NEST_RATIO)
    add("Nest_Beg_I", NBI); add("Nest_End_I", NEI)
    add("Nest_Beg_J", NBJ); add("Nest_End_J", NEJ)

txt = "\n".join(L) + "\n"
os.makedirs(os.path.dirname(OUT_FILE), exist_ok=True)
open(OUT_FILE, "w").write(txt)
print(txt)
print(f"--> ditulis ke {OUT_FILE}")
