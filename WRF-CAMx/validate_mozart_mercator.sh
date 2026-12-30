#!/bin/bash
# DRY-RUN: uji patch [CAMX-FIX-13] pada SALINAN di /tmp; sumber asli TAK disentuh.
set -e
SRC=/home/ayas/Build_WRF/WRF-CAMx/src/mozart2camx_v4.2/src
T=/tmp/merc_dryrun
rm -rf "$T"; mkdir -p "$T"
cp "$SRC/mozart2camx.f" "$T/mozart2camx.f"
cp "$SRC/Makefile"      "$T/Makefile"
F="$T/mozart2camx.f"; MK="$T/Makefile"

awk '
  { print }
  (!done1 && index($0,"lpolar = .TRUE.")>0) {
    print "      elseif( iproj .EQ. 5 ) then"
    print "         gdtyp = 7"
    print "         lmerc = .TRUE."
    done1=1
  }
' "$F" > "$F.1" && mv "$F.1" "$F"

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
' "$F" > "$F.2" && mv "$F.2" "$F"

awk '
  { print }
  (!done3 && $0 ~ /^pspgeo\.o \\$/) { print "mrcgeo.o \\"; done3=1 }
' "$MK" > "$MK.1" && mv "$MK.1" "$MK"

echo "########## EDIT 1 -- blok proyeksi (konteks) ##########"
grep -n -A2 "iproj .EQ. 4" "$F" | head -12
echo
echo "########## EDIT 2 -- loop cell-center (konteks, cat -A utk kolom &) ##########"
awk '/if\( gdtyp .EQ. 6 \) then/{p=1} p{print NR": "$0} /call lat_lon/{p=0}' "$F" | cat -A
echo
echo "########## EDIT 3 -- Makefile OBJ ##########"
grep -n "pspgeo.o\|mrcgeo.o\|lat_lon.o" "$MK"
echo
echo "########## sanity: hitung kemunculan (harap tiap 1x) ##########"
printf "  iproj .EQ. 5 : %s\n" "$(grep -c 'iproj .EQ. 5' "$F")"
printf "  gdtyp .EQ. 7 : %s\n" "$(grep -c 'gdtyp .EQ. 7' "$F")"
printf "  call mrcgeo   : %s\n" "$(grep -c 'call mrcgeo' "$F")"
printf "  mrcgeo.o (MK) : %s\n" "$(grep -c '^mrcgeo.o' "$MK")"
rm -rf "$T"
echo "(salinan /tmp dihapus; sumber asli tidak berubah)"
