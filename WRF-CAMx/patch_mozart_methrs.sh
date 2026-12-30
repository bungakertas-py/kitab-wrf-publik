#!/usr/bin/env bash
# =============================================================================
# [CAMX-FIX-15]  MOZART2CAMx: hours_to_run salah untuk met NON-per-jam.
#
#   mozart2camx.f:412  nhours_met = NSTEPS  (= JUMLAH record met, bukan jam)
#   mozart2camx.f:430  hours_to_run = (nhours_met-1)/tstep
#   -> benar HANYA jika met per-jam. Met 3-jam-an (mis. wrfout d01 output 3h):
#      25 record = 72 jam, tapi kode kira 24 jam -> BC cuma 4 langkah (1 hari)
#      -> CAMx STOP di NCF_CHK_TSTEP ("Did not find suitable timesteps").
#
#   FIX: baca atribut TSTEP file met (HHMMSS, mis. 030000=3jam) -> met_dt_hr,
#        span jam = (nhours_met-1)*met_dt_hr. Jakarta(72*1)=72, senyar(24*3)=72
#        -> hours_to_run=12 keduanya. Backward-compatible (met_dt_hr=1 utk
#        cabang biner/legacy, hasil identik lama).
#
# Idempoten. Claude menulis; USER menjalankan lalu rebuild MOZART.
# =============================================================================
set -euo pipefail
F="$HOME/Build_WRF/WRF-CAMx/src/mozart2camx_v4.2/src/mozart2camx.f"
[ -f "$F" ] || { echo "TIDAK ADA: $F"; exit 1; }

python3 - "$F" <<'PY'
import sys, os, shutil, re
f = sys.argv[1]
src = open(f).read()
if "met_dt_hr" in src:
    print("[skip] sudah dipatch (met_dt_hr ada)"); sys.exit(0)

bak = f + ".bak-methrs"
if not os.path.exists(bak):
    shutil.copy2(f, bak)

lines = src.split("\n")
out = []
decl_done = ins_done = False
DECL   = re.compile(r'^\s*integer\s+hours_to_run\s*$')
MODANC = re.compile(r'MOD\(\(nhours_met - 1\),tstep\)')
BLOCK = [
 "      met_dt_hr = 1",
 "      if( lnetcdf_in ) then",
 "        ierr = nf_get_att_int(imet3d, NF_GLOBAL, 'TSTEP', met_dt_hr)",
 "        if( ierr .NE. NF_NOERR ) met_dt_hr = 10000",
 "        met_dt_hr = met_dt_hr / 10000",
 "        if( met_dt_hr .LT. 1 ) met_dt_hr = 1",
 "      endif",
]
for ln in lines:
    if not decl_done and DECL.match(ln):
        out.append(ln)
        out.append("      integer  met_dt_hr")
        decl_done = True
        continue
    if not ins_done and MODANC.search(ln):
        out.extend(BLOCK)          # sisipkan tepat sebelum baris MOD
        ins_done = True
    out.append(ln)

new = "\n".join(out)
# perbaiki 2 baris rumus + baris MOD (span = (nhours_met-1)*met_dt_hr)
new = new.replace("(nhours_met - 1) / tstep",
                  "((nhours_met - 1)*met_dt_hr) / tstep")
new = new.replace("MOD((nhours_met - 1),tstep)",
                  "MOD(((nhours_met - 1)*met_dt_hr),tstep)")

assert decl_done, "GAGAL: deklarasi hours_to_run tak ketemu"
assert ins_done,  "GAGAL: baris MOD anchor tak ketemu"
assert "met_dt_hr" in new
open(f, "w").write(new)
print("[ok] deklarasi + blok baca TSTEP + 3 rumus dipatch")
PY

echo
echo "Verifikasi:"
grep -n "met_dt_hr\|hours_to_run =\|MOD(((nhours_met" "$F" | sed 's/^/   /'
echo
echo "SELESAI. Rebuild MOZART:"
echo "  cd $HOME/Build_WRF/WRF-CAMx/src/mozart2camx_v4.2/src && make CB6r4_CF__WACCM"
