#!/usr/bin/env python3
"""
buat_ldasin.py -- forcing per jam WRF-Hydro OFFLINE (FORC_TYP = 1) dari ERA5 + IMERG, di grid geo_em mana pun.

Masukan : folder potongan ERA5 (unduh_era5.py) dan IMERG (unduh_imerg.py), file geo_em domain Hydro.
Keluaran: <ke>/YYYYMMDDHH.LDASIN_DOMAIN<n>, satu file per jam (UTC), variabel (Time, south_north, west_east):
  T2D [K], Q2D [kg/kg], U2D V2D [m/s], PSFC [Pa]      <- ERA5 analisis SAAT jam HH
  SWDOWN LWDOWN [W/m2]                              <- ERA5 akumulasi 1 jam yang BERAKHIR di HH / 3600
  RAINRATE [mm/s]                                   <- rata-rata IMERG 2 x 30 menit (HH-1:00..HH:00) / 3600
                                                       (--hujan era5: lsp + cp ERA5 jam yang berakhir di HH)
Aturan waktu dari source v5.3.0 (module_lsm_forcing.F, FORC_TYP 1): langkah model HH-1 -> HH membaca file HH.
Interpolasi bilinear dari grid lintang-bujur ERA5 (0.25) / IMERG (0.1) ke XLAT_M/XLONG_M geo_em.
File jam awal (--mulai) ikut ditulis walau langkah pertama membaca jam berikutnya.

Pakai (python dengan netCDF4, mis. ~/miniforge3/envs/wrfh_gis_env/bin/python):
  python buat_ldasin.py --geo ~/Build_WRF/WRF-Hydro-5.3.0-offline/run/DOMAIN/geo_em.d02.nc \\
      --era5 ~/DATA/era5/kotak_105.5_108_-7.75_-5.25 --imerg ~/DATA/imerg/kotak_105.65_107.95_-7.55_-5.25 \\
      --mulai 2025010100 --sampai 2026012400 --ke ~/Build_WRF/WRF-Hydro-5.3.0-offline/run/FORCING
  tambahkan --cek untuk memeriksa kelengkapan masukan saja (tanpa menulis).
Opsi: --hujan imerg|era5 (bawaan imerg), --domain 1 (= IGRID hydro.namelist), --paralel 8
"""
import argparse
import glob
import os
import sys
import time
from datetime import datetime, timedelta, timezone
from multiprocessing import get_context

import netCDF4 as nc
import numpy as np

AN = {"T2D": "128_167_2t", "TD": "128_168_2d", "PSFC": "128_134_sp", "U2D": "128_165_10u", "V2D": "128_166_10v"}
ACC = {"SWDOWN": "128_169_ssrd", "LWDOWN": "128_175_strd", "LSP": "128_142_lsp", "CP": "128_143_cp"}
SATUAN = {"T2D": "K", "Q2D": "kg kg-1", "U2D": "m s-1", "V2D": "m s-1", "PSFC": "Pa",
          "SWDOWN": "W m-2", "LWDOWN": "W m-2", "RAINRATE": "mm s-1"}
G = {}  # data bersama untuk proses anak (fork)


# ------------------------------------------------------------------ interpolasi bilinear
def indeks_1d(src, t):
    """Indeks kiri & bobot kanan untuk titik t pada sumbu reguler src (naik atau turun)."""
    naik = src[1] > src[0]
    s = src if naik else src[::-1]
    k = np.clip(np.searchsorted(s, t) - 1, 0, len(s) - 2)
    w = (t - s[k]) / (s[k + 1] - s[k])
    if np.any(w < -1e-6) or np.any(w > 1 + 1e-6):
        sys.exit(f"!! titik domain di luar grid sumber ({t.min():.2f}..{t.max():.2f} vs {s[0]:.2f}..{s[-1]:.2f}); "
                 "unduh ulang dengan kotak lebih besar")
    return (k, w) if naik else (len(s) - 2 - k, 1 - w)


def bobot(src_lat, src_lon, tlat, tlon):
    j, wy = indeks_1d(np.asarray(src_lat, "f8"), tlat)
    i, wx = indeks_1d(np.asarray(src_lon, "f8"), tlon)
    return j, i, wy, wx


def interp(f, b):
    j, i, wy, wx = b
    return ((1 - wy) * (1 - wx) * f[..., j, i] + (1 - wy) * wx * f[..., j, i + 1]
            + wy * (1 - wx) * f[..., j + 1, i] + wy * wx * f[..., j + 1, i + 1])


def uji_bilinear():
    """Medan linear harus direproduksi persis, termasuk sumbu lintang menurun (seperti ERA5)."""
    la, lo = np.arange(-5.0, -8.01, -0.25), np.arange(105.5, 108.01, 0.25)
    f = 2.0 * la[:, None] + 3.0 * lo[None, :]
    tla, tlo = np.array([[-6.13, -7.0]]), np.array([[106.81, 107.4]])
    assert np.allclose(interp(f, bobot(la, lo, tla, tlo)), 2.0 * tla + 3.0 * tlo), "uji bilinear gagal"


