#!/bin/bash
# GFS 0.25 untuk forecast seri GEN_BE (B-matrix CV5/CV7, metode NMC: butuh ramalan +12 & +24 jam) -> folder ini.
# Isian: jarak siklus 12, jam 0-24, langkah 3 (BAWAAN bila dijalankan dari folder ini). Tidak perlu untuk CV3.
#   Contoh Senyar: siklus 2025111700 s/d 2025112312 (126 file).
# Tanpa argumen: ditanya interaktif (+penjelasan). Atau langsung: bash unduh.sh --mulai YYYYMMDDHH [--sampai ...] [--cek]
H="$(cd "$(dirname "$0")" && pwd)"
exec bash "$H/../unduh_data_wrf.sh" gfs --ke "$H" "$@"
