#!/usr/bin/env python3
"""
unduh_imerg.py -- hujan GPM IMERG per 30 menit (NASA GES DISC) dipotong ke kotak domain mana pun.

Hasil: 1 file per hari  <ke>/imerg_YYYYMMDD.nc  berisi precipitation(time=48, lat, lon) mm/jam (laju rata-rata
tiap 30 menit; time = AWAL tiap 30 menit, detik sejak 1970-01-01 UTC). Aman diulang: hari yang lengkap dilewati.

Sumber (--sumber):
  auto    (bawaan) opendap bila server gpm1 bisa dihubungi, selain itu cloud.
  opendap server gpm1 memotong kotak di server -> unduhan kecil. (IP Google Cloud DIBLOKIR, uji 29 Des 2026)
  cloud   Earthdata Cloud (AWS): unduh file global utuh (±7,5 MB/30 menit), potong lokal, file global
          LANGSUNG dihapus. Disk sementara ±360 MB per hari yang sedang diproses.
Produk (--produk):
  auto    (bawaan) per hari pakai FINAL bila sudah terbit (dikoreksi penakar hujan), selain itu LATE.
          Dicek lewat katalog CMR NASA (publik). 29 Des 2026: Final V07 s.d. 30 Sep 2025, Late s.d. akhir Des 2026.
  final / late   paksa satu produk untuk seluruh rentang.
Login: akun NASA Earthdata yang sudah meng-authorize "NASA GESDISC DATA ARCHIVE", disimpan di ~/.netrc:
  machine urs.earthdata.nasa.gov login USERNAME password PASSWORD      (lalu: chmod 600 ~/.netrc)

Pakai (python dengan netCDF4, mis. ~/miniforge3/envs/wrfh_gis_env/bin/python):
  python unduh_imerg.py --mulai 20250101 --sampai 20260124 --geo ~/Build_WRF/WPS-4.6.0/geo_em.d02.nc
  python unduh_imerg.py --mulai 20230901 --sampai 20230930 --kotak 108 119 -5 7 --produk late
  python unduh_imerg.py --mulai 20250101 --sampai 20260124 --geo geo_em.d02.nc --cek     # daftar saja
Opsi: --geo FILE | --kotak W E S N (salah satu wajib), --tepi 0.5, --ke FOLDER
      (bawaan ~/DATA/imerg/kotak_W_E_S_N), --paralel 4 (hari bersamaan), --sumber, --produk, --cek
"""
import argparse
import calendar
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from datetime import datetime, timedelta, timezone
from multiprocessing import Pool

import netCDF4 as nc
import numpy as np

SUMBER = {
    "opendap": "https://gpm1.gesdisc.eosdis.nasa.gov/opendap/GPM_L3",
    "cloud": "https://data.gesdisc.earthdata.nasa.gov/data/GPM_L3",
}
CMR = "https://cmr.earthdata.nasa.gov/search/granules.json"
PRODUK = {  # nama -> (koleksi GES DISC, short_name CMR, awalan nama file)
    "final": ("GPM_3IMERGHH.07", "GPM_3IMERGHH", "3B-HHR"),
    "late": ("GPM_3IMERGHHL.07", "GPM_3IMERGHHL", "3B-HHR-L"),
}
VERSI = "V07B"
DX = 0.1  # grid IMERG: lon -179.95..179.95 (3600), lat -89.95..89.95 (1800)


def kotak_dari_geo(path, tepi):
    with nc.Dataset(path) as d:
        la = d["XLAT_C" if "XLAT_C" in d.variables else ("XLAT_M" if "XLAT_M" in d.variables else "XLAT")][:]
        lo = d["XLONG_C" if "XLONG_C" in d.variables else ("XLONG_M" if "XLONG_M" in d.variables else "XLONG")][:]
    return float(lo.min()) - tepi, float(lo.max()) + tepi, float(la.min()) - tepi, float(la.max()) + tepi


