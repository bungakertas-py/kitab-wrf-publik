#!/bin/bash
# ============================================================================
#  verify_kit.sh -- cek kelengkapan & integritas kit C:\BuildWRF sebelum di-tar.
#  Jalankan dari mana saja:  bash tools/verify_kit.sh   [--quick]
#    --quick : lewati gzip -t pada geog (2.6 GB) -> cuma cek ukuran (lebih cepat)
#  Exit 0 bila semua beres; !=0 bila ada yang GAGAL.
# ============================================================================
set -u
KIT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0; FAIL=0; WARN=0
ok()   { echo "  [OK]    $1"; PASS=$((PASS+1)); }
bad()  { echo "  [GAGAL] $1"; FAIL=$((FAIL+1)); }
warn() { echo "  [WARN]  $1"; WARN=$((WARN+1)); }
have() { [ -s "$1" ]; }
gzok() { gzip -t "$1" 2>/dev/null; }

QUICK="no"; [ "${1:-}" = "--quick" ] && QUICK="yes"

echo "==================================================================="
echo " VERIFY KIT : $KIT"
echo "==================================================================="

echo "[1] Skrip installer"
if have "$KIT/BuildWRF4.6.1Gacor.bash"; then
  bash -n "$KIT/BuildWRF4.6.1Gacor.bash" 2>/dev/null \
    && ok "BuildWRF4.6.1Gacor.bash (sintaks OK)" || bad "BuildWRF...bash SINTAKS ERROR"
else bad "BuildWRF4.6.1Gacor.bash tak ada"; fi

echo "[2] camx_tarballs (6 tgz -- wajib, camx.com butuh login)"
for t in CAMx_v7.32.src.250801.tgz v7.32.specific.inputs.250801.tgz \
         wrfcamx_v5.2.10Jan22.tgz o3map.31may20.tgz \
         tuv4.8.camx7.30.24jun24.tgz mozart2camx.26mar24.tgz; do
  f="$KIT/camx_tarballs/$t"
  if have "$f" && gzok "$f"; then ok "$t"; else bad "$t (hilang/rusak)"; fi
done

echo "[3] src_tarballs (5 -- offline; kosong = -all akan wget saat install)"
for t in WRFV4.6.1.tar.gz WPSV4.6.0.TAR.gz jasper-1.900.1.tar.gz ARWpost_V3.tar.gz; do
  f="$KIT/src_tarballs/$t"
  if have "$f" && gzok "$f"; then ok "$t"
  elif have "$f"; then bad "$t RUSAK (jalankan tools/fetch_offline_tarballs.sh)"
  else warn "$t tak ada (offline belum disiapkan)"; fi
done
g="$KIT/src_tarballs/geog_high_res_mandatory.tar.gz"
if have "$g"; then
  if [ "$QUICK" = "yes" ]; then
    sz=$(stat -c%s "$g" 2>/dev/null || echo 0)
    [ "$sz" -gt 2000000000 ] && ok "geog... ($(du -h "$g"|cut -f1), cek ukuran)" \
      || bad "geog... ukuran <2GB (PARTIAL)"
  else
    echo "      (cek geog 2.6G, sebentar...)"
    gzok "$g" && ok "geog_high_res_mandatory.tar.gz" || bad "geog... RUSAK/partial"
  fi
else warn "geog... tak ada (offline belum disiapkan)"; fi

echo "[4] data/edgar_2022 (71 zip, tiap zip 1 member _2022_)"
ez=$(find "$KIT/data/edgar_2022" -name '*.zip' 2>/dev/null | wc -l)
if [ "$ez" -eq 71 ]; then
  b=0
  while IFS= read -r z; do
    l=$(unzip -Z1 "$z" 2>/dev/null); c=$(printf '%s\n' "$l" | grep -c .)
    h=$(printf '%s\n' "$l" | grep -c _2022_)
    { [ "$c" = 1 ] && [ "$h" = 1 ]; } || { b=$((b+1)); echo "      rusak: $z"; }
  done < <(find "$KIT/data/edgar_2022" -name '*.zip' | sort)
  [ "$b" -eq 0 ] && ok "EDGAR 2022: 71/71 zip valid" || bad "EDGAR: $b zip bermasalah"
else bad "EDGAR: $ez/71 zip (tak lengkap) -- jalankan tools/edgar_slim_2022.py"; fi

echo "[5] data/waccm (per-episode, manual)"
if find "$KIT/data/waccm" -name '*.nc' 2>/dev/null | grep -q .; then
  ok "ada berkas WACCM (.nc): $(find "$KIT/data/waccm" -name '*.nc' | wc -l)"
else warn "kosong -- normal; isi manual per-episode saat mau run CAMx"; fi

echo "[6] camx_run (referensi run CAMx)"
for f in run_camx.sh case.conf edgar_to_camx.py; do
  have "$KIT/camx_run/$f" && ok "camx_run/$f" || bad "camx_run/$f hilang"
done

echo "[6b] namelist_templates (Tahap C -- template WRF CAMx-safe)"
have "$KIT/namelist_templates/README.md" && ok "namelist_templates/README.md" \
  || bad "namelist_templates/README.md hilang"
for d in d01_9km_d02_3km d01_5km_d02_1km d01_3km_d02_1km; do
  for f in namelist.wps namelist.input; do
    have "$KIT/namelist_templates/$d/$f" && ok "namelist_templates/$d/$f" \
      || bad "namelist_templates/$d/$f hilang"
  done
done

echo "[7] docs + tools"
have "$KIT/docs/TROUBLESHOOTING.md" && ok "docs/TROUBLESHOOTING.md" || bad "docs/TROUBLESHOOTING.md hilang"
for f in fetch_offline_tarballs.sh edgar_slim_2022.py; do
  have "$KIT/tools/$f" && ok "tools/$f" || bad "tools/$f hilang"
done

echo "-------------------------------------------------------------------"
echo "Ukuran kit: $(du -sh "$KIT" 2>/dev/null | cut -f1)"
echo "RINGKASAN : OK=$PASS  GAGAL=$FAIL  WARN=$WARN"
if [ "$FAIL" -eq 0 ]; then
  echo "==> KIT SIAP di-backup."
  echo "    tar -cf /mnt/d/WRF-Kit.tar -C \"$(dirname "$KIT")\" \"$(basename "$KIT")\""
  exit 0
else
  echo "==> ADA $FAIL masalah -- perbaiki dulu sebelum backup."
  exit 1
fi
