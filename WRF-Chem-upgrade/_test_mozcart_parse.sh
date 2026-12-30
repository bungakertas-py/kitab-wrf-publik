#!/usr/bin/env bash
# Uji: apakah anthro_emis bisa PARSE mozcart.inp (namelist) tanpa error sintaks.
# Sukses-parse = dia lanjut cari wrfinput lalu berhenti (bukan "failed to read namelist").
EXE=/home/ayas/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/anthro_emiss/src/anthro_emis
INP=/mnt/c/BuildWRF/WRF-Chem-upgrade/mozcart.inp
WORK=/tmp/moz_parse_test
rm -rf "$WORK"; mkdir -p "$WORK"; cd "$WORK"
echo ">> jalankan: anthro_emis < mozcart.inp  (dari $WORK, tanpa wrfinput)"
echo "-------------------------------------------------------------------"
"$EXE" < "$INP" 2>&1 | head -40
echo "-------------------------------------------------------------------"
echo ">> INTERPRETASI:"
echo "   - kalau muncul 'failed to read namelist' / 'namelist' error -> SINTAKS SALAH"
echo "   - kalau muncul soal wrfinput / open / d01 -> NAMELIST OK (lolos parse)"
