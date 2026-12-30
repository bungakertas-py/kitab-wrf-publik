#!/usr/bin/env python3
"""Gabung file WACCM harian (unduhan langsung, global ±8,6 GB/hari) jadi SATU file kecil berpotongan kotak domain,
siap dibaca mozbc (fn_moz). Pengganti form WACCM untuk periode yang masih ada di arsip langsung ACOM.

Kenapa digabung: mozbc pindah ke file berikutnya dengan menaikkan ANGKA TERAKHIR di nama file (next_flnm),
sedangkan nama file harian berakhiran ...-00000.nc -> tidak bisa berpindah tanggal. Satu file = aman.

Pemakaian (di folder ~/DATA/WACCM, setelah bash unduh.sh):
  python3 gabung_waccm.py                                      # INTERAKTIF: tanya kotak (saran dari geo_em.d01 bila ada) & hapus
  python3 gabung_waccm.py --bbox -17 20 96 132                 # S N W E (derajat), semua file harian di folder ini
  python3 gabung_waccm.py --geo ~/Build_WRF/WPS-4.6.0/geo_em.d01.nc   # kotak = d01 + margin 3 derajat
  python3 gabung_waccm.py --cek waccm_20260916_20260922.nc     # hanya cek nama spesies spc_map mozbc.inp ada di file
Opsi: --mulai YYYYMMDD --sampai YYYYMMDD (pilih hari) ; --margin 3 ; --hapus (hapus file harian setelah sukses)
Hasil: waccm_<mulai>_<sampai>.nc -> isi fn_moz di mozbc.inp dengan nama itu.
"""
import argparse, glob, math, os, re, sys
import numpy as np
from netCDF4 import Dataset, date2num, num2date

INP = os.path.expanduser("~/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/mozbc/mozbc.inp")


def cek_spesies(nc, inp=INP):
    """Cocokkan nama spesies WACCM di spc_map mozbc.inp dengan isi file. def_missing_var=.true. membuat mozbc
    DIAM-DIAM mengisi nol untuk nama yang tak ada -> cek dulu di sini. Return jumlah yang hilang."""
    if not os.path.exists(inp):
        print(f"  (cek spesies dilewati: {inp} tidak ada)"); return 0
    t = open(inp).read()
    suf = (re.search(r"moz_var_suffix\s*=\s*'([^']*)'", t) or [None, ""])[1]
    blok = t[t.index("spc_map"):].split("\n/")[0]
    perlu = sorted({term.split("*")[-1].strip() + suf
                    for e in re.findall(r"'([^']*->[^']*)'", blok)
                    for term in e.split("->")[1].split(";")[0].split("+")})
    with Dataset(nc) as ds:
        hilang = [n for n in perlu if n not in ds.variables]
    print(f"Cek spc_map ({inp}): {len(perlu) - len(hilang)}/{len(perlu)} spesies WACCM ada di file")
    if hilang:
        print("  TIDAK ADA (mozbc akan mengisi NOL): " + " ".join(hilang))
    return len(hilang)


POLA = re.compile(r"\.cam\.h3\.(\d{4})-(\d{2})-(\d{2})-00000\.nc$")


