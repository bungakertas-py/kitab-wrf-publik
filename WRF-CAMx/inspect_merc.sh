#!/bin/bash
S=/home/ayas/Build_WRF/WRF-CAMx/src/wrfcamx_v5.2/src
echo "===== readwrf.f90: proyeksi & origin (baris ~428-476) ====="
sed -n '428,476p' "$S/readwrf.f90"
echo ""
echo "===== readwrf.f90: cari MERCATOR / olat / olon / project setup ====="
grep -niE 'mercator|olat|olon|xlono|ylato|project|iproj|deltax|call .*geo' "$S/readwrf.f90" | head -40
echo ""
echo "===== mrcgeo.f90: kepala (definisi Mercator) ====="
sed -n '1,60p' "$S/mrcgeo.f90"