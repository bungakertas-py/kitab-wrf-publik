#!/usr/bin/env bash
D=/home/ayas/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/anthro_emiss/src
echo "===== (A) penanganan 'units' + konversi di anthro_utils.f90 ====="
grep -niE "units|mole|km2|km\^2|molecular|con_fac|unit_conv|3600|per_area|kg|1\.e|1\.0e|/ *area|cell_area|molecw" "$D/anthro_utils.f90" | head -60
echo
echo "===== (B) idem di anthro_emis.f90 (bagian output/scaling) ====="
grep -niE "units|mol/km2|mol km|ug/m|molecw|con_fac|unit_conv|scale|3600|1\.e|area|write.*units|put_att.*units" "$D/anthro_emis.f90" | head -50
echo
echo "===== (C) README.anthro_emis: kalimat soal units input ====="
grep -niE "unit|mole|km2|km\^2|kg|second|hour|area|flux|per " "$D/README.anthro_emis" | head -40
