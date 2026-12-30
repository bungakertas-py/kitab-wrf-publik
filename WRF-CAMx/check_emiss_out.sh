#!/bin/bash
f=/home/ayas/Build_WRF/WRF-CAMx/run/emiss/emiss.d01.nc
echo "=== ukuran ==="; ls -lh "$f"
echo ""; echo "=== dimensi ==="
ncdump -h "$f" | sed -n '/dimensions:/,/variables:/p'
echo "=== jumlah spesies (VAR) + TFLAG ada? ==="
ncdump -h "$f" | grep -cE "float [A-Z0-9_]+\(TSTEP"
ncdump -h "$f" | grep -E "int TFLAG|int ETFLAG"
echo ""; echo "=== global attr kunci ==="
ncdump -h "$f" | grep -iE ":SDATE|:TSTEP =|:NSTEPS|:NCOLS|:NROWS|:NVARS|:P_ALP|:P_GAM|:XORIG|:YORIG|:XCELL|:GDTYP|:FTYPE|:ITZON"
echo ""; echo "=== satuan: gas NO vs aerosol PEC ==="
ncdump -h "$f" | grep -A2 'float NO(TSTEP' | grep units
ncdump -h "$f" | grep -A2 'float PEC(TSTEP' | grep units
echo ""; echo "=== TFLAG langkah 0 & 23 (jam) ==="
ncdump -v TFLAG "$f" | sed -n '/ TFLAG =/,/;/p' | grep -oE '2025328, +[0-9]+' | awk '!s[$0]++' | head -3
ncdump -v TFLAG "$f" | sed -n '/ TFLAG =/,/;/p' | grep -oE '2025328, +[0-9]+' | awk '!s[$0]++' | tail -2
echo ""; echo "=== bandingkan VAR-LIST dgn file test (harus sama urutan) ==="
ncdump -h "$f" | grep -A1 'VAR-LIST' | tr -s ' ' | head -c 200; echo
