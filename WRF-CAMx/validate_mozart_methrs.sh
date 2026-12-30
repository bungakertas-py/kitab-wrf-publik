#!/usr/bin/env bash
# Dry-run [CAMX-FIX-15]: terapkan ke salinan /tmp, sumber TIDAK disentuh.
set -e
S="$HOME/Build_WRF/WRF-CAMx/src/mozart2camx_v4.2/src/mozart2camx.f"
T=/tmp/mozart2camx_test.f
cp "$S" "$T"

python3 - "$T" <<'PY'
import sys, re
f = sys.argv[1]
lines = open(f).read().split("\n")
out=[]; decl=False; ins=False
DECL=re.compile(r'^\s*integer\s+hours_to_run\s*$')
MODANC=re.compile(r'MOD\(\(nhours_met - 1\),tstep\)')
BLOCK=["      met_dt_hr = 1","      if( lnetcdf_in ) then",
 "        ierr = nf_get_att_int(imet3d, NF_GLOBAL, 'TSTEP', met_dt_hr)",
 "        if( ierr .NE. NF_NOERR ) met_dt_hr = 10000",
 "        met_dt_hr = met_dt_hr / 10000",
 "        if( met_dt_hr .LT. 1 ) met_dt_hr = 1","      endif"]
for ln in lines:
    if not decl and DECL.match(ln):
        out.append(ln); out.append("      integer  met_dt_hr"); decl=True; continue
    if not ins and MODANC.search(ln):
        out.extend(BLOCK); ins=True
    out.append(ln)
new="\n".join(out)
new=new.replace("(nhours_met - 1) / tstep","((nhours_met - 1)*met_dt_hr) / tstep")
new=new.replace("MOD((nhours_met - 1),tstep)","MOD(((nhours_met - 1)*met_dt_hr),tstep)")
assert decl and ins
open(f,"w").write(new)
print("decl:",decl,"insert:",ins)
PY

echo
echo "=== baris hasil ==="
grep -n "met_dt_hr\|hours_to_run =\|MOD(((nhours_met\|if( lnetcdf_in )" "$T" | sed 's/^/   /'
echo
echo "=== cek fixed-form kolom >72 (harus KOSONG) ==="
awk 'length($0)>72{printf "  BARIS %d (%d kol): %s\n",NR,length($0),$0}' "$T" | grep "met_dt_hr\|hours_to_run" || echo "  (tak ada baris baru >72 kol) OK"
echo
echo "=== cek 250-style sisa: (nhours_met - 1) / tstep tanpa met_dt_hr (harus 0) ==="
grep -c "(nhours_met - 1) / tstep" "$T" | sed 's/^/  cocok lama tersisa: /'
grep -c "met_dt_hr) / tstep" "$T" | sed 's/^/  cocok baru: /'
rm -f "$T"
