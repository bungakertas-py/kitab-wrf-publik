#!/bin/bash
# Generator: menulis src/tuv4.8.camx7.30/tuv_jakarta.job
# Membangun tuv.inp dengan '|' TEPAT di kolom 20 (printf '%-19s|%s', spasi bukan TAB).
# Mekanisme CB6r4 (sama dgn test case terverifikasi). Jalankan:
#   bash /mnt/c/ModulCAMx/make_tuv_job.sh
set -e
TUVROOT=/home/ayas/Build_WRF/WRF-CAMx/src/tuv4.8.camx7.30
JOB=$TUVROOT/tuv_jakarta.job
O3MAP=/home/ayas/Build_WRF/WRF-CAMx/run/o3col/o3map.jakarta.nov2025
PHOTO=/home/ayas/Build_WRF/WRF-CAMx/run/photo
OUT=$PHOTO/tuv.CB6r4.jakarta

{
printf '#!/bin/csh -f\n'
printf '# TUV v4.8 (CAMx v7.30/7.32) - Jakarta grid induk d01, mekanisme CB6r4\n'
printf 'cd %s\n' "$TUVROOT"
printf 'mkdir -p %s\n' "$PHOTO"
printf '\n'
printf 'cat << EOF >! ./tuv.inp\n'
printf '%-19s|%s\n' 'program version'     'TUV4.8CAMx7.30_CB6r4'
printf '%-19s|%s\n' 'output file name'    "$OUT"
printf '%-19s|%s\n' 'o3map file name'     "$O3MAP"
printf '%-19s|%s\n' '# of vert levels'    '11'
printf '%-19s|%s\n' 'levels, km agl'      '0. 0.15 0.35 0.60 1.00 2.00 3.00 4.00 6.00 8.00 10.0'
printf '%-19s|%s\n' 'date (YYMMDD)'       '251125'
printf '%-19s|%s\n' 'rad transfer scheme' '2'
printf '%-19s|%s\n' '# of phot reactions' '23'
printf '%-19s|%s\n' 'TUV reaction #s'     '94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 114, 115, 116, 111, 112, 113'
printf 'EOF\n'
printf '\n'
printf './src/tuv\n'
printf '\n'
printf 'mv -f tuv.inp      %s.inp\n'  "$OUT"
printf 'mv -f tuv_diag.out %s.diag\n' "$OUT"
} > "$JOB"
echo "OK: ditulis $JOB"
