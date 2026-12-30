#!/usr/bin/env python3
"""Cek hasil mozbc (pengaman 'gagal-senyap'): mozbc bisa tampak sukses di log tapi tidak mengisi kimia.

Jalankan SETELAH mozbc d01 & d02, SEBELUM wrf.exe:
  python3 cek_mozbc.py                                  # folder run bawaan ~/Build_WRF/WRF-4.6.1-CHEM/run
  python3 cek_mozbc.py /path/ke/folder/run
Lulus bila, untuk tiap spesies uji: ada, > 0, dan BERVARIASI horizontal (WACCM berpola 3D;
profil bawaan real.exe seragam mendatar). wrfbdy_d01: batas spesies ada, > 0, dan tidak konstan.
Keluar kode 1 bila ada yang gagal -> jangan jalankan wrf.exe dulu, cek log mozbc.
"""
import glob, os, sys
import numpy as np
from netCDF4 import Dataset

SPESIES = ["o3", "co"]          # keduanya dipetakan di spc_map mozbc.inp
run = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/Build_WRF/WRF-4.6.1-CHEM/run")
gagal = 0


def lapor(ok, pesan):
    global gagal
    gagal += not ok
    print(("  OK    " if ok else "  GAGAL ") + pesan)


files = sorted(glob.glob(os.path.join(run, "wrfinput_d0?")))
if not files:
    sys.exit(f"!! tidak ada wrfinput_d0* di {run}")
for f in files:
    print(os.path.basename(f))
    with Dataset(f) as ds:
        for sp in SPESIES:
            if sp not in ds.variables:
                lapor(False, f"{sp}: tidak ada (real.exe ke-2 dg chem_opt=112 belum jalan?)"); continue
            x = np.asarray(ds[sp][0], dtype=float)              # (lev, y, x)
            k = x.shape[0] // 2                                 # level tengah troposfer
            m, cv = x.max(), x[k].std() / max(abs(x[k].mean()), 1e-30)
            lapor(m > 0 and cv > 1e-3, f"{sp}: maks {m:.3g} ppmv, variasi mendatar lev {k} = {cv:.2%}"
                  + ("" if cv > 1e-3 else "  <- seragam = belum diisi mozbc"))

bdy = os.path.join(run, "wrfbdy_d01")
if os.path.exists(bdy):
    print("wrfbdy_d01")
    with Dataset(bdy) as ds:
        for sp in SPESIES:
            v = f"{sp}_BXS"
            if v not in ds.variables:
                lapor(False, f"{v}: tidak ada (have_bcs_chem/mozbc do_bc d01?)"); continue
            x = np.asarray(ds[v][:], dtype=float)
            lapor(x.max() > 0 and x.std() > 0, f"{v}: maks {x.max():.3g}, sd {x.std():.3g}")
else:
    lapor(False, "wrfbdy_d01 tidak ada")

print("HASIL:", "LULUS -- boleh lanjut wrf.exe" if not gagal else f"{gagal} cek GAGAL -- jangan jalankan wrf.exe dulu")
sys.exit(1 if gagal else 0)
