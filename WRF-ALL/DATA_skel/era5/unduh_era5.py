#!/usr/bin/env python3
"""
unduh_era5.py -- ERA5 per jam (GDEX d633000, TANPA login) dipotong ke kotak domain mana pun.

Server GDEX mendukung baca sebagian file (byte-range): variabel analisis (2t, 2d, sp, 10u, 10v) hanya
potongan kotak yang terbaca (±40 MB per bulan, bukan 1,1 GB). Variabel akumulasi (ssrd, strd, lsp, cp)
tersimpan global per jam di server, jadi tetap terbaca utuh (±350-600 MB per setengah bulan), tapi yang
disimpan ke disk hanya potongan kotak. Aman diulang: file yang sudah lengkap dilewati.
Tiap file diproses di proses anak dengan batas waktu (--batas). Kalau macet (baca byte-range bisa
menggantung tanpa batas), proses anak dibunuh lalu file diulang lewat jalur unduh utuh (curl).

Pakai (python dengan netCDF4, mis. ~/miniforge3/envs/wrfh_gis_env/bin/python):
  python unduh_era5.py --mulai 202501 --sampai 202601 --geo ~/Build_WRF/WPS-4.6.0/geo_em.d02.nc
  python unduh_era5.py --mulai 202309 --sampai 202309 --kotak 108 119 -5 7 --var 2t,lsp,cp
  python unduh_era5.py --mulai 202501 --sampai 202601 --geo geo_em.d02.nc --cek      # daftar saja
Opsi:
  --geo FILE        kotak dari XLAT_M/XLONG_M file geo_em (atau wrfinput/wrfout) + --tepi derajat
  --kotak W E S N   kotak manual (derajat; bujur barat boleh negatif). Salah satu --geo/--kotak wajib.
  --tepi 0.5        tambahan di tiap sisi kotak --geo (bawaan 0.5 derajat = 2 sel ERA5)
  --var LIST        nama pendek dipisah koma (bawaan 7 forcing WRF-Hydro): 2t,2d,sp,10u,10v,ssrd,strd
                    tersedia: lihat KATALOG di bawah; atau kode mentah GDEX 'an:128_167_2t' / 'acc:128_169_ssrd'
  --ke FOLDER       tujuan (bawaan ~/DATA/era5/kotak_W_E_S_N, jadi kotak berbeda tak pernah tercampur)
  --paralel 4       jumlah file yang diproses bersamaan
  --batas 15        menit maksimal per percobaan per file (normal ±1-2 mnt); naikkan bila jaringan lambat
  --cek             tampilkan daftar file + status, tanpa mengunduh
Keluaran: nama file sama dengan sumber GDEX (mudah dilacak), atribut global 'kotak' dan 'sumber'.
Waktu: an = 'time' (jam sejak 1900-01-01, UTC). acc = 'forecast_initial_time' (06/18 UTC) x 'forecast_hour'
(1..12); nilai = akumulasi 1 jam yang BERAKHIR pada init + forecast_hour (satuan J m-2 atau m).
"""
import argparse
import calendar
import os
import signal
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed

import netCDF4 as nc
import numpy as np

GDEX = "https://data.gdex.ucar.edu/d633000"
KATALOG = {  # nama pendek -> (kelompok, kode GDEX)
    "2t": ("an", "128_167_2t"),      # suhu 2 m (K)
    "2d": ("an", "128_168_2d"),      # titik embun 2 m (K)
    "sp": ("an", "128_134_sp"),      # tekanan permukaan (Pa)
    "10u": ("an", "128_165_10u"),    # angin 10 m (m/s)
    "10v": ("an", "128_166_10v"),
    "ssrd": ("acc", "128_169_ssrd"),  # radiasi matahari turun (J m-2 per jam)
    "strd": ("acc", "128_175_strd"),  # radiasi gelombang panjang turun (J m-2 per jam)
    "lsp": ("acc", "128_142_lsp"),    # hujan skala besar (m per jam); tp tidak ada di GDEX -> lsp + cp
    "cp": ("acc", "128_143_cp"),      # hujan konvektif (m per jam)
}
BAWAAN = "2t,2d,sp,10u,10v,ssrd,strd"


