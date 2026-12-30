#!/bin/bash
# Unduh output global WACCM (Specified Dynamics, stream h3 = 6-jaman: 00/06/12/18Z)
# untuk membuat IC/BC CAMx lewat MOZART2CAMx.
# Sumber: NCAR ACOM, akses langsung TANPA registrasi. ~8,57 GB/berkas, format netCDF.
# Episode 24-27 Nov 2025 -> butuh berkas 24,25,26,27 (BC 3 hari). 23 & 28 opsional (margin).
# wget -c => bisa di-resume kalau putus. Jalankan (boleh lewat nohup untuk unduhan panjang):
#   bash /mnt/c/ModulCAMx/download_waccm.sh
set -e
BASE="https://www.acom.ucar.edu/waccm/DATA"
PREFIX="f.e22.beta02.FWSD.f09_f09_mg17.cesm2_2_beta02.forecast.001.cam.h3"
OUT=/home/ayas/DATA/WACCM
mkdir -p "$OUT"
cd "$OUT"

for d in 2025-11-24 2025-11-25 2025-11-26 2025-11-27 ; do
  echo "=== unduh $d ($PREFIX.$d-00000.nc) ==="
  wget -c "$BASE/$PREFIX.$d-00000.nc"
done

echo ""
echo "SELESAI. Berkas WACCM tersimpan di $OUT :"
ls -lh "$OUT"
