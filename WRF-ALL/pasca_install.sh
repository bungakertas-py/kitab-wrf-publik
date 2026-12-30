#!/usr/bin/env bash
# =============================================================================
#  pasca_install.sh -- menyamakan hasil instalasi dengan box acuan (Debian13-WRF, Des 2026)
#  Dipanggil otomatis di akhir:  bash BuildWRF4.6.1Gacor.bash -all
#  Bisa juga dijalankan sendiri (aman diulang; yang sudah ada dilewati, editan Anda TIDAK ditimpa):
#      bash ~/BuildWRF/WRF-ALL/pasca_install.sh
#
#  Prasyarat: -all sudah membangun WRF-ARW, WPS (+WPS_GEOG), WRFDA, ARWpost, CAMx di ~/Build_WRF.
#  EDGAR mentah (71 zip) diunggah lebih dulu ke ~/DATA/edgar_2022 (atau ada di <kit>/data/edgar_2022).
#
#  Tahap:  1 apt tambahan        2 8 geog chem             3 kerangka ~/DATA (skrip unduh) + 3b vegetasi fire_emis
#          4 EDGAR mentah        5 MEGAN penuh (25 GB)      6 EDGAR -> 23 file MOZCART
#          7 WRF-Chem (±1 jam)   8 anthro/megan/mozbc/fire/wes_coldens   9 TUV.phot
#         10 config chem (namelist.wps, namelist.input, *.inp)           11 WRFDA Senyar
#         12 CAMx Modul Bersih (~/CAMx)                                   13 verifikasi
#  Tiap tahap dilaporkan OK/GAGAL; tahap gagal tidak menghentikan tahap lain. Log: ~/Build_WRF/pasca_install.log
# =============================================================================
set -u
KIT_DIR="$(cd "$(dirname "$0")" && pwd)"            # .../BuildWRF/WRF-ALL
ROOT="$(dirname "$KIT_DIR")"                         # .../BuildWRF
CHEMKIT="$ROOT/WRF-Chem-upgrade"
SENYAR="$ROOT/WRFDA/namelist_senyar"
MB="$ROOT/WRF-CAMx/Modul Bersih"
B="$HOME/Build_WRF"; D="$HOME/DATA"
T="$B/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main"
CR="$B/WRF-4.6.1-CHEM/run"
LOG="$B/pasca_install.log"
export PATH="$PATH:/usr/sbin:/sbin"
mkdir -p "$B" "$D"; : > "$LOG"

HASIL=""
tahap() {  # tahap "judul" fungsi
  echo; echo "################ $1 ################" | tee -a "$LOG"
  if "$2" 2>&1 | tee -a "$LOG"; [ "${PIPESTATUS[0]}" -eq 0 ]; then HASIL+=$'\n'"  [ OK ]  $1"
  else HASIL+=$'\n'"  [GAGAL] $1  (lihat $LOG)"; fi
}
pasang() {  # pasang SUMBER TUJUAN : salin hanya bila tujuan belum ada (editan pengguna aman)
  if [ -e "$2" ]; then echo "  ada, dilewati: $2"; else cp -p "$1" "$2" && echo "  dipasang: $2"; fi
}

t_apt() {
  sudo apt-get install -y flex bison bzip2 unzip tmux aria2 nco python3-numpy python3-netcdf4 python3-pyproj
}

t_geogchem() {
  cd "$B/WPS_GEOG" || return 1
  local i
  for i in modis_landuse_21class_30s soiltype_top_2m soiltype_bot_2m albedo_ncep maxsnowalb erod clayfrac_5m sandfrac_5m; do
    [ -f "$i/index" ] && { echo "  ada: $i"; continue; }
    wget -c -q "https://www2.mmm.ucar.edu/wrf/src/wps_files/$i.tar.bz2" && tar xjf "$i.tar.bz2" && rm -f "$i.tar.bz2" \
      && echo "  dipasang: $i" || { echo "  GAGAL: $i"; return 1; }
  done
}

t_data() {
  cp -rn "$KIT_DIR/DATA_skel/." "$D/" && find "$D" -maxdepth 3 -name '*.sh' -exec chmod +x {} + \
    && echo "  kerangka ~/DATA: $(ls "$D" | tr '\n' ' ')"
}