def indeks(arr, a, b):
    i = np.where((arr >= a) & (arr <= b))[0]
    if i.size == 0:
        sys.exit(f"!! kotak {a}..{b} tidak memotong koordinat {arr.min()}..{arr.max()}")
    return slice(int(i[0]), int(i[-1]) + 1)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--bbox", nargs=4, type=float, metavar=("S", "N", "W", "E"))
    p.add_argument("--geo", help="geo_em.d01.nc: kotak = batas d01 + margin")
    p.add_argument("--margin", type=float, default=3.0)
    p.add_argument("--mulai"); p.add_argument("--sampai")
    p.add_argument("--hapus", action="store_true")
    p.add_argument("--folder", default=os.path.dirname(os.path.abspath(__file__)))
    p.add_argument("--cek", metavar="FILE", help="hanya cek spesies spc_map mozbc.inp di file gabungan yang sudah ada")
    a = p.parse_args()
    if a.cek:
        sys.exit(1 if cek_spesies(a.cek) else 0)

    def batas_geo(f):                              # batas asli d01 (derajat) dari geo_em
        with Dataset(f) as g:
            la, lo = g["XLAT_M"][0], g["XLONG_M"][0]
            return float(la.min()), float(la.max()), float(lo.min()), float(lo.max())

    geo = a.geo or os.path.expanduser("~/Build_WRF/WPS-4.6.0/geo_em.d01.nc")
    if a.geo and not os.path.exists(a.geo):
        sys.exit(f"!! --geo {a.geo} tidak ada (jalankan geogrid dulu, atau pakai --bbox)")
    d01 = batas_geo(geo) if os.path.exists(geo) else None
    saran = None if d01 is None else (math.floor(d01[0] - a.margin), math.ceil(d01[1] + a.margin),   # bulatkan KE LUAR
                                      math.floor(d01[2] - a.margin), math.ceil(d01[3] + a.margin))
    if a.bbox:
        s, n, w, e = a.bbox
    elif a.geo:
        s, n, w, e = saran
    else:                                          # mode interaktif
        print("Kotak potong WACCM dalam DERAJAT lintang/bujur (bukan jumlah grid e_we/e_sn):\n"
              "  - HARUS menutupi SELURUH d01. Lebih besar boleh & dianjurkan; lebih kecil = mozbc gagal di tepi.\n"
              "  - Beri margin ±3 derajat tiap sisi: sel WACCM ±1 derajat, mozbc butuh titik di luar tepi domain.\n"
              "  - Terlalu besar hanya membuat file lebih besar (tidak salah).\n"
              "  - Sudut d01 ada di WRF Domain Wizard (corners) atau dari geo_em.d01.nc setelah geogrid.\n"
              "  Contoh Kalimantan simetris: d01 13.4S-16.3N, 99.6-128.4E -> -17 20 96 132")
        if d01:
            print(f"  d01 dari {geo}: S {d01[0]:.2f} N {d01[1]:.2f} W {d01[2]:.2f} E {d01[3]:.2f}"
                  f" -> saran +{a.margin:g} derajat: {' '.join(map(str, saran))}  (Enter = pakai saran)")
        isi = input(f"Kotak S N W E{' [' + ' '.join(map(str, saran)) + ']' if saran else ''}: ").split()
        if not isi and saran:
            s, n, w, e = saran
        elif len(isi) == 4:
            s, n, w, e = map(float, isi)
        else:
            sys.exit("!! isi 4 angka: S N W E")
        a.hapus = input("Hapus file harian (±8,6 GB/hari) setelah sukses? (y/n) [n]: ").strip().lower() == "y"
    if d01:                                        # pengaman: kotak wajib menutupi d01
        if not (s <= d01[0] and n >= d01[1] and w <= d01[2] and e >= d01[3]):
            sys.exit(f"!! kotak S {s} N {n} W {w} E {e} TIDAK menutupi d01 (S {d01[0]:.2f} N {d01[1]:.2f} "
                     f"W {d01[2]:.2f} E {d01[3]:.2f}). Perbesar kotak.")
        if min(d01[0] - s, n - d01[1], d01[2] - w, e - d01[3]) < 1.5:
            print("  PERINGATAN: margin < 1,5 derajat di salah satu sisi -- interpolasi mozbc di tepi bisa kurang titik")
    else:
        print("  (geo_em.d01.nc tidak ditemukan: pastikan sendiri kotak menutupi seluruh d01 + margin)")
    w, e = w % 360, e % 360                       # WACCM bujur 0..360
    if w > e:
        sys.exit("!! kotak memotong bujur 0 -- shortcut: belum didukung (tak relevan untuk Indonesia)")

    hari = sorted((("".join(POLA.search(f).groups()), f) for f in glob.glob(os.path.join(a.folder, "*.cam.h3.*-00000.nc"))
                   if POLA.search(f)))
    hari = [(d, f) for d, f in hari if (not a.mulai or d >= a.mulai) and (not a.sampai or d <= a.sampai)]
    if not hari:
        sys.exit(f"!! tidak ada file WACCM harian (*.cam.h3.YYYY-MM-DD-00000.nc) di {a.folder}")
    out = os.path.join(a.folder, f"waccm_{hari[0][0]}_{hari[-1][0]}.nc")
    print(f"Kotak S {s:.2f} N {n:.2f} W {w:.2f} E {e:.2f} | {len(hari)} file: {hari[0][0]}..{hari[-1][0]}")

    with Dataset(hari[0][1]) as src, Dataset(out + ".tmp", "w", format="NETCDF4_CLASSIC") as dst:
        sla, slo = indeks(src["lat"][:], s, n), indeks(src["lon"][:], w, e)
        cut = {"lat": sla, "lon": slo}
        for d in src.dimensions.values():
            size = None if d.isunlimited() or d.name == "time" else (
                len(range(*cut[d.name].indices(len(d)))) if d.name in cut else len(d))
            dst.createDimension(d.name, size)
        dst.setncatts({k: src.getncattr(k) for k in src.ncattrs()})
        for v in src.variables.values():
            fill = v.getncattr("_FillValue") if "_FillValue" in v.ncattrs() else None
            o = dst.createVariable(v.name, v.datatype, v.dimensions, fill_value=fill, zlib=True, complevel=1)
            o.setncatts({k: v.getncattr(k) for k in v.ncattrs() if k != "_FillValue"})
        t0 = 0
        for _, f in hari:
            with Dataset(f) as ds:
                ds.set_auto_maskandscale(False); ds.set_auto_chartostring(False)
                nt = len(ds.dimensions["time"])
                for v in ds.variables.values():
                    if "time" not in v.dimensions and t0 > 0:
                        continue                                   # statis: cukup dari file pertama
                    idx = tuple(cut.get(dn, slice(None)) for dn in v.dimensions)
                    data = v[idx]
                    if v.name in ("time", "time_bnds") and getattr(v, "units", None) != getattr(dst[v.name], "units", None):
                        cal = getattr(v, "calendar", "standard")    # tiap file harian bisa beda 'days since ...'
                        data = date2num(num2date(data, v.units, cal), dst[v.name].units, cal)
                    dv = dst[v.name]; dv.set_auto_maskandscale(False); dv.set_auto_chartostring(False)
                    if "time" in v.dimensions:
                        k = v.dimensions.index("time")
                        tidx = tuple(slice(t0, t0 + nt) if j == k else slice(None) for j in range(len(v.dimensions)))
                        dv[tidx] = data
                    else:
                        dv[...] = data
                t0 += nt
            print(f"  + {os.path.basename(f)} ({nt} waktu)")
        if "date" in dst.variables and "datesec" in dst.variables:   # yang dibaca mozbc
            kunci = dst["date"][:].astype(np.int64) * 100000 + dst["datesec"][:].astype(np.int64)
            if not np.all(np.diff(kunci) > 0):
                sys.exit("!! date/datesec tidak naik (duplikat/urutan salah):\n   "
                         + " ".join(f"{d}_{s}" for d, s in zip(dst["date"][:], dst["datesec"][:])))
        tt = dst["time"][:]
        assert np.all(np.diff(tt) > 0), "sumbu waktu tidak naik setelah konversi satuan -- cek file harian"
    os.replace(out + ".tmp", out)
    print(f"SELESAI: {out}  ({os.path.getsize(out) / 1e6:.0f} MB, {t0} waktu)")
    print(f"mozbc.inp -> fn_moz = '{os.path.basename(out)}'")
    cek_spesies(out)
    if a.hapus:
        for _, f in hari:
            os.remove(f)
        print(f"file harian dihapus ({len(hari)})")


if __name__ == "__main__":
    main()
