#!/bin/bash
M=/home/ayas/Build_WRF/WRF-CAMx/met
for f in wrfout_d01_jakarta wrfout_d02_jakarta; do
  echo "################## $f ##################"
  ncdump -h "$M/$f" | grep -iE ":(TITLE|GRID_ID|I_PARENT_START|J_PARENT_START|PARENT_GRID_RATIO|DX|DY|CEN_LAT|CEN_LON|TRUELAT1|TRUELAT2|MOAD_CEN_LAT|STAND_LON|MAP_PROJ) ="
  echo "--- dimensi ---"
  ncdump -h "$M/$f" | grep -iE "^\s+(west_east|south_north|bottom_top|Time) ="
  echo ""
done
