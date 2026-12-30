#!/usr/bin/env bash
# =====================================================================
# build_wes_coldens.sh — build exo_coldens + wesely (NCAR WRF-Chem Tools, folder wes_coldens)
#   WAJIB untuk kimia MOZART/MOZCART (chem_opt 112):
#     wesely      -> wrf_season_wes_usgs_d0X.nc  (deposisi kering Wesely; dibuka module_dep_simple)
#     exo_coldens -> exo_coldens_d0X              (kolom O2/O3 di atas model untuk fotolisis)
#   Keduanya membaca wrfinput_d0X (hasil real.exe ke-1) + data bawaan di folder wes_coldens.
# Pola build sama dg mozbc/fire_emis: Makefile memakai AR_FILES (bukan AR_LIBS).
# Jalankan: bash /mnt/c/BuildWRF/WRF-Chem-upgrade/build_wes_coldens.sh
# =====================================================================
set -u
W="$HOME/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/wes_coldens"
[ -d "$W" ] || { echo "FATAL: $W tidak ada (jalankan build_anthro_emis.sh dulu utk unduh repo)"; exit 1; }
cd "$W"
echo "############ BUILD exo_coldens + wesely ############"
rm -f *.o *.mod exo_coldens wesely 2>/dev/null
for t in exo_coldens wesely; do
  rm -f *.o *.mod
  make "$t" FC=gfortran NETCDF_DIR=/usr \
       FFLAGS="-g -ffree-line-length-none -fallow-argument-mismatch" \
       AR_FILES="-lnetcdff -lnetcdf" >> build_wes_coldens.log 2>&1
done
echo
echo "=================== HASIL ==================="
ok=1
for t in exo_coldens wesely; do
  if [ -x "$t" ]; then ls -lh "$t"; else echo ">> GAGAL: $t"; ok=0; fi
done
if [ "$ok" = 1 ]; then
  echo ">> SUKSES: $W/{exo_coldens,wesely}"
  echo ">> data bawaan: $(ls "$W"/*.nc | tr '\n' ' ')"
else
  echo ">> Ekor build_wes_coldens.log:"; tail -40 build_wes_coldens.log
  echo ">> (kirim ekor log ini ke Claude untuk diagnosa)"; exit 1
fi
echo "============================================="
