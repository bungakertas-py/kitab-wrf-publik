#!/usr/bin/env bash
# =====================================================================
# patch_chem_profile.sh — perbaiki bug WRF-Chem 4.6.1 di real.exe untuk MOZCART (chem_opt=112) dkk.
#
# Gejala : real.exe KE-2 (chem_opt=112, chem_in_opt=0) SIGSEGV di
#          __module_input_chem_data_MOD_make_chem_profile ("STARTING WITH BACKGROUND CHEMISTRY"),
#          tetap crash walau ulimit -s unlimited; makin mungkin pada domain/patch besar.
# Sebab  : chem/module_input_chem_data.F -- setup_gasprofile_maps TIDAK mengisi peta profil (iref/fracref)
#          untuk MOZART/MOZCART ("nothing done for mozcart_kpp"), tapi make_chem_profile tetap memakai
#          is=iref(l-1)=0 -> membaca stor(:,:,:,0) di luar batas array.
# Patch  : spesies tanpa peta (is di luar 1..lo) diisi 0 lalu dilewati. Profil latar ini toh ditimpa mozbc
#          (IC/BC WACCM). Mekanisme lain (RADM/RACM/CBMZ, peta terisi) tidak berubah.
# Pakai  : bash patch_chem_profile.sh [folder WRF-Chem]   (bawaan ~/Build_WRF/WRF-4.6.1-CHEM). Idempoten.
#          Dipanggil otomatis oleh build_wrfchem.sh. Pada build yang SUDAH jadi: jalankan, lalu compile ulang
#          (lihat pesan di akhir).
# =====================================================================
set -eu
DIR="${1:-$HOME/Build_WRF/WRF-4.6.1-CHEM}"
F="$DIR/chem/module_input_chem_data.F"
[ -f "$F" ] || { echo "!! $F tidak ada"; exit 1; }
if grep -q "PATCH-BuildWRF make_chem_profile" "$F"; then echo ">> patch make_chem_profile sudah terpasang: $F"; exit 0; fi

perl -0pi -e '
  s{(SUBROUTINE make_chem_profile.*?\n(\s*)is=iref\(l-1\)[ \t]*\n)}{$1$2IF ( is < 1 .OR. is > lo ) THEN   ! PATCH-BuildWRF make_chem_profile: peta kosong (MOZCART dll) -> 0, ditimpa mozbc\n$2   chem(nx1:nx2,nz1:nz2,ny1:ny2,l) = 0.\n$2   CYCLE\n$2ENDIF\n}s
' "$F"

if grep -q "PATCH-BuildWRF make_chem_profile" "$F"; then
  echo ">> patch terpasang di $F:"
  grep -n -B1 -A4 "PATCH-BuildWRF make_chem_profile" "$F"
  echo ">> Bila WRF-Chem SUDAH ter-compile: cd $DIR && export WRF_CHEM=1 WRF_KPP=1 WRF_EM_CORE=1 NETCDF=/usr \\"
  echo "     FLEX_LIB_DIR=/usr/lib/x86_64-linux-gnu YACC='yacc -d' J='-j 8' && ./compile em_real > compile_patch.log 2>&1"
  echo "!! PERHATIAN: ./compile em_real MENGGANTI run/namelist.input dg namelist contoh WRF (kasus 2019-09-04)."
  echo "   Namelist kita dicadangkan otomatis -> sesudah compile: cd run && cp \$(ls -t namelist.input.backup.* | head -1) namelist.input"
else
  echo "!! pola 'is=iref(l-1)' di make_chem_profile tidak ditemukan -- source berbeda versi? Patch TIDAK dipasang."; exit 1
fi
