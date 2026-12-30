#!/bin/bash
# Obs little_r SURFACE (SURFACE_OBS:YYYYMMDDHH) -> folder ini, untuk OBSPROC -> WRFDA 3DVAR. ±150 MB per file.
# Isian: cukup JAM ANALISIS = jam mulai run (awal = akhir), tersedia 00/06/12/18Z (sama dengan upper).
#   Contoh Senyar: 2025112400. Contoh Kalimantan: 2026091700.
# Tanpa argumen: ditanya interaktif (+penjelasan). Atau langsung: bash unduh.sh --mulai YYYYMMDDHH [--sampai ...] [--cek]
H="$(cd "$(dirname "$0")" && pwd)"
exec bash "$H/../../unduh_data_wrf.sh" surface --ke "$(dirname "$H")" "$@"
