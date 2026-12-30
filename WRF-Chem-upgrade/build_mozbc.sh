#!/usr/bin/env bash
# =====================================================================
# build_mozbc.sh — build mozbc (NCAR WRF-Chem Tools)
#   repo (sudah ada dari build_anthro_emis.sh):
#     ~/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/mozbc
#   exe -> .../mozbc/mozbc
#
# mozbc = penyiap IC/BC KIMIA: baca model global (WACCM/CAM-chem/MOZART),
#         perbarui wrfinput_d0X + wrfbdy_d01 (analog MOZART2CAMx di CAMx).
#         Dipakai saat have_bcs_chem=.true. (pivot 2026-07-11).
#
# Pola build = sama dg anthro_emis / megan_bio_emiss (footgun Debian:
#   FC=pgf90 default, -lnetcdff tak terdeteksi multiarch, gfortran14
#   arg-mismatch).
# Jalankan: bash /mnt/c/BuildWRF/WRF-Chem-upgrade/build_mozbc.sh
# =====================================================================
set -u
REPO="$HOME/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main"
M="$REPO/mozbc"
[ -d "$M" ] || { echo "FATAL: $M tidak ada (jalankan build_anthro_emis.sh dulu utk unduh repo)"; exit 1; }

# Beberapa rilis menaruh source di mozbc/src, sebagian langsung di mozbc/.
SRC="$M"
[ -d "$M/src" ] && SRC="$M/src"
cd "$SRC"
echo "############ BUILD mozbc ############"
echo ">> source: $SRC"

export FC=gfortran
export NETCDF_DIR=/usr
GF_FFLAGS="-g -ffree-line-length-none -fallow-argument-mismatch"
FORCE_LIBS="-lnetcdff -lnetcdf"

echo ">> clean *.o *.mod + exe lama ..."
rm -f *.o *.mod mozbc 2>/dev/null

# make_mozbc (csh) DILEWATI: FC default pgf90 + deteksi -lnetcdff via (NB: Makefile mozbc pakai AR_FILES, bukan AR_LIBS)
# /usr/lib/libnetcdff.a (tak ada di multiarch). Panggil make langsung.
echo ">> make mozbc (gfortran + -fallow-argument-mismatch + paksa netcdff) ..."
make mozbc FC=gfortran F90=gfortran NETCDF_DIR=/usr \
     FFLAGS="$GF_FFLAGS" AR_LIBS="$FORCE_LIBS" AR_FILES="$FORCE_LIBS" > build_mozbc.log 2>&1

# Fallback: sebagian Makefile tak punya target bernama 'mozbc' -> make polos.
if [ ! -x mozbc ]; then
  echo ">> target 'mozbc' gagal/tak ada -> coba 'make' polos ..."
  rm -f *.o *.mod 2>/dev/null
  make FC=gfortran F90=gfortran NETCDF_DIR=/usr \
       FFLAGS="$GF_FFLAGS" AR_LIBS="$FORCE_LIBS" AR_FILES="$FORCE_LIBS" >> build_mozbc.log 2>&1
fi

echo
echo "=================== HASIL ==================="
if [ -x mozbc ]; then
  ls -lh mozbc
  file mozbc 2>/dev/null
  echo ">> SUKSES: $SRC/mozbc"
  echo ">> template namelist contoh (MOZCART) biasanya ada di repo ini juga:"
  ls "$M"/*.inp "$SRC"/*.inp 2>/dev/null | head
  echo ">> Pakai template siap-pakai kita: /mnt/c/BuildWRF/WRF-Chem-upgrade/mozbc.inp"
  echo ">> LANGKAH BERIKUT: unduh WACCM/CAM-chem utk episode (13-16 Agu 2023),"
  echo ">>   set fn_moz + dir_moz + spc_map di mozbc.inp, lalu: ./mozbc < mozbc.inp"
else
  echo ">> GAGAL. Ekor build_mozbc.log:"
  tail -40 build_mozbc.log
  echo ">> (kirim ekor log ini ke Claude untuk diagnosa; laporkan juga nama target di Makefile)"
  exit 1
fi
echo "============================================="
