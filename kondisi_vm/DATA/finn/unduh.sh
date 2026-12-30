#!/bin/bash
# FINN v2.9.1 NRT (emisi kebakaran HARIAN, speciasi MOZART) -> folder ini, utk fire_emis WRF-Chem. ±9 MB/hari.
# Tersedia ±1 Mei 2026 s/d beberapa hari lalu (tahun lama: arsip GDEX d312009, manual).
# Isian: TANGGAL YYYYMMDD, jarak 24. Rentang = setiap hari yang dilalui run = jumlah fire_filename di fire.inp.
#   Contoh Kalimantan (run 17 Sep 00Z - 21 Sep 00Z): bash unduh.sh --mulai 20260917 --sampai 20260921  (5 file)
# Setelah unduh: gunzip -k *.gz  (fire_emis butuh .txt).
# SEKALI: 4 file vegetasi *_from_img.nc (tempfor/tropfor/shrub/grass) wajib di folder ini -> baca README.txt (form ACOM).
# Tanpa argumen: ditanya interaktif (+penjelasan). Atau langsung: bash unduh.sh --mulai YYYYMMDD [--sampai YYYYMMDD] [--cek]
H="$(cd "$(dirname "$0")" && pwd)"
exec bash "$H/../unduh_data_wrf.sh" finn --ke "$H" "$@"
