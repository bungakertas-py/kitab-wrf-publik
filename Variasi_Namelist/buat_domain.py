#!/usr/bin/env python3
"""Buat pasangan namelist.wps + namelist.input untuk domain SIMETRIS rasio 3 (gaya Kalimantan), di mana pun.

Aturan (sama dengan desain Kalimantan yang disetujui 23 Des 2026):
  - Mercator, ref_lat/ref_lon = pusat; truelat1 = ref_lat; stand_lon = ref_lon
  - d02 tepat di TENGAH d01, margin sama di 4 sisi; parent_grid_ratio = 3; (e_we/e_sn d02 - 1) habis dibagi 3
  - proporsi d01 : d02 sama dengan Kalimantan -> margin d01 = 0,64 x (sel d02 terpendek / 3)
  - time_step = 5 x dx d01 (km) -> 45 s untuk 9 km, 15 s untuk 3 km (habis membagi 3600)
  - dx d01 <= 4 km -> cumulus dimatikan (grey zone) -> chem_conv_tr & conv_tr_wetscav ikut 0 (aturan cu_diag WRF-Chem)

Pemakaian (di folder ini; templat = _dasar/namelist.wps & _dasar/namelist.input = kondisi server):
  python3 buat_domain.py NAMA --pusat LAT LON --ukuran-d02 WE_KM SN_KM --dx2 KM
  python3 buat_domain.py NAMA --bbox S N W E --tepi DERAJAT --dx2 KM      # pusat & ukuran dari kotak wilayah + tepi
Hasil: folder NAMA/ berisi namelist.wps, namelist.input, CATATAN.txt (sudut, nilai OBSPROC/WRFDA, kotak WACCM, taksiran RAM)
Tanggal & semua opsi lain TIDAK diubah (ikut templat) -> ganti tanggal sendiri per kasus.
"""
import argparse, math, os, re, sys

R_E = 6370000.0
MARGIN_PROP = 0.64          # Kalimantan: margin 100 sel d01 / (468/3 = 156 sel)  -> 0,64
MB_PER_KOLOM = 0.28         # RAM real/wrf WRF-Chem MOZCART 45 level: ±105 GB / 373 ribu kolom (VM, Des 2026)


def mercator(lat0, lon0):
    c = math.cos(math.radians(lat0))
    y0 = math.log(math.tan(math.pi / 4 + math.radians(lat0) / 2))
    lon_at = lambda xm: lon0 + math.degrees(xm / (R_E * c))
    lat_at = lambda ym: math.degrees(2 * math.atan(math.exp(y0 + ym / (R_E * c))) - math.pi / 2)
    ym_of = lambda lat: (math.log(math.tan(math.pi / 4 + math.radians(lat) / 2)) - y0) * R_E * c
    return lon_at, lat_at, ym_of, c


def kelipatan3(x):
    return max(3, int(math.ceil(x / 3.0)) * 3)


