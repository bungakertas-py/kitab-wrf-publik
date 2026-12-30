#!/bin/bash
# Obs little_r UPPER-AIR (OBS:YYYYMMDDHH) -> folder ini, untuk OBSPROC -> WRFDA 3DVAR. ±2-4,5 GB per file.
# Isian: cukup JAM ANALISIS = jam mulai run (awal = akhir), tersedia 00/06/12/18Z.
#   Jendela waktu obs: time_window_min/max di namelist.obsproc. 3DVAR cycling: awal..akhir, jarak 6.
#   Contoh Senyar: 2025112400. Contoh Kalimantan: 2026091700.
# Tanpa argumen: ditanya interaktif (+penjelasan). Atau langsung: bash unduh.sh --mulai YYYYMMDDHH [--sampai ...] [--cek]
H="$(cd "$(dirname "$0")" && pwd)"
exec bash "$H/../../unduh_data_wrf.sh" upper --ke "$(dirname "$H")" "$@"
