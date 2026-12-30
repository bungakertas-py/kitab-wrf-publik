#!/bin/bash
# Verifikasi test-case CAMx: banding outputs/ (hasil kita) vs outputs_ref/ (referensi gfortran)
T=/home/ayas/Build_WRF/WRF-CAMx/testcase
DIR=/tmp/nccompare
mkdir -p "$DIR"

dump_var () {   # $1=file $2=var $3=outfile
  ncdump -v "$2" "$1" \
   | sed -n "/^ $2 =/,/;/p" \
   | sed "s/^ $2 =//" \
   | tr -d ';' | tr ',' '\n' \
   | grep -oE '[-+0-9.eE]+' > "$3"
}

compare () {   # $1=var $2=grd  $3=day
  local var="$1" grd="$2" day="$3"
  local f="CAMx.v7.32.36.12.201606${day}.avrg.grd${grd}.nc"
  dump_var "$T/outputs/$f"     "$var" "$DIR/ours.txt"
  dump_var "$T/outputs_ref/$f" "$var" "$DIR/ref.txt"
  python3 - "$DIR/ours.txt" "$DIR/ref.txt" "$var grd$grd d$day" <<'PY'
import sys
a=[float(x) for x in open(sys.argv[1])]
b=[float(x) for x in open(sys.argv[2])]
tag=sys.argv[3]
if len(a)!=len(b):
    print(f"[{tag}] JUMLAH NILAI BEDA ours={len(a)} ref={len(b)}"); sys.exit()
n=len(a); ident=sum(1 for x,y in zip(a,b) if x==y)
maxabs=maxrel=sumrel=0.0; nrel=0
for x,y in zip(a,b):
    d=abs(x-y); maxabs=max(maxabs,d)
    den=max(abs(x),abs(y))
    if den>0:
        r=d/den; maxrel=max(maxrel,r); sumrel+=r; nrel+=1
print(f"[{tag}] N={n} identik={100*ident/n:5.1f}%  maxabs={maxabs:.2e}  maxrel={maxrel:.2e}  meanrel={(sumrel/nrel if nrel else 0):.2e}")
PY
}

for day in 10 11; do
  for grd in 01 02; do
    compare O3  $grd $day
  done
done
for day in 10 11; do
  for grd in 01 02; do
    compare NO2 $grd $day
  done
done
