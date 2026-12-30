#!/bin/bash
# =====================================================================
# Menerapkan lingkungan run OTOMATIS ke instalasi CAMx yang SUDAH ADA,
# di folder terpisah: /home/ayas/Build_WRF/WRF-CAMx/run_otomatis/
# (tidak menyentuh src/ maupun run/ lama yang berisi hasil Jakarta).
#
# Jalankan SEKALI:  bash /mnt/c/ModulCAMx/deploy_run_otomatis.sh
# =====================================================================
set -e
DEST=/home/ayas/Build_WRF/WRF-CAMx/run_otomatis
DEV=/mnt/c/ModulCAMx

mkdir -p "$DEST"
cp -f "$DEV/run_camx.sh"      "$DEST/run_camx.sh"
cp -f "$DEV/edgar_to_camx.py" "$DEST/edgar_to_camx.py"
if [ -f "$DEST/case.conf" ]; then
  echo "case.conf sudah ada di run_otomatis -> TIDAK ditimpa (edit Anda aman)."
else
  cp "$DEV/case.conf" "$DEST/case.conf"
  echo "case.conf template disalin."
fi
chmod +x "$DEST/run_camx.sh"

echo ""
echo "=== isi $DEST ==="
ls -la "$DEST"

echo ""
echo "=== cek deteksi akar instalasi (harus menunjuk WRF-CAMx yg punya src/) ==="
cd "$DEST"
self=$(pwd); cr=$self
while [ "$cr" != "/" ] && [ ! -d "$cr/src/src.v7.32" ]; do cr=$(dirname "$cr"); done
echo "  WORK (folder kerja) = $self"
echo "  CAMX_ROOT terdeteksi = $cr"
for f in "$cr/src/src.v7.32/CAMx.v7.32.noMPI.NCF4.gfortran" \
         "$cr/src/v7.32.specific.inputs/inputs/CAMx7.32.chemparam.CB6r4_CF3_COMPLX" \
         "$cr/met/wrfout_d01_jakarta"; do
  [ -e "$f" ] && echo "  [OK] $f" || echo "  [HILANG] $f"
done

echo ""
echo "=== LANGKAH BERIKUT ==="
echo "1. Edit konfigurasi:   nano $DEST/case.conf"
echo "     (tanggal, N_DOMAINS, path wrfout/WACCM; grid SW = AUTO)"
echo "2. Uji input dulu (tanpa run CAMx panjang):"
echo "     cd $DEST && bash run_camx.sh case.conf --setup-only"
echo "3. Bila lolos, run penuh:"
echo "     cd $DEST && nohup bash run_camx.sh case.conf >& run.log &"
echo "   Hasil -> $DEST/run/outputs/"
