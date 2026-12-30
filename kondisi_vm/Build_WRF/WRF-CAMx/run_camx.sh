#!/bin/bash
# =============================================================================
#  run_camx.sh <case.conf>   --  ORKESTRATOR simulasi CAMx dari satu config.
#  Pipeline: WRFCAMx(1-2 grid) -> O3MAP -> TUV -> MOZART2CAMx -> EDGAR -> CAMx.
#
#  Semua bug/isu tahap-run dari riwayat sudah ditangani:
#   * Grid CAMx diturunkan dari ORIGIN CETAKAN WRFCAMx sendiri (probe), bukan
#     pyproj -> offset integer EKSAK, lolos toleransi 0.01 sel di resolusi apa pun
#     (inilah sebab lama d02 gagal 31 m). d02 di-SNAP ke grid d01 -> nest align.
#   * Proyeksi pakai STAND_LON (bukan CEN_LON); TIME_ZONE=0 (WRF selalu UTC).
#   * O3MAP/TUV/MOZART: '|' tepat kolom 20 (printf '%-19s|%s').
#   * WACCM diverifikasi punya P0/hyam/hybm sebelum MOZART; output MOZART dihapus
#     dulu (STOP 7001); SATU run ProcessDate=hari pertama meng-cover periode.
#   * CAMx.in: Output pakai HOA (bukan POA); Inline_Ix_Emissions='BYPASS' (iodine
#     CB6r4); cek setup (.true.) lalu run penuh (.false.); tak menimpa output baik.
#
#  Dijalankan OLEH PENGGUNA:  bash run_camx.sh case.conf   [--setup-only]
# =============================================================================
set -u

CONF="${1:?pakai: bash run_camx.sh case.conf [--setup-only|--test-run|--minutes N]}"
SETUP_ONLY="no"; RUN_MINUTES=0
shift || true
while [ $# -gt 0 ]; do
  case "$1" in
    --setup-only) SETUP_ONLY="yes" ;;              # siapkan input saja, tak jalankan CAMx
    --test-run)   RUN_MINUTES=4 ;;                 # jalankan CAMx maks 4 menit lalu stop
    --minutes)    RUN_MINUTES="${2:-4}"; shift ;;  # jalankan CAMx maks N menit lalu stop
  esac
  shift
done

# WORK = lokasi skrip ini (folder kerja: met/emiss/outputs ditulis di sini).
# CAMX_ROOT = akar INSTALASI (punya src/ exe) -> auto-deteksi dg naik dari WORK,
#             sehingga run_camx.sh boleh diletakkan di subfolder (mis. run_otomatis/).
SELF_DIR="$(cd "$(dirname "$0")" && pwd)"
WORK="$SELF_DIR"
_cr="$WORK"
while [ "$_cr" != "/" ] && [ ! -d "$_cr/src/src.v7.32" ]; do _cr="$(dirname "$_cr")"; done
if [ -d "$_cr/src/src.v7.32" ]; then export CAMX_ROOT="$_cr"; else export CAMX_ROOT="$WORK"; fi
# shellcheck disable=SC1090
source "$CONF"

# ---- util ----
log(){ printf '\n\033[1;36m[run_camx] %s\033[0m\n' "$*"; }
die(){ printf '\n\033[1;31m[run_camx GAGAL] %s\033[0m\n' "$*" >&2; exit 1; }
calc(){ awk "BEGIN{printf \"%.6f\", $1}"; }
iround(){ awk "BEGIN{printf \"%.0f\", $1}"; }
rec(){ printf '%-19s|%s\n' "$1" "$2"; }   # '|' TEPAT di kolom 20

# ---- path ----  (exe dari akar instalasi; folder kerja di bawah WORK/run/)
SRC=$CAMX_ROOT/src
MET=$WORK/run/met
O3D=$WORK/run/o3col
PHO=$WORK/run/photo
ICB=$WORK/run/icbc
EMI=$WORK/run/emiss
OUT=$WORK/run/outputs
mkdir -p "$MET" "$O3D" "$PHO" "$ICB" "$EMI" "$OUT"

