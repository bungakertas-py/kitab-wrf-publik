#!/bin/bash
cd /home/ayas/Build_WRF/WRF-CAMx/run/icbc
echo "=== IC: jumlah langkah (harus 1) + stempel (harus 2025328,0) ==="
ncdump -h ic.d01.nc | grep -E "TSTEP = UNLIMITED"
ncdump -v TFLAG ic.d01.nc | sed -n '/ TFLAG =/,/;/p' | grep -oE '202[0-9]+, +[0-9]+' | awk '!s[$0]++'
echo ""
echo "=== BC O3: rentang nilai (ppm) -- harus positif, orde 1e-2..1e-1, tak ada NaN ==="
ncdump -v O3 bc.d01.nc | sed -n '/ O3 =/,/;/p' | tr ',' '\n' | grep -oE '[0-9]+\.[0-9eE+-]+' \
  | sort -g | awk 'NR==1{min=$1} {max=$1} END{print "  min =", min, " max =", max, " (n="NR")"}'
echo ""
echo "=== BC dimensi grid (COL/ROW/LAY/VAR) ==="
ncdump -h bc.d01.nc | grep -E "COL = |ROW = |LAY = |VAR = "
