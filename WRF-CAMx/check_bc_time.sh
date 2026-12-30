#!/bin/bash
# usage: check_bc_time.sh <bc_file.nc>
cd /home/ayas/Build_WRF/WRF-CAMx/run/icbc
F="${1:-bc.d01.nov2025.nc}"
echo "=== $F : jumlah langkah waktu (NSTEPS) ==="
ncdump -h "$F" | grep -E ":NSTEPS|:TSTEP |TSTEP = UNLIMITED"
echo "=== stempel waktu UNIK (date, time) ==="
ncdump -v TFLAG "$F" | sed -n '/ TFLAG =/,/;/p' \
  | grep -oE '202[0-9]+, +[0-9]+' | awk '!seen[$0]++'