WRFCAMX=$SRC/wrfcamx_v5.2/src/wrfcamx
O3MAP=$SRC/src_v3.1/o3map
TUVROOT=$SRC/tuv4.8.camx7.30
TUVEXE=$TUVROOT/src/tuv
MOZART=$SRC/mozart2camx_v4.2/src/mozart2camx_CB6r4_CF__WACCM
CAMXEXE=$SRC/src.v7.32/CAMx.v7.32.noMPI.NCF4.gfortran

# =============================================================================
#  TAHAP 0 -- pemeriksaan awal
# =============================================================================
log "TAHAP 0: pemeriksaan executable, data, & konfigurasi"
for e in "$WRFCAMX" "$O3MAP" "$TUVEXE" "$MOZART" "$CAMXEXE"; do
  [ -x "$e" ] || die "executable hilang: $e  (jalankan BuildWRF ... -camx dulu)"
done
[ -f "$D01_WRFOUT" ] || die "wrfout d01 tak ada: $D01_WRFOUT"
if [ "$N_DOMAINS" -ge 2 ]; then [ -f "$D02_WRFOUT" ] || die "wrfout d02 tak ada: $D02_WRFOUT"; fi
[ -f "$WACCM_FILE" ] || die "berkas WACCM tak ada: $WACCM_FILE (subset manual dulu)"
[ -d "$EDGAR_DIR" ]  || die "folder EDGAR tak ada: $EDGAR_DIR"

# ---- turunan tanggal ----
WC_START="${START_YYYYMMDD:2:6}00"          # YYMMDDHH untuk WRFCAMx
WC_END="${END_YYYYMMDD:2:6}${END_HH}"
TUV_YYMMDD="${START_YYYYMMDD:2:6}"
log "Periode: $START_YYYYMMDD 00Z -> $END_YYYYMMDD ${END_HH}Z (WRFCAMx: $WC_START..$WC_END)"

# =============================================================================
#  TAHAP 1 -- WRFCAMx (probe origin -> grid eksak -> run) untuk tiap domain
# =============================================================================
# bangun input WRFCAMx (nx ny dx swx swy wrfout prefix note)
wrf_input(){
  local nx=$1 ny=$2 dx=$3 swx=$4 swy=$5 wrf=$6 pfx=$7 note=$8 freq=$9
  rec 'Run note'           "$note"
  rec 'CAMx nested grid'   'F'
  rec 'Diagnostic fields'  'T'
  rec 'Seaice adjustment'  'F'
  rec 'KV Method'          "$KV_METHOD"
  rec 'Minimum Kv'         '0.1'
  rec 'Projection'         "$MAP_PROJ"
  rec 'Subgrid Convection' 'DIAG'
  rec 'Subgrid Stratiform' 'T'
  rec 'Start/end date'     "$WC_START $WC_END"
  rec 'WRF output freq'    "$freq"
  rec 'Grid time zone'     "$TIME_ZONE"
  rec 'CAMx grid size'     "$nx, $ny, $NLAYERS"
  rec 'CAMx Dx, Dy'        "$dx $dx"
  rec 'CAMx orig & params' "$swx, $swy, $PROJ_LON0, $PROJ_LAT0, $PROJ_TLAT1, $PROJ_TLAT2"
  rec 'Layer mapping'      "$LAYER_MAP"
  rec 'CAMx LU file'       "./camx.lu.$pfx.nc"
  rec 'CAMx 3D file'       "./camx.3d.$pfx.nc"
  rec 'CAMx 2D file'       "./camx.2d.$pfx.nc"
  rec 'CAMx Kv file'       "./camx.kv.$pfx.nc"
  rec 'Input snow age'     ''
  rec 'Initial snow age'   '0'
  rec 'Output snow age'    ''
  rec 'WRF filename'       "$wrf"
}

