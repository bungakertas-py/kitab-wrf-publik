#!/bin/bash
# Build WRFCAMx v5.2 dengan gfortran + NetCDF sistem (/usr). Jalankan di WSL.
set -e
SRC=/home/ayas/Build_WRF/WRF-CAMx/src/wrfcamx_v5.2/src
MK=$SRC/Makefile

echo "== backup Makefile -> Makefile.orig (sekali saja) =="
cp -n "$MK" "$MK.orig"
echo "== mulai bersih dari Makefile.orig (idempoten) =="
cp "$MK.orig" "$MK"

echo "== edit Makefile (pilih gfortran + NetCDF /usr + flag mismatch) =="
sed -i \
 -e 's|^FC = pgf90|#FC = pgf90|' \
 -e 's|^FLGS = -O2 -Mnoframe.*|#&|' \
 -e 's|^###FC = gfortran|FC = gfortran|' \
 -e 's|^###FLGS = -O2 -fno-align-commons.*|FLGS = -O2 -fno-align-commons -frecord-marker=4 -ffixed-line-length-0 -fallow-argument-mismatch|' \
 -e 's|^LIBS  = -L/usr/local/netcdf/lib|LIBS  = -L/usr/lib/x86_64-linux-gnu|' \
 -e 's|^INC   = -I/usr/local/netcdf/include|INC   = -I/usr/include|' \
 "$MK"

echo "== baris kunci setelah edit =="
grep -nE '^#?FC |^FLGS|^LIBS|^INC|^FLAGG' "$MK"

echo "== make (bersih dulu) =="
cd "$SRC"
make clean >/dev/null 2>&1 || true
make 2>&1 | tail -25

echo ""
echo "== hasil executable =="
ls -la "$SRC/wrfcamx" 2>&1 && echo "SUKSES: wrfcamx terbentuk" || echo "GAGAL: wrfcamx tidak terbentuk"
