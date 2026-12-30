#!/usr/bin/env bash
# =====================================================================
# build_chem_all.sh — SATU bash: pasang SELURUH toolchain WRF-Chem-upgrade
#   + siapkan SEMUA data (kecuali WACCM yg manual) di mesin Debian/Ubuntu.
#
#   Untuk TEMAN: cukup jalankan berkas ini SEKALI dari dalam kit:
#       bash build_chem_all.sh
#   (butuh internet + hak sudo utk apt; ~1.5-2 jam; ~40 GB disk).
#
#   Rangkaian tahap (tiap tahap dilaporkan PASS/GAGAL, lanjut walau ada yg gagal):
#     1  apt: flex bison unzip python3-numpy python3-netcdf4  (dep chem+converter)
#     2  siapkan tarball WRF (dari kit) -> ~/Build_WRF/
#     3  build WRF-4.6.1-CHEM (MOZCART 112 + KPP)        [build_wrfchem.sh]
#     4  build anthro_emis (emisi antropogenik)          [build_anthro_emis.sh]
#     5  build megan_bio_emiss (biogenik MEGAN)          [build_megan_bio_emiss.sh]
#     6  build mozbc (IC/BC kimia dari WACCM)            [build_mozbc.sh]
#     7  unduh + extract DATA MEGAN (~25 GB)             [download_megan_data.sh]
#     8  konversi EDGAR-2022 (bundel) -> 20 file emisi   [edgar_to_wrfchem.py]
#     9  gelar template .inp ke folder tool
#     10 verifikasi akhir                                [verify_chem_toolchain.sh]
#
#   ASUMSI: mesin sudah bisa build WRF biasa (netCDF/HDF5/MPI/gfortran ada) —
#   teman menjalankan WRF utk met, jadi dep dasar sudah terpasang. Tahap 1
#   hanya menambah yang KHUSUS chem (flex/bison utk KPP) + Python netCDF.
#
#   Lewati tahap berat (mis. mengulang setelah gagal di tengah):
#     SKIP_APT=1  SKIP_MEGAN=1  SKIP_EDGAR=1  bash build_chem_all.sh
# =====================================================================
set -u
KIT="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"; [ -z "$KIT" ] && KIT="$(pwd)"
BUILD="$HOME/Build_WRF"
DATA="$HOME/DATA"
LOG="$KIT/build_chem_all.log"
: > "$LOG"

RESULT=""   # akumulasi "TAHAP<TAB>status"
say(){ echo "$*" | tee -a "$LOG"; }
stage(){ # stage "<judul>" <cmd...>
  local title="$1"; shift
  say ""; say "############################################################"
  say "#  $title"; say "############################################################"
  if "$@" 2>&1 | tee -a "$LOG"; then
    RESULT="$RESULT
  [ OK ] $title"
  else
    RESULT="$RESULT
  [GAGAL] $title  (lihat $LOG)"
  fi
}

say "KIT   = $KIT"
say "BUILD = $BUILD"
say "DATA  = $DATA"
mkdir -p "$BUILD" "$DATA"

# ---- 1. apt (khusus chem + converter) --------------------------------------
apt_step(){
  if [ "${SKIP_APT:-0}" = "1" ]; then echo ">> SKIP_APT=1 -> lewati apt"; return 0; fi
  if ! command -v sudo >/dev/null 2>&1; then echo "!! sudo tak ada; pasang manual: flex bison unzip python3-numpy python3-netcdf4"; return 1; fi
  sudo apt-get update -y && \
  sudo apt-get install -y flex bison unzip csh m4 python3 python3-numpy python3-netcdf4
}
stage "TAHAP 1/10 — apt (flex bison unzip python netCDF)" apt_step

# ---- 2. siapkan tarball WRF utk build_wrfchem.sh ---------------------------
stage_wrf_tarball(){
  local dst="$BUILD/WRFV4.6.1.tar.gz"
  if [ -f "$dst" ] && gzip -t "$dst" 2>/dev/null; then echo ">> tarball WRF sudah ada di $dst"; return 0; fi
  local src="$KIT/src_tarballs/WRFV4.6.1.tar.gz"
  if [ -f "$src" ]; then echo ">> salin $src -> $dst"; cp -f "$src" "$dst"; gzip -t "$dst"; return $?; fi
  echo "!! tarball WRF tak ada di kit ($src) & belum di $dst."
  echo "!! Taruh WRFV4.6.1.tar.gz di kit/src_tarballs/ atau di $BUILD/ lalu ulang."
  return 1
}
stage "TAHAP 2/10 — siapkan tarball WRF" stage_wrf_tarball