def bulan_berikut(y, m):
    return (y + 1, 1) if m == 12 else (y, m + 1)


def daftar_bulan(a, b):
    y, m = int(a[:4]), int(a[4:6])
    while y * 100 + m <= int(b):
        yield y, m
        y, m = bulan_berikut(y, m)


def daftar_file(kode, kelompok, mulai, sampai):
    """Path relatif GDEX yang menutup bulan mulai..sampai (UTC)."""
    bln = list(daftar_bulan(mulai, sampai))
    if kelompok == "an":
        return [f"e5.oper.an.sfc/{y}{m:02d}/e5.oper.an.sfc.{kode}.ll025sc."
                f"{y}{m:02d}0100_{y}{m:02d}{calendar.monthrange(y, m)[1]:02d}23.nc" for y, m in bln]
    # akumulasi: file setengah bulan 06 UTC tgl 1 -> 06 UTC tgl 16 -> 06 UTC tgl 1 bulan berikut.
    # Jam 00-06 UTC tgl 1 bulan pertama ada di file paruh kedua bulan SEBELUMNYA.
    y0, m0 = bln[0]
    sebelum = (y0 - 1, 12) if m0 == 1 else (y0, m0 - 1)
    hasil = []
    for y, m in [sebelum] + bln:
        if (y, m) != sebelum:
            hasil.append((f"{y}{m:02d}0106", f"{y}{m:02d}1606", y, m))
        ny, nm = bulan_berikut(y, m)
        hasil.append((f"{y}{m:02d}1606", f"{ny}{nm:02d}0106", y, m))
    return [f"e5.oper.fc.sfc.accumu/{y}{m:02d}/e5.oper.fc.sfc.accumu.{kode}.ll025sc.{a}_{b}.nc"
            for a, b, y, m in sorted(hasil)]


def kotak_dari_geo(path, tepi):
    with nc.Dataset(path) as d:
        la = d["XLAT_C" if "XLAT_C" in d.variables else ("XLAT_M" if "XLAT_M" in d.variables else "XLAT")][:]
        lo = d["XLONG_C" if "XLONG_C" in d.variables else ("XLONG_M" if "XLONG_M" in d.variables else "XLONG")][:]
    return float(lo.min()) - tepi, float(lo.max()) + tepi, float(la.min()) - tepi, float(la.max()) + tepi


def rapikan_kotak(w, e, s, n):
    """Bulatkan keluar ke grid 0.25 derajat, bujur ke 0..360 seperti ERA5."""
    w, e = np.floor(w * 4) / 4 % 360, np.ceil(e * 4) / 4 % 360
    s, n = np.floor(s * 4) / 4, np.ceil(n * 4) / 4
    # shortcut: kotak yang memotong bujur 0 (Greenwich) tidak didukung; pecah jadi 2 kotak bila perlu
    if not (w < e and -90 <= s < n <= 90):
        sys.exit(f"!! kotak tidak sah / memotong bujur 0: W={w} E={e} S={s} N={n}")
    return float(w), float(e), float(s), float(n)


def teks_kotak(k):
    return " ".join(f"{v:g}" for v in k)


def kotak_cocok(path, k):
    try:
        with nc.Dataset(path) as d:
            return getattr(d, "kotak", "") == teks_kotak(k)
    except OSError:
        return False