def indeks_kotak(w, e, s, n):
    """Indeks sel IMERG (inklusif) yang pusatnya di dalam kotak; bujur -180..180."""
    w, e = [((v + 180) % 360) - 180 for v in (w, e)]
    # shortcut: kotak yang memotong bujur 180 (garis tanggal) tidak didukung; pecah jadi 2 kotak bila perlu
    if not (w < e and -90 <= s < n <= 90):
        sys.exit(f"!! kotak tidak sah / memotong bujur 180: W={w} E={e} S={s} N={n}")
    i0, i1 = int(np.floor((w + 180) / DX)), int(np.ceil((e + 180) / DX)) - 1
    j0, j1 = int(np.floor((s + 90) / DX)), int(np.ceil((n + 90) / DX)) - 1
    return max(i0, 0), min(i1, 3599), max(j0, 0), min(j1, 1799)


def teks_kotak(ij):
    i0, i1, j0, j1 = ij
    return f"{-180 + DX * (i0 + .5):.2f} {-180 + DX * (i1 + .5):.2f} {-90 + DX * (j0 + .5):.2f} {-90 + DX * (j1 + .5):.2f}"


def nama_file(produk, t):
    kol, _, awal = PRODUK[produk]
    e = t + timedelta(minutes=29, seconds=59)
    mnt = t.hour * 60 + t.minute
    f = f"{awal}.MS.MRG.3IMERG.{t:%Y%m%d}-S{t:%H%M%S}-E{e:%H%M%S}.{mnt:04d}.{VERSI}.HDF5"
    return f"{kol}/{t:%Y}/{t.timetuple().tm_yday:03d}/{f}"


def final_tersedia(hari):
    """Katalog CMR NASA (publik, tanpa login): apakah Final sudah terbit untuk hari ini (48 file)?"""
    t = f"{hari:%Y-%m-%d}"
    url = f"{CMR}?short_name={PRODUK['final'][1]}&version=07&temporal={t}T00:00:00Z,{t}T23:59:59Z&page_size=1"
    r = subprocess.run(["curl", "-sS", "-D", "-", "-o", "/dev/null", "--max-time", "60", "--retry", "3", url],
                       capture_output=True, text=True)
    m = re.search(r"(?im)^cmr-hits:\s*(\d+)", r.stdout)
    if not m:
        raise RuntimeError(f"katalog CMR tidak menjawab: {r.stderr.strip()[:150]}")
    return int(m.group(1)) >= 48


def pilih_sumber():
    r = subprocess.run(["curl", "-s", "-o", "/dev/null", "--max-time", "20", SUMBER["opendap"] + "/"])
    return "opendap" if r.returncode == 0 else "cloud"


def baca(f, sumber, ij):
    """-> hujan (lat,lon), lat, lon, waktu awal (detik). opendap = sudah dipotong; cloud = file global."""
    with open(f, "rb") as fb:
        if fb.read(4) != b"\x89HDF":
            raise RuntimeError("server mengirim halaman HTML, bukan data: cek ~/.netrc dan "
                               "authorize 'NASA GESDISC DATA ARCHIVE' di urs.earthdata.nasa.gov")
    i0, i1, j0, j1 = ij
    with nc.Dataset(f) as d:
        g = d if sumber == "opendap" else d.groups["Grid"]
        cut = (0, slice(None), slice(None)) if sumber == "opendap" else (0, slice(i0, i1 + 1), slice(j0, j1 + 1))
        p = np.ma.filled(g["precipitation"][cut], np.nan).T  # (lon,lat) -> (lat,lon)
        lat = g["lat"][:] if sumber == "opendap" else g["lat"][j0:j1 + 1]
        lon = g["lon"][:] if sumber == "opendap" else g["lon"][i0:i1 + 1]
        tv = g["time"]  # satuan dibaca dari file: HDF5 V07 = detik sejak 1980-01-06 (GPS), bukan 1970
        t = nc.num2date(tv[0], tv.units, only_use_cftime_datetimes=False, only_use_python_datetimes=True)
        return p, lat, lon, calendar.timegm(t.timetuple())


def hari_cocok(path, kotak):
    try:
        with nc.Dataset(path) as d:
            return getattr(d, "kotak", "") == kotak and d.dimensions["time"].size == 48
    except (OSError, KeyError):
        return False


