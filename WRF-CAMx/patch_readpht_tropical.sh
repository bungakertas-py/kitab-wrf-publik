#!/usr/bin/env bash
# =============================================================================
# [CAMX-FIX-14]  Turunkan batas bawah "reasonable" kolom ozon di CAMx core
#                dari 250 DU -> 200 DU (readpht.f), agar domain EKUATOR
#                (Indonesia: kolom O3 tropis ~210-260 DU) tidak ditolak.
#
# Pasangan dari [CAMX-FIX-12] (floor O3MAP 250->200). O3MAP kini menghasilkan
# nilai kolom tropis nyata (mis. senyar 225/232/240/248/255 DU), TUV meneruskan
# apa adanya, tetapi CAMx readpht.f meng-hardcode rentang 250-600 -> STOP 7005.
#
# BONUS: baris cetak error salah format (REAL dicetak dengan '(a,a)' -> sampah
# "Found: aC"). Diperbaiki ke f8.1 supaya diagnosa terbaca.
#
# Idempoten (aman dijalankan berulang), membuat backup .bak sekali.
# Claude menulis; USER menjalankan lalu me-rebuild CAMx core.
# =============================================================================
set -euo pipefail

F="$HOME/Build_WRF/WRF-CAMx/src/src.v7.32/CAMx/readpht.f"
[ -f "$F" ] || { echo "TIDAK ADA: $F"; exit 1; }

[ -f "$F.bak" ] || cp -p "$F" "$F.bak"

# --- edit 1: batas bawah 250. -> 200. pada baris cek rentang ---------------
if grep -q 'ozcl(iozn).lt.250.' "$F"; then
  sed -i 's/ozcl(iozn)\.lt\.250\./ozcl(iozn).lt.200./' "$F"
  echo "[edit1] batas bawah 250 -> 200  : OK"
elif grep -q 'ozcl(iozn).lt.200.' "$F"; then
  echo "[edit1] batas bawah sudah 200    : SKIP (sudah dipatch)"
else
  echo "[edit1] pola tidak ditemukan     : GAGAL"; exit 2
fi

# --- edit 2: perbaiki format cetak REAL (kosmetik, opsional) ---------------
# baris: write(iout,'(a,a)') '       Found: ',ozcl(iozn)
if grep -q "Found: ',ozcl(iozn)" "$F"; then
  sed -i "s/write(iout,'(a,a)') '       Found: ',ozcl(iozn)/write(iout,'(a,f8.1)') '       Found: ',ozcl(iozn)/" "$F"
  echo "[edit2] format cetak REAL f8.1   : OK"
else
  echo "[edit2] baris cetak sudah f8.1   : SKIP"
fi

echo
echo "Verifikasi baris terkait:"
grep -n 'ozcl(iozn).lt\.\|Found: ' "$F" | sed 's/^/   /'
echo
echo "SELESAI. Rebuild CAMx core:"
echo "  cd $HOME/Build_WRF/WRF-CAMx/src/src.v7.32 && make COMPILER=gfortran NCF=NCF4_C"