def tulis_potongan(src, part, k, url):
    w, e, s, n = k
    with nc.Dataset(src) as d, nc.Dataset(part, "w", format="NETCDF4") as o:
        data = [v for v in d.variables.values() if v.ndim >= 3]
        assert len(data) == 1, f"harus 1 variabel data 3D/4D, ada {[v.name for v in data]}"
        data = data[0]
        la, lo = d["latitude"][:], d["longitude"][:]
        j = np.where((la >= s - 1e-6) & (la <= n + 1e-6))[0]
        i = np.where((lo >= w - 1e-6) & (lo <= e + 1e-6))[0]
        assert j.size and i.size, "kotak di luar grid"
        cut = {"latitude": slice(j[0], j[-1] + 1), "longitude": slice(i[0], i[-1] + 1)}
        for nama in data.dimensions:
            ukuran = cut[nama].stop - cut[nama].start if nama in cut else len(d.dimensions[nama])
            o.createDimension(nama, None if d.dimensions[nama].isunlimited() else ukuran)
        for v in d.variables.values():  # koordinat & waktu (1-D) yang dimensinya ada di keluaran
            if v.ndim == 1 and v.dimensions[0] in o.dimensions:
                ov = o.createVariable(v.name, v.dtype, v.dimensions)
                ov.setncatts({a: v.getncattr(a) for a in v.ncattrs() if a != "_FillValue"})
                ov[:] = v[cut.get(v.dimensions[0], slice(None))]
        isi = getattr(data, "_FillValue", None)
        ov = o.createVariable(data.name, data.dtype, data.dimensions, zlib=True, complevel=4, fill_value=isi)
        ov.setncatts({a: data.getncattr(a) for a in data.ncattrs()
                      if a not in ("_FillValue", "quantization", "quantization_nsd")})
        ov[:] = data[tuple(cut.get(dm, slice(None)) for dm in data.dimensions)]
        o.setncatts({"kotak": teks_kotak(k), "sumber": url,
                     "dibuat": time.strftime("%Y-%m-%d %H:%M UTC", time.gmtime()), "oleh": "unduh_era5.py"})


def unduh_satu(rel, keluar, k, utuh):
    """Isi proses anak: satu file, satu percobaan. Gagal = exception (kode keluar bukan 0)."""
    url = f"{GDEX}/{rel}"
    part, glob = keluar + ".part", keluar + ".global"
    if not utuh:
        try:
            tulis_potongan(url + "#mode=bytes", part, k, url)  # baca sebagian lewat HTTP byte-range
        except OSError:                    # netCDF tanpa byte-range / baca putus -> unduh utuh, potong lokal
            utuh = True
    if utuh:
        # --speed-limit/--speed-time: putus kalau < 10 kB/s selama 2 menit (curl tidak ikut menggantung)
        subprocess.run(["curl", "-fsSL", "--retry", "5", "-C", "-", "--speed-limit", "10000",
                        "--speed-time", "120", "-o", glob, url], check=True)
        tulis_potongan(glob, part, k, url)
    os.replace(part, keluar)
    if os.path.exists(glob):
        os.remove(glob)


def proses(tugas, batas):
    """Jalan di thread: tiap percobaan = proses anak yang bisa dibunuh bila lewat batas menit."""
    rel, keluar, k = tugas
    t0, galat = time.time(), ""
    for coba in range(1, 4):
        cmd = [sys.executable, os.path.abspath(__file__), "--_satu", rel, keluar, teks_kotak(k)]
        anak = subprocess.Popen(cmd + (["--_utuh"] if coba > 1 else []), start_new_session=True)
        try:
            if anak.wait(timeout=batas * 60) == 0:
                return "ok", rel, time.time() - t0
            galat = f"kode keluar {anak.returncode} (lihat pesan di atas)"
        except subprocess.TimeoutExpired:
            os.killpg(anak.pid, signal.SIGKILL)  # sekelompok: curl anaknya ikut berhenti
            anak.wait()
            galat = f"macet > {batas:g} mnt, dibunuh"
        print(f"   ulang ({coba}/3) {os.path.basename(rel)}: {galat}", flush=True)
        if os.path.exists(keluar + ".part"):
            os.remove(keluar + ".part")
        time.sleep(30 * coba)
    return "gagal", f"{rel}  ({galat})", time.time() - t0