# probe: jalankan WRFCAMx dg grid dummy tak-selaras -> ia cetak origin WRF lalu
# STOP di cek keselarasan (cepat). Kembalikan: x0wrf y0wrf wrf_nx wrf_ny
probe_wrf(){
  local wrf=$1 dx=$2 freq=$3 po
  po=$( wrf_input 20 20 "$dx" 0.123 0.123 "$wrf" probe "PROBE" "$freq" \
        | ( cd "$MET" && "$WRFCAMX" ) 2>&1 )
  local line=$(echo "$po" | grep 'SW x/y corner' | tail -1)
  local ndim=$(echo "$po" | grep 'NX,NY,NZ'      | tail -1)
  PROBE_X0=$(echo "$line" | awk '{print $(NF-1)}')
  PROBE_Y0=$(echo "$line" | awk '{print $NF}')
  PROBE_NX=$(echo "$ndim" | awk '{print $(NF-2)}')
  PROBE_NY=$(echo "$ndim" | awk '{print $(NF-1)}')
  if [ -z "$PROBE_X0" ] || [ -z "$PROBE_NX" ]; then
    echo "$po" | tail -25 >&2
    die "probe WRFCAMx gagal membaca origin/NX dari $wrf (lihat keluaran di atas)"
  fi
}

# jalankan WRFCAMx sebenarnya + verifikasi met terbentuk
run_wrf(){
  local nx=$1 ny=$2 dx=$3 swx=$4 swy=$5 wrf=$6 pfx=$7 freq=$8
  log "WRFCAMx $pfx: grid ${nx}x${ny}@${dx}km SW=($swx,$swy) proj=$MAP_PROJ freq=${freq}min"
  rm -f "$MET/camx.3d.$pfx.nc" "$MET/camx.kv.$pfx.nc.$KV_METHOD"
  wrf_input "$nx" "$ny" "$dx" "$swx" "$swy" "$wrf" "$pfx" "CAMx $pfx $CASE" "$freq" \
     | ( cd "$MET" && "$WRFCAMX" ) 2>&1 | tee "$MET/wrfcamx.$pfx.log" | tail -4
  [ -s "$MET/camx.3d.$pfx.nc" ] || die "WRFCAMx $pfx tak menghasilkan camx.3d.$pfx.nc (cek $MET/wrfcamx.$pfx.log)"
  [ -s "$MET/camx.kv.$pfx.nc.$KV_METHOD" ] || die "WRFCAMx $pfx tak menghasilkan camx.kv (.$KV_METHOD)"
}

# --- d01 ---
if [ "${D01_SW_X:-AUTO}" = "AUTO" ]; then
  probe_wrf "$D01_WRFOUT" "$D01_DX" "$D01_FREQ"
  D01_SW_X=$(calc "$PROBE_X0 + $D01_MARGIN*$D01_DX")
  D01_SW_Y=$(calc "$PROBE_Y0 + $D01_MARGIN*$D01_DX")
  D01_NX=$(( PROBE_NX - 2*D01_MARGIN ))
  D01_NY=$(( PROBE_NY - 2*D01_MARGIN ))
  log "d01 AUTO: originWRF=($PROBE_X0,$PROBE_Y0) margin=$D01_MARGIN -> ${D01_NX}x${D01_NY} SW=($D01_SW_X,$D01_SW_Y)"
fi
run_wrf "$D01_NX" "$D01_NY" "$D01_DX" "$D01_SW_X" "$D01_SW_Y" "$D01_WRFOUT" d01 "$D01_FREQ"

