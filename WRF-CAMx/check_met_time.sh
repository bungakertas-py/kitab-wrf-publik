#!/bin/bash
cd /home/ayas/Build_WRF/WRF-CAMx/run/met
echo "=== met d01 3D: NSTEPS attr + TSTEP dim ==="
ncdump -h camx.3d.d01.nc | grep -iE ":NSTEPS|:TSTEP |TSTEP = UNLIMITED"
echo ""
echo "=== met d01 3D: distinct TFLAG timestamps (date, time) ==="
ncdump -v TFLAG camx.3d.d01.nc | sed -n '/ TFLAG =/,/;/p' \
  | grep -oE '202[0-9]+, +[0-9]+' | awk '!seen[$0]++'
echo ""
echo "=== count distinct ==="
ncdump -v TFLAG camx.3d.d01.nc | sed -n '/ TFLAG =/,/;/p' \
  | grep -oE '202[0-9]+, +[0-9]+' | awk '!s[$0]++' | wc -l
