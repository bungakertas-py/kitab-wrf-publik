#!/usr/bin/env bash
D=/home/ayas/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/anthro_emiss/src
echo "===== con_fac & pencocokan string units di data_file_utils.f90 ====="
grep -niE "con_fac|units|kg|m-2|m\^-2|s-1|s\^-1|/s|per second|molecw|3600|1\.e|1\.0e|trim\(units|index\(units|== *.kg" "$D/data_file_utils.f90" | head -60
echo
echo "===== konteks 30 baris sekitar pembacaan units (cari set con_fac) ====="
awk 'NR>=1140 && NR<=1230' "$D/data_file_utils.f90"