# --- d02 (snap ke grid d01 -> nest align) ---
if [ "$N_DOMAINS" -ge 2 ]; then
  if [ "${D02_SW_X:-AUTO}" = "AUTO" ]; then
    probe_wrf "$D02_WRFOUT" "$D02_DX" "$D02_FREQ"
    RAWX=$(calc "$PROBE_X0 + $D02_MARGIN*$D02_DX")
    RAWY=$(calc "$PROBE_Y0 + $D02_MARGIN*$D02_DX")
    KX=$(iround "($RAWX - $D01_SW_X)/$D01_DX")
    KY=$(iround "($RAWY - $D01_SW_Y)/$D01_DX")
    D02_SW_X=$(calc "$D01_SW_X + $KX*$D01_DX")   # SNAP: SW_d02 = SW_d01 + K*dx01
    D02_SW_Y=$(calc "$D01_SW_Y + $KY*$D01_DX")
    D02_NX=$(( PROBE_NX - 2*D02_MARGIN ))
    D02_NY=$(( PROBE_NY - 2*D02_MARGIN ))
    # rapikan ukuran agar kelipatan NEST_RATIO
    D02_NX=$(( (D02_NX/NEST_RATIO)*NEST_RATIO ))
    D02_NY=$(( (D02_NY/NEST_RATIO)*NEST_RATIO ))
    log "d02 AUTO: snap K=($KX,$KY) -> ${D02_NX}x${D02_NY} SW=($D02_SW_X,$D02_SW_Y)"
  fi
  # --- GERBANG VERIFIKASI NEST (offset harus integer, ukuran kelipatan ratio) ---
  OFFX=$(calc "($D02_SW_X - $D01_SW_X)/$D01_DX")
  OFFY=$(calc "($D02_SW_Y - $D01_SW_Y)/$D01_DX")
  RX=$(awk "BEGIN{d=$OFFX-int($OFFX+0.5); printf \"%.4f\", (d<0?-d:d)}")
  RY=$(awk "BEGIN{d=$OFFY-int($OFFY+0.5); printf \"%.4f\", (d<0?-d:d)}")
  awk "BEGIN{exit !($RX<0.001 && $RY<0.001)}" || die "NEST tak selaras: offset d01-sel=($OFFX,$OFFY) bukan bulat. Cek margin d02 (harus kelipatan NEST_RATIO) atau wrfout nest."
  [ $(( D02_NX % NEST_RATIO )) -eq 0 ] || die "D02_NX=$D02_NX bukan kelipatan NEST_RATIO=$NEST_RATIO"
  [ $(( D02_NY % NEST_RATIO )) -eq 0 ] || die "D02_NY=$D02_NY bukan kelipatan NEST_RATIO=$NEST_RATIO"
  log "GERBANG NEST OK: offset integer ($OFFX,$OFFY), ukuran kelipatan $NEST_RATIO"
  # --- BUFFER NEST CAMx: file MET & EMISI grid-2 = interior + cincin 1 sel halus
  #     tiap sisi. Dari indeks nest, CAMx menghitung grid halus = interior*mesh+2
  #     dgn origin digeser -1 sel halus (SW). Jadi file d02 HARUS berukuran +2 &
  #     origin -D02_DX, kalau tidak -> NCF_CHK_GRIDDEF gagal. Interior D02_SW/NX
  #     TETAP dipakai utk gerbang di atas + indeks Nest_Beg/End di CAMx.in.
  D02B_SW_X=$(calc "$D02_SW_X - $D02_DX")
  D02B_SW_Y=$(calc "$D02_SW_Y - $D02_DX")
  D02B_NX=$(( D02_NX + 2 ))
  D02B_NY=$(( D02_NY + 2 ))
  log "buffer nest d02: file met/emiss ${D02B_NX}x${D02B_NY} SW=($D02B_SW_X,$D02B_SW_Y)"
  run_wrf "$D02B_NX" "$D02B_NY" "$D02_DX" "$D02B_SW_X" "$D02B_SW_Y" "$D02_WRFOUT" d02 "$D02_FREQ"
fi

# =============================================================================
#  TAHAP 2 -- OMI (unduh) + O3MAP (grid induk d01)
# =============================================================================
log "TAHAP 2: OMI + O3MAP (grid induk d01)"
mkdir -p "$OMI_DIR"
# daftar tanggal OMI = START-1 .. END (bantalan 1 hari di depan)
OMI_DATES=(); d=$(date -u -d "${START_YYYYMMDD} -1 day" +%Y%m%d)
end=$(date -u -d "${END_YYYYMMDD}" +%Y%m%d)
while [ "$d" -le "$end" ]; do OMI_DATES+=("$d"); d=$(date -u -d "$d +1 day" +%Y%m%d); done

