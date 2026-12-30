#!/bin/bash
D=/home/ayas/Build_WRF/WRF-4.6.1-ARW/run/senyar_out/da_nmc
for f in wrfout_d01_2025-11-24_00:00:00 wrfout_d02_2025-11-24_00:00:00; do
  echo "################## $f ##################"
  ncdump -h "$D/$f" | grep -iE ":(TITLE|GRID_ID|I_PARENT_START|J_PARENT_START|PARENT_GRID_RATIO|DX|DY|CEN_LAT|CEN_LON|TRUELAT1|TRUELAT2|MOAD_CEN_LAT|STAND_LON|MAP_PROJ|BOTTOM-TOP_GRID_DIMENSION) ="
  echo "--- dimensi ---"
  ncdump -h "$D/$f" | grep -iE "^\s+(west_east|south_north|bottom_top|Time) ="
  echo "--- rentang waktu (Times) ---"
  ncdump -v Times "$D/$f" 2>/dev/null | grep -A99 'Times =' | grep -oE '2025-[0-9]{2}-[0-9]{2}_[0-9]{2}:[0-9]{2}:[0-9]{2}' | sed -n '1p;$p'
  echo ""
done