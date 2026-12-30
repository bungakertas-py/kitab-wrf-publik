#!/usr/bin/env python3
# gen_tuv_inp.py -- buat tuv.inp (berkas masukan TUV) dari grid_values.txt
# (tanggal) + parameter mekanisme fotokimia. TUV menghitung tabel laju fotolisis
# langit-cerah dari kolom ozon O3MAP.
import os
CAMX_HOME = os.environ.get("CAMX_HOME", os.path.expanduser("~/CAMx"))
GRID = f"{CAMX_HOME}/run/grid_values.txt"

# ==================== KONFIGURASI (sesuaikan studi kasus) ====================
CASE       = "jakarta"
TUV_MECH   = "CB6r4"
O3MAP_FILE = f"{CAMX_HOME}/run/o3col/o3map.{CASE}"   # keluaran O3MAP (Langkah 3.3)
OUTDIR     = "."
# --- parameter TETAP mekanisme CB6r4 (jangan diubah kecuali ganti mekanisme) ---
NLEV   = 11
LEVELS = "0. 0.15 0.35 0.60 1.00 2.00 3.00 4.00 6.00 8.00 10.0"
RXN_N  = 23
RXN    = ("94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, "
         "108, 109, 110, 114, 115, 116, 111, 112, 113")
# ============================================================================

G = {}
for ln in open(GRID):
    ln = ln.strip()
    if ln and not ln.startswith("#") and ":" in ln:
        k, v = ln.split(":", 1); G[k.strip()] = v.strip()

YYMMDD = G["START_YYYYMMDD"][2:]      # 251124 (TUV memakai hari pertama episode)

def rec(label, val):  return f"{label:<19}|{val}\n"     # '|' TEPAT di kolom 20

inp = (rec("program version", f"TUV4.8CAMx7.30_{TUV_MECH}") +
       rec("output file name", f"tuv.{TUV_MECH}.{CASE}") +
       rec("o3map file name", O3MAP_FILE) +
       rec("# of vert levels", str(NLEV)) +
       rec("levels, km agl", LEVELS) +
       rec("date (YYMMDD)", YYMMDD) +
       rec("rad transfer scheme", "2") +
       rec("# of phot reactions", str(RXN_N)) +
       rec("TUV reaction #s", RXN))

open(f"{OUTDIR}/tuv.inp", "w").write(inp)
print(f"tulis {OUTDIR}/tuv.inp")