t_finn_veg() {   # vegetasi fire_emis (statis, sekali): 4 x *_from_img.nc (±3,7 GB/file) -> ~/DATA/finn
  local src="$KIT_DIR/data/finn_veg" t ada=0
  mkdir -p "$D/finn"
  for t in tempfor tropfor shrub grass; do
    [ -s "$D/finn/${t}_from_img.nc" ] && { ada=$((ada + 1)); continue; }
    [ -f "$src/${t}_from_img.nc.tgz" ] || { echo "  $src/${t}_from_img.nc.tgz tidak ada (form ACOM: baca ~/DATA/finn/README.txt)"; return 1; }
    [ "$(df -BG --output=avail "$D/finn" | tail -1 | tr -dc 0-9)" -ge 5 ] || { echo "  ruang disk < 5 GB, ${t} dilewati"; return 1; }
    tar xzf "$src/${t}_from_img.nc.tgz" -O > "$D/finn/${t}_from_img.nc.part" \
      && mv "$D/finn/${t}_from_img.nc.part" "$D/finn/${t}_from_img.nc" && echo "  dipasang: ${t}_from_img.nc" \
      || { rm -f "$D/finn/${t}_from_img.nc.part"; echo "  GAGAL ekstrak ${t}"; return 1; }
  done
  echo "  vegetasi fire_emis: 4/4 di $D/finn ($ada sudah ada sebelumnya)"
}

t_edgar_mentah() {
  local n; n=$(ls "$D"/edgar_2022/*/*.zip 2>/dev/null | wc -l)
  if [ "$n" -lt 71 ] && [ -d "$KIT_DIR/data/edgar_2022" ]; then
    mkdir -p "$D/edgar_2022" && cp -rn "$KIT_DIR/data/edgar_2022/." "$D/edgar_2022/"
    n=$(ls "$D"/edgar_2022/*/*.zip 2>/dev/null | wc -l)
  fi
  # belum ada -> unduh dari GitHub Releases repo kit ini (tag data-edgar-2022: edgar_2022.tar.partNN + .sha256)
  if [ "$n" -lt 71 ] && command -v gh >/dev/null && git -C "$ROOT" remote get-url origin >/dev/null 2>&1; then
    local repo tmp="$D/.edgar_rilis"
    repo=$(git -C "$ROOT" remote get-url origin | sed -E 's#.*github\.com[:/]##; s#\.git$##')
    mkdir -p "$tmp" && echo "  unduh EDGAR dari GitHub Releases $repo (data-edgar-2022, ±3 GB) ..."
    gh release download data-edgar-2022 -R "$repo" -p 'edgar_2022.tar.part*' -p 'edgar_2022.tar.sha256' -D "$tmp" --skip-existing \
      || { echo "  GAGAL unduh rilis (gh auth login? nama tag?)"; return 1; }
    [ "$(cat "$tmp"/edgar_2022.tar.part* | sha256sum | cut -d' ' -f1)" = "$(cut -d' ' -f1 "$tmp/edgar_2022.tar.sha256")" ] \
      || { echo "  checksum EDGAR TIDAK cocok -> hapus $tmp lalu ulangi"; return 1; }
    cat "$tmp"/edgar_2022.tar.part* | tar xf - -C "$D" && rm -rf "$tmp"
    n=$(ls "$D"/edgar_2022/*/*.zip 2>/dev/null | wc -l)
  fi
  echo "  EDGAR mentah: $n/71 zip di $D/edgar_2022"
  [ "$n" -ge 71 ] || { echo "  -> unggah dulu folder edgar_2022 dari laptop ke $D/edgar_2022, lalu ulangi skrip ini"; return 1; }
}

t_megan() {  # tarball dihapus setelah ekstrak -> cek file dulu agar tak unduh ulang 3,2 GB
  [ "$(ls "$D"/megan/*.nc 2>/dev/null | wc -l)" -ge 19 ] && { echo "  sudah 19 file"; return 0; }
  bash "$D/megan/unduh_megan.sh" && rm -f "$D/megan.data.tar.gz"
}

t_edgar_mozart() {
  [ "$(ls "$D"/EDGAR2022_MOZART/*.nc 2>/dev/null | wc -l)" -ge 23 ] && { echo "  sudah 23 file"; return 0; }
  [ "$(ls "$D"/edgar_2022/*/*.zip 2>/dev/null | wc -l)" -ge 71 ] || { echo "  EDGAR mentah belum lengkap"; return 1; }
  bash "$D/EDGAR2022_MOZART/buat_edgar_mozcart.sh"
}

t_wrfchem() {
  [ -x "$B/WRF-4.6.1-CHEM/main/wrf.exe" ] && { echo "  sudah ada: WRF-4.6.1-CHEM"; return 0; }
  bash "$CHEMKIT/build_wrfchem.sh"
}

