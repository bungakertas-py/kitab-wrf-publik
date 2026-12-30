#!/bin/bash
# ============================================================================
#  fetch_offline_tarballs.sh
#  Isi  <kit>/src_tarballs/  dengan tarball sumber (WRF/WPS/Jasper/ARWpost/geog)
#  supaya kit bisa dipakai OFFLINE di komputer lain.
#
#  Untuk tiap tarball, prioritas:
#    (1) sudah ada & valid di src_tarballs         -> lewati
#    (2) ada salinan di ~/Build_WRF (hasil build   -> SALIN (tak perlu unduh!)
#        sebelumnya) atau ~/Build_WRF/LIBRARIES
#    (3) baru wget dari internet
#  Jadi di box yang sudah pernah build, semuanya cukup DISALIN (termasuk geog
#  2.6 GB); di mesin BARU yang kosong barulah di-wget.
#
#  CAMx (6 tgz, camx.com butuh login) TIDAK di sini -- sudah di <kit>/camx_tarballs/.
#
#  Pakai:
#     bash fetch_offline_tarballs.sh            # semua termasuk geog
#     bash fetch_offline_tarballs.sh --no-geog  # tanpa WPS_GEOG (hemat 2.64 GB)
# ============================================================================
set -u
WRFv="4.6.1"
WPSv="4.6.0"
KIT="$(cd "$(dirname "$0")/.." && pwd)"          # <kit> = induk folder tools/
TB="$KIT/src_tarballs"
mkdir -p "$TB"

# Lokasi salinan lokal (hasil build sebelumnya) yang boleh dipakai tanpa unduh
LOCAL_SRCS=("$HOME/Build_WRF" "$HOME/Build_WRF/LIBRARIES")

WITH_GEOG="yes"
[ "${1:-}" = "--no-geog" ] && WITH_GEOG="no"

get() {  # get <namafile> <url>
  local name="$1" url="$2" out="$TB/$1" src
  # (1) sudah ada & valid -> lewati
  if [ -s "$out" ] && gzip -t "$out" 2>/dev/null; then
    echo "  ada & valid, lewati : $name"; return
  fi
  # (2) salinan lokal di box -> salin (menimpa partial bila ada)
  for src in "${LOCAL_SRCS[@]}"; do
    if [ -s "$src/$name" ]; then
      echo "  salin dari $src : $name"
      cp -f "$src/$name" "$out" && return
    fi
  done
  # (3) unduh
  echo "  unduh : $name"
  wget -c "$url" -O "$out" || { echo "  GAGAL: $name"; rm -f "$out"; }
}

echo "Kit  : $KIT"
echo "Tujuan: $TB"
echo "Sumber lokal dicek: ${LOCAL_SRCS[*]}"
echo

get "WRFV${WRFv}.tar.gz"        "https://github.com/wrf-model/WRF/releases/download/v${WRFv}/v${WRFv}.tar.gz"
get "WPSV${WPSv}.TAR.gz"        "https://github.com/wrf-model/WPS/archive/v${WPSv}.tar.gz"
get "jasper-1.900.1.tar.gz"     "https://www2.mmm.ucar.edu/wrf/OnLineTutorial/compile_tutorial/tar_files/jasper-1.900.1.tar.gz"
get "ARWpost_V3.tar.gz"         "https://www2.mmm.ucar.edu/wrf/src/ARWpost_V3.tar.gz"

if [ "$WITH_GEOG" = "yes" ]; then
  get "geog_high_res_mandatory.tar.gz" "https://www2.mmm.ucar.edu/wrf/src/wps_files/geog_high_res_mandatory.tar.gz"
fi

echo
echo "Isi src_tarballs:"
ls -lh "$TB"