if [ "${OMI_AUTO_DOWNLOAD:-yes}" = "yes" ]; then
  BASE=https://acd-ext.gsfc.nasa.gov/anonftp/toms/omi/data/Level3e/ozone
  for dd in "${OMI_DATES[@]}"; do
    out="$OMI_DIR/L3e_ozone_omi_${dd}.txt"
    [ -s "$out" ] && continue
    yr="${dd:0:4}"; key="${dd:0:4}m${dd:4:4}"
    fn=$(wget -qO- "$BASE/Y$yr/" | grep -oE "OMI-Aura_L3-OMTO3etoz_${key}_v[0-9]+-[0-9a-z]+\.txt" | sort -u | tail -1)
    [ -n "$fn" ] && wget -q -O "$out" "$BASE/Y$yr/$fn" && echo "  OMI $dd: $fn"
  done
fi
# O3MAP butuh satu berkas per hari episode (START..END). Rakit daftar yg ADA.
NF=0; TOMS_LINES=""
o=$START_YYYYMMDD
while [ "$o" -le "$END_YYYYMMDD" ]; do
  f="$OMI_DIR/L3e_ozone_omi_${o}.txt"
  if [ -s "$f" ]; then NF=$((NF+1)); TOMS_LINES+="$(rec 'Bday,Eday,TOMS file' "${o:2:6},${o:2:6},$f")"$'\n'; fi
  o=$(date -u -d "$o +1 day" +%Y%m%d)
done
[ "$NF" -ge 1 ] || die "tak ada berkas OMI di $OMI_DIR untuk periode ini. Unduh manual (L3e_ozone_omi_YYYYMMDD.txt) lalu ulangi."
O3OUT="$O3D/o3map.$CASE"
{
  rec 'Coordinate project'  "$MAP_PROJ"
  rec 'xo,yo,cln,clt,t1,t2' "$D01_SW_X,$D01_SW_Y,$PROJ_LON0,$PROJ_LAT0,$PROJ_TLAT1,$PROJ_TLAT2"
  rec 'dx,dy'               "$D01_DX,$D01_DX"
  rec 'nx,ny'               "$D01_NX,$D01_NY"
  rec 'Output filename'     "$O3OUT"
  rec 'Numbr of TOMS files' "$NF"
  printf '%s' "$TOMS_LINES"
} | ( cd "$O3D" && "$O3MAP" ) 2>&1 | tee "$O3D/o3map.log" | tail -4
[ -s "$O3OUT" ] || die "O3MAP tak menghasilkan $O3OUT (cek $O3D/o3map.log)"

# =============================================================================
#  TAHAP 3 -- TUV (fotolisis; baca header O3MAP)
# =============================================================================
log "TAHAP 3: TUV ($TUV_MECH)"
TUVOUT="$PHO/tuv.$TUV_MECH.$CASE"
{
  rec 'program version'     "TUV4.8CAMx7.30_${TUV_MECH}"
  rec 'output file name'    "$TUVOUT"
  rec 'o3map file name'     "$O3OUT"
  rec '# of vert levels'    '11'
  rec 'levels, km agl'      '0. 0.15 0.35 0.60 1.00 2.00 3.00 4.00 6.00 8.00 10.0'
  rec 'date (YYMMDD)'       "$TUV_YYMMDD"
  rec 'rad transfer scheme' '2'
  rec '# of phot reactions' "$TUV_RXN_N"
  rec 'TUV reaction #s'     "$TUV_RXN"
} > "$TUVROOT/tuv.inp"
( cd "$TUVROOT" && "./src/$(basename "$TUVEXE")" ) 2>&1 | tee "$PHO/tuv.log" | tail -4
[ -f "$TUVROOT/tuv.inp" ] && mv -f "$TUVROOT/tuv.inp" "$TUVOUT.inp"
[ -f "$TUVROOT/tuv_diag.out" ] && mv -f "$TUVROOT/tuv_diag.out" "$TUVOUT.diag"
[ -s "$TUVOUT" ] || die "TUV tak menghasilkan $TUVOUT (cek $PHO/tuv.log)"

