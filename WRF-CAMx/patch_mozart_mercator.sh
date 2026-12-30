#!/bin/bash
# ============================================================================
# [CAMX-FIX-13] Tambal MOZART2CAMx v4.2 agar mendukung proyeksi MERCATOR (CPROJ=5)
# ----------------------------------------------------------------------------
# MOZART2CAMx v4.2 hanya mengenal iproj 0/1/2/4 (latlon/UTM/Lambert/PolarStereo).
# Domain Mercator (mis. senyar, N-Sumatra) -> "Invalid projection type: 5" -> stop.
# Perbaikan = port subroutine mrcgeo (sudah ada di WRFCAMx) ke MOZART, mirip
# cara pspgeo dipakai untuk Polar (gdtyp==6). Sisi OUTPUT sudah siap: logical
# 'lmerc' + ncf_set_global.f (lmerc -> cproj=5, gdtyp=7) sudah ada -> tak diedit.
#
# 3 edit: (1) blok proyeksi +cabang iproj==5; (2) loop cell-center +cabang
# gdtyp==7 panggil mrcgeo; (3) salin mrcgeo.f90 + tambah mrcgeo.o ke Makefile.
# Idempotent + backup. Jalankan: bash /mnt/c/ModulCAMx/patch_mozart_mercator.sh
# ============================================================================
set -e
SRC=/home/ayas/Build_WRF/WRF-CAMx/src/mozart2camx_v4.2/src
WRFCAMX_SRC=/home/ayas/Build_WRF/WRF-CAMx/src/wrfcamx_v5.2/src
F="$SRC/mozart2camx.f"
MK="$SRC/Makefile"

cd "$SRC"
ts=$(date +%Y%m%d%H%M%S 2>/dev/null || echo bak)

# ---- guard: sudah dipatch? ----
if grep -q "iproj .EQ. 5" "$F" && [ -f "$SRC/mrcgeo.f90" ] && grep -q "mrcgeo.o" "$MK"; then
  echo "[SKIP] MOZART sudah mendukung Mercator (patch [CAMX-FIX-13] terpasang)."
  exit 0
fi

cp -n "$F"  "$F.pre-merc.$ts"  2>/dev/null || true
cp -n "$MK" "$MK.pre-merc.$ts" 2>/dev/null || true
echo "[backup] $F.pre-merc.$ts  +  $MK.pre-merc.$ts"

# ---- EDIT 1: blok proyeksi -- tambah cabang iproj==5 setelah 'lpolar = .TRUE.' ----
if grep -q "iproj .EQ. 5" "$F"; then
  echo "[skip 1] cabang iproj==5 sudah ada"
else
  awk '
    { print }
    (!done1 && index($0,"lpolar = .TRUE.")>0) {
      print "      elseif( iproj .EQ. 5 ) then"
      print "         gdtyp = 7"
      print "         lmerc = .TRUE."
      done1=1
    }
  ' "$F" > "$F.tmp" && mv "$F.tmp" "$F"
  echo "[edit 1] cabang proyeksi iproj==5 (gdtyp=7, lmerc=.TRUE.) ditambahkan"
fi

# ---- EDIT 2: loop cell-center -- tambah cabang gdtyp==7 (mrcgeo) setelah baris ke-2 pspgeo ----
if grep -q "call mrcgeo" "$F"; then
  echo "[skip 2] panggilan mrcgeo sudah ada"
else
  awk '
    { print }
    (!done2 && index($0,"AMAX1(p_bet,p_alp),xloc")>0) {
      print "          elseif( gdtyp .EQ. 7 ) then"
      print "            xloc = (xorig+(i-0.5)*xcell)/1000."
      print "            yloc = (yorig+(j-0.5)*ycell)/1000."
      print "            call mrcgeo(1,p_gam,ycent,p_alp,"
      print "     &            xloc,yloc,rlon(i,j),rlat(i,j))"
      done2=1
    }
  ' "$F" > "$F.tmp" && mv "$F.tmp" "$F"
  echo "[edit 2] cabang cell-center gdtyp==7 -> mrcgeo ditambahkan"
fi

# ---- EDIT 3a: salin mrcgeo.f90 (self-contained) dari WRFCAMx ----
if [ -f "$SRC/mrcgeo.f90" ]; then
  echo "[skip 3a] mrcgeo.f90 sudah ada"
else
  cp "$WRFCAMX_SRC/mrcgeo.f90" "$SRC/mrcgeo.f90"
  echo "[edit 3a] mrcgeo.f90 disalin dari WRFCAMx"
fi

# ---- EDIT 3b: tambah mrcgeo.o ke OBJ Makefile setelah pspgeo.o ----
if grep -q "^mrcgeo.o" "$MK"; then
  echo "[skip 3b] mrcgeo.o sudah di Makefile"
else
  awk '
    { print }
    (!done3 && $0 ~ /^pspgeo\.o \\$/) { print "mrcgeo.o \\"; done3=1 }
  ' "$MK" > "$MK.tmp" && mv "$MK.tmp" "$MK"
  echo "[edit 3b] mrcgeo.o ditambahkan ke OBJ Makefile"
fi

echo
echo "==================== VERIFIKASI ===================="
echo "-- blok proyeksi (harus tampak iproj .EQ. 5) --"
grep -n "iproj .EQ." "$F" | sed 's/^/   /'
echo "-- cell-center (harus tampak gdtyp .EQ. 7 + call mrcgeo) --"
grep -n "gdtyp .EQ.\|call mrcgeo\|call pspgeo" "$F" | sed 's/^/   /'
echo "-- Makefile OBJ (pspgeo.o lalu mrcgeo.o) --"
grep -n "pspgeo.o\|mrcgeo.o" "$MK" | sed 's/^/   /'
echo "-- mrcgeo.f90 --"
ls -la "$SRC/mrcgeo.f90" | sed 's/^/   /'
echo "===================================================="
echo
echo "SELESAI patch sumber. LANGKAH BERIKUT (Anda jalankan sendiri):"
echo "   cd $SRC"
echo "   make CB6r4_CF__WACCM"
echo "   ls -la mozart2camx_CB6r4_CF__WACCM   # harus ter-relink dg timestamp baru"
