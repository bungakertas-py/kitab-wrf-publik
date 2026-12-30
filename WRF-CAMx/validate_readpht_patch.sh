#!/usr/bin/env bash
# Dry-run: terapkan [CAMX-FIX-14] ke salinan /tmp; sumber TIDAK disentuh.
set -e
S="$HOME/Build_WRF/WRF-CAMx/src/src.v7.32/CAMx/readpht.f"
T=/tmp/readpht_test.f
cp "$S" "$T"
echo "--- SEBELUM ---"; grep -n 'ozcl(iozn).lt\.\|Found: ' "$T"
sed -i 's/ozcl(iozn)\.lt\.250\./ozcl(iozn).lt.200./' "$T"
sed -i "s/write(iout,'(a,a)') '       Found: ',ozcl(iozn)/write(iout,'(a,f8.1)') '       Found: ',ozcl(iozn)/" "$T"
echo "--- SESUDAH ---"; grep -n 'ozcl(iozn).lt\.\|Found: ' "$T"
echo
echo "cek: batas 200 ada?   :" $(grep -c 'ozcl(iozn).lt.200.' "$T")
echo "cek: 250 sisa (harus 0):" $(grep -c 'ozcl(iozn).lt.250.' "$T")
echo "cek: f8.1 ada?         :" $(grep -c "'(a,f8.1)') '       Found: ',ozcl(iozn)" "$T")
rm -f "$T"
