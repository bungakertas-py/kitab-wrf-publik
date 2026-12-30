#!/usr/bin/env bash
# =====================================================================
# build_camx_all.sh — SATU bash: pasang CAMx + siapkan kasus Jakarta,
#   pasangan dari build_chem_all.sh (kit Chem). Debian/Ubuntu.
#
#   Untuk TEMAN: jalankan SEKALI dari dalam kit:
#       bash build_camx_all.sh
#
#   Tahap (tiap tahap dilaporkan PASS/GAGAL):
#     1  pasang CAMx v7.32 + 4 helper (15 patch)     [BuildWRF...bash -camx]
#     2  gelar case.jakarta.conf -> case.conf + arahkan EDGAR_DIR ke bundel kit
#     3  verifikasi (5 exe + run_camx.sh + EDGAR + namelist)
#
#   CAMx TAK BISA di-run dalam bash ini: butuh wrfout (WRF Anda) + WACCM (manual)
#   lebih dulu. Setelah keduanya siap -> jalankan run_camx.sh (lihat ringkasan).
#
#   Lewati install (mis. sudah terpasang, mau re-deploy case saja): SKIP_INSTALL=1
# =====================================================================
set -u
KIT="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"; [ -z "$KIT" ] && KIT="$(pwd)"
CAMXROOT="$HOME/Build_WRF/WRF-CAMx"
LOG="$KIT/build_camx_all.log"; : > "$LOG"

RESULT=""
say(){ echo "$*" | tee -a "$LOG"; }
stage(){ local title="$1"; shift
  say ""; say "############################################################"
  say "#  $title"; say "############################################################"
  if "$@" 2>&1 | tee -a "$LOG"; then RESULT="$RESULT
  [ OK ] $title"; else RESULT="$RESULT
  [GAGAL] $title  (lihat $LOG)"; fi
}

say "KIT      = $KIT"
say "CAMXROOT = $CAMXROOT"

# ---- 1. pasang CAMx (installer -camx) --------------------------------------
install_step(){
  if [ "${SKIP_INSTALL:-0}" = "1" ]; then echo ">> SKIP_INSTALL=1 -> lewati install"; return 0; fi
  local inst="$KIT/BuildWRF4.6.1Gacor.bash"
  [ -f "$inst" ] || { echo "!! installer tak ada: $inst"; return 1; }
  bash "$inst" -camx
}
stage "TAHAP 1/3 — pasang CAMx + 4 helper" install_step

# ---- 2. arahkan EDGAR_DIR di TEMPLATE case.conf (bukan file kasus terpisah) --
case_step(){
  [ -d "$CAMXROOT" ] || { echo "!! $CAMXROOT belum ada (install gagal?)"; return 1; }
  local dst="$CAMXROOT/case.conf"
  # Template case.conf DIGELAR OLEH installer (-camx). Tidak ada berkas kasus
  # terpisah -- template inilah yang Anda edit sendiri (lihat modul).
  [ -f "$dst" ] || { echo "!! template case.conf tak ada di $dst (harusnya digelar TAHAP 1) -> cek install"; return 1; }
  echo ">> template case.conf ada: $dst (edit sendiri sesuai namelist Anda)"
  # arahkan EDGAR_DIR ke EDGAR bundel kit (absolut) utk kenyamanan
  local ed="$KIT/data/edgar_2022"
  if [ -d "$ed" ]; then
    sed -i "s#^EDGAR_DIR=.*#EDGAR_DIR=\"$ed\"#" "$dst"
    echo ">> EDGAR_DIR -> $ed (bundel kit)"
  else
    echo "!! EDGAR bundel tak ada di $ed -> edit EDGAR_DIR manual di $dst"
  fi
}
stage "TAHAP 2/3 — arahkan EDGAR_DIR di template case.conf" case_step

# ---- 3. verifikasi ----------------------------------------------------------
verify_step(){
  local ok=0 bad=0
  chk(){ [ -x "$1" ] && { echo "  [OK]  $2"; ok=$((ok+1)); } || { echo "  [FAIL] $2 ($1)"; bad=$((bad+1)); }; }
  chk "$CAMXROOT/src/src.v7.32/CAMx.v7.32.noMPI.NCF4.gfortran"     "CAMx inti"
  # exe helper (nama bisa versi-spesifik -> cek via glob)
  for pat in "$CAMXROOT/src/wrfcamx_v5.2/src/wrfcamx"* \
             "$CAMXROOT/src/src_v3.1/o3map"* \
             "$CAMXROOT/src/tuv4.8.camx7.30/src/tuv"* \
             "$CAMXROOT/src/mozart2camx_v4.2/src/mozart2camx"*; do
    f=$(ls $pat 2>/dev/null | head -1)
    [ -n "$f" ] && [ -x "$f" ] && { echo "  [OK]  $(basename "$f")"; ok=$((ok+1)); } \
                               || { echo "  [FAIL] $(basename "$pat")"; bad=$((bad+1)); }
  done
  [ -f "$CAMXROOT/run_camx.sh" ]     && { echo "  [OK]  run_camx.sh"; ok=$((ok+1)); }   || { echo "  [FAIL] run_camx.sh"; bad=$((bad+1)); }
  [ -f "$CAMXROOT/edgar_to_camx.py" ]&& { echo "  [OK]  edgar_to_camx.py"; ok=$((ok+1)); }|| { echo "  [FAIL] edgar_to_camx.py"; bad=$((bad+1)); }
  [ -d "$KIT/data/edgar_2022" ]      && { echo "  [OK]  EDGAR-2022 bundel"; ok=$((ok+1)); }|| { echo "  [WARN] EDGAR bundel"; }
  [ -d "$KIT/namelist_templates/d01_9km_d02_3km" ] && { echo "  [OK]  namelist Jakarta"; ok=$((ok+1)); } || { echo "  [WARN] namelist template"; }
  echo ">> OK=$ok GAGAL=$bad"; [ "$bad" -eq 0 ]
}
stage "TAHAP 3/3 — verifikasi instalasi" verify_step

# ---- ringkasan --------------------------------------------------------------
say ""; say "############################################################"
say "#  RINGKASAN build_camx_all"; say "############################################################"
say "$RESULT"
say ""
say "LANGKAH BERIKUT (manual, lalu run):"
say "  A. wrfout Jakarta: jalankan WRF pakai namelist_templates/d01_9km_d02_3km/"
say "     (met = urusan Anda). Salin: cp wrfout_d0{1,2}_* $CAMXROOT/run/met/wrfout_d0{1,2}_jakarta"
say "  B. WACCM subset (acom.ucar.edu/waccm/download.shtml) meliputi d01 Jakarta"
say "     + tanggal, memuat P0/hyam/hybm -> ~/DATA/WACCM/, set WACCM_FILE di case.conf."
say "  C. Edit $CAMXROOT/case.conf: START/END_YYYYMMDD, EDGAR_MONTH, WACCM_FILE, D0x_WRFOUT."
say ""
say "  Lalu:  cd $CAMXROOT"
say "         bash run_camx.sh case.conf --setup-only"
say "         bash run_camx.sh case.conf --test-run --minutes 10"
say "         nohup bash run_camx.sh case.conf >& run.log &"
say ""
say "Log lengkap: $LOG"