def proses(tugas):
    hari, keluar, ij, produk_pilih, sumber = tugas
    kotak = teks_kotak(ij)
    if os.path.exists(keluar) and hari_cocok(keluar, kotak):
        return "ada", hari, "", 0.0
    t0, galat = time.time(), ""
    awal = datetime(hari.year, hari.month, hari.day, tzinfo=timezone.utc)
    jam = [awal + timedelta(minutes=30 * k) for k in range(48)]
    i0, i1, j0, j1 = ij
    cons = f".nc4?precipitation[0:0][{i0}:{i1}][{j0}:{j1}],lat[{j0}:{j1}],lon[{i0}:{i1}],time"
    for coba in range(1, 4):
        tmp = tempfile.mkdtemp(prefix="imerg_", dir=os.path.dirname(keluar))
        try:
            produk = produk_pilih if produk_pilih != "auto" else ("final" if final_tersedia(hari) else "late")
            jar = os.path.join(tmp, "cookies")
            perintah = ["curl", "-sS", "-f", "-n", "-L", "-c", jar, "-b", jar, "--retry", "3", "--max-time", "300", "-g"]
            for k, t in enumerate(jam):  # 48 unduhan dalam 1 proses curl (koneksi dipakai ulang)
                url = f"{SUMBER[sumber]}/{nama_file(produk, t)}" + (cons if sumber == "opendap" else "")
                perintah += ["-o", os.path.join(tmp, f"{k:02d}.h5"), url]
            r = subprocess.run(perintah, capture_output=True, text=True)
            if r.returncode:
                raise RuntimeError(f"curl {r.returncode}: {r.stderr.strip()[:200]}")
            hujan, waktu = [], []
            for k in range(48):
                f = os.path.join(tmp, f"{k:02d}.h5")
                p, lat, lon, w = baca(f, sumber, ij)
                os.remove(f)  # file global langsung dihapus setelah dipotong
                hujan.append(p)
                waktu.append(w)
            jam_detik = [int(t.timestamp()) for t in jam]
            assert waktu == jam_detik, f"waktu file tidak urut/beda: {waktu[:2]}... vs {jam_detik[:2]}..."
            part = keluar + ".part"
            with nc.Dataset(part, "w", format="NETCDF4") as o:
                o.createDimension("time", 48)
                o.createDimension("lat", lat.size)
                o.createDimension("lon", lon.size)
                o.createVariable("time", "i4", ("time",))[:] = jam_detik
                o["time"].units = "seconds since 1970-01-01 00:00:00 UTC"
                o["time"].long_name = "awal interval 30 menit"
                o.createVariable("lat", "f4", ("lat",))[:] = lat
                o.createVariable("lon", "f4", ("lon",))[:] = lon
                v = o.createVariable("precipitation", "f4", ("time", "lat", "lon"), zlib=True, complevel=4,
                                     fill_value=np.float32(-9999.9))
                v[:] = np.ma.masked_invalid(np.array(hujan, dtype="f4"))
                v.units = "mm/hr"
                v.long_name = f"IMERG {produk} {VERSI} precipitation (laju rata-rata 30 menit)"
                o.setncatts({"kotak": kotak, "produk": produk, "koleksi": PRODUK[produk][0], "sumber": sumber,
                             "dibuat": time.strftime("%Y-%m-%d %H:%M UTC", time.gmtime()), "oleh": "unduh_imerg.py"})
            os.replace(part, keluar)
            return "ok", hari, f"{produk} ({sumber})", time.time() - t0
        except Exception as ex:
            galat = f"{type(ex).__name__}: {ex}"
            if "halaman HTML" in galat or "error: 401" in galat or "error: 403" in galat:
                galat += "  -> LOGIN DITOLAK: cek ~/.netrc dan authorize 'NASA GESDISC DATA ARCHIVE'"
                break  # masalah login: mengulang tidak membantu
            time.sleep(20 * coba)
        finally:
            shutil.rmtree(tmp, ignore_errors=True)  # sisa file global / cookie selalu dibersihkan
    return "gagal", hari, galat, time.time() - t0


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--mulai", required=True, help="YYYYMMDD")
    p.add_argument("--sampai", help="YYYYMMDD (bawaan = --mulai)")
    p.add_argument("--geo")
    p.add_argument("--kotak", nargs=4, type=float, metavar=("W", "E", "S", "N"))
    p.add_argument("--tepi", type=float, default=0.5)
    p.add_argument("--produk", choices=["auto", "final", "late"], default="auto")
    p.add_argument("--sumber", choices=["auto", "opendap", "cloud"], default="auto")
    p.add_argument("--ke")
    p.add_argument("--paralel", type=int, default=4)
    p.add_argument("--cek", action="store_true")
    a = p.parse_args()
    try:
        h0 = datetime.strptime(a.mulai, "%Y%m%d").date()
        h1 = datetime.strptime(a.sampai or a.mulai, "%Y%m%d").date()
    except ValueError:
        sys.exit("!! format tanggal salah (YYYYMMDD)")
    if h1 < h0:
        sys.exit("!! --sampai lebih awal dari --mulai")
    if bool(a.geo) == bool(a.kotak):
        sys.exit("!! pakai salah satu: --geo FILE atau --kotak W E S N")
    ij = indeks_kotak(*(kotak_dari_geo(os.path.expanduser(a.geo), a.tepi) if a.geo else a.kotak))
    kotak = teks_kotak(ij)
    ke = os.path.expanduser(a.ke or "~/DATA/imerg/kotak_" + kotak.replace(" ", "_"))
    if ke.startswith("/mnt/"):
        sys.exit("!! tujuan di /mnt (Windows) lambat; pakai folder Linux, mis. ~/DATA/imerg")
    sumber = a.sumber if a.sumber != "auto" else pilih_sumber()
    hari = [h0 + timedelta(days=k) for k in range((h1 - h0).days + 1)]
    tugas = [(h, os.path.join(ke, f"imerg_{h:%Y%m%d}.nc"), ij, a.produk, sumber) for h in hari]
    print(f"== IMERG {h0}..{h1} ({len(hari)} hari x 48) | produk {a.produk} | sumber {sumber} | kotak pusat sel "
          f"W E S N = {kotak} ({ij[1] - ij[0] + 1}x{ij[3] - ij[2] + 1} sel) -> {ke}", flush=True)
    if a.cek:
        ada = sum(os.path.exists(t[1]) and hari_cocok(t[1], kotak) for t in tugas)
        if a.produk == "auto":  # cari hari terakhir Final secara biner (katalog CMR publik)
            lo, hi = -1, len(hari) - 1
            while lo < hi:
                mid = (lo + hi + 1) // 2
                lo, hi = (mid, hi) if final_tersedia(hari[mid]) else (lo, mid - 1)
            print(f"  Final: {'tidak ada' if lo < 0 else f'{hari[0]} .. {hari[lo]}'} | "
                  f"Late: {'tidak dipakai' if lo == len(hari) - 1 else f'{hari[lo + 1]} .. {hari[-1]}'}")
        print(f"(--cek: {ada} hari ada, {len(tugas) - ada} perlu diproses; tidak ada yang diunduh)")
        return 0
    if not os.path.exists(os.path.expanduser("~/.netrc")):
        sys.exit("!! ~/.netrc belum ada (login Earthdata). Lihat petunjuk di bagian atas script ini.")
    os.makedirs(ke, exist_ok=True)
    gagal = 0
    with Pool(max(1, a.paralel), maxtasksperchild=1) as pool:
        for n, (st, h, info, dt) in enumerate(pool.imap_unordered(proses, tugas), 1):
            gagal += st == "gagal"
            print(f"[{n}/{len(tugas)}] {st:5s} {h}  {info}  {dt / 60:.1f} mnt", flush=True)
    print("SELESAI: semua hari lengkap." if not gagal else
          f"ADA {gagal} HARI GAGAL: jalankan perintah yang sama lagi (yang lengkap dilewati).")
    return 1 if gagal else 0


if __name__ == "__main__":
    sys.exit(main())