# =============================================================================
#  TAHAP 4 -- MOZART2CAMx (IC/BC/TC grid induk d01 dari WACCM)
# =============================================================================
log "TAHAP 4: MOZART2CAMx (IC/BC/TC d01)"
# verifikasi WACCM punya P0/hyam/hybm (kalau tidak -> MOZART STOP 7006)
WH=$(ncdump -h "$WACCM_FILE" 2>/dev/null)
for v in ' P0' ' hyam' ' hybm'; do
  echo "$WH" | grep -qE "(float|double)$v" || die "WACCM $WACCM_FILE tak punya variabel$v -> subset ulang menyertakan SEMUA variabel."
done
BC=$ICB/bc.d01.nc; IC=$ICB/ic.d01.nc; TC=$ICB/tc.d01.nc
rm -f "$BC" "$IC" "$TC"   # MOZART STOP 7001 bila output sudah ada
{
  rec 'NetCDF output files' '.true.'
  rec 'First MOZART file'   "$WACCM_FILE"
  rec 'Second MOZART file'  ''
  rec 'CAMx 3D met file'    "$MET/camx.3d.d01.nc"
  rec 'CAMx 2D met file'    "$MET/camx.2d.d01.nc"
  rec 'ProcessDateYYYYMMDD' "$START_YYYYMMDD"
  rec 'Output BC file?'     "$BC"
  rec 'Output IC file?'     "$IC"
  rec 'Output TC file?'     "$TC"
} | ( cd "$ICB" && "$MOZART" ) 2>&1 | tee "$ICB/mozart.log" | tail -6
# MOZART membuat header netCDF KOSONG (~32 B) SEBELUM error proyeksi -> [ -s ]
# saja lolos palsu. Cek: (a) tak ada ERROR di log, (b) bc/ic berisi data nyata (>1KB).
if grep -qiE 'ERROR|Invalid projection|not supported|not covered' "$ICB/mozart.log"; then
  die "MOZART gagal (cek $ICB/mozart.log) -- mis. proyeksi tak didukung, atau grid CAMx keluar dari cakupan WACCM (perluas subset WACCM)"
fi
szBC=$(stat -c%s "$BC" 2>/dev/null || echo 0); szIC=$(stat -c%s "$IC" 2>/dev/null || echo 0)
[ "$szBC" -gt 1024 ] && [ "$szIC" -gt 1024 ] || \
  die "MOZART hanya menulis header kosong bc/ic (bc=${szBC}B ic=${szIC}B; cek $ICB/mozart.log)"

# =============================================================================
#  TAHAP 5 -- EDGAR -> emisi (kedua grid)   [edgar_to_camx.py]
# =============================================================================
log "TAHAP 5: EDGAR -> emisi"
# antarmuka via environment (edgar_to_camx.py membaca EDG_*):
export EDG_ROOT="$CAMX_ROOT" EDG_EDGAR_DIR="$EDGAR_DIR" EDG_YEAR="$EDGAR_YEAR" EDG_MONTH="$EDGAR_MONTH"
export EDG_START="$START_YYYYMMDD"
export EDG_OM_OC="$OM_OC" EDG_NOX_NO="$NOX_NO_FRAC" EDG_NDOM="$N_DOMAINS"
export EDG_PROJ="$PROJ_LON0,$PROJ_LAT0,$PROJ_TLAT1,$PROJ_TLAT2"
export EDG_MAP_PROJ="$MAP_PROJ" EDG_MET="$MET/camx.3d.d01.nc"
export EDG_D01="$D01_SW_X,$D01_SW_Y,$D01_DX,$D01_NX,$D01_NY"
# emisi grid-2 pakai grid BUFFERED (cocok dg definisi grid-2 CAMx), fallback interior utk 1-domain
export EDG_D02="${D02B_SW_X:-$D02_SW_X},${D02B_SW_Y:-$D02_SW_Y},$D02_DX,${D02B_NX:-$D02_NX},${D02B_NY:-$D02_NY}"
export EDG_OUT="$EMI"
if [ -f "$WORK/edgar_to_camx.py" ]; then
  python3 "$WORK/edgar_to_camx.py" 2>&1 | tee "$EMI/edgar.log" | tail -6
