#!/bin/bash
# =====================================================================
#  pasang_hydro_offline.sh -- build WRF-Hydro v5.3.0 STANDALONE (offline, Noah-MP), TERPISAH dari WRF
#
#  Hasil : ~/Build_WRF/WRF-Hydro-5.3.0-offline/run/wrf_hydro_NoahMP.exe   (run -> trunk/NDHMS/Run)
#          + tabel *.TBL dan templat namelist.hrldas / hydro.namelist di folder run yang sama
#          run/wrf_hydro.exe = tautan bawaan NCAR ke wrf_hydro_NoahMP.exe (run: mpirun -np N ./wrf_hydro.exe)
#  Opsi compile SAMA dengan coupled (pasang_hydro.sh): WRF_HYDRO=1, HYDRO_D=0, SPATIAL_SOIL=0,
#  NUDGING=0 (= template/setEnvar.sh) -> HYDRO_RST offline cocok untuk run coupled WRF-4.6.1-Hydro.
#  Tag v5.3.0 = kode Hydro di WRF 4.6.1 (v5.3.0-WRFv4.5) minus perapian kode (dicek 29 Des 2026).
#
#  Script HANYA build. Folder kerja, forcing, namelist, dan run dikerjakan pengguna sendiri.
#  Pakai:  bash ~/BuildWRF/WRF-ALL/pasang_hydro_offline.sh
#  netCDF lain:  NETCDF_INC=/path/include NETCDF_LIB=/path/lib bash pasang_hydro_offline.sh
#  TAMBALAN bug v5.3.0 (30 Des 2026): Data_Rec/rt_include.inc mendeklarasikan ov_rough(50), tetapi lsm_input
#  menyebarkannya dengan mpp_land_bcast_real(leng=100) -> rank selain 0 menimpa memori di sebelahnya -> crash
#  multi-proses (opal_convertor_unpack di get_dist_lsm) setiap kali hydro2dtbl.nc DIBUAT (run pertama). -> ov_rough(100).
#  Terbukti 30 Des: tanpa tambalan np 10 crash (kode 139) hanya saat hydro2dtbl.nc dibuat; jalur shared memory OpenMPI
#  aman (pembungkus btl self,tcp lama TIDAK diperlukan, dibuang).
#  Build lama tanpa tambalan, perbarui di tempat (namelist & *.TBL di run dicadangkan lalu dikembalikan):
#         PERBARUI=1 bash pasang_hydro_offline.sh
# =====================================================================
set -u
VER=5.3.0
B="$HOME/Build_WRF"
O="$B/WRF-Hydro-$VER-offline"
TMP="$B/wrf_hydro_nwm_public-$VER"                     # folder ekstrak sementara (nama bawaan tarball)
TB="$B/wrf_hydro_nwm_public-$VER.tar.gz"
URL="https://github.com/NCAR/wrf_hydro_nwm_public/archive/refs/tags/v$VER.tar.gz"
LOG="$B/pasang_hydro_offline.log"
export PATH="$PATH:/usr/sbin:/sbin"
export NETCDF_INC="${NETCDF_INC:-/usr/include}" NETCDF_LIB="${NETCDF_LIB:-/usr/lib/x86_64-linux-gnu}"
mkdir -p "$B"
exec > >(tee "$LOG") 2>&1
TANDA="$O/.tambalan_ov_rough"

tambal() {  # dijalankan di trunk/NDHMS
  sed -i 's/ov_rough(50)/ov_rough(100)/' Data_Rec/rt_include.inc
  grep -q 'ov_rough(100)' Data_Rec/rt_include.inc || { echo "!! tambalan ov_rough gagal (cek Data_Rec/rt_include.inc)"; return 1; }
  echo "  tambalan ov_rough(100) terpasang"
}