t_tools() {  # build hanya yg belum ada (build_anthro_emis.sh mengunduh ulang repo -> jangan diulang)
  local ok=0
  [ -x "$T/anthro_emiss/src/anthro_emis" ]   || bash "$CHEMKIT/build_anthro_emis.sh"     || ok=1
  [ -x "$T/megan_bio_emiss/megan_bio_emiss" ] || bash "$CHEMKIT/build_megan_bio_emiss.sh" || ok=1
  [ -x "$T/mozbc/mozbc" ]                    || bash "$CHEMKIT/build_mozbc.sh"            || ok=1
  [ -x "$T/fire_emiss/src/fire_emis" ]       || bash "$CHEMKIT/build_fire_emis.sh"        || ok=1
  [ -x "$T/wes_coldens/wesely" ]             || bash "$CHEMKIT/build_wes_coldens.sh"      || ok=1
  return $ok
}

t_tuv() {
  cd "$CR" || return 1
  [ -f wrf_tuv_xsqy.nc ] && { echo "  sudah ada"; return 0; }
  wget -q -O TUV.phot.bz2 https://www.acom.ucar.edu/wrf-chem/TUV.phot.bz2 && tar xjf TUV.phot.bz2 && rm -f TUV.phot.bz2 \
    && echo "  DATAE1/ DATAJ1/ wrf_tuv_xsqy.nc dipasang"
}

t_config_chem() {
  local W="$B/WPS-4.6.0" f
  [ -e "$W/Vtable" ] || { ln -s ungrib/Variable_Tables/Vtable.GFS "$W/Vtable" && echo "  link WPS: Vtable -> Vtable.GFS"; }
  # variasi domain simetris (pulau/provinsi/kota) -> ~/Build_WRF/Variasi_Namelist (salin bila belum ada)
  [ -d "$ROOT/Variasi_Namelist" ] && mkdir -p "$B/Variasi_Namelist" && cp -rn "$ROOT/Variasi_Namelist/." "$B/Variasi_Namelist/" \
    && echo "  Variasi_Namelist -> $B/Variasi_Namelist"
  # namelist.wps & namelist.input: ganti bawaan sekali (cadangan .bawaan); bila sudah versi kit -> biarkan
  if grep -q "CONTOH AWAL" "$W/namelist.wps" 2>/dev/null; then echo "  ada, dilewati: $W/namelist.wps"
  else [ -f "$W/namelist.wps.bawaan" ] || cp -p "$W/namelist.wps" "$W/namelist.wps.bawaan"; cp "$CHEMKIT/namelist.wps" "$W/namelist.wps" && echo "  dipasang: $W/namelist.wps"; fi
  if grep -q "CONTOH AWAL" "$CR/namelist.input" 2>/dev/null; then echo "  ada, dilewati: $CR/namelist.input"
  else [ -f "$CR/namelist.input.bawaan" ] || cp -p "$CR/namelist.input" "$CR/namelist.input.bawaan"; cp "$CHEMKIT/namelist.input" "$CR/namelist.input" && echo "  dipasang: $CR/namelist.input"; fi
  f="$T/anthro_emiss/src/mozcart.inp"   # contoh NCAR (IPCC) disingkirkan agar tak tertukar
  grep -q "IPCC_emissions" "$f" 2>/dev/null && mv "$f" "$f.contoh_ncar"
  pasang "$CHEMKIT/mozcart.inp" "$f"
  pasang "$CHEMKIT/bioemis.inp" "$T/megan_bio_emiss/bioemis.inp"
  pasang "$CHEMKIT/fire.inp"    "$T/fire_emiss/src/fire.inp"
  pasang "$CHEMKIT/mozbc.inp"   "$T/mozbc/mozbc.inp"
}

