#!/bin/bash
# Generator: menulis run/o3col/o3map_jakarta.job dengan tanda '|' TEPAT di kolom 20
# (memakai printf '%-19s|%s' -> label dipadatkan ke 19 spasi, lalu '|' di kolom 20).
# Dijamin memakai SPASI, bukan TAB. Jalankan:  bash /mnt/c/ModulCAMx/make_o3map_job.sh
set -e
OUT=/home/ayas/Build_WRF/WRF-CAMx/run/o3col/o3map_jakarta.job
mkdir -p /home/ayas/Build_WRF/WRF-CAMx/run/o3col
{
printf '#!/bin/csh\n'
printf 'cd /home/ayas/Build_WRF/WRF-CAMx/run/o3col\n'
printf '/home/ayas/Build_WRF/WRF-CAMx/src/src_v3.1/o3map << EOF\n'
printf '%-19s|%s\n' 'Coordinate project'  'LAMBERT'
printf '%-19s|%s\n' 'xo,yo,cln,clt,t1,t2' '-294.488831,-292.464844,106.845,-6.230,-6.998,-6.998'
printf '%-19s|%s\n' 'dx,dy'               '9.,9.'
printf '%-19s|%s\n' 'nx,ny'               '65,65'
printf '%-19s|%s\n' 'Output filename'     'o3map.jakarta.nov2025'
printf '%-19s|%s\n' 'Numbr of TOMS files' '4'
printf '%-19s|%s\n' 'Bday,Eday,TOMS file' '251124,251124,/home/ayas/DATA/OMI/L3e_ozone_omi_20251124.txt'
printf '%-19s|%s\n' 'Bday,Eday,TOMS file' '251125,251125,/home/ayas/DATA/OMI/L3e_ozone_omi_20251125.txt'
printf '%-19s|%s\n' 'Bday,Eday,TOMS file' '251126,251126,/home/ayas/DATA/OMI/L3e_ozone_omi_20251126.txt'
printf '%-19s|%s\n' 'Bday,Eday,TOMS file' '251127,251127,/home/ayas/DATA/OMI/L3e_ozone_omi_20251127.txt'
printf 'EOF\n'
} > "$OUT"
echo "OK: ditulis $OUT"