# ---- 3..6 build 4 tool ------------------------------------------------------
stage "TAHAP 3/10 — build WRF-Chem (MOZCART+KPP)" bash "$KIT/build_wrfchem.sh"
stage "TAHAP 4/10 — build anthro_emis"            bash "$KIT/build_anthro_emis.sh"
stage "TAHAP 5/10 — build megan_bio_emiss"        bash "$KIT/build_megan_bio_emiss.sh"
stage "TAHAP 6/10 — build mozbc"                  bash "$KIT/build_mozbc.sh"

# ---- 7. data MEGAN ----------------------------------------------------------
megan_step(){
  if [ "${SKIP_MEGAN:-0}" = "1" ]; then echo ">> SKIP_MEGAN=1 -> lewati unduh MEGAN"; return 0; fi
  MEGAN_DIR="$DATA/megan" bash "$KIT/download_megan_data.sh"
}
stage "TAHAP 7/10 — data MEGAN (~25 GB)" megan_step

# ---- 8. konversi EDGAR (bundel) -> emisi MOZART -----------------------------
edgar_step(){
  if [ "${SKIP_EDGAR:-0}" = "1" ]; then echo ">> SKIP_EDGAR=1 -> lewati konversi EDGAR"; return 0; fi
  local ed="$KIT/data/edgar_2022"
  [ -d "$ed" ] || { echo "!! EDGAR bundel tak ada di $ed"; return 1; }
  export EDG_EDGAR_DIR="$ed"
  export EDG_OUT="$DATA/EDGAR2022_MOZART"
  export EDG_YEAR=2022 EDG_PRODUCT=FT2022 EDG_MONTHS=1-12
  echo ">> konversi 12 bulan EDGAR-2022 -> $EDG_OUT (~5.8 GB, 20 file)"
  python3 "$KIT/edgar_to_wrfchem.py"
}
stage "TAHAP 8/10 — konversi EDGAR-2022 -> emisi MOZART" edgar_step

# ---- 9. gelar template .inp ke folder tool ---------------------------------
deploy_inp(){
  local T="$BUILD/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main"
  local A="$T/anthro_emiss/src" G="$T/megan_bio_emiss" MZ="$T/mozbc"; [ -d "$T/mozbc/src" ] && MZ="$T/mozbc/src"
  local n=0
  [ -d "$A" ]  && { cp -f "$KIT/mozcart.inp" "$A/mozcart.inp"  && echo ">> mozcart.inp -> $A"; n=$((n+1)); }
  [ -d "$G" ]  && { cp -f "$KIT/bioemis.inp" "$G/bioemis.inp"  && echo ">> bioemis.inp -> $G"; n=$((n+1)); }
  [ -d "$MZ" ] && { cp -f "$KIT/mozbc.inp"   "$MZ/mozbc.inp"   && echo ">> mozbc.inp   -> $MZ"; n=$((n+1)); }
  [ "$n" -gt 0 ]
}
stage "TAHAP 9/10 — gelar template .inp" deploy_inp

# ---- 10. verifikasi ---------------------------------------------------------
stage "TAHAP 10/10 — verifikasi toolchain" bash "$KIT/verify_chem_toolchain.sh"

# ---- ringkasan --------------------------------------------------------------
say ""
say "############################################################"
say "#  RINGKASAN build_chem_all"
say "############################################################"
say "$RESULT"
say ""
say "LANGKAH MANUAL YANG TERSISA (tak bisa diotomasi):"
say "  A. wrfout: jalankan WRF pakai namelist Jakarta di namelist_templates/"
say "     d01_9km_d02_3km/ (met = urusan Anda). WPS chem: tukar dulu"
say "     GEOGRID.TBL -> GEOGRID.TBL.ARW_CHEM sebelum geogrid.exe."
say "  B. WACCM subset (form acom.ucar.edu/waccm/download.shtml) meliputi d01"
say "     + tanggal, memuat P0/hyam/hybm -> set fn_moz+dir_moz+spc_map di mozbc.inp."
say "  C. Set bulan LAI di bioemis.inp (episode Agustus -> start/end_lai_mnth=8),"
say "     dan data_yrs_offset di mozcart.inp (= tahun_sim - 2022)."
say ""
say "ALUR RUN (setelah A/B/C siap), di folder run berisi wrfinput_d0X:"
say "  real.exe(chem_opt=0) -> anthro_emis<mozcart.inp + megan_bio_emiss<bioemis.inp (+fire_emis)"
say "  -> real.exe(chem_opt=112, chem_in_opt=0) -> mozbc<mozbc.inp -> wrf.exe -> ARWpost"
say ""
say "Log lengkap: $LOG"
