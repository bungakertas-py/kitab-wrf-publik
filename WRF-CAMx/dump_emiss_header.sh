#!/bin/bash
f=/home/ayas/Build_WRF/WRF-CAMx/testcase/emiss/camx_area.area.20160610.36km.nc
echo "=== SEMUA GLOBAL ATTRIBUTES ==="
ncdump -h "$f" | sed -n '/global attributes/,$p'
echo ""
echo "=== struktur TFLAG + 1 species (lengkap) ==="
ncdump -h "$f" | grep -A5 -E "int TFLAG|float ACET\("
echo ""
echo "=== dimensi ==="
ncdump -h "$f" | sed -n '/dimensions:/,/variables:/p'
echo ""
echo "=== nilai TFLAG langkah pertama + VGLVLS/ETFLAG cek ==="
ncdump -h "$f" | grep -iE "TFLAG|ETFLAG|VGLVLS|VGTYP|VGTOP|:SDATE|:STIME|:GDNAM|:VAR-LIST|:NTHIK|:P_ALP|:P_BET|:P_GAM|:XCENT|:YCENT|:XORIG|:YORIG|:XCELL|:YCELL" | head -40
