#!/bin/bash
# =====================================================================
#  unduh_data_wrf.sh — pengunduh data WRF serba-guna, RENTANG WAKTU BEBAS.
#  Tanpa login. Aman diulang: file lengkap dilewati, file terputus dilanjutkan.
#
#  Letak: ~/DATA/unduh_data_wrf.sh ; tiap folder punya pemicu sendiri: cd ~/DATA/gfs && bash unduh.sh
#  MODE INTERAKTIF (menu + isian rentang):   bash unduh_data_wrf.sh
#  ISIAN SATU SUMBER (tanpa --mulai):        bash unduh_data_wrf.sh gfs [--ke FOLDER]
#  MODE PERINTAH:  bash unduh_data_wrf.sh <sumber> --mulai YYYYMMDDHH [--sampai YYYYMMDDHH]
#                       [--tiap JAM] [--jam AWAL-AKHIR] [--langkah JAM] [--ke FOLDER] [--cek]
#
#  Sumber (semua lewat API/arsip publik):
#    gfs      GFS 0.25 ramalan (GDEX d084001). --mulai/--sampai = SIKLUS, --tiap = jarak siklus,
#             --jam = jam ramalan (mis. 24-96), --langkah = jarak jam ramalan (bawaan 3)
#    fnl      FNL/GDAS 0.25 analisis f00 (GDEX d083003), tiap 6 jam
#    upper    obs little_r upper-air  OBS:YYYYMMDDHH        (GDEX d351000), 00/06/12/18Z
#    surface  obs little_r permukaan  SURFACE_OBS:YYYYMMDDHH (GDEX d461000), 00/06/12/18Z
#    obs      upper + surface sekaligus
#    waccm    WACCM global harian (ACOM). HANYA ±1 tahun terakhir; ±8,6 GB/hari.
#             Episode lebih lama: minta subset lewat form acom.ucar.edu/waccm/download.shtml
#    finn     FINN v2.9.1 near-real-time, emisi kebakaran harian (speciasi MOZART) utk fire_emis WRF-Chem.
#             1 file/hari (±9 MB .txt.gz). Tersedia ±1 Mei 2026 s/d beberapa hari lalu. Tahun lama
#             (2002-2025): arsip GDEX d312009 (FINNv2.5, file tahunan), unduh manual.
#  --cek  = tampilkan daftar file + total ukuran saja, tanpa mengunduh.
#
#  Contoh:
#    bash unduh_data_wrf.sh gfs --mulai 2026091700 --sampai 2026092100 --tiap 6 --jam 0-3   # run biasa, interval_seconds 10800
#    bash unduh_data_wrf.sh gfs --mulai 2025112300 --jam 24-27            # uji 3 jam Senyar
#    bash unduh_data_wrf.sh gfs --mulai 2025111700 --sampai 2025112312 --tiap 12 --jam 0-24 --ke ~/DATA/genbe_gfs
#    bash unduh_data_wrf.sh obs --mulai 2025112400                         # obs 3DVAR 24 Nov 00Z
#    bash unduh_data_wrf.sh fnl --mulai 2023081000 --sampai 2023081800 --cek
#    bash unduh_data_wrf.sh finn --mulai 20260915 --sampai 20260920      # fire 6 hari
#
#  Bawaan folder: gfs ~/DATA/gfs | fnl ~/DATA/fnl | obs ~/DATA/obs/{upper,surface} | waccm ~/DATA/WACCM | finn ~/DATA/finn
#  Folder tujuan WAJIB di filesystem Linux (nama OBS:... memakai titik dua, ilegal di NTFS).
# =====================================================================
set -u
GDEX=https://osdf-director.osg-htc.org/ncar/gdex
GDEX_LANGSUNG=https://data.gdex.ucar.edu   # server asli GDEX: cadangan bila cache OSDF error (mis. node Singapura HTTP 500)
WACCM_URL=https://www.acom.ucar.edu/waccm/DATA/f.e22.beta02.FWSD.f09_f09_mg17.cesm2_2_beta02.forecast.001.cam.h3
# shortcut: hanya folder NRT FINN2.9 (±Mei 2026 ke depan); kalau ACOM memindah/arsip folder ini, ganti URL-nya
FINN_URL=https://www.acom.ucar.edu/acresp/MODELING/finn_emis_txt/FINN2.9/txt/FINNv2.9.1_NRTmodvrs_MOZART

