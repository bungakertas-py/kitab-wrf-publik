#!/usr/bin/env bash
# =====================================================================
# siapkan_rilis_edgar.sh — pecah EDGAR mentah (71 zip, ±3 GB) jadi bagian < 2 GB + sha256, lalu (opsional)
# unggah ke GitHub Releases repo kit (tag data-edgar-2022). Dipakai SEKALI oleh pemilik repo.
# pasca_install.sh tahap 4 mengunduh & menyambungnya otomatis di device baru.
#
# Pakai: bash siapkan_rilis_edgar.sh <edgar_2022.tar | folder berisi edgar_2022/> <folder_keluaran> [OWNER/REPO]
#        tanpa OWNER/REPO = hanya pecah + checksum (unggah manual nanti):
#        gh release create data-edgar-2022 -R OWNER/REPO <keluaran>/edgar_2022.tar.part* <keluaran>/edgar_2022.tar.sha256 \
#           --title "Data EDGAR v8.1 AP 2022 (mentah)" --notes "71 zip; disambung otomatis oleh pasca_install.sh"
# =====================================================================
set -euo pipefail
SRC="${1:?sumber: edgar_2022.tar atau folder induk edgar_2022}"; OUT="${2:?folder keluaran}"; REPO="${3:-}"
mkdir -p "$OUT"
if [ -d "$SRC/edgar_2022" ]; then
  n=$(ls "$SRC"/edgar_2022/*/*.zip | wc -l); [ "$n" -eq 71 ] || { echo "!! $n/71 zip"; exit 1; }
  tar cf - -C "$SRC" edgar_2022 | split -b 1900M -d - "$OUT/edgar_2022.tar.part"
else
  tar tf "$SRC" | grep -c '\.zip$' | grep -qx 71 || { echo "!! $SRC bukan tar EDGAR 71 zip"; exit 1; }
  split -b 1900M -d "$SRC" "$OUT/edgar_2022.tar.part"
fi
cat "$OUT"/edgar_2022.tar.part* | sha256sum > "$OUT/edgar_2022.tar.sha256"
ls -lh "$OUT"; cat "$OUT/edgar_2022.tar.sha256"
if [ -n "$REPO" ]; then
  gh release create data-edgar-2022 -R "$REPO" "$OUT"/edgar_2022.tar.part* "$OUT/edgar_2022.tar.sha256" \
     --title "Data EDGAR v8.1 AP 2022 (mentah)" --notes "71 zip EDGAR v8.1 AP 2022; disambung & dicek sha256 otomatis oleh WRF-ALL/pasca_install.sh"
fi