def ganti(teks, kunci, nilai, wajib=True):
    # nilai yang memuat '!' mengganti komentar lama juga
    pola = rf'(?m)^(\s*{re.escape(kunci)}\s*=\s*)[^!\n]*?(\s*(!.*)?)$'
    baru, n = re.subn(pola, lambda m: f"{m.group(1)}{nilai}" + ("" if "!" in nilai else m.group(2)), teks, count=1)
    if wajib and n == 0:
        sys.exit(f"!! kunci '{kunci}' tidak ditemukan di templat")
    return baru


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("nama")
    p.add_argument("--pusat", nargs=2, type=float, metavar=("LAT", "LON"))
    p.add_argument("--ukuran-d02", nargs=2, type=float, metavar=("WE_KM", "SN_KM"))
    p.add_argument("--bbox", nargs=4, type=float, metavar=("S", "N", "W", "E"))
    p.add_argument("--tepi", type=float, default=0.5, help="tambahan tepi d02 di luar bbox (derajat), bawaan 0,5")
    p.add_argument("--dx2", type=float, required=True, help="resolusi d02 (km); d01 = 3 x dx2")
    p.add_argument("--dasar", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "_dasar"))
    a = p.parse_args()

    dx2 = a.dx2 * 1000.0
    dx1 = 3 * dx2
    if a.bbox:
        s, n, w, e = a.bbox
        s, n, w, e = s - a.tepi, n + a.tepi, w - a.tepi, e + a.tepi
        lat0, lon0 = round((s + n) / 2, 2), round((w + e) / 2, 2)
        _, _, ym_of, c = mercator(lat0, lon0)
        we_m = math.radians(e - w) * R_E * c
        sn_m = ym_of(n) - ym_of(s)
    elif a.pusat and a.ukuran_d02:
        lat0, lon0 = a.pusat
        we_m, sn_m = a.ukuran_d02[0] * 1000, a.ukuran_d02[1] * 1000
    else:
        p.error("beri --bbox S N W E, atau --pusat LAT LON bersama --ukuran-d02 WE_KM SN_KM")
    lon_at, lat_at, _, _ = mercator(lat0, lon0)

    n2x, n2y = kelipatan3(we_m / dx2), kelipatan3(sn_m / dx2)          # sel massa d02
    m = int(round(MARGIN_PROP * min(n2x, n2y) / 3))                       # margin d01 (sel), sama 4 sisi
    n1x, n1y = n2x // 3 + 2 * m, n2y // 3 + 2 * m
    assert n1x - m - n2x // 3 == m and n1y - m - n2y // 3 == m          # simetris
    dt = int(round(5 * dx1 / 1000))
    while 3600 % dt:
        dt -= 1
    cu_on = dx1 > 4000
    sudut = lambda nx, ny, dx: (lat_at(-ny * dx / 2), lat_at(ny * dx / 2), lon_at(-nx * dx / 2), lon_at(nx * dx / 2))
    S1, N1, W1, E1 = sudut(n1x, n1y, dx1)
    S2, N2, W2, E2 = sudut(n2x, n2y, dx2)

    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), a.nama)
    os.makedirs(out, exist_ok=True)
    kepala = (f"! ==========================================================================\n"
              f"!  VARIASI '{a.nama}' -- dibuat buat_domain.py (simetris, rasio 3, proporsi Kalimantan)\n"
              f"!  pusat {lat0:.2f}/{lon0:.2f} | d01 {dx1/1000:g} km {n1x+1}x{n1y+1}: {S1:.2f}..{N1:.2f}N, {W1:.2f}..{E1:.2f}E\n"
              f"!  d02 {dx2/1000:g} km {n2x+1}x{n2y+1}: {S2:.2f}..{N2:.2f}N, {W2:.2f}..{E2:.2f}E | margin {m} sel d01 tiap sisi\n"
              f"!  Opsi lain & tanggal = templat _dasar (kondisi server). Ganti tanggal per kasus.\n"
              f"! ==========================================================================\n")

    wps = open(os.path.join(a.dasar, "namelist.wps")).read()
    wps = wps[re.search(r"(?m)^\s*&", wps).start():]               # buang kepala templat (baris pertama yang DIAWALI &)                                            # buang kepala templat
    for k, v in [("max_dom", "2,"), ("e_we", f"{n1x+1}, {n2x+1},"), ("e_sn", f"{n1y+1}, {n2y+1},"),
                 ("i_parent_start", f"1,   {m+1},"), ("j_parent_start", f"1,   {m+1},"),
                 ("dx", f"{dx1:g},"), ("dy", f"{dx1:g},"), ("ref_lat", f"{lat0},"), ("ref_lon", f"{lon0},"),
                 ("truelat1", f"{lat0},"), ("stand_lon", f"{lon0},")]:
        wps = ganti(wps, k, v)
    open(os.path.join(out, "namelist.wps"), "w", newline="\n").write(kepala + wps)

    inp = open(os.path.join(a.dasar, "namelist.input")).read()
    inp = inp[re.search(r"(?m)^\s*&", inp).start():]               # buang kepala templat (baris pertama yang DIAWALI &)
    for k, v in [("max_dom", "2,"), ("e_we", f"{n1x+1},  {n2x+1},"), ("e_sn", f"{n1y+1},  {n2y+1},"),
                 ("i_parent_start", f"1,   {m+1},"), ("j_parent_start", f"1,   {m+1},"),
                 ("dx", f"{dx1:g}, {dx2:g},"), ("dy", f"{dx1:g}, {dx2:g},"),
                 ("time_step", f"{dt},"), ("radt", f"{int(dx1/1000)},    {int(dx1/1000)},"),
                 ("cu_physics", "3,     0,      ! Grell-Freitas (lazim WRF-Chem; cu_diag=1 otomatis)" if cu_on
                                else "0,     0,      ! dx d01 <= 4 km: tanpa cumulus (grey zone)"),
                 ("chem_conv_tr", "1,     0,      ! transport konvektif kimia d01 (butuh Grell)" if cu_on
                                  else "0,     0,      ! 0 karena tanpa cumulus Grell (aturan cu_diag)"),
                 ("conv_tr_wetscav", "1,     0," if cu_on else "0,     0,")]:
        inp = ganti(inp, k, v, wajib=k not in ("chem_conv_tr", "conv_tr_wetscav"))
    open(os.path.join(out, "namelist.input"), "w", newline="\n").write(kepala + inp)

    kolom = (n1x * n1y + n2x * n2y)
    with open(os.path.join(out, "CATATAN.txt"), "w", newline="\n") as f:
        f.write(kepala.replace("! ", "").replace("!", "") + "\n")
        f.write(f"namelist.wps / namelist.input : e_we {n1x+1},{n2x+1} | e_sn {n1y+1},{n2y+1} | i/j_parent_start {m+1}/{m+1}\n"
                f"                                dx {dx1:g},{dx2:g} m | time_step {dt} s | radt {int(dx1/1000)} | "
                f"cu_physics {'3 (Grell-Freitas)' if cu_on else '0 (grey zone)'},0 | chem_conv_tr {'1' if cu_on else '0'},0\n\n"
                f"namelist.obsproc (WRFDA)      : PHIC=MOAD_CEN_LAT={lat0} | XLONC=STANDARD_LON={lon0} | TRUELAT1={lat0}\n"
                f"                                NESTIX={n1y+1},{n2y+1} (e_sn) | NESTJX={n1x+1},{n2x+1} (e_we) | "
                f"DIS={dx1/1000:g},{dx2/1000:g} | NESTI=NESTJ=1,{m+1}\n"
                f"namelist.input WRFDA (var/run): e_we={n1x+1} e_sn={n1y+1} dx=dy={dx1:g} cu_physics={'3' if cu_on else '0'}\n\n"
                f"Kotak WACCM (d01 + 3 derajat) : python3 gabung_waccm.py --bbox {math.floor(S1-3)} {math.ceil(N1+3)} "
                f"{math.floor(W1-3)} {math.ceil(E1+3)}\n"
                f"Kolom grid                    : d01 {n1x*n1y/1e3:.0f} rb + d02 {n2x*n2y/1e3:.0f} rb = {kolom/1e3:.0f} rb\n"
                f"Taksiran RAM WRF-Chem         : ±{kolom*MB_PER_KOLOM/1e3:.0f} GB (patokan Kalimantan 0,28 MB/kolom; "
                f"WRF-ARW saja jauh lebih kecil)\n")
    print(f"{a.nama}: d01 {n1x+1}x{n1y+1} @{dx1/1000:g} km, d02 {n2x+1}x{n2y+1} @{dx2/1000:g} km, i/j {m+1}, "
          f"dt {dt}s, cu {'GF' if cu_on else 'off'}, ±{kolom*MB_PER_KOLOM/1e3:.0f} GB -> {out}")


if __name__ == "__main__":
    main()
