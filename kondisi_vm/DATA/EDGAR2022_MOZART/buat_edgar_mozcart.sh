#!/usr/bin/env bash
# Konversi EDGAR v8.1 2022 mentah (~/DATA/edgar_2022, 71 zip) -> 23 file siap anthro_emis di folder ini
# (global 0.1 deg, var emis_tot kg m-2 s-1): NOx CO SO2 NH3 OC BC PM2.5 PM10 + 13 VOC MOZART + PM25_OTHER, PM10_COARSE (untuk MOZCART).
# Jalankan:  bash ~/DATA/EDGAR2022_MOZART/buat_edgar_mozcart.sh      (±6,6 GB, RAM puncak ±2,5 GB)
# Aman diulang: hanya menimpa file EDGAR_2022_emi_*.nc miliknya sendiri.
H="$(cd "$(dirname "$0")" && pwd)"
export EDG_EDGAR_DIR="${EDG_EDGAR_DIR:-$HOME/DATA/edgar_2022}" EDG_OUT="$H"
[ -d "$EDG_EDGAR_DIR/NOx" ] || { echo "EDGAR mentah tak ada di $EDG_EDGAR_DIR"; exit 1; }
python3 -I "$H/edgar_build.py" || exit 1
n=$(ls "$H"/EDGAR_2022_emi_*.0.1x0.1.nc 2>/dev/null | wc -l)
[ "$n" -eq 23 ] && echo "OK: 23/23 file di $H ($(du -sh "$H" | cut -f1))" || { echo "GAGAL: baru $n/23 file"; exit 1; }