t_wrfda_senyar() {
  local V="$B/WRFDA-4.6.1/var" A="$B/WRF-4.6.1-ARW/run"
  ln -sf "$B/WRFDA-4.6.1/run/LANDUSE.TBL"        "$V/run/LANDUSE.TBL"
  ln -sf "$B/WRFDA-4.6.1/var/build/da_wrfvar.exe"    "$V/run/da_wrfvar.exe"
  ln -sf "$B/WRFDA-4.6.1/var/build/da_update_bc.exe" "$V/run/da_update_bc.exe"
  [ -e "$V/run/be.dat" ] || ln -s be.dat.cv3 "$V/run/be.dat"   # B-matrix generik CV3 (siap 3DVAR tanpa gen_be)
  echo "  link var/run: LANDUSE.TBL da_wrfvar.exe da_update_bc.exe be.dat->be.dat.cv3"
  local AKT="$ROOT/WRFDA/namelist_aktif"; [ -d "$AKT" ] || AKT="$SENYAR"   # aktif = kondisi server terakhir
  pasang "$AKT/namelist.input.wrfda_d01"    "$V/run/namelist.input"
  pasang "$AKT/parame.in"                   "$V/run/parame.in"
  pasang "$AKT/namelist.obsproc"            "$V/obsproc/namelist.obsproc"
  pasang "$SENYAR/namelist.input.wrfda_d01" "$V/run/namelist.input.senyar"
  pasang "$SENYAR/namelist.obsproc"         "$V/obsproc/namelist.obsproc.senyar"
  pasang "$SENYAR/namelist.wps"             "$B/WPS-4.6.0/namelist.wps.senyar"
  if grep -q "e_we *= *201" "$A/namelist.input" 2>/dev/null; then echo "  ada, dilewati: $A/namelist.input"
  else [ -f "$A/namelist.input.bawaan" ] || cp -p "$A/namelist.input" "$A/namelist.input.bawaan"; cp "$SENYAR/namelist.input" "$A/namelist.input" && echo "  dipasang: $A/namelist.input (Senyar)"; fi
  mkdir -p "$B/genbe" && pasang "$SENYAR/forecast_one_init.py" "$B/genbe/forecast_one_init.py"
}

t_camx_modul() {  # struktur Modul Bersih: ~/CAMx/{tarballs,src,data,run}; src = salinan build -camx (15 patch sama)
  local C="$HOME/CAMx"
  mkdir -p "$C"/{tarballs,src,modul} "$C/data/wrfout" "$C"/run/{met,o3col,photo,icbc,emiss,outputs}
  cp -n "$KIT_DIR"/camx_tarballs/*.tgz "$C/tarballs/"
  [ -d "$C/src/src.v7.32" ] || cp -a "$B/WRF-CAMx/src/." "$C/src/" || return 1
  [ -e "$C/data/edgar" ] || ln -s "$D/edgar_2022" "$C/data/edgar"
  [ -e "$C/data/waccm" ] || ln -s "$D/WACCM"      "$C/data/waccm"
  [ -e "$C/data/omi" ]   || ln -s "$D/OMI"        "$C/data/omi"
  cp -n "$MB"/*.py "$MB/Modul_CAMx_Manual.pdf" "$C/modul/" 2>/dev/null
  grep -q 'CAMX_HOME' "$HOME/.bashrc" || echo 'export CAMX_HOME=$HOME/CAMx' >> "$HOME/.bashrc"
  echo "  ~/CAMx: $(ls "$C" | tr '\n' ' ') | src: $(ls "$C/src" | tr '\n' ' ')"
}

t_verifikasi() {
  DEV="$CHEMKIT" bash "$CHEMKIT/verify_chem_toolchain.sh"
}

tahap "1/13 apt tambahan (flex bison python netCDF)"        t_apt
tahap "2/13 8 geog chem ke WPS_GEOG"                        t_geogchem
tahap "3/13 kerangka ~/DATA + skrip unduh"                  t_data
tahap "3b/13 vegetasi fire_emis (4 x 3,7 GB) ke ~/DATA/finn" t_finn_veg
tahap "4/13 EDGAR mentah (71 zip)"                          t_edgar_mentah
tahap "5/13 MEGAN penuh (unduh 3,2 GB -> 19 file)"          t_megan
tahap "6/13 EDGAR -> 23 file MOZCART"                       t_edgar_mozart
tahap "7/13 build WRF-Chem (WRF-4.6.1-CHEM)"                t_wrfchem
tahap "8/13 build anthro/megan/mozbc/fire/wes_coldens"      t_tools
tahap "9/13 TUV.phot (fotolisis phot_opt=4)"                t_tuv
tahap "10/13 config chem (namelist + .inp)"                 t_config_chem
tahap "11/13 WRFDA Senyar (namelist, LANDUSE, genbe)"       t_wrfda_senyar
tahap "12/13 CAMx Modul Bersih (~/CAMx)"                    t_camx_modul
tahap "13/13 verifikasi toolchain chem"                     t_verifikasi

echo; echo "================ RINGKASAN pasca_install ================"
echo "$HASIL"
echo "Yang tetap manual per kasus: data dinamis (bash ~/DATA/<folder>/unduh.sh: gfs, finn, obs, genbe_gfs),"
echo "WACCM lewat form (~/DATA/WACCM/TUTORIAL_WACCM.txt), lalu isi fn_moz di mozbc.inp & WACCM_FILE di case.conf."
echo "Log lengkap: $LOG"
