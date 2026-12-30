#!/bin/bash
# OMI L3e kolom ozon harian (NASA) -> folder ini (~/DATA/OMI), untuk O3MAP CAMx. ±0,5 MB/hari.
# Isian: TANGGAL YYYYMMDD awal & akhir episode CAMx (+1 hari cadangan otomatis).
#   Contoh: bash unduh.sh --mulai 20260917 --sampai 20260921        (--cek = hanya cek ketersediaan)
# Tanpa argumen: ditanya interaktif. run_camx.sh (otomatis) juga mengunduh sendiri bila OMI_AUTO_DOWNLOAD=yes.
H="$(cd "$(dirname "$0")" && pwd)"
if [ $# -eq 0 ]; then
  read -r -p "Tanggal awal episode YYYYMMDD: " m; read -r -p "Tanggal akhir episode YYYYMMDD: " s
  set -- --mulai "$m" --sampai "$s"
fi
exec python3 "$H/unduh_omi.py" --ke "$H" "$@"