# ------------------------------------------------------------------ baca masukan
def jam_utc(nilai, satuan):
    t = nc.num2date(nilai, satuan, only_use_cftime_datetimes=False, only_use_python_datetimes=True)
    return [x.replace(tzinfo=timezone.utc) for x in np.atleast_1d(t)]


def baca_era5_an(folder, kode):
    data, waktu, lat, lon = [], [], None, None
    for f in sorted(glob.glob(os.path.join(folder, f"e5.oper.an.sfc.{kode}.*.nc"))):
        with nc.Dataset(f) as d:
            v = [x for x in d.variables.values() if x.ndim == 3][0]
            data.append(np.asarray(v[:], "f4"))
            waktu += jam_utc(d["time"][:], d["time"].units)
            lat, lon = d["latitude"][:], d["longitude"][:]
    if not data:
        sys.exit(f"!! tidak ada file ERA5 {kode} di {folder}")
    return np.concatenate(data), {t: k for k, t in enumerate(waktu)}, lat, lon


def baca_era5_acc(folder, kode):
    """Akumulasi per jam: waktu sah = forecast_initial_time + forecast_hour (akhir jam akumulasi)."""
    data, waktu, lat, lon = [], [], None, None
    for f in sorted(glob.glob(os.path.join(folder, f"e5.oper.fc.sfc.accumu.{kode}.*.nc"))):
        with nc.Dataset(f) as d:
            v = [x for x in d.variables.values() if x.ndim == 4][0]
            arr = np.asarray(v[:], "f4")
            init = jam_utc(d["forecast_initial_time"][:], d["forecast_initial_time"].units)
            fh = [int(h) for h in d["forecast_hour"][:]]
            data.append(arr.reshape(-1, arr.shape[2], arr.shape[3]))
            waktu += [t0 + timedelta(hours=h) for t0 in init for h in fh]
            lat, lon = d["latitude"][:], d["longitude"][:]
    if not data:
        sys.exit(f"!! tidak ada file ERA5 {kode} di {folder}")
    return np.concatenate(data), {t: k for k, t in enumerate(waktu)}, lat, lon


def baca_imerg(folder, h0, h1):
    data, waktu, lat, lon = [], [], None, None
    hari = (h0 - timedelta(hours=1)).date()
    while hari <= h1.date():
        f = os.path.join(folder, f"imerg_{hari:%Y%m%d}.nc")
        if not os.path.exists(f):
            sys.exit(f"!! IMERG tidak ada: {f}")
        with nc.Dataset(f) as d:
            data.append(np.ma.filled(d["precipitation"][:].astype("f4"), np.nan))
            waktu += jam_utc(d["time"][:], d["time"].units)
            lat, lon = d["lat"][:], d["lon"][:]
        hari += timedelta(days=1)
    return np.concatenate(data), {t: k for k, t in enumerate(waktu)}, lat, lon


