#!/usr/bin/env python3
"""
cek_spinup_hydro.py -- cek kestabilan spin-up WRF-Hydro offline dari output harian/per jam.

Mode 1, di VM (folder run, cukup numpy + netCDF4):
  python cek_spinup_hydro.py --run . --ke spinup_ringkas.csv
  -> CSV rata-rata domain per waktu output + ringkasan di layar.
Mode 2, di laptop (butuh matplotlib):
  python cek_spinup_hydro.py --gambar spinup_ringkas.csv
  -> PNG 4 panel di sebelah CSV.

Yang dibaca (nama dari Routing/module_NWM_io_dict.F v5.3.0):
  *.LDASOUT_DOMAIN*  ACCPRCP, ACCECAN+ACCEDIR+ACCETRAN (mm, akumulasi sejak awal run), UGDRNOFF (mm, akumulasi),
                     SOIL_M (per lapis), ZWT.  SFCRNOFF TIDAK ditulis bila routing aktif (sfcflag = 0).
  *.GWOUT_DOMAIN*    depth (rata-rata bucket), outflow (jumlah)
  *.CHRTOUT_DOMAIN*  streamflow (maksimum semua titik kanal = kira-kira debit hilir terbesar)
"""
import argparse
import csv
import glob
import os
import sys
from datetime import datetime, timedelta

import numpy as np

KOLOM_SM = "sm"


def rata(a):
    a = np.ma.masked_invalid(np.ma.asarray(a, dtype="f8"))
    return float(a.mean()) if a.count() else float("nan")


def baca_ldas(path):
    import netCDF4 as nc
    with nc.Dataset(path) as d:
        v = d.variables
        hasil = {"accprcp": rata(v["ACCPRCP"][0]),
                 "accet": sum(rata(v[n][0]) for n in ("ACCECAN", "ACCEDIR", "ACCETRAN")),
                 "ugdrnoff": rata(v["UGDRNOFF"][0]),
                 "zwt": rata(v["ZWT"][0]) if "ZWT" in v else float("nan")}
        sm = v["SOIL_M"]
        ax = [i for i, dm in enumerate(sm.dimensions[1:]) if "soil" in dm.lower()]
        assert len(ax) == 1, f"dimensi lapis tanah SOIL_M tak dikenali: {sm.dimensions}"
        isi = np.ma.masked_greater(sm[0], 0.99)  # sel air (SMOIS = 1) bukan tanah
        isi = np.moveaxis(isi, ax[0], 0).reshape(isi.shape[ax[0]], -1)
        for k in range(isi.shape[0]):
            hasil[f"{KOLOM_SM}{k + 1}"] = rata(isi[k])
    return hasil


def baca_opsional(path, nama, fungsi):
    import netCDF4 as nc
    if not os.path.exists(path):
        return float("nan")
    with nc.Dataset(path) as d:
        return fungsi(np.ma.masked_invalid(np.ma.asarray(d[nama][:], dtype="f8")))


