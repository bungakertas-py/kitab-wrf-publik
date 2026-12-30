#!/usr/bin/env bash
# =====================================================================
# verify_chem_toolchain.sh — cek KELENGKAPAN toolchain WRF-Chem di box
#   Satu ringkasan OK / GAGAL / WARN (gaya tools/verify_kit.sh).
#   READ-ONLY: tidak menulis/mengubah apa pun.
#
# Jalankan: bash /mnt/c/BuildWRF/WRF-Chem-upgrade/verify_chem_toolchain.sh
# Override path (mis. di server kampus, home beda):
#   BUILD=~/Build_WRF DATA=~/DATA bash verify_chem_toolchain.sh
# =====================================================================
set -u
BUILD="${BUILD:-$HOME/Build_WRF}"
DATA="${DATA:-$HOME/DATA}"
CHEM="${CHEM:-$BUILD/WRF-4.6.1-CHEM}"
TOOLS="${TOOLS:-$BUILD/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main}"
DEV="${DEV:-/mnt/c/BuildWRF/WRF-Chem-upgrade}"

OK=0; BAD=0; WARN=0
ok()   { echo "  [ OK ] $1"; OK=$((OK+1)); }
bad()  { echo "  [FAIL] $1"; BAD=$((BAD+1)); }
warn() { echo "  [WARN] $1"; WARN=$((WARN+1)); }
have() { [ -x "$1" ]; }

echo "############################################################"
echo "#  VERIFIKASI TOOLCHAIN WRF-CHEM"
echo "#  BUILD=$BUILD"
echo "#  DATA =$DATA"
echo "############################################################"

echo; echo "== [1] WRF-Chem (real+wrf, CHEM+KPP) =="
if have "$CHEM/main/wrf.exe" && have "$CHEM/main/real.exe"; then
  ok "wrf.exe + real.exe ada ($CHEM/main)"
  NOBJ=$(find "$CHEM/chem" -name '*.o' 2>/dev/null | wc -l)
  [ "$NOBJ" -gt 0 ] && ok "chem/*.o ter-compile ($NOBJ file)" || bad "chem/*.o kosong -> WRF_CHEM tak aktif?"
  NK=$(nm "$CHEM/main/wrf.exe" 2>/dev/null | grep -ic 'emissions_driver\|mozcart\|kpp\|wkppc')
  [ "$NK" -gt 0 ] && ok "modul kimia/KPP ter-link di wrf.exe ($NK simbol)" || bad "wrf.exe tanpa modul kimia (build ARW polos?)"
else
  bad "wrf.exe/real.exe TIDAK ada -> jalankan build_wrfchem.sh"
fi

echo; echo "== [2] anthro_emis =="
A="$TOOLS/anthro_emiss/src/anthro_emis"
have "$A" && ok "anthro_emis ($A)" || bad "anthro_emis tak ada -> build_anthro_emis.sh"

echo; echo "== [3] megan_bio_emiss =="
G="$TOOLS/megan_bio_emiss/megan_bio_emiss"
have "$G" && ok "megan_bio_emiss ($G)" || bad "megan_bio_emiss tak ada -> build_megan_bio_emiss.sh"

echo; echo "== [4] mozbc (IC/BC kimia) =="
MZ="$TOOLS/mozbc/mozbc"; [ -x "$TOOLS/mozbc/src/mozbc" ] && MZ="$TOOLS/mozbc/src/mozbc"
have "$MZ" && ok "mozbc ($MZ)" || bad "mozbc tak ada -> build_mozbc.sh"

echo; echo "== [4b] fire_emis (kebakaran FINN) =="
FE="$TOOLS/fire_emiss/src/fire_emis"
have "$FE" && ok "fire_emis ($FE)" || warn "fire_emis tak ada -> build_fire_emis.sh (hanya perlu bila fire dipakai)"

echo; echo "== [5] template namelist (.inp) di dev =="
for f in mozcart.inp bioemis.inp mozbc.inp; do
  [ -f "$DEV/$f" ] && ok "$f ada" || bad "$f hilang di $DEV"
done

echo; echo "== [6] emisi antropogenik EDGAR-2022 -> MOZART =="
ED="$DATA/EDGAR2022_MOZART"
if [ -d "$ED" ]; then
  NE=$(ls "$ED"/EDGAR_2022_emi_*.0.1x0.1.nc 2>/dev/null | wc -l)
  [ "$NE" -ge 23 ] && ok "file EDGAR_2022_emi_*.nc = $NE (target 23)" \
                   || warn "file EDGAR_2022_emi_*.nc baru $NE/23 -> bash ~/DATA/EDGAR2022_MOZART/buat_edgar_mozcart.sh"
else
  warn "$ED belum ada -> bash ~/DATA/EDGAR2022_MOZART/buat_edgar_mozcart.sh"
fi

echo; echo "== [7] data MEGAN (biogenik, *_30sec.nc) =="
MG="$DATA/megan"
if [ -d "$MG" ]; then
  NM=$(ls "$MG"/*_30sec.nc 2>/dev/null | wc -l)
  [ "$NM" -ge 15 ] && ok "file MEGAN *_30sec.nc = $NM" \
                   || warn "MEGAN *_30sec.nc baru $NM (target ~19) -> extract ulang megan.data.tar.gz"
else
  warn "$MG belum ada -> download_megan_data.sh"
fi

echo; echo "== [8] WPS GEOGRID.TBL.ARW_CHEM =="
WPS=$(ls -d "$BUILD"/WPS-* 2>/dev/null | head -1)
if [ -n "${WPS:-}" ] && [ -f "$WPS/geogrid/GEOGRID.TBL.ARW_CHEM" ]; then
  ok "GEOGRID.TBL.ARW_CHEM ($WPS/geogrid)"
else
  warn "GEOGRID.TBL.ARW_CHEM tak ditemukan (perlu utk geogrid chem)"
fi

echo
echo "############################################################"
echo "#  RINGKASAN:  OK=$OK  GAGAL=$BAD  WARN=$WARN"
if [ "$BAD" -eq 0 ]; then
  echo "#  -> Toolchain INTI lengkap. WARN = data/opsi bisa disiapkan per-episode."
else
  echo "#  -> Ada $BAD komponen INTI hilang; lihat [FAIL] di atas."
fi
echo "############################################################"
[ "$BAD" -eq 0 ]
