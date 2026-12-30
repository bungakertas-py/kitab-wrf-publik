#!/bin/bash
# Rakit GIF semua basemap x variabel, 0.75 dtk/frame.
# Jalankan SETELAH plot_camx_frames.py selesai (atau atas frame yg sudah ada).
#   bash /mnt/c/ModulCAMx/make_gifs.sh
cd /home/ayas/Build_WRF/WRF-CAMx/run/plots || exit 1

DELAY=60          # satuan 1/100 dtk -> 60 = 0.6 dtk/frame
for bm in */ ; do
  bm=${bm%/}
  [ -d "$bm" ] || continue
  for var in pm25 no o3; do
    d="$bm/$var"
    if ls "$d"/${var}_*.png >/dev/null 2>&1; then
      out="${bm}_${var}.gif"
      n=$(ls "$d"/${var}_*.png | wc -l)
      echo "GIF: $out  ($n frame) ..."
      convert -delay $DELAY -loop 0 "$d"/${var}_*.png -layers Optimize "$out"
    fi
  done
done
echo ""
echo "Selesai. GIF di: run/plots/<basemap>_<variabel>.gif"
ls -lh /home/ayas/Build_WRF/WRF-CAMx/run/plots/*.gif 2>/dev/null
