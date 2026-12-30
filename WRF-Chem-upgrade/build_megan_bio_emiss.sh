#!/usr/bin/env bash
# =====================================================================
# build_megan_bio_emiss.sh — build megan_bio_emiss (NCAR WRF-Chem Tools)
#   repo (sudah ada): ~/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main
#   exe -> .../megan_bio_emiss/megan_bio_emiss
#
# Pola build = sama dg anthro_emis (footgun Debian: FC=pgf90 default,
# -lnetcdff tak terdeteksi multiarch, gfortran14 arg-mismatch).
# Jalankan: bash /mnt/c/BuildWRF/WRF-Chem-upgrade/build_megan_bio_emiss.sh
# =====================================================================
set -u
M="$HOME/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/megan_bio_emiss"
[ -d "$M" ] || { echo "FATAL: $M tidak ada (jalankan build_anthro_emis.sh dulu utk unduh repo)"; exit 1; }
cd "$M"

export FC=gfortran
export NETCDF_DIR=/usr

echo ">> clean *.o *.mod + exe lama ..."
rm -f *.o *.mod megan_bio_emiss megan_xform surfdata_xform 2>/dev/null

echo ">> make megan_bio_emiss (gfortran + -fallow-argument-mismatch + paksa netcdff) ..."
make megan_bio_emiss FC=gfortran F90=gfortran NETCDF_DIR=/usr \
     FFLAGS="-g -ffree-line-length-none -fallow-argument-mismatch" \
     AR_LIBS="-lnetcdff -lnetcdf" > build_megan.log 2>&1

echo
echo "=================== HASIL ==================="
if [ -x megan_bio_emiss ]; then
  ls -lh megan_bio_emiss
  file megan_bio_emiss 2>/dev/null
  echo ">> SUKSES: $M/megan_bio_emiss"
  echo ">> CATATAN: perlu DATA input MEGAN (transformed 30sec) di run-time (unduh menyusul)."
else
  echo ">> GAGAL. Ekor build_megan.log:"
  tail -40 build_megan.log
  exit 1
fi
echo "============================================="
