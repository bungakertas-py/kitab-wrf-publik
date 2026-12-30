#!/usr/bin/env bash
# =====================================================================
# build_fire_emis.sh — build fire_emis (NCAR WRF-Chem Tools; emisi kebakaran FINN)
#   repo (sudah ada dari build_anthro_emis.sh):
#     ~/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/fire_emiss/src
#   exe -> .../fire_emiss/src/fire_emis   (contoh .inp di .../fire_emiss/run)
#
# fire_emis: data FINN (teks harian) -> wrffirechemi_d0X_<tanggal> (auxinput7),
#   dipakai wrf.exe bila biomass_burn_opt=2 (MOZCART).
# Pola build = sama dg anthro/megan/mozbc, TAPI Makefile ini memakai AR_FILES
#   (bukan AR_LIBS) dan butuh CC=gcc utk 2 file C (PolyUtils.c, hires_timer.c).
# Jalankan: bash /mnt/c/BuildWRF/WRF-Chem-upgrade/build_fire_emis.sh
# =====================================================================
set -u
SRC="$HOME/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/fire_emiss/src"
[ -d "$SRC" ] || { echo "FATAL: $SRC tidak ada (jalankan build_anthro_emis.sh dulu utk unduh repo)"; exit 1; }
cd "$SRC"
echo "############ BUILD fire_emis ############"
echo ">> source: $SRC"

# Bawaan max_files = 5 -> fire.inp > 5 hari (fire_filename(6)) gagal "failed to read namelist; error = 5010".
# Naikkan ke 366 (setahun) -> praktis berapa pun hari FINN. Konstanta compile-time: cukup sekali saat build. Idempoten.
sed -i 's/\(integer, parameter :: max_files *= *\)[0-9]*/\1366/' fire_emis.f90 fire_emis.base.f90
echo ">> max_files: $(grep -ho 'max_files *= *[0-9]*' fire_emis.f90 | head -1)"

echo ">> clean *.o *.mod + exe lama ..."
rm -f *.o *.mod fire_emis 2>/dev/null

echo ">> make (gfortran + gcc + -fallow-argument-mismatch + paksa netcdff) ..."
make FC=gfortran CC=gcc NETCDF_DIR=/usr \
     FFLAGS="-g -O0 -ffree-line-length-none -fallow-argument-mismatch" \
     CCFLAGS="-O2 -std=c99 -g" \
     AR_FILES="-lnetcdff -lnetcdf" > build_fire.log 2>&1

echo
echo "=================== HASIL ==================="
if [ -x fire_emis ]; then
  ls -lh fire_emis
  echo ">> SUKSES: $SRC/fire_emis"
  echo ">> contoh namelist: $(ls ../run/*.inp 2>/dev/null | tr '\n' ' ')"
else
  echo ">> GAGAL. Ekor build_fire.log:"
  tail -40 build_fire.log
  echo ">> (kirim ekor log ini ke Claude untuk diagnosa)"
  exit 1
fi
echo "============================================="
