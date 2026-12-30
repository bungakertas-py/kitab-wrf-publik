#!/usr/bin/env python3
"""Unduh ubin DEM FABDEM V1-2 (30 m, tajuk hutan & bangunan sudah dihapus) untuk satu kotak wilayah.

Pemakaian (hasil ke folder tiles/ di samping skrip ini):
  python3 unduh_dem.py geo_em.d03.nc                 # kotak = batas domain geo_em + margin
  python3 unduh_dem.py --bbox -3.5 -0.5 113 114.8    # kotak manual: S N W E (derajat)
Opsi:  --margin 0.2   tambahan tepi (derajat, bawaan 0.2)
       --cek          hanya tampilkan ubin & ukuran zip, tanpa mengunduh
       --simpan-zip   jangan hapus zip blok 10x10 derajat setelah diekstrak
Sumber: Univ. Bristol (data.bris.ac.uk), lisensi CC BY-NC-SA 4.0 (NON-komersial).
FABDEM hanya dibagi per blok 10x10 derajat (~1 GB/zip); yang diekstrak hanya ubin 1x1 derajat yang perlu.
Unduhan terputus dilanjutkan (wget -c) saat perintah diulang; ubin yang sudah ada dilewati.
"""
import argparse, math, os, subprocess, sys, urllib.request, zipfile

URL = "https://data.bris.ac.uk/datasets/s5hqmjcdj8yo2ibzi9b4ew3sn"
VER = "FABDEM_V1-2"


def lat_s(v): return f"{'N' if v >= 0 else 'S'}{abs(v):02d}"
def lon_s(v): return f"{'E' if v >= 0 else 'W'}{abs(v):03d}"


def ubin(s, n, w, e):
    """Ubin 1x1 derajat (nama = pojok barat daya) yang menutupi kotak, dikelompokkan per zip blok 10x10."""
    blok = {}
    for la in range(math.floor(s), math.floor(n) + 1):
        for lo in range(math.floor(w), math.floor(e) + 1):
            la0, lo0 = la // 10 * 10, lo // 10 * 10
            z = f"{lat_s(la0)}{lon_s(lo0)}-{lat_s(la0 + 10)}{lon_s(lo0 + 10)}_{VER}.zip"
            blok.setdefault(z, []).append(f"{lat_s(la)}{lon_s(lo)}_{VER}.tif")
    return blok


# cek mandiri penamaan (contoh nyata dari isi zip FABDEM)
assert ubin(-0.5, -0.5, 113.2, 113.2) == {f"S10E110-N00E120_{VER}.zip": [f"S01E113_{VER}.tif"]}
assert list(ubin(2.0, 2.0, 109.5, 109.5)) == [f"N00E100-N10E110_{VER}.zip"]


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("geo_em", nargs="?", help="file geo_em.d0X.nc (batas domain diambil dari XLAT_M/XLONG_M)")
    p.add_argument("--bbox", nargs=4, type=float, metavar=("S", "N", "W", "E"))
    p.add_argument("--margin", type=float, default=0.2)
    p.add_argument("--cek", action="store_true")
    p.add_argument("--simpan-zip", action="store_true")
    a = p.parse_args()

    if a.bbox:
        s, n, w, e = a.bbox
    elif a.geo_em:
        from netCDF4 import Dataset
        with Dataset(a.geo_em) as nc:
            la, lo = nc["XLAT_M"][0], nc["XLONG_M"][0]
            s, n, w, e = float(la.min()), float(la.max()), float(lo.min()), float(lo.max())
    else:
        p.error("beri file geo_em atau --bbox S N W E")
    s, n, w, e = s - a.margin, n + a.margin, w - a.margin, e + a.margin
    print(f"Kotak (+margin {a.margin}): S {s:.2f}  N {n:.2f}  W {w:.2f}  E {e:.2f}")

    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tiles")
    os.makedirs(out, exist_ok=True)
    for z, tifs in ubin(s, n, w, e).items():
        perlu = [t for t in tifs if not os.path.exists(os.path.join(out, t))]
        print(f"\n{z}: {len(tifs)} ubin ({len(tifs) - len(perlu)} sudah ada)")
        if not perlu:
            continue
        if a.cek:
            with urllib.request.urlopen(urllib.request.Request(f"{URL}/{z}", method="HEAD")) as r:
                print(f"  ukuran zip: {int(r.headers['Content-Length']) / 1e9:.2f} GB ; perlu: {' '.join(perlu)}")
            continue
        zp = os.path.join(out, z)
        if subprocess.call(["wget", "-c", "-q", "--show-progress", "-O", zp, f"{URL}/{z}"]) != 0:
            sys.exit(f"  GAGAL mengunduh {z} -- ulangi perintah untuk melanjutkan")
        with zipfile.ZipFile(zp) as zf:
            ada = set(zf.namelist())
            for t in perlu:
                if t in ada:
                    zf.extract(t, out); print(f"  diekstrak: {t}")
                else:
                    print(f"  tidak ada di zip (laut penuh): {t}")
        if not a.simpan_zip:
            os.remove(zp)
    print("\n(--cek: belum ada yang diunduh; jalankan lagi tanpa --cek)" if a.cek else f"\nSelesai. Ubin di {out}")


if __name__ == "__main__":
    main()
