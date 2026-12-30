#!/bin/bash
# Read-only: stream isi pristine tiap Makefile helper dari tarball (dengan nomor baris)
D=/home/ayas/Build_WRF/WRF-CAMx/tarballs
echo "=================== WRFCAMX: wrfcamx_v5.2/src/Makefile ==================="
tar -xzOf "$D/wrfcamx_v5.2.10Jan22.tgz" wrfcamx_v5.2/src/Makefile | cat -n | head -40
echo "=================== O3MAP: ./src_v3.1/makefile ==================="
tar -xzOf "$D/o3map.31may20.tgz" ./src_v3.1/makefile | cat -n | head -40
echo "=================== TUV: tuv4.8.camx7.30/src/Makefile ==================="
tar -xzOf "$D/tuv4.8.camx7.30.24jun24.tgz" tuv4.8.camx7.30/src/Makefile | cat -n | sed -n '1,90p'
echo "=================== MOZART: mozart2camx_v4.2/src/Makefile ==================="
tar -xzOf "$D/mozart2camx.26mar24.tgz" mozart2camx_v4.2/src/Makefile | cat -n | head -60
