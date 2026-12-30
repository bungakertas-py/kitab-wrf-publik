#!/usr/bin/env bash
# intip daftar entri awal tarball tanpa unduh penuh (ambil ~8MB pertama)
URL="https://www.acom.ucar.edu/wrf-chem/megan.data.tar.gz"
echo ">> ambil 8MB awal + list entri tar (top-level dir/file):"
curl -s -r 0-8000000 "$URL" 2>/dev/null | tar tzf - 2>/dev/null | head -30