def main():
    if sys.argv[1:2] == ["--_satu"]:  # mode internal: dipanggil proses() untuk 1 file
        rel, keluar, kotak = sys.argv[2:5]
        unduh_satu(rel, keluar, tuple(float(v) for v in kotak.split()), "--_utuh" in sys.argv)
        return 0
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--mulai", required=True, help="YYYYMM")
    p.add_argument("--sampai", help="YYYYMM (bawaan = --mulai)")
    p.add_argument("--geo")
    p.add_argument("--kotak", nargs=4, type=float, metavar=("W", "E", "S", "N"))
    p.add_argument("--tepi", type=float, default=0.5)
    p.add_argument("--var", default=BAWAAN)
    p.add_argument("--ke")
    p.add_argument("--paralel", type=int, default=4)
    p.add_argument("--batas", type=float, default=15, help="menit per percobaan per file")
    p.add_argument("--cek", action="store_true")
    a = p.parse_args()
    sampai = a.sampai or a.mulai
    for t in (a.mulai, sampai):
        if not (len(t) == 6 and t.isdigit() and 1 <= int(t[4:]) <= 12):
            sys.exit(f"!! format bulan salah: {t} (YYYYMM)")
    if int(sampai) < int(a.mulai):
        sys.exit("!! --sampai lebih awal dari --mulai")
    if bool(a.geo) == bool(a.kotak):
        sys.exit("!! pakai salah satu: --geo FILE atau --kotak W E S N")
    k = rapikan_kotak(*(kotak_dari_geo(os.path.expanduser(a.geo), a.tepi) if a.geo else a.kotak))
    ke = os.path.expanduser(a.ke or "~/DATA/era5/kotak_" + "_".join(f"{v:g}" for v in k))
    if ke.startswith("/mnt/"):
        sys.exit("!! tujuan di /mnt (Windows) lambat; pakai folder Linux, mis. ~/DATA/era5")
    tugas = []
    for nama in [x.strip() for x in a.var.split(",") if x.strip()]:
        if nama in KATALOG:
            kel, kode = KATALOG[nama]
        elif ":" in nama and nama.split(":", 1)[0] in ("an", "acc"):
            kel, kode = nama.split(":", 1)
        else:
            sys.exit(f"!! variabel tak dikenal: {nama} (pilih {','.join(KATALOG)} atau an:/acc:kode_GDEX)")
        tugas += [(rel, os.path.join(ke, os.path.basename(rel)), k) for rel in daftar_file(kode, kel, a.mulai, sampai)]

    print(f"== ERA5 {a.mulai}..{sampai} | kotak W E S N = {teks_kotak(k)} (bujur 0..360) | {len(tugas)} file -> {ke}")
    if a.cek:
        ada = sum(os.path.exists(t[1]) and kotak_cocok(t[1], k) for t in tugas)
        for rel, out, _ in tugas:
            print(f"  {os.path.basename(rel):75s} {'ada' if os.path.exists(out) and kotak_cocok(out, k) else 'perlu'}")
        print(f"(--cek: {ada} ada, {len(tugas) - ada} perlu diproses; tidak ada yang diunduh)")
        return 0
    os.makedirs(ke, exist_ok=True)
    gagal, n, sisa = 0, 0, []
    for t in tugas:  # cek "ada" di thread utama: netCDF/HDF5 tidak aman dipakai banyak thread
        if os.path.exists(t[1]) and kotak_cocok(t[1], k):
            n += 1
            print(f"[{n}/{len(tugas)}] ada   {os.path.basename(t[0])}  0.0 mnt", flush=True)
        else:
            sisa.append(t)
    with ThreadPoolExecutor(max(1, a.paralel)) as ex:
        for f in as_completed([ex.submit(proses, t, a.batas) for t in sisa]):
            st, rel, dt = f.result()
            n += 1
            gagal += st == "gagal"
            print(f"[{n}/{len(tugas)}] {st:5s} {os.path.basename(rel)}  {dt / 60:.1f} mnt", flush=True)
    print("SELESAI: semua file lengkap." if not gagal else
          f"ADA {gagal} YANG GAGAL: jalankan perintah yang sama lagi (yang lengkap dilewati).")
    return 1 if gagal else 0


if __name__ == "__main__":
    sys.exit(main())
