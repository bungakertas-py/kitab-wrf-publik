#!/bin/bash
# Bandingkan satu variabel antara dua file NetCDF via ncdump (tanpa netCDF4/nccmp).
# Argumen: VAR OURS_FILE REF_FILE
VAR="$1"; OURS="$2"; REF="$3"
DIR=/tmp/nccompare
mkdir -p "$DIR"

dump_var () {
  # keluarkan hanya angka data untuk variabel $2 dari file $1
  ncdump -v "$2" "$1" \
   | sed -n "/^ $2 =/,/;/p" \
   | sed "s/^ $2 =//" \
   | tr -d ';' | tr ',' '\n' \
   | grep -oE '[-+0-9.eE]+' > "$3"
}

dump_var "$OURS" "$VAR" "$DIR/ours.txt"
dump_var "$REF"  "$VAR" "$DIR/ref.txt"

python3 - "$DIR/ours.txt" "$DIR/ref.txt" "$VAR" <<'PY'
import sys
a = [float(x) for x in open(sys.argv[1])]
b = [float(x) for x in open(sys.argv[2])]
var = sys.argv[3]
if len(a) != len(b):
    print(f"[{var}] JUMLAH NILAI BEDA: ours={len(a)} ref={len(b)}"); sys.exit()
n=len(a); ident=0; maxabs=0.0; maxrel=0.0; sumrel=0.0; nrel=0
for x,y in zip(a,b):
    if x==y: ident+=1
    d=abs(x-y)
    if d>maxabs: maxabs=d
    denom=max(abs(x),abs(y))
    if denom>0:
        r=d/denom
        if r>maxrel: maxrel=r
        sumrel+=r; nrel+=1
print(f"[{var}] N={n}  identik={ident} ({100*ident/n:.2f}%)")
print(f"      max|abs diff| = {maxabs:.3e}")
print(f"      max rel diff  = {maxrel:.3e}")
print(f"      mean rel diff = {(sumrel/nrel if nrel else 0):.3e}")
PY