if [ -x "$O/run/wrf_hydro_NoahMP.exe" ]; then
  if [ -e "$TANDA" ]; then echo "  ada, dilewati: $O/run/wrf_hydro_NoahMP.exe (sudah ditambal)"; exit 0; fi
  if [ "${PERBARUI:-0}" != 1 ]; then
    echo "!! $O sudah ada tetapi BELUM ditambal (ov_rough): run multi-proses crash saat hydro2dtbl.nc dibuat."
    echo "   Perbarui di tempat:  PERBARUI=1 bash $0"
    echo "   (sementara aman bila DOMAIN/hydro2dtbl.nc sudah ada, atau run pertama pakai -np 1)"
    exit 0
  fi
  cd "$O/trunk/NDHMS" || exit 1
  CAD="$O/cadangan_run_$(date +%Y%m%d%H%M).tar.gz"
  # compile_offline_NoahMP.sh: make clean + rm Run/*TBL Run/*namelist* + salin templat NCAR -> cadangkan dulu
  (cd Run && tar -czf "$CAD" $(ls -d *namelist* *.TBL 2>/dev/null)) || { echo "!! gagal mencadangkan Run/"; exit 1; }
  echo "  cadangan isi run: $CAD"
  tambal || exit 1
  ./compile_offline_NoahMP.sh template/setEnvar.sh > compile_offline.log 2>&1
  [ -x Run/wrf_hydro_NoahMP.exe ] || { echo "!! GAGAL compile ulang: lihat $O/trunk/NDHMS/compile_offline.log (cadangan: $CAD)"; exit 1; }
  tar -xzf "$CAD" -C Run --unlink-first || { echo "!! gagal mengembalikan isi run dari $CAD"; exit 1; }
  touch "$TANDA"
  echo "================ DIPERBARUI (ditambal) ================"
  ls -l "$O/run/wrf_hydro_NoahMP.exe" "$O/run/wrf_hydro.exe"; exit 0
fi

# ---- prasyarat (dipasang kit build WRF) ----
for c in mpif90 gfortran make wget tar; do
  command -v "$c" >/dev/null || { echo "!! '$c' tidak ada (build WRF dengan kit dulu)"; exit 1; }
done
[ -e "$NETCDF_LIB/libnetcdff.so" ] || [ -e "$NETCDF_LIB/libnetcdff.a" ] \
  || { echo "!! libnetcdff tidak ada di $NETCDF_LIB (atur NETCDF_LIB)"; exit 1; }
[ -e "$NETCDF_INC/netcdf.mod" ] || { echo "!! netcdf.mod tidak ada di $NETCDF_INC (atur NETCDF_INC)"; exit 1; }

# ---- source ----
cd "$B" || exit 1
if [ ! -s "$TB" ]; then
  echo "  unduh $URL"
  wget -q "$URL" -O "$TB" || { rm -f "$TB"; echo "!! gagal unduh source"; exit 1; }
fi
rm -rf "$TMP"                                           # sisa ekstrak gagal sebelumnya (dibuat script ini)
tar -xzf "$TB" || { echo "!! tarball rusak: hapus $TB lalu ulangi"; exit 1; }
cd "$TMP/trunk/NDHMS" || exit 1
echo "  versi: $(cat .version)"
tambal || exit 1

# ---- configure (2 = gfort, MPI) ----
./configure 2 || exit 1
# NETCDFLIB: configure hanya menulis -lnetcdf bila libnetcdff.a tak ada -> tulis ulang lengkap
sed -i '/^NETCDFLIB/d' macros
echo "NETCDFLIB       =       -L$NETCDF_LIB -lnetcdff -lnetcdf" >> macros
# MPP/mpp_land.F memakai mpif.h: gfortran >= 10 menolak beda tipe argumen MPI tanpa flag ini
sed -i 's/^\(F90FLAGS *=.*\)$/\1 -fallow-argument-mismatch/' macros
grep -E "^(F90FLAGS|NETCDFINC|NETCDFLIB|COMPILER90)" macros

# ---- compile (serial, beberapa menit) ----
./compile_offline_NoahMP.sh template/setEnvar.sh > compile_offline.log 2>&1
tail -15 compile_offline.log
if [ ! -x Run/wrf_hydro_NoahMP.exe ]; then
  echo "!! GAGAL build: lihat $TMP/trunk/NDHMS/compile_offline.log"
  grep -nE "Error|error:" compile_offline.log | head -20
  exit 1
fi

# ---- pindah ke folder tetap ----
cd "$B" || exit 1
if [ -d "$O" ]; then mv "$O" "$O-lama-$(date +%Y%m%d%H%M)" && echo "  folder lama dipindah: $O-lama-*"; fi
mv "$TMP" "$O" || exit 1
ln -sfn trunk/NDHMS/Run "$O/run"

touch "$TANDA"

echo
echo "================ BERHASIL ================"
ls -l "$O/run/wrf_hydro_NoahMP.exe" "$O/run/wrf_hydro.exe"
ls "$O/run"
echo "Folder run offline: $O/run"
