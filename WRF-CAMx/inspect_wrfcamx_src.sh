#!/bin/bash
# Read-only: cari di sumber WRFCAMx bagaimana ia MENCETAK origin WRF (x0,y0) &
# pesan keselarasan/offset saat windowing, agar bisa di-parse otomatis.
S=/home/ayas/Build_WRF/WRF-CAMx/src/wrfcamx_v5.2/src
echo "===== daftar berkas sumber ====="
ls "$S"
echo ""
echo "===== grep pola cetakan origin / offset / outside / window ====="
grep -rniE 'x0|y0|origin|offset|outside|align|sw corner|lower.?left|does not|not align|write\(' "$S"/*.f "$S"/*.f90 2>/dev/null \
  | grep -iE 'write|x0|y0|origin|offset|outside|align|corner|left' | head -80
