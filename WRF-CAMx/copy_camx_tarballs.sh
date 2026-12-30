#!/bin/bash
SRC=/home/ayas/Build_WRF/WRF-CAMx/tarballs
DST=/mnt/c/BuildWRF/camx_tarballs
echo "== ukuran sumber =="
du -h "$SRC"/*.tgz
echo "total sumber:"; du -ch "$SRC"/*.tgz | tail -1
echo "== menyalin ke bundle =="
cp -v "$SRC"/*.tgz "$DST"/
echo "== isi bundle sekarang =="
ls -lh "$DST"/
echo "== verifikasi integritas (gzip -t) =="
for f in "$DST"/*.tgz; do
  if gzip -t "$f" 2>/dev/null; then echo "  OK  $(basename "$f")"; else echo "  RUSAK $(basename "$f")"; fi
done