else
  die "edgar_to_camx.py tak ada di $WORK (harus sebelah run_camx.sh)"
fi
[ -s "$EMI/emiss.d01.nc" ] || die "emisi d01 tak terbentuk ($EMI/emiss.d01.nc)"

[ "$SETUP_ONLY" = "yes" ] && { log "SEMUA INPUT SIAP (--setup-only). CAMx tidak dijalankan."; exit 0; }

# =============================================================================
#  TAHAP 6 -- CAMx.in + jalankan CAMx
# =============================================================================
log "TAHAP 6: menyusun CAMx.in & menjalankan CAMx"
cd "$WORK/run"
ROOTOUT="outputs/CAMx.$CASE"

# blok output species
SPBLOCK=""; i=0
for sp in $OUTPUT_SPECIES; do i=$((i+1)); SPBLOCK+=" Output_Species_Names($i)  = '$sp',"$'\n'; done

# blok nest (bila 2 domain)
NESTBLOCK=""; GRID2=""
if [ "$N_DOMAINS" -ge 2 ]; then
  NBI=$(iround "($D02_SW_X - $D01_SW_X)/$D01_DX + 1")
  NBJ=$(iround "($D02_SW_Y - $D01_SW_Y)/$D01_DX + 1")
  NEI=$(( NBI + D02_NX/NEST_RATIO - 1 ))
  NEJ=$(( NBJ + D02_NY/NEST_RATIO - 1 ))
  NESTBLOCK=" Nest_Meshing_Factor(2) = $NEST_RATIO,
 Nest_Beg_I_Index(2)    = $NBI,
 Nest_End_I_Index(2)    = $NEI,
 Nest_Beg_J_Index(2)    = $NBJ,
 Nest_End_J_Index(2)    = $NEJ,"
  GRID2=" Surface_Grid(2) = '$MET/camx.lu.d02.nc',
 Met3D_Grid(2)   = '$MET/camx.3d.d02.nc',
 Met2D_Grid(2)   = '$MET/camx.2d.d02.nc',
 Vdiff_Grid(2)   = '$MET/camx.kv.d02.nc.$KV_METHOD',
 Emiss_Grid(2,1) = '$EMI/emiss.d02.nc',"
  log "nest CAMx.in: I[$NBI..$NEI] J[$NBJ..$NEJ] mesh=$NEST_RATIO"
fi