def ringkas(run, ke):
    ldas = sorted(glob.glob(os.path.join(run, "*.LDASOUT_DOMAIN*")))
    if not ldas:
        sys.exit(f"!! tidak ada *.LDASOUT_DOMAIN* di {run}")
    baris = []
    for i, f in enumerate(ldas, 1):
        cap = os.path.basename(f)[:12]
        b = {"waktu": datetime.strptime(cap, "%Y%m%d%H%M").strftime("%Y-%m-%d %H:%M")}
        b.update(baca_ldas(f))
        gw = glob.glob(os.path.join(run, cap + ".GWOUT_DOMAIN*"))
        ch = glob.glob(os.path.join(run, cap + ".CHRTOUT_DOMAIN*"))
        b["gw_depth"] = baca_opsional(gw[0], "depth", lambda a: float(a.mean())) if gw else float("nan")
        b["gw_outflow"] = baca_opsional(gw[0], "outflow", lambda a: float(a.sum())) if gw else float("nan")
        b["q_maks"] = baca_opsional(ch[0], "streamflow", lambda a: float(a.max())) if ch else float("nan")
        baris.append(b)
        if i % 50 == 0:
            print(f"  [{i}/{len(ldas)}] {b['waktu']}", flush=True)
    kolom = list(baris[0])
    with open(ke, "w", newline="") as o:
        w = csv.DictWriter(o, fieldnames=kolom)
        w.writeheader()
        w.writerows(baris)

    t = [datetime.strptime(b["waktu"], "%Y-%m-%d %H:%M") for b in baris]
    sm = [k for k in kolom if k.startswith(KOLOM_SM)]
    a, z = baris[0], baris[-1]
    hari = (t[-1] - t[0]).total_seconds() / 86400
    print(f"\n== {len(baris)} output, {t[0]:%Y-%m-%d %H} .. {t[-1]:%Y-%m-%d %H} ({hari:.0f} hari) -> {ke}")
    print(f"Neraca air (rata-rata domain, mm): hujan {z['accprcp'] - a['accprcp']:.0f} | "
          f"ET {z['accet'] - a['accet']:.0f} | aliran bawah tanah (UGDRNOFF) {z['ugdrnoff'] - a['ugdrnoff']:.0f}")
    # pembanding: tanggal yang sama 1 tahun sebelum output terakhir (bila ada)
    target = t[-1] - timedelta(days=365)
    j = min(range(len(t)), key=lambda i: abs(t[i] - target))
    print(f"\n{'variabel':10s} {'awal ' + t[0].strftime('%Y-%m-%d'):>17s} {t[j]:%Y-%m-%d}  {t[-1]:%Y-%m-%d}  "
          f"beda 1 thn")
    for k in sm + ["zwt", "gw_depth"]:
        x0, x1, x2 = a[k], baris[j][k], z[k]
        beda = (x2 - x1) / abs(x1) * 100 if x1 and np.isfinite(x1) else float("nan")
        print(f"{k:10s} {x0:17.3f} {x1:10.3f}  {x2:10.3f}  {beda:+8.1f} %")
    if abs((t[-1] - t[j]).days - 365) > 3:
        print("(catatan: output kurang dari 1 tahun, kolom tengah bukan tanggal yang sama tahun lalu)")
    print("\nBaca: lapis terdalam dan gw_depth paling lambat menyesuaikan. Stabil = hanya pola musiman yang"
          "\nberulang; kalau di akhir run masih ada tren naik/turun di luar pola musim, spin-up belum cukup.")


def gambar(path):
    try:
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
    except ImportError:
        sys.exit("!! butuh matplotlib (pakai python lain yang punya matplotlib)")
    with open(path) as f:
        r = list(csv.DictReader(f))
    t = [datetime.strptime(b["waktu"], "%Y-%m-%d %H:%M") for b in r]
    kol = lambda k: np.array([float(b[k]) for b in r])
    sm = [k for k in r[0] if k.startswith(KOLOM_SM)]
    hujan, et = np.diff(kol("accprcp")), np.diff(kol("accet"))
    fig, ax = plt.subplots(4, 1, figsize=(11, 10), sharex=True)
    ax[0].bar(t[1:], hujan, width=0.9, color="#3b7dd8", label="hujan")
    ax[0].plot(t[1:], et, color="#d8823b", lw=1, label="ET")
    ax[0].set_ylabel("mm per output")
    ax[0].set_title("Hujan dan evapotranspirasi rata-rata domain")
    ax[0].legend(loc="upper right", frameon=False)
    for k, w in zip(sm, ["#8fd18f", "#4caf50", "#2e7d32", "#1b4d1e"]):
        ax[1].plot(t, kol(k), color=w, lw=1.4, label=f"lapis {k[2:]}")
    ax[1].set_ylabel("m3 per m3")
    ax[1].set_title("Kelembapan tanah per lapis")
    ax[1].legend(loc="lower right", frameon=False, ncol=len(sm))
    ax[2].plot(t, kol("gw_depth"), color="#6a4c93", lw=1.4)
    ax[2].set_ylabel("depth")
    ax[2].set_title("Kedalaman air bucket air tanah rata-rata")
    ax[3].plot(t, kol("q_maks"), color="#c0392b", lw=1.2)
    ax[3].set_ylabel("m3 per detik")
    ax[3].set_title("Debit maksimum di jaringan sungai")
    for a in ax:
        a.grid(alpha=0.3)
    fig.tight_layout()
    out = os.path.splitext(path)[0] + ".png"
    fig.savefig(out, dpi=130)
    print(f"gambar -> {out}")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--run", default=".", help="folder run berisi output (bawaan: folder ini)")
    p.add_argument("--ke", default="spinup_ringkas.csv")
    p.add_argument("--gambar", metavar="CSV", help="buat PNG dari CSV hasil mode 1")
    a = p.parse_args()
    if a.gambar:
        gambar(a.gambar)
    else:
        ringkas(a.run, a.ke)


if __name__ == "__main__":
    main()
