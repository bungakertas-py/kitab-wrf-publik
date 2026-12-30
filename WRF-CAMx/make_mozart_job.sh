#!/bin/bash
# =====================================================================
# Generator job MOZART2CAMx  --  Jakarta 2025, grid induk d01
# WACCM subset -> IC / BC / TC CAMx (mekanisme CB6r4_CF)
#
# MOZART2CAMx memproses SATU hari per run (lihat sample job & komentar
# "process for 1 full day" di mozart2camx.f). Jadi kita jalankan per
# hari lalu gabungkan BC. Skrip ini membuat job untuk SATU ProcessDate.
#
# Pakai:  bash /mnt/c/ModulCAMx/make_mozart_job.sh <YYYYMMDD> <tag>
#   contoh:  bash .../make_mozart_job.sh 20251124 d24
#
# Format baris (20X,A): '|' WAJIB di kolom 20 -> pakai printf '%-19s|%s'.
# =====================================================================
set -e

PDATE="${1:?ProcessDate YYYYMMDD wajib, mis. 20251124}"
TAG="${2:?tag output wajib, mis. d24}"

B=/home/ayas/Build_WRF/WRF-CAMx
JOB=$B/run/icbc/mozart_${TAG}.job
EXE=$B/src/mozart2camx_v4.2/src/mozart2camx_CB6r4_CF__WACCM
WACCM=/home/ayas/DATA/WACCM/waccm-20260704054749154547.nc
MET3D=$B/run/met/camx.3d.d01.nc
MET2D=$B/run/met/camx.2d.d01.nc
OUTBC=$B/run/icbc/bc.${TAG}.nc
OUTIC=$B/run/icbc/ic.${TAG}.nc
OUTTC=$B/run/icbc/tc.${TAG}.nc

rec() { printf '%-19s|%s\n' "$1" "$2"; }

{
  echo '#!/bin/csh -f'
  echo '#'
  echo "# MOZART2CAMx: WACCM subset -> CAMx IC/BC/TC d01, ProcessDate ${PDATE} (tag ${TAG})"
  echo '# Dibuat otomatis oleh make_mozart_job.sh -- JANGAN sunting manual (| harus di kolom 20).'
  echo '# MOZART2CAMx BERHENTI (error 7001) bila file output sudah ada -> hapus dulu.'
  echo "rm -f $OUTBC"
  echo "rm -f $OUTIC"
  echo "rm -f $OUTTC"
  echo ''
  echo "$EXE << IEOF"
  rec 'NetCDF output files' '.true.'
  rec 'First MOZART file'   "$WACCM"
  rec 'Second MOZART file'  ''
  rec 'CAMx 3D met file'    "$MET3D"
  rec 'CAMx 2D met file'    "$MET2D"
  rec 'ProcessDateYYYYMMDD' "$PDATE"
  rec 'Output BC file?'     "$OUTBC"
  rec 'Output IC file?'     "$OUTIC"
  rec 'Output TC file?'     "$OUTTC"
  echo 'IEOF'
} > "$JOB"

chmod +x "$JOB"
echo "Wrote: $JOB  (ProcessDate=$PDATE)"