write_camx_in(){  # $1 = .true./.false. utk Diagnostic_Error_Check
cat > CAMx.in <<CAMXEOF

 &CAMx_Control
 Run_Message      = 'CAMx v7.32 $CASE $MECH',
 Time_Zone        = $TIME_ZONE,
 Restart          = .false.,
 Start_Date_Hour  = ${START_YYYYMMDD:0:4},${START_YYYYMMDD:4:2},${START_YYYYMMDD:6:2},0000,
 End_Date_Hour    = ${END_YYYYMMDD:0:4},${END_YYYYMMDD:4:2},${END_YYYYMMDD:6:2},${END_HH}00,
 Maximum_Timestep    = 15.,
 Met_Input_Frequency = $D01_FREQ.,
 Ems_Input_Frequency = 60.,
 Output_Frequency    = 60.,
 Map_Projection = '$MAP_PROJ',
 UTM_Zone       = 0,
 Longitude_Pole = $PROJ_LON0,
 Latitude_Pole  = $PROJ_LAT0,
 True_Latitude1 = $PROJ_TLAT1,
 True_Latitude2 = $PROJ_TLAT2,
 Number_of_Grids      = $N_DOMAINS,
 Master_SW_XCoord     = $D01_SW_X,
 Master_SW_YCoord     = $D01_SW_Y,
 Master_Cell_XSize    = $D01_DX,
 Master_Cell_YSize    = $D01_DX,
 Master_Grid_Columns  = $D01_NX,
 Master_Grid_Rows     = $D01_NY,
 Number_of_Layers     = $NLAYERS,
$NESTBLOCK
 Diagnostic_Error_Check = $1,
 Flexi_Nest             = .false.,
 Advection_Solver       = 'PPM',
 Vadvection_Solver      = 'IMPLICIT',
 Chemistry_Solver       = 'EBI',
 PiG_Submodel           = 'None',
 Probing_Tool           = 'None',
 Chemistry              = .true.,
 Drydep_Model           = 'ZHANG03',
 Bidi_NH3_Drydep        = .false.,
 Wet_Deposition         = .true.,
 ACM2_Diffusion         = .false.,
 Surface_Model          = .false.,
 Inline_Ix_Emissions    = 'BYPASS',
 Super_Stepping         = .true.,
 Gridded_Emissions      = .true.,
 Point_Emissions        = .false.,
 Ignore_Emission_Dates  = .true.,
 Root_Output_Name         = '$ROOTOUT',
 Average_Output_3D        = .false.,
 NetCDF_Format_Output     = .true.,
 NetCDF_Use_Compression   = .false.,
$SPBLOCK
 Chemistry_Parameters = '$CHEMPARAM',
 Photolysis_Rates     = '$TUVOUT',
 Ozone_Column         = '$O3OUT',
 Initial_Conditions   = '$IC',
 Boundary_Conditions  = '$BC',
 Top_Concentrations   = '$TC',
 Master_Grid_Restart  = ' ',
 Nested_Grid_Restart  = ' ',
 PiG_Restart          = ' ',
 Surface_Grid(1) = '$MET/camx.lu.d01.nc',
 Met3D_Grid(1)   = '$MET/camx.3d.d01.nc',
 Met2D_Grid(1)   = '$MET/camx.2d.d01.nc',
 Vdiff_Grid(1)   = '$MET/camx.kv.d01.nc.$KV_METHOD',
 Emiss_Grid(1,1) = '$EMI/emiss.d01.nc',
$GRID2
 /
CAMXEOF
}

ulimit -s unlimited 2>/dev/null
export OMP_NUM_THREADS=1

# 6a. cek setup dulu (.true. -> CAMx validasi semua input lalu berhenti)
log "6a. cek setup (Diagnostic_Error_Check=.true.)"
write_camx_in .true.
"$CAMXEXE" 2>&1 | tee "$OUT/camx.setupcheck.log" | tail -8
grep -qiE 'SUCCESSFUL MODEL STARTUP|Diagnostic run' "$OUT/camx.setupcheck.log" \
  || die "cek setup CAMx GAGAL -- perbaiki input dulu (lihat $OUT/camx.setupcheck.log)"
log "cek setup OK."

# 6b. run (.false.)
write_camx_in .false.
if [ "$RUN_MINUTES" -gt 0 ]; then
  log "6b. MODE UJI: CAMx jalan maks ${RUN_MINUTES} menit lalu dihentikan (tak sampai nc final)"
  timeout "${RUN_MINUTES}m" "$CAMXEXE" 2>&1 | tee "$OUT/camx.run.log" | tail -14
  rc=${PIPESTATUS[0]}
  if [ "$rc" -eq 124 ]; then
    log "UJI OK: CAMx berjalan ${RUN_MINUTES} menit tanpa crash lalu di-timeout. Setup + integrasi awal SEHAT."
  elif grep -qi 'END SIMULATION' "$OUT/camx.run.log"; then
    log "CAMx SELESAI dalam < ${RUN_MINUTES} menit (END SIMULATION)."
  else
    die "CAMx berhenti abnormal (rc=$rc) sebelum timeout -- lihat $OUT/camx.run.log"
  fi
  exit 0
fi
log "6b. simulasi penuh (Diagnostic_Error_Check=.false.) -- ini yang lama"
"$CAMXEXE" 2>&1 | tee "$OUT/camx.run.log" | tail -8
grep -qi 'END SIMULATION' "$OUT/camx.run.log" || die "CAMx berhenti sebelum END SIMULATION (lihat $OUT/camx.run.log)"

log "SELESAI. Output: $WORK/run/${ROOTOUT}.avrg.grd01.nc"
[ "$N_DOMAINS" -ge 2 ] && echo "           + ...avrg.grd02.nc (nest)"
