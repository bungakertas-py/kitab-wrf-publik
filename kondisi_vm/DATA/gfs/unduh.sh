#!/bin/bash
# GFS 0.25 -> folder ini (met untuk WPS). Nama file gfs.0p25.<SIKLUS>.f<JAM>.grib2 = valid pada SIKLUS + JAM.
# Isian: waktu awal/akhir = SIKLUS (00/06/12/18Z) dari jam mulai s/d jam akhir run. Arsip GDEX hanya per 3 jam.
#   Run biasa, data 3 jam (interval_seconds 10800): jarak 6, jam 0-3   -> f000+f003  (BAWAAN)
#   Run biasa, data 6 jam (interval_seconds 21600): jarak 6, jam 0-0   -> f000
#   Mode prakiraan 1 siklus                       : akhir = awal, jam 0-96
#   Contoh Kalimantan 17-21 Sep 2026: bash unduh.sh --mulai 2026091700 --sampai 2026092100 --tiap 6 --jam 0-3
#   Contoh Senyar: siklus 2025112300, jam 24-96 (prakiraan 1 siklus).
# WPS: ./link_grib.csh <folder>/gfs.0p25.*.f00[03].grib2  (link hanya file yang dipakai)
# Tanpa argumen: ditanya interaktif (+penjelasan). Atau langsung: bash unduh.sh --mulai YYYYMMDDHH [--sampai ...] [--cek]
H="$(cd "$(dirname "$0")" && pwd)"
exec bash "$H/../unduh_data_wrf.sh" gfs --ke "$H" "$@"