# ------------------------------------------------------------------ tulis per jam
def tulis(t):
    a = {}
    # shortcut: tanpa koreksi ketinggian (lapse rate) dari topografi ERA5 ±28 km ke 1 km; suhu & tekanan di puncak
    # gunung (Gede-Pangrango) terlalu hangat/tinggi. Tambahkan koreksi (orografi ERA5 128_129_z) bila ET pegunungan penting.
    for nm in ("T2D", "U2D", "V2D", "PSFC", "TD"):
        arr, idx = G["an"][nm]
        a[nm] = interp(arr[idx[t]], G["b_era"])
    tdc = a.pop("TD") - 273.15
    e = 6.112 * np.exp(17.67 * tdc / (tdc + 243.5))                   # tekanan uap dari titik embun (hPa)
    a["Q2D"] = 0.622 * e / (a["PSFC"] / 100.0 - 0.378 * e)           # kelembapan spesifik (kg/kg)
    for nm in ("SWDOWN", "LWDOWN"):
        arr, idx = G["acc"][nm]
        a[nm] = np.maximum(interp(arr[idx[t]], G["b_era"]) / 3600.0, 0.0)
    if G["hujan"] == "imerg":
        arr, idx = G["imerg"]
        p = 0.5 * (arr[idx[t - timedelta(minutes=60)]] + arr[idx[t - timedelta(minutes=30)]])  # mm/jam
        kosong = int(np.isnan(p).sum())
        a["RAINRATE"] = np.maximum(interp(np.nan_to_num(p), G["b_imerg"]), 0.0) / 3600.0
    else:
        kosong = 0
        (lsp, il), (cp, ic) = G["acc"]["LSP"], G["acc"]["CP"]
        a["RAINRATE"] = np.maximum(interp(lsp[il[t]] + cp[ic[t]], G["b_era"]), 0.0) * 1000.0 / 3600.0  # m/jam -> mm/s
    ny, nx = G["shape"]
    keluar = os.path.join(G["ke"], f"{t:%Y%m%d%H}.LDASIN_DOMAIN{G['domain']}")
    with nc.Dataset(keluar + ".part", "w", format="NETCDF4") as o:
        o.createDimension("Time", 1)
        o.createDimension("south_north", ny)
        o.createDimension("west_east", nx)
        for nm in SATUAN:
            v = o.createVariable(nm, "f4", ("Time", "south_north", "west_east"), zlib=True, complevel=1)
            v[0] = a[nm].astype("f4")
            v.units = SATUAN[nm]
        o.TITLE = "OUTPUT FROM buat_ldasin.py (ERA5 + " + ("IMERG" if G["hujan"] == "imerg" else "ERA5 lsp+cp") + ")"
        o.valid_time = f"{t:%Y-%m-%d_%H:%M:%S}"
    os.replace(keluar + ".part", keluar)
    return kosong


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--geo", required=True)
    p.add_argument("--era5", required=True)
    p.add_argument("--imerg")
    p.add_argument("--mulai", required=True, help="YYYYMMDDHH (UTC)")
    p.add_argument("--sampai", required=True, help="YYYYMMDDHH (UTC)")
    p.add_argument("--ke", required=True)
    p.add_argument("--hujan", choices=["imerg", "era5"], default="imerg")
    p.add_argument("--domain", type=int, default=1)
    p.add_argument("--paralel", type=int, default=8)
    p.add_argument("--cek", action="store_true")
    a = p.parse_args()
    uji_bilinear()
    try:
        h0, h1 = [datetime.strptime(x, "%Y%m%d%H").replace(tzinfo=timezone.utc) for x in (a.mulai, a.sampai)]
    except ValueError:
        sys.exit("!! format waktu salah (YYYYMMDDHH)")
    if h1 < h0:
        sys.exit("!! --sampai lebih awal dari --mulai")
    if a.hujan == "imerg" and not a.imerg:
        sys.exit("!! --hujan imerg butuh --imerg FOLDER")
    jam = [h0 + timedelta(hours=k) for k in range(int((h1 - h0).total_seconds() // 3600) + 1)]
    era, imerg = os.path.expanduser(a.era5), os.path.expanduser(a.imerg or "")

    with nc.Dataset(os.path.expanduser(a.geo)) as d:
        tlat = np.asarray(d["XLAT_M"][0], "f8")
        tlon = np.asarray(d["XLONG_M"][0], "f8")
    G.update(shape=tlat.shape, ke=os.path.expanduser(a.ke), domain=a.domain, hujan=a.hujan, an={}, acc={})
    print(f"== LDASIN {h0:%Y-%m-%d %H} .. {h1:%Y-%m-%d %H} UTC ({len(jam)} jam) | grid {tlat.shape} | hujan {a.hujan}",
          flush=True)

    lat = lon = None
    for nm, kode in AN.items():
        arr, idx, lat, lon = baca_era5_an(era, kode)
        G["an"][nm] = (arr, idx)
    G["b_era"] = bobot(lat, lon, tlat, tlon % 360)
    for nm in (["SWDOWN", "LWDOWN"] + (["LSP", "CP"] if a.hujan == "era5" else [])):
        arr, idx, la2, lo2 = baca_era5_acc(era, ACC[nm])
        assert np.allclose(la2, lat) and np.allclose(lo2, lon), f"grid ERA5 {nm} beda dengan analisis"
        G["acc"][nm] = (arr, idx)
    if a.hujan == "imerg":
        arr, idx, la3, lo3 = baca_imerg(imerg, h0, h1)
        G["imerg"] = (arr, idx)
        G["b_imerg"] = bobot(la3, lo3, tlat, ((tlon + 180) % 360) - 180)

    # kelengkapan masukan untuk SEMUA jam sebelum menulis apa pun
    hilang = []
    for t in jam:
        hilang += [f"ERA5 {nm} {t:%Y-%m-%d %H}" for nm, (_, idx) in {**G["an"], **G["acc"]}.items() if t not in idx]
        if a.hujan == "imerg":
            hilang += [f"IMERG {x:%Y-%m-%d %H:%M}" for x in (t - timedelta(minutes=60), t - timedelta(minutes=30))
                       if x not in G["imerg"][1]]
    if hilang:
        print(f"!! {len(hilang)} masukan tidak ada, contoh: {hilang[:5]}")
        return 1
    print("  masukan lengkap untuk semua jam.", flush=True)
    if a.cek:
        print("(--cek: tidak ada yang ditulis)")
        return 0

    os.makedirs(G["ke"], exist_ok=True)
    t0, kosong = time.time(), 0
    with get_context("fork").Pool(max(1, a.paralel)) as pool:  # fork: proses anak mewarisi data G (Python 3.14 bawaannya forkserver)
        for n, k in enumerate(pool.imap(tulis, jam, chunksize=24), 1):
            kosong += k
            if n % 720 == 0 or n == len(jam):
                print(f"  [{n}/{len(jam)}] ditulis s.d. {jam[n - 1]:%Y-%m-%d %H} UTC  ({(time.time() - t0) / 60:.1f} mnt)",
                      flush=True)
    if kosong:
        print(f"  catatan: {kosong} sel IMERG kosong (NaN) diisi 0 hujan")
    print(f"SELESAI: {len(jam)} file di {G['ke']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
