#!/usr/bin/env bash
D=/home/ayas/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/anthro_emiss/src
echo "===== (A) pola nama file output di source (wrfchemi/00z/12z) ====="
grep -rniE "wrfchemi|_00z|_12z|serial_output|diurnal" "$D"/*.f90 | head -40
echo
echo "===== (B) README.anthro_emis: bagian output/serial/diurnal/io_style ====="
grep -niE "wrfchemi|00z|12z|serial|diurnal|io_style|two dataset|output_interval|one file|per domain" "$D/README.anthro_emis" | head -50