bantuan()  { sed -n '3,/^# =====/p' "$0" | sed '$d; s/^# \{0,2\}//'; }
gagal()    { echo "!! $*" >&2; return 1; }
norm()     { [[ "$1" =~ ^[0-9]{8}$ ]] && echo "${1}00" || echo "$1"; }     # YYYYMMDD -> YYYYMMDD00
cekwaktu() { [[ "$1" =~ ^[0-9]{10}$ ]] && date -u -d "${1:0:4}-${1:4:2}-${1:6:2} ${1:8:2}:00 UTC" >/dev/null 2>&1 \
               || gagal "waktu '$1' salah, format YYYYMMDDHH (mis. 2025112400)"; }
tambah()   { date -u -d "${1:0:4}-${1:4:2}-${1:6:2} ${1:8:2}:00 UTC +$2 hours" +%Y%m%d%H; }
diLinux()  { case "$(realpath -m "$1")" in /mnt/*) gagal "$1 ada di /mnt (Windows). Pakai folder Linux, mis. ~/DATA";; esac; }
lengkap()   { [ "$(stat -c %s "$1" 2>/dev/null || echo 0)" = "$2" ] && [ ! -e "$1.aria2" ]; }   # .aria2 = unduhan paralel belum selesai
bawaanTiap() { case "$1" in waccm|finn) echo 24;; *) echo 6;; esac; }

# ---- susun daftar URL -> tujuan dari: SUMBER MULAI SAMPAI TIAP JAM LANGKAH KE ----
susun() {
  URLS=(); DESTS=()
  MULAI=$(norm "$MULAI"); SAMPAI=$(norm "${SAMPAI:-$MULAI}")
  cekwaktu "$MULAI" || return 1; cekwaktu "$SAMPAI" || return 1
  [ "$SAMPAI" -ge "$MULAI" ] || { gagal "akhir rentang lebih awal dari awal"; return 1; }
  [[ "$TIAP" =~ ^[1-9][0-9]*$ ]] || { gagal "jarak waktu (--tiap) harus bilangan jam > 0"; return 1; }
  KE="${KE/#\~/$HOME}"
  local t f n dir
  case "$SUMBER" in
    gfs)
      [[ "$JAM" =~ ^[0-9]+-[0-9]+$ ]] || { gagal "jam ramalan wajib AWAL-AKHIR (mis. 24-96)"; return 1; }
      local f0=$((10#${JAM%-*})) f1=$((10#${JAM#*-}))
      [ "$f1" -ge "$f0" ] || { gagal "jam ramalan: akhir < awal"; return 1; }
      [[ "$LANGKAH" =~ ^[1-9][0-9]*$ ]] || { gagal "langkah jam ramalan harus bilangan > 0"; return 1; }
      dir="${KE:-$HOME/DATA/gfs}"; diLinux "$dir" || return 1
      for ((t = MULAI; t <= SAMPAI; )); do
        for ((f = f0; f <= f1; f += LANGKAH)); do
          n=$(printf 'gfs.0p25.%s.f%03d.grib2' "$t" "$f")
          URLS+=("$GDEX/d084001/${t:0:4}/${t:0:8}/$n"); DESTS+=("$dir/$n")
        done
        t=$(tambah "$t" "$TIAP")
      done ;;
    fnl)
      dir="${KE:-$HOME/DATA/fnl}"; diLinux "$dir" || return 1
      for ((t = MULAI; t <= SAMPAI; )); do
        n=gdas1.fnl0p25.$t.f00.grib2
        URLS+=("$GDEX/d083003/${t:0:4}/${t:0:6}/$n"); DESTS+=("$dir/$n")
        t=$(tambah "$t" "$TIAP")
      done ;;
    upper|surface|obs)
      dir="${KE:-$HOME/DATA/obs}"; diLinux "$dir" || return 1
      for ((t = MULAI; t <= SAMPAI; )); do
        [ "$SUMBER" != surface ] && { URLS+=("$GDEX/d351000/little_r/${t:0:4}/OBS:$t");         DESTS+=("$dir/upper/OBS:$t"); }
        [ "$SUMBER" != upper ]   && { URLS+=("$GDEX/d461000/little_r/${t:0:4}/SURFACE_OBS:$t"); DESTS+=("$dir/surface/SURFACE_OBS:$t"); }
        t=$(tambah "$t" "$TIAP")
      done ;;
    waccm)
      dir="${KE:-$HOME/DATA/WACCM}"; diLinux "$dir" || return 1
      for ((t = MULAI; t <= SAMPAI; )); do
        n=$(basename "$WACCM_URL").${t:0:4}-${t:4:2}-${t:6:2}-00000.nc
        URLS+=("$WACCM_URL.${t:0:4}-${t:4:2}-${t:6:2}-00000.nc"); DESTS+=("$dir/$n")
        t=$(tambah "$t" "$TIAP")
      done ;;
    finn)
      dir="${KE:-$HOME/DATA/finn}"; diLinux "$dir" || return 1
      for ((t = MULAI; t <= SAMPAI; )); do
        n=$(basename "$FINN_URL")_${t:0:8}.txt.gz
        URLS+=("${FINN_URL}_${t:0:8}.txt.gz"); DESTS+=("$dir/$n")
        t=$(tambah "$t" "$TIAP")
      done ;;
    *) gagal "sumber tak dikenal: $SUMBER (gfs|fnl|upper|surface|obs|waccm|finn)"; return 1 ;;
  esac
}

# ---- tahap 1: ukuran di server (HEAD) + ruang disk ----
periksa() {
  echo "== $SUMBER: ${#URLS[@]} file"
  SIZES=(); TOTAL=0; SISA=0; ADA_HILANG=0
  local i h kode sz punya st p
  for i in "${!URLS[@]}"; do
    h=$(curl -sIL --retry 3 -w 'KODE:%{http_code}\n' "${URLS[$i]}" | tr -d '\r'); kode=${h##*KODE:}
    if [ "$kode" != 200 ] && [[ ${URLS[$i]} == "$GDEX"/* ]]; then   # cache OSDF gagal -> pakai server GDEX langsung
      URLS[$i]=$GDEX_LANGSUNG${URLS[$i]#"$GDEX"}
      h=$(curl -sIL --retry 3 -w 'KODE:%{http_code}\n' "${URLS[$i]}" | tr -d '\r'); kode=${h##*KODE:}
    fi
    sz=$(awk 'tolower($1)=="content-length:"{v=$2} END{print v}' <<<"$h")
    if [ "$kode" != 200 ] || [ -z "$sz" ]; then
      SIZES+=(""); ADA_HILANG=1
      printf '  %-40s TIDAK ADA di server (HTTP %s)\n' "$(basename "${DESTS[$i]}")" "$kode"; continue
    fi
    SIZES+=("$sz"); TOTAL=$((TOTAL + sz))
    punya=$(stat -c %s "${DESTS[$i]}" 2>/dev/null || echo 0)
    if lengkap "${DESTS[$i]}" "$sz"; then st="sudah lengkap"; else st="perlu diunduh"; SISA=$((SISA + sz - punya)); fi
    printf '  %-40s %8s MB  %s\n' "$(basename "${DESTS[$i]}")" $((sz / 1000000)) "$st"
  done
  p=$(dirname "${DESTS[0]}"); while [ ! -d "$p" ]; do p=$(dirname "$p"); done
  BEBAS=$(df -B1 --output=avail "$p" | tail -1)
  # Di WSL, df Linux = kapasitas virtual VHDX; ruang nyata = drive C: tempat VHDX disimpan.
  if [ -d /mnt/c ] && mountpoint -q /mnt/c; then
    local c; c=$(df -B1 --output=avail /mnt/c | tail -1); [ "$c" -lt "$BEBAS" ] && BEBAS=$c
  fi
  echo "Total: $((TOTAL / 1000000)) MB | perlu diunduh: $((SISA / 1000000)) MB | ruang bebas: $((BEBAS / 1000000)) MB"
}

# ---- tahap 2: unduh ----
unduh() {
  [ "$SISA" -lt "$BEBAS" ] || { gagal "ruang disk tidak cukup. Persempit rentang atau kosongkan disk."; return 1; }
  local i sz out g=$ADA_HILANG
  for i in "${!URLS[@]}"; do
    sz=${SIZES[$i]}; out=${DESTS[$i]}; [ -n "$sz" ] || continue
    mkdir -p "$(dirname "$out")"
    lengkap "$out" "$sz" && continue
    echo ">> $(basename "$out") ($((sz / 1000000)) MB)"
    if [ "$SUMBER" = waccm ] && command -v aria2c >/dev/null; then   # ACOM membatasi per koneksi -> 16 koneksi (spt cirrus)
      aria2c -c -x 16 -s 16 --console-log-level=warn --summary-interval=60 -d "$(dirname "$out")" -o "$(basename "$out")" "${URLS[$i]}" \
        || { echo "!! terputus: $(basename "$out")"; g=1; continue; }
    else
      curl -fL --retry 5 -C - -o "$out" "${URLS[$i]}" \
        || { [[ ${URLS[$i]} == "$GDEX"/* ]] && curl -fL --retry 5 -C - -o "$out" "$GDEX_LANGSUNG${URLS[$i]#"$GDEX"}"; } \
        || { echo "!! terputus: $(basename "$out")"; g=1; continue; }
    fi
    lengkap "$out" "$sz" || { echo "!! belum lengkap/ukuran tidak cocok: $(basename "$out")"; g=1; }
  done
  [ "$g" = 0 ] && echo "SELESAI: semua file lengkap." || { echo "ADA YANG GAGAL/TIDAK ADA: ulangi (melanjutkan, tidak dari nol)."; return 1; }
}

tanya() { local v; read -r -p "$1 [$2]: " v || true; echo "${v:-$2}"; }

panduan() {   # penjelasan singkat sebelum isian interaktif (nilai dalam [..] = bawaan, Enter = pakai)
  echo "------------------------------------------------------------------------"
  case "$SUMBER" in
    gfs) cat <<'EOF'
 GFS: nama file gfs.0p25.<SIKLUS>.f<JAM>.grib2 -> isinya VALID pada SIKLUS + JAM ramalan.
      Waktu awal/akhir = SIKLUS (00/06/12/18Z), dari jam mulai s/d jam akhir run. Arsip hanya per 3 jam.
  Resep:
   - Run biasa, data tiap 3 jam (interval_seconds = 10800): jarak 6, jam 0-3, langkah 3 -> f000+f003
   - Run biasa, data tiap 6 jam (interval_seconds = 21600): jarak 6, jam 0-0 -> f000 saja
   - Mode prakiraan satu siklus (mis. 4 hari)             : akhir = awal, jam 0-96, langkah 3
   - GEN_BE CV5/CV7 (metode NMC, butuh +12 & +24 jam)     : jarak 12, jam 0-24 (folder genbe_gfs)
  link_grib di WPS: ambil hanya yang dipakai, mis. ./link_grib.csh <folder>/gfs.0p25.*.f00[03].grib2
EOF
;;
    fnl) cat <<'EOF'
 FNL: analisis murni tiap 6 jam (00/06/12/18Z), 1 file per waktu -> interval_seconds = 21600.
      Waktu awal/akhir = jam mulai/akhir run, jarak 6. Vtable.GFS.
EOF
;;
    upper|surface|obs) cat <<'EOF'
 OBS little_r (OBSPROC -> WRFDA 3DVAR): cukup JAM ANALISIS = jam mulai run (mis. 2026091700),
      jadi awal = akhir. Tersedia 00/06/12/18Z; jendela waktu obs diatur time_window_min/max di namelist.obsproc.
      3DVAR cycling (analisis tiap 6 jam): isi awal..akhir dengan jarak 6.
EOF
;;
    waccm) cat <<'EOF'
 WACCM: TANPA FORM untuk ±1 tahun terakhir. 1 file global per HARI (±8,6 GB). Isi TANGGAL YYYYMMDD, jarak 24.
      Rentang = H-1 sebelum mulai run s/d hari akhir run (mozbc perlu menutupi seluruh periode).
      Bila aria2 terpasang (sudo apt install -y aria2) diunduh 16 koneksi paralel (lebih cepat).
      SESUDAH unduh, gabung + potong ke kotak domain jadi 1 file untuk mozbc (fn_moz):
         python3 gabung_waccm.py --bbox S N W E     (atau --geo geo_em.d01.nc ; tambah --hapus utk buang file harian)
      Periode lebih lama dari ±1 tahun: form (baca TUTORIAL_WACCM.txt).
EOF
;;
    finn) cat <<'EOF'
 FINN: emisi kebakaran HARIAN, 1 file per hari. Isi TANGGAL YYYYMMDD, jarak 24.
      Rentang = setiap hari yang disentuh run: run 17 Sep 00Z - 21 Sep 00Z -> 20260917 s/d 20260921 (5 file),
      sama dengan jumlah fire_filename di fire.inp. Setelah unduh: gunzip -k *.gz (fire_emis butuh .txt).
EOF
;;
  esac
  echo "------------------------------------------------------------------------"
}

isian() {   # tanya rentang utk $SUMBER (KE boleh sudah diisi), cek, tawarkan unduh
  local lanjut label="Waktu awal YYYYMMDDHH" jam0="0-3"
  panduan
  case "$SUMBER" in gfs) label="Waktu awal (siklus) YYYYMMDDHH";; waccm|finn) label="Tanggal awal YYYYMMDD";; esac
  MULAI=""
  while [ -z "$MULAI" ]; do
    read -r -p "$label: " MULAI || { echo; return 1; }
  done
  SAMPAI=$(tanya "${label/awal/akhir}" "$MULAI")
  TIAP=$(bawaanTiap "$SUMBER")
  case "$KE" in *genbe*) [ "$SUMBER" = gfs ] && { TIAP=12; jam0="0-24"; };; esac   # dipanggil dari folder genbe_gfs
  [ "$SAMPAI" != "$MULAI" ] && TIAP=$(tanya "Jarak antar waktu (jam)" "$TIAP")
  JAM=""; LANGKAH=3
  if [ "$SUMBER" = gfs ]; then JAM=$(tanya "Jam ramalan AWAL-AKHIR" "$jam0"); LANGKAH=$(tanya "Langkah jam ramalan" 3); fi
  susun || return 1
  periksa
  read -r -p "Unduh sekarang? (y/n) [n]: " lanjut || lanjut=n
  case "$lanjut" in y|Y) unduh ;; *) echo "(tidak diunduh)" ;; esac
}

interaktif() {
  local pil lanjut
  while true; do
    echo
    echo "=========== UNDUH DATA WRF ==========="
    echo " 1) GFS 0.25 ramalan          (met untuk WPS)"
    echo " 2) FNL 0.25 analisis         (met untuk WPS, hindcast)"
    echo " 3) OBS upper-air little_r    (WRFDA OBSPROC)"
    echo " 4) OBS surface little_r      (WRFDA OBSPROC)"
    echo " 5) OBS upper + surface"
    echo " 6) WACCM global              (IC/BC CAMx & WRF-Chem; hanya ±1 tahun terakhir)"
    echo " 7) FINN kebakaran harian     (fire_emis WRF-Chem; ±Mei 2026 ke depan)"
    echo " q) keluar"
    read -r -p "Pilih: " pil || return 0
    case "$pil" in 1) SUMBER=gfs;; 2) SUMBER=fnl;; 3) SUMBER=upper;; 4) SUMBER=surface;; 5) SUMBER=obs;; 6) SUMBER=waccm;; 7) SUMBER=finn;;
                   q|Q) return 0;; *) echo "pilihan tidak dikenal"; continue;; esac
    KE=""; isian
    read -r -p "Unduh data lain? (y/n) [y]: " lanjut || return 0
    case "$lanjut" in n|N) return 0 ;; esac
  done
}

command -v curl >/dev/null || { echo "!! curl tidak ada: sudo apt-get install -y curl"; exit 1; }
if [ $# -eq 0 ]; then interaktif; exit $?; fi
case "$1" in -h|--help) bantuan; exit 0;; esac
SUMBER="$1"; shift
MULAI=""; SAMPAI=""; TIAP=""; JAM=""; LANGKAH=3; KE=""; CEK=0
while [ $# -gt 0 ]; do
  case "$1" in
    --mulai|--siklus) MULAI="${2:-}"; shift ;;
    --sampai)  SAMPAI="${2:-}"; shift ;;
    --tiap)    TIAP="${2:-}"; shift ;;
    --jam)     JAM="${2:-}"; shift ;;
    --langkah) LANGKAH="${2:-}"; shift ;;
    --ke)      KE="${2:-}"; shift ;;
    --cek)     CEK=1 ;;
    *) echo "!! opsi tak dikenal: $1 (lihat: bash $0 --help)"; exit 1 ;;
  esac; shift
done
case "$SUMBER" in gfs|fnl|upper|surface|obs|waccm|finn) ;; *) echo "!! sumber tak dikenal: $SUMBER (gfs|fnl|upper|surface|obs|waccm|finn)"; exit 1;; esac
if [ -z "$MULAI" ]; then isian; exit $?; fi
TIAP="${TIAP:-$(bawaanTiap "$SUMBER")}"
susun || exit 1
periksa
[ "$CEK" = 1 ] && { echo "(--cek: tidak ada yang diunduh)"; exit $ADA_HILANG; }
unduh
