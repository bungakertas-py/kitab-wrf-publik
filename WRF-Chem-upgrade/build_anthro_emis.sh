#!/usr/bin/env bash
# =====================================================================
# build_anthro_emis.sh — unduh + build anthro_emis (NCAR WRF-Chem Tools)
#   repo : https://github.com/NCAR/WRF-Chem-Preprocessing-Tools
#   tools -> ~/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools/
#   exe  -> .../anthro_emiss/src/anthro_emis
#
# Jalankan (di dalam Debian-WRF, atau via `wsl -d Debian-WRF bash ...`):
#   bash /mnt/c/BuildWRF/WRF-Chem-upgrade/build_anthro_emis.sh
#
# Butuh internet. Ringan (~beberapa menit). Idempotent (repo di-refresh).
# =====================================================================
set -u

TOOLS="$HOME/Build_WRF/WRF-Chem-Tools"
REPO_URL="https://github.com/NCAR/WRF-Chem-Preprocessing-Tools.git"
TARBALL_URL="https://github.com/NCAR/WRF-Chem-Preprocessing-Tools/archive/refs/heads/main.tar.gz"

echo "############ BUILD anthro_emis ############"
mkdir -p "$TOOLS"
cd "$TOOLS"

# --- 0. OFFLINE: pakai tarball repo yg dibundel di kit bila ada --------------
KIT="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"; [ -z "$KIT" ] && KIT="$(pwd)"
REPO=""
for lt in "$KIT/src_tarballs/wrfchem_tools.tar.gz" "$KIT/wrfchem_tools.tar.gz"; do
  [ -s "$lt" ] || continue
  echo ">> [offline] extract repo tool dari kit: $lt"
  rm -rf WRF-Chem-Preprocessing-Tools-main WRF-Chem-Preprocessing-Tools
  tar xzf "$lt" && REPO="$TOOLS/$(tar tzf "$lt" 2>/dev/null | head -1 | cut -d/ -f1)"
  break
done

# --- 1. unduh repo (git -> wget -> curl) bila belum ada dari kit -------------
if [ -z "$REPO" ] && command -v git >/dev/null 2>&1; then
  echo ">> git clone (depth 1) ..."
  rm -rf WRF-Chem-Preprocessing-Tools
  if git clone --depth 1 "$REPO_URL" >/dev/null 2>&1; then
    REPO="$TOOLS/WRF-Chem-Preprocessing-Tools"
  fi
fi
if [ -z "$REPO" ]; then
  echo ">> git gagal/tak ada -> unduh tarball ..."
  rm -f tools.tar.gz; rm -rf WRF-Chem-Preprocessing-Tools-main
  if command -v wget >/dev/null 2>&1; then
    wget -q -O tools.tar.gz "$TARBALL_URL"
  else
    curl -fsSL -o tools.tar.gz "$TARBALL_URL"
  fi
  tar xzf tools.tar.gz && REPO="$TOOLS/WRF-Chem-Preprocessing-Tools-main"
fi
SRC="$REPO/anthro_emiss/src"
[ -d "$SRC" ] || { echo "FATAL: folder $SRC tidak ada (unduh gagal?)"; exit 1; }
echo ">> source: $SRC"
cd "$SRC"

# --- 2. env & flags ----------------------------------------------------------
export FC=gfortran
export NETCDF_DIR=/usr
GF_FFLAGS="-g -ffree-line-length-none -fallow-argument-mismatch"
FORCE_LIBS="-lnetcdff -lnetcdf"
echo ">> FC=$FC  NETCDF_DIR=$NETCDF_DIR"

# --- 3. build: make langsung dg override penuh -------------------------------
#   make_anthro DILEWATI: (a) default FC=pgf90 (tak ada), (b) deteksi -lnetcdff
#   via /usr/lib/libnetcdff.a gagal di Debian multiarch, (c) tak menyertakan
#   -fallow-argument-mismatch (gfortran14 -> "Rank mismatch" fatal).
echo ">> clean *.o *.mod (cegah built-in rule 'm2c' dari .mod sisa) ..."
rm -f *.o *.mod anthro_emis 2>/dev/null
echo ">> make (gfortran + -fallow-argument-mismatch + paksa -lnetcdff -lnetcdf) ..."
make FC=gfortran F90=gfortran NETCDF_DIR=/usr \
     FFLAGS="$GF_FFLAGS" AR_LIBS="$FORCE_LIBS" \
     > build_anthro.log 2>&1

# --- 5. verifikasi -----------------------------------------------------------
echo
echo "=================== HASIL ==================="
if [ -x anthro_emis ]; then
  ls -lh anthro_emis
  file anthro_emis 2>/dev/null
  echo ">> SUKSES: $SRC/anthro_emis"
  echo ">> template namelist tersedia: $SRC/mozcart.inp (+ README.mozcart.inp)"
  echo ">> LANGKAH BERIKUT: Tahap 2 baseline run (WPS ARW_CHEM -> real chem_opt=0 -> anthro_emis)."
else
  echo ">> GAGAL. Ekor build_anthro.log:"
  tail -40 build_anthro.log
  echo ">> (kirim ekor log ini ke Claude untuk diagnosa)"
  exit 1
fi
echo "============================================="
