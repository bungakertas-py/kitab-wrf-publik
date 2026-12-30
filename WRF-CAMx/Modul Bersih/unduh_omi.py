#!/usr/bin/env python3
"""Unduh kolom ozon OMI L3e harian (NASA, tanpa login) untuk O3MAP CAMx -> omi_<YYYYMMDD>.txt.
Berdasarkan modul CAMx Bersih Langkah 1.8 (Cara 2), dijadikan berkas + argumen.

Pakai (di ~/DATA/OMI; ~/CAMx/data/omi menunjuk ke sini):
  python3 unduh_omi.py --mulai 20260917 --sampai 20260921     # + 1 hari cadangan sebelum mulai (bawaan)
  python3 unduh_omi.py --mulai 20260917 --sampai 20260921 --cek   # hanya cek ketersediaan
Rentang = hari pertama s/d hari terakhir episode CAMx. Nama asli berubah stempel proses -> daftar folder lalu cocokkan.
"""
import argparse, datetime, os, re, urllib.request

BASE = "https://acd-ext.gsfc.nasa.gov/anonftp/toms/omi/data/Level3e/ozone"


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--mulai", required=True); p.add_argument("--sampai", required=True)
    p.add_argument("--buffer", type=int, default=1, help="hari cadangan sebelum mulai (bawaan 1)")
    p.add_argument("--ke", default=os.path.dirname(os.path.abspath(__file__)))
    p.add_argument("--cek", action="store_true")
    a = p.parse_args()
    d = datetime.datetime.strptime(a.mulai, "%Y%m%d") - datetime.timedelta(days=a.buffer)
    d1 = datetime.datetime.strptime(a.sampai, "%Y%m%d")
    os.makedirs(a.ke, exist_ok=True)
    indeks, hilang = {}, 0
    while d <= d1:
        ymd, yr, key = d.strftime("%Y%m%d"), d.strftime("%Y"), d.strftime("%Ym%m%d")
        out = os.path.join(a.ke, f"omi_{ymd}.txt")
        d += datetime.timedelta(days=1)
        if os.path.exists(out) and os.path.getsize(out) > 0:
            print(f"  [ada]    {ymd}"); continue
        if yr not in indeks:
            indeks[yr] = urllib.request.urlopen(f"{BASE}/Y{yr}/", timeout=60).read().decode("latin-1")
        hit = sorted(set(re.findall(rf"OMI-Aura_L3-OMTO3etoz_{key}_v[0-9]+-[0-9a-z]+\.txt", indeks[yr])))
        if not hit:
            print(f"  [TIDAK ADA] {ymd} di server"); hilang += 1; continue
        if a.cek:
            print(f"  [tersedia] {ymd}: {hit[-1]}"); continue
        urllib.request.urlretrieve(f"{BASE}/Y{yr}/{hit[-1]}", out)
        print(f"  [OK]     {ymd} <- {hit[-1]}")
    print(f"SELESAI ({'cek' if a.cek else 'unduh'}). Folder: {a.ke}" + (f" | {hilang} hari tidak ada" if hilang else ""))
    return 1 if hilang else 0


if __name__ == "__main__":
    raise SystemExit(main())
