#!/bin/bash
f=/home/ayas/Build_WRF/WRF-CAMx/testcase/emiss/camx_area.area.20160610.36km.nc
echo "=== dims + global attr penting ==="
ncdump -h "$f" | grep -iE "TSTEP = |COL = |ROW = |LAY = |VAR = |:NVARS|:NSTEPS|:NLAYS|:UPNAM|:FTYPE|:GDTYP" | head -20
echo ""
echo "=== daftar spesies (nama variabel emisi) ==="
ncdump -h "$f" | grep -oE "float [A-Za-z0-9_]+\(TSTEP" | sed 's/float //; s/(TSTEP//' | tr '\n' ' '
echo ""
echo ""
echo "=== atribut variabel NO (satuan dsb) ==="
ncdump -h "$f" | grep -A6 'float NO(TSTEP'
echo ""
echo "=== atribut variabel PEC (aerosol; satuan) ==="
ncdump -h "$f" | grep -A6 'float PEC(TSTEP'
