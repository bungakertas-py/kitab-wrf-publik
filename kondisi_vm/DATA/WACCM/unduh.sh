#!/bin/bash
# WACCM global harian (IC/BC CAMx & mozbc WRF-Chem) -> folder ini. ±8,6 GB per hari, HANYA ±1 tahun terakhir.
# Isian: TANGGAL YYYYMMDD, jarak 24. Rentang = H-1 sebelum mulai run s/d hari akhir run.
# TANPA form untuk ±1 tahun terakhir; aria2 terpasang -> 16 koneksi paralel. SESUDAH unduh, gabung jadi 1 file mozbc:
#   python3 gabung_waccm.py --bbox S N W E   (atau --geo geo_em.d01.nc ; --hapus buang file harian) -> fn_moz
# Episode lebih lama dari ±1 tahun: minta subset lewat form (link via email) -> TUTORIAL_WACCM.txt di folder ini.
#   Contoh Kalimantan: bash unduh.sh --mulai 20260916 --sampai 20260922 ; python3 gabung_waccm.py --bbox -17 20 96 132
# Tanpa argumen: ditanya interaktif (+penjelasan). Atau langsung: bash unduh.sh --mulai YYYYMMDD [--sampai ...] [--cek]
H="$(cd "$(dirname "$0")" && pwd)"
exec bash "$H/../unduh_data_wrf.sh" waccm --ke "$H" "$@"
