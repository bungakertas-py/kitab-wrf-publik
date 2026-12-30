#!/usr/bin/env bash
# recon_wrfchem.sh — inventarisasi read-only untuk upgrade WRF-Chem EDGAR 2010->2022
# Jalankan (dari Windows):
#   wsl -d Debian-WRF bash /mnt/c/BuildWRF/WRF-Chem-upgrade/recon_wrfchem.sh
# TIDAK mengubah apa pun (hanya find/grep/ncdump -h).
set +e

# Lokasi pencarian. Tambah path lain di sini kalau WRF-Chem ada di tempat berbeda.
ROOTS="/home /mnt/d"

echo "==================================================================="
echo " RECON WRF-CHEM  (read-only)   roots: $ROOTS"
echo "==================================================================="

echo
echo "### 1. registry.chem (menentukan versi WRF-Chem + arti chem_opt) ###"
REGS=$(find $ROOTS -maxdepth 7 -name registry.chem 2>/dev/null)
echo "${REGS:-  (tidak ketemu)}"

echo
echo "### 2. Arti chem_opt==301 di tiap registry.chem ###"
for r in $REGS; do
  echo "--- $r"
  grep -nE 'chem_opt[[:space:]]*==[[:space:]]*301' "$r" 2>/dev/null | head -5
done

echo
echo "### 3. Executable anthro_emis / megan_bio_emiss / real.exe / wrf.exe ###"
find $ROOTS -maxdepth 7 \( -name 'anthro_emis' -o -name 'megan_bio_emiss' \
  -o -name 'real.exe' -o -name 'wrf.exe' \) -type f 2>/dev/null

echo
echo "### 4. Data EDGAR-HTAP 2010 lama (target format konversi) ###"
HTAP=$(find $ROOTS -maxdepth 9 -iname 'EDGAR_HTAP_emi_*.nc' 2>/dev/null | head -30)
echo "${HTAP:-  (tidak ketemu)}"

echo
echo "### 5. Header 1 file HTAP = ground-truth format yang dibaca anthro_emis ###"
ONE=$(echo "$HTAP" | head -1)
if [ -n "$ONE" ]; then
  echo "--- ncdump -h $ONE"
  ncdump -h "$ONE" 2>/dev/null | head -70
else
  echo "  (lewati; tak ada file HTAP)"
fi

echo
echo "### 6. mozcart.inp / bioemis.inp lama (kalau ada) ###"
find $ROOTS -maxdepth 9 \( -name 'mozcart.inp' -o -name 'bioemis.inp' \) 2>/dev/null | head -10

echo
echo "==================== SELESAI RECON ===================="
