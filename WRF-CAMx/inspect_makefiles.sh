#!/bin/bash
# Read-only: temukan path Makefile di dalam tiap tarball helper + tampilkan isinya (pristine)
D=/home/ayas/Build_WRF/WRF-CAMx/tarballs
for f in wrfcamx_v5.2.10Jan22.tgz o3map.31may20.tgz tuv4.8.camx7.30.24jun24.tgz mozart2camx.26mar24.tgz; do
  echo "############################## $f ##############################"
  tar -tzf "$D/$f" | grep -iE 'makefile' | grep -viE '\.o$|\.mod$'
done
