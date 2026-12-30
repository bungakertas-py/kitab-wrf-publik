#!/bin/bash
# Sinkronkan body heredoc di build script dg berkas dev terkini (idempotent).
set -e
BS=/mnt/c/BuildWRF/BuildWRF4.6.1Gacor.bash
sync_one(){  # $1=tag  $2=dev file
  awk -v tag="$1" -v df="$2" '
    index($0, "\x27" tag "\x27") { print; while((getline l < df) > 0) print l; skip=1; next }
    skip==1 && $0==tag { print; skip=0; next }
    skip==1 { next }
    { print }
  ' "$BS" > "$BS.tmp" && mv "$BS.tmp" "$BS"
}
sync_one RUNCAMX_EOF  /mnt/c/ModulCAMx/run_camx.sh
sync_one EDGARPY_EOF  /mnt/c/ModulCAMx/edgar_to_camx.py
sync_one CASECONF_EOF /mnt/c/ModulCAMx/case.conf
echo "sinkron OK; build script: $(wc -l < "$BS") baris"
