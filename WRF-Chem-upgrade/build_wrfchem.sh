#!/usr/bin/env bash
# =====================================================================
# build_wrfchem.sh — build WRF 4.6.1 dengan CHEM + KPP di folder BARU
#   ~/Build_WRF/WRF-4.6.1-CHEM/   (build ARW/CAMx yang lama TIDAK disentuh)
#
# Prasyarat (Langkah 1, sekali saja): sudo apt install -y flex bison
# Jalankan (dari PowerShell):
#   wsl -d Debian-WRF bash /mnt/c/BuildWRF/WRF-Chem-upgrade/build_wrfchem.sh
#
# LAMA (~30-60 menit). Aman diputus & diulang (extract fresh tiap run).
# Override opsi configure kalau perlu:  CONFIG_OPT=32 (serial) bash build_wrfchem.sh
# Kalau compile gagal karena paralel:   JLEVEL=1  bash build_wrfchem.sh
# =====================================================================
set -u

BUILD="$HOME/Build_WRF"
SRC_TARBALL="$BUILD/WRFV4.6.1.tar.gz"
CHEM_DIR="$BUILD/WRF-4.6.1-CHEM"
CONFIG_OPT="${CONFIG_OPT:-34}"     # 34 = gfortran/gcc (dmpar) — sama dg build ARW
NEST_OPT="${NEST_OPT:-1}"          # 1 = basic nesting
JLEVEL="${JLEVEL:-4}"              # make -j; turunkan ke 1 kalau race-error KPP/chem

echo "###############################################################"
echo "#  BUILD WRF-CHEM 4.6.1   ->  $CHEM_DIR"
echo "#  config opt=$CONFIG_OPT  nesting=$NEST_OPT  make -j$JLEVEL"
echo "###############################################################"

# --- 0. sanity: dependensi ---------------------------------------------------
FAIL=0
for t in flex gfortran mpif90 gcc csh m4 perl make; do
  command -v "$t" >/dev/null 2>&1 || { echo "  FATAL: '$t' MISSING"; FAIL=1; }
done
if ! ls /usr/lib/x86_64-linux-gnu/libfl.a >/dev/null 2>&1; then
  echo "  FATAL: libfl.a MISSING -> jalankan Langkah 1: sudo apt install -y flex bison"; FAIL=1
fi
if ! command -v yacc >/dev/null 2>&1 && ! command -v bison >/dev/null 2>&1; then
  echo "  FATAL: yacc/bison MISSING -> sudo apt install -y bison"; FAIL=1
fi
[ -f "$SRC_TARBALL" ] || { echo "  FATAL: tarball $SRC_TARBALL tidak ada"; FAIL=1; }
[ "$FAIL" = 0 ] || { echo ">> Perbaiki dependensi dulu, lalu ulang."; exit 1; }
echo ">> dependensi OK"

# --- 1. extract fresh --------------------------------------------------------
if [ -d "$CHEM_DIR" ]; then
  OLD="$CHEM_DIR.old-$(date +%Y%m%d-%H%M%S)"
  echo ">> $CHEM_DIR sudah ada -> dipindah ke $OLD"
  mv "$CHEM_DIR" "$OLD"
fi
cd "$BUILD"
echo ">> extract $SRC_TARBALL ..."
rm -rf WRFV4.6.1
tar xzf "$SRC_TARBALL"          # -> WRFV4.6.1/
mv WRFV4.6.1 "$CHEM_DIR"
cd "$CHEM_DIR"
echo ">> tree WRF-Chem di $(pwd)"
# patch bug make_chem_profile (real.exe ke-2 MOZCART SIGSEGV) -- lihat patch_chem_profile.sh
bash "$(dirname "$(readlink -f "$0")")/patch_chem_profile.sh" "$CHEM_DIR" || exit 1

# --- 2. env chem + kpp -------------------------------------------------------
export WRF_EM_CORE=1
export WRF_NMM_CORE=0
export WRF_DA_CORE=0
export WRF_CHEM=1
export WRF_KPP=1
export NETCDF=/usr
export HDF5=/usr/lib/x86_64-linux-gnu/hdf5/serial
export FLEX_LIB_DIR=/usr/lib/x86_64-linux-gnu
export WRFIO_NCD_LARGE_FILE_SUPPORT=1
if command -v yacc >/dev/null 2>&1; then export YACC='yacc -d'; else export YACC='bison -y -d'; fi
export J="-j $JLEVEL"
echo ">> WRF_CHEM=$WRF_CHEM WRF_KPP=$WRF_KPP  YACC='$YACC'  FLEX_LIB_DIR=$FLEX_LIB_DIR"

# --- 3. configure ------------------------------------------------------------
echo ">> ./clean -a ..."
./clean -a >/dev/null 2>&1 || true
echo ">> ./configure (opt $CONFIG_OPT, nest $NEST_OPT) -> configure_chem.log ..."
printf '%s\n%s\n' "$CONFIG_OPT" "$NEST_OPT" | ./configure > configure_chem.log 2>&1
# verifikasi opsi benar (gfortran + dmpar) SEBELUM compile 1 jam
if grep -q 'DM_FC *= *mpif90' configure.wrf 2>/dev/null && grep -qi 'gfortran' configure.wrf 2>/dev/null; then
  echo ">> configure OK: gfortran + dmpar"
else
  echo "!! configure.wrf BUKAN gfortran/dmpar seperti diharapkan."
  echo "!! Cek menu di configure_chem.log, lalu ulang dg CONFIG_OPT=<nomor benar>."
  grep -iE 'gfortran|dmpar' configure_chem.log | head -20
  exit 1
fi

# --- 4. compile em_real ------------------------------------------------------
echo ">> ./compile em_real  (LAMA ~30-60 mnt; log -> compile_chem.log) ..."
echo ">>   mulai: $(date)"
./compile em_real > compile_chem.log 2>&1
echo ">>   selesai: $(date)"

# --- 5. verifikasi (WRF ./compile sering exit 0 walau gagal -> cek exe) -------
echo
echo "=================== HASIL ==================="
ls -lh main/*.exe 2>/dev/null
if [ -x main/wrf.exe ] && [ -x main/real.exe ]; then
  NCHEM=$(nm main/wrf.exe 2>/dev/null | grep -ic 'emissions_driver\|mozcart\|kpp')
  echo ">> SUKSES: real.exe + wrf.exe terbentuk."
  echo ">> modul kimia dlm wrf.exe (harus >0): $NCHEM"
  echo ">> LANGKAH BERIKUT: build anthro_emis + siapkan namelist WPS(ARW_CHEM)."
else
  echo ">> GAGAL: exe tidak lengkap. Ekor compile_chem.log:"
  tail -40 compile_chem.log
  exit 1
fi
echo "============================================="
