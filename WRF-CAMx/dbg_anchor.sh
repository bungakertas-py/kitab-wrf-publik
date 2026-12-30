#!/bin/bash
F=/home/ayas/Build_WRF/WRF-CAMx/src/mozart2camx_v4.2/src/mozart2camx.f
echo "== grep the pspgeo continuation line, show with cat -A =="
grep -n "rlat(i,j))" "$F" | cat -A | head
echo
echo "== awk index tests =="
awk '{ if (index($0,"AMAX1(p_bet,p_alp),xloc")>0) print NR": long1"}' "$F"
awk '{ if (index($0,"rlat(i,j))")>0)              print NR": rlat2close"}' "$F"
awk '{ if (index($0,"rlat(i,j)")>0)               print NR": rlat1close"}' "$F"
awk '{ if (index($0,"xloc,yloc,rlon")>0)          print NR": xyrlon"}' "$F"
