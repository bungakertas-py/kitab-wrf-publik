#!/bin/bash
# =====================================================================
#  Render 3 metode (kontrol / cv3 / cv7) -> PNG per folder -> GIF.
#  PNG dipisah per metode+field:  frames/<metode>_<field>/
#  Jalankan DARI folder berisi: plot_senyar.gs, frames_to_gif.py,
#  dan ketiga pasangan .ctl/.dat (mis. ~/Build_WRF/ARWpost/senyar).
#  Pakai:  bash make_frames.sh [wspd|slp|tc|rain|rainr]
# =====================================================================
set -e
cd "$(dirname "$0")"

# supaya GrADS menemukan cbar.gs milik ARWpost
export GASCRP=$HOME/Build_WRF/ARWpost/scripts

FIELD=${1:-wspd}          # wspd (default) atau slp

render () {                # $1=ctl  $2=label  $3=tag(folder)
  ctl=$1 ; lab=$2 ; tag=$3
  dir="frames/${tag}_${FIELD}"
  if [ ! -e "$ctl" ]; then echo "LEWAT: $ctl belum ada"; return; fi
  echo ">>> $lab  ($ctl)  ->  $dir/"
  mkdir -p "$dir"
  rm -f "$dir"/*.png
  grads -blc "run plot_senyar.gs $ctl $lab $dir $FIELD"
  python3 frames_to_gif.py "$dir" "senyar_${tag}_${FIELD}.gif" 1000
}

# --- sesuaikan nama .ctl bila berbeda ---
render senyar_kontrol.ctl Kontrol kontrol
render senyar_cv3.ctl     DA-cv3  cv3
render senyar_cv7.ctl     DA-cv7  cv7

# --- GIF gabungan 3-panel: Kontrol | cv3 | cv7 (dua rasio) ---
echo ">>> Gabungan 3-panel (Kontrol | cv3 | cv7)"
python3 combine_gif.py "$FIELD" land "senyar_3metode_${FIELD}_landscape.gif" 1000 800
python3 combine_gif.py "$FIELD" port "senyar_3metode_${FIELD}_potret.gif"    1000 800

echo "------------------------------------------------------------"
echo "PNG : frames/kontrol_${FIELD} , frames/cv3_${FIELD} , frames/cv7_${FIELD}"
echo "GIF : senyar_kontrol_${FIELD}.gif , senyar_cv3_${FIELD}.gif , senyar_cv7_${FIELD}.gif"
echo "GAB : senyar_3metode_${FIELD}_landscape.gif (panel 4:3)"
echo "      senyar_3metode_${FIELD}_potret.gif    (panel 3:4)"
