#!/bin/bash
# =====================================================================
#  pasang_hydro.sh -- WRF-Hydro coupled SIAP-RUN untuk satu kasus (bawaan: banjir Jakarta Jan 2026)
#
#  Script ini HANYA menyiapkan wadah (di folder standar, tanpa folder kasus / symlink kasus):
#   1. build ~/Build_WRF/WRF-4.6.1-Hydro (WRF 4.6.1 + WRF-Hydro v5.3.0 bawaan tarball; WPS TIDAK disentuh)
#   2. alat GIS: git, Miniforge (~/miniforge3, TANPA conda init) + env wrfh_gis_env + NCAR wrf_hydro_gis_preprocessor
#      (+ unduh_dem.py di ~/DATA/dem)
#   3. namelist kasus -> WPS-4.6.0/namelist.wps
#                        WRF-4.6.1-Hydro/run/{namelist.input, hydro.namelist, HYDRO.TBL, CHANPARM.TBL} + folder DOMAIN/
#                        + run/wrf.exe pembungkus (paksa OpenMPI btl self,tcp; perintah run tetap biasa)
#                        WRFDA-4.6.1/var/obsproc/namelist.obsproc, var/run/{namelist.input, parame.in} (+ link be.dat, fg, ...)
#      File asli disimpan sekali sebagai *.lama. Setelah terpasang, editan pengguna TIDAK ditimpa saat script diulang.
#  geogrid, DEM, GIS (Fulldom -> run/DOMAIN), real, DA, wrf.exe dikerjakan PENGGUNA sendiri, urutannya di
#  ~/Build_WRF/WRF-4.6.1-Hydro/run/LANGKAH_RUN.txt (langkah khusus WRF-Hydro ditandai [HYDRO]).
#
#  Pakai:  bash ~/BuildWRF/WRF-ALL/pasang_hydro.sh
#  Kasus lain: KASUS=nama VN_KASUS=/path/folder_namelist RFAC=4 bash pasang_hydro.sh
#              (namelist kasus baru hanya dipasang bila penanda run/.kasus_terpasang dihapus dulu)
# =====================================================================
set -u
KIT_DIR="$(cd "$(dirname "$0")" && pwd)"            # .../WRF-ALL
ROOT="$(dirname "$KIT_DIR")"                         # repo/kit (berisi Variasi_Namelist)
B="$HOME/Build_WRF"; D="$HOME/DATA"
H="$B/WRF-4.6.1-Hydro"; R="$H/run"
W="$B/WPS-4.6.0"; V="$B/WRFDA-4.6.1/var"
KASUS="${KASUS:-jakarta}"
VN="$ROOT/Variasi_Namelist"; [ -d "$VN" ] || VN="$B/Variasi_Namelist"
VN_KASUS="${VN_KASUS:-$VN/4_banjir_jakarta}"
RFAC="${RFAC:-4}"                                    # grid routing = dx d02 / RFAC (1 km / 4 = 250 m = DXRT)
GISDIR="$B/WRF-Hydro-GIS"; G="$GISDIR/$KASUS"
GISENV="$HOME/miniforge3/envs/wrfh_gis_env"
GISTOOL="$GISDIR/wrfhydro_gis/Build_Routing_Stack.py"
TANDA="$R/.kasus_terpasang"
LOG="$B/pasang_hydro.log"
export PATH="$PATH:/usr/sbin:/sbin"
mkdir -p "$B"; : > "$LOG"

HASIL=""
tahap() {  # tahap "judul" fungsi
  echo; echo "################ $1 ################" | tee -a "$LOG"
  if "$2" 2>&1 | tee -a "$LOG"; [ "${PIPESTATUS[0]}" -eq 0 ]; then HASIL+=$'\n'"  [ OK ]  $1"
  else HASIL+=$'\n'"  [GAGAL] $1  (lihat $LOG)"; fi
}
pasang() {  # pasang SUMBER TUJUAN: file asli TUJUAN disimpan sekali sebagai TUJUAN.lama
  [ -e "$2" ] && [ ! -e "$2.lama" ] && mv "$2" "$2.lama"
  cp -p "$1" "$2" && echo "  dipasang: $2"
}

# ---------------------------------------------------------------- 1. build
t_build() {
  if [ -x "$H/main/wrf.exe" ] && [ -f "$H/hydro/lib/libHYDRO.a" ]; then echo "  ada, dilewati: $H"; return 0; fi
  cd "$B" || return 1
  local tb="$B/WRFV4.6.1.tar.gz"
  [ -f "$tb" ] || tb="$KIT_DIR/src_tarballs/WRFV4.6.1.tar.gz"
  [ -f "$tb" ] || { wget -q https://github.com/wrf-model/WRF/releases/download/v4.6.1/v4.6.1.tar.gz -O "$B/WRFV4.6.1.tar.gz" && tb="$B/WRFV4.6.1.tar.gz"; } || return 1
  [ -d WRFV4.6.1 ] && mv WRFV4.6.1 WRFV4.6.1-old
  tar -zxf "$tb" || return 1
  echo "  versi hydro: $(cat WRFV4.6.1/hydro/.version 2>/dev/null)"
  # bug hydro v5.3.0: ov_rough(50) tapi disebar mpp_land_bcast_real(leng=100) -> crash multi-proses saat
  # hydro2dtbl.nc dibuat (sama dengan pasang_hydro_offline.sh; ditemukan 30 Des 2026)
  sed -i 's/ov_rough(50)/ov_rough(100)/' WRFV4.6.1/hydro/Data_Rec/rt_include.inc
  grep -q 'ov_rough(100)' WRFV4.6.1/hydro/Data_Rec/rt_include.inc || { echo "  GAGAL tambalan ov_rough"; return 1; }
  ( cd WRFV4.6.1 || exit 1
    unset WRF_CHEM WRF_KPP
    export NETCDF="${NETCDF:-/usr}" HDF5="${HDF5:-/usr/lib/x86_64-linux-gnu/hdf5/serial}" WRFIO_NCD_LARGE_FILE_SUPPORT=1
    export WRF_HYDRO=1 HYDRO_D=0 SPATIAL_SOIL=0 WRF_HYDRO_RAPID=0 NCEP_WCOSS=0 NWM_META=0 WRF_HYDRO_NUDGING=0   # = hydro/template/setEnvar.sh
    sed -i 's#$NETCDF/lib#$NETCDF/lib/x86_64-linux-gnu#g' configure
    ( echo 34 ; echo 1 ) | ./configure
    sed -i 's#-L/usr/lib -lnetcdff -lnetcdf#-L/usr/lib/x86_64-linux-gnu -lnetcdff -lnetcdf#g' configure.wrf
    grep -q -- "-DWRF_HYDRO" configure.wrf || echo "  PERINGATAN: -DWRF_HYDRO tidak ada di configure.wrf"
    logsave compile_hydro.log ./compile -j "${JLEVEL:-4}" em_real )
  if [ -x WRFV4.6.1/main/wrf.exe ] && [ -f WRFV4.6.1/hydro/lib/libHYDRO.a ]; then
    [ -d "$H" ] && mv "$H" "$H-old"
    mv WRFV4.6.1 "$H" && echo "  WRF-Hydro berhasil: $H/main/wrf.exe"
  else
    echo "  GAGAL build -- periksa $B/WRFV4.6.1/compile_hydro.log"; return 1
  fi
}

# ---------------------------------------------------------------- 2. alat GIS
t_gis_alat() {
  # git tidak selalu ada (image Debian Google Cloud tanpa git); sudo -n = gagal cepat bila butuh kata sandi
  command -v git >/dev/null || sudo -n apt-get install -y git \
    || { echo "  git belum ada: jalankan sudo apt-get install -y git lalu ulangi script"; return 1; }
  if [ ! -x "$HOME/miniforge3/bin/conda" ]; then
    wget -q https://github.com/conda-forge/miniforge/releases/latest/download/Miniforge3-Linux-x86_64.sh -O "$B/Miniforge3.sh" \
      && bash "$B/Miniforge3.sh" -b -p "$HOME/miniforge3"; rm -f "$B/Miniforge3.sh"
  else echo "  ada, dilewati: ~/miniforge3"; fi
  [ -x "$HOME/miniforge3/bin/conda" ] || return 1
  if [ ! -d "$GISENV" ]; then   # versi = anjuran README wrf_hydro_gis_preprocessor (teruji: GDAL 3.6.3)
    "$HOME/miniforge3/bin/conda" create -y -n wrfh_gis_env -c conda-forge python=3.10 gdal=3.6.3 netCDF4=1.6.3 \
      numpy=1.24.2 pyproj=3.4.1 whitebox=2.3.5 packaging=23.0 shapely=2.0.1 "setuptools<70" || return 1
  else echo "  ada, dilewati: $GISENV"; fi
  # whitebox 2.3.5 mengimpor pkg_resources (sudah dibuang di setuptools baru, mis. 84) -> kunci setuptools<70
  "$GISENV/bin/python" -c "import pkg_resources" 2>/dev/null \
    || "$HOME/miniforge3/bin/conda" install -y -n wrfh_gis_env -c conda-forge "setuptools<70" || return 1
  if [ ! -f "$GISTOOL" ]; then   # clone lewat folder sementara: aman walau GISDIR sudah berisi folder kasus
    rm -rf "$B/.gis_clone" && git clone -q https://github.com/NCAR/wrf_hydro_gis_preprocessor.git "$B/.gis_clone" \
      && mkdir -p "$GISDIR" && cp -a "$B/.gis_clone/." "$GISDIR/" && rm -rf "$B/.gis_clone" || return 1
  else echo "  ada, dilewati: $GISDIR"; fi
  mkdir -p "$D/dem" && cp -n "$KIT_DIR/DATA_skel/dem/unduh_dem.py" "$D/dem/" || return 1
  "$GISENV/bin/python" -W ignore -c "from osgeo import gdal; import whitebox, netCDF4; print('  GDAL', gdal.__version__)"
}

# ---------------------------------------------------------------- 3. namelist kasus -> folder standar
t_namelist() {
  local f
  for f in namelist.wps namelist.input hydro.namelist namelist.obsproc namelist.input.wrfda_d01 parame.in; do
    [ -f "$VN_KASUS/$f" ] || { echo "  tidak ada: $VN_KASUS/$f"; return 1; }
  done
  [ -d "$R" ] && [ -d "$W" ] || { echo "  folder $R atau $W belum ada"; return 1; }
  if [ -f "$TANDA" ]; then
    echo "  namelist kasus '$(cat "$TANDA")' sudah terpasang -> dilewati (editan aman; pasang ulang: rm $TANDA)"
  else
    pasang "$VN_KASUS/namelist.wps"               "$W/namelist.wps"
    pasang "$VN_KASUS/namelist.input"             "$R/namelist.input"
    pasang "$VN_KASUS/hydro.namelist"             "$R/hydro.namelist"
    pasang "$VN/_dasar_hydro/HYDRO.TBL_MODIS21"   "$R/HYDRO.TBL"        # 21 kelas MODIS (+Lakes)
    pasang "$H/hydro/template/HYDRO/CHANPARM.TBL" "$R/CHANPARM.TBL"
    if [ -d "$V/run" ]; then
      pasang "$VN_KASUS/namelist.obsproc"         "$V/obsproc/namelist.obsproc"
      pasang "$VN_KASUS/namelist.input.wrfda_d01" "$V/run/namelist.input"
      pasang "$VN_KASUS/parame.in"                "$V/run/parame.in"
      # hasil DA kasus sebelumnya dipindah (tidak dihapus) agar tak ikut tersalin ke run kasus ini
      ( cd "$V/run" && mkdir -p hasil_lama && for f in wrfvar_output ob.ascii fg wrfinput_d01 wrfbdy_d01 rsl.* da_wrfvar.log; do
          [ -f "$f" ] && [ ! -L "$f" ] && mv "$f" hasil_lama/; done; rmdir hasil_lama 2>/dev/null; true )
    else echo "  WRFDA belum dibangun ($V): namelist DA dilewati"; fi
    echo "$KASUS" > "$TANDA"
  fi
  if [ -d "$V/run" ]; then   # link tetap DA (sama untuk tiap kasus); ob.ascii disalin tiap run
    ln -sfn be.dat.cv3 "$V/run/be.dat"
    ln -sfn "$R/wrfinput_d01" "$V/run/fg"
    ln -sfn "$R/wrfinput_d01" "$V/run/wrfinput_d01"
    ln -sfn "$R/wrfbdy_d01"   "$V/run/wrfbdy_d01"
  fi
  # run/wrf.exe = pembungkus: jalur shared memory (btl sm) OpenMPI 5 membuat Hydro crash di MPI_Scatterv
  # (uji 28 Des 2026: -np 10 crash, -np 10 --mca btl self,tcp jalan) -> tiap proses dipaksa btl self,tcp,
  # sehingga perintah run tetap 'mpirun -np 10 ./wrf.exe'. Yang dihapus hanya symlink; main/wrf.exe utuh.
  # CATATAN 30 Des 2026: penyebab crash sebenarnya kemungkinan besar bug ov_rough (ditambal di t_build); di offline
  # terbukti btl sm aman. Pembungkus dipertahankan karena konfigurasi inilah yang teruji pada run 72 jam.
  if [ -L "$R/wrf.exe" ] || [ ! -e "$R/wrf.exe" ]; then
    rm -f "$R/wrf.exe"
    printf '#!/bin/sh\n# pembungkus WRF-Hydro (pasang_hydro.sh): OpenMPI 5 btl sm crash di MPI_Scatterv Hydro -> btl self,tcp\nexport OMPI_MCA_btl=self,tcp\nexec %s/main/wrf.exe "$@"\n' "$H" > "$R/wrf.exe" \
      && chmod +x "$R/wrf.exe" && echo "  dipasang: $R/wrf.exe (pembungkus btl self,tcp)"
  else echo "  ada, dilewati: $R/wrf.exe (pembungkus)"; fi
  mkdir -p "$G" "$R/DOMAIN" && echo "  folder GIS: $G   |   folder DOMAIN: $R/DOMAIN (diisi langkah GIS)"
  grep "^frxst_pts_out" "$R/hydro.namelist"
}

# ---------------------------------------------------------------- folder Kasus/ desain lama (s.d. 28 Des 2026)
t_rapikan() {
  local k
  for k in "$B"/Kasus/*/; do
    [ -d "$k" ] || continue
    if ls "$k"RUN/wrfout_* >/dev/null 2>&1; then echo "  berisi wrfout, TIDAK dihapus: $k"
    else rm -rf "$k" && echo "  folder kasus lama dihapus (tak dipakai lagi): $k"; fi
  done
  rmdir "$B/Kasus" 2>/dev/null; true
}

# ---------------------------------------------------------------- langkah berikutnya
t_langkah() {
  local s e ob gs ge obh
  s=$(sed -n "s/^ *start_date *= *'\([^']*\)'.*/\1/p" "$W/namelist.wps" | head -1)
  e=$(sed -n "s/^ *end_date *= *'\([^']*\)'.*/\1/p"   "$W/namelist.wps" | head -1)
  ob=$(sed -n "s/^ *time_analysis *= *'\([^']*\)'.*/\1/p" "$V/obsproc/namelist.obsproc" 2>/dev/null | head -1)
  gs=$(date -u -d "${s/_/ }" +%Y%m%d%H); ge=$(date -u -d "${e/_/ }" +%Y%m%d%H)
  obh=$([ -n "$ob" ] && date -u -d "${ob/_/ }" +%Y%m%d%H)
  cat > "$R/LANGKAH_RUN.txt" <<EOF
WRF-Hydro siap-run: kasus $KASUS  (wadah disiapkan pasang_hydro.sh, $(date '+%Y-%m-%d %H:%M'))
[HYDRO] = langkah/berkas yang TIDAK ada di WRF-ARW biasa.
Sudah dipasang script:
  WPS : $W/namelist.wps
  WRF : $R/namelist.input   (sf_surface_physics = 4 Noah-MP: wajib Hydro)
  [HYDRO] $R/{hydro.namelist, HYDRO.TBL, CHANPARM.TBL}, folder DOMAIN/ (masih kosong, diisi langkah 3)
  DA  : $V/obsproc/namelist.obsproc, $V/run/{namelist.input, parame.in}  (be.dat, fg, wrfinput_d01, wrfbdy_d01 sudah ter-link)

# 1. Unduh data
bash ~/DATA/unduh_data_wrf.sh gfs --mulai $gs --sampai $ge --tiap 6 --jam 0-3
bash ~/DATA/unduh_data_wrf.sh obs --mulai $obh                 # hanya bila pakai DA

# 2. WPS (sama dengan WRF-ARW)
cd $W
./geogrid.exe > geogrid_run.log 2>&1; tail -1 geogrid_run.log  # -> geo_em.d01.nc, geo_em.d02.nc
rm -f GRIBFILE.* FILE:*
./link_grib.csh ~/DATA/gfs/gfs.0p25.*.f00[03].grib2           # folder gfs hanya berisi data kasus ini
ln -sf ungrib/Variable_Tables/Vtable.GFS Vtable
./ungrib.exe > ungrib_run.log 2>&1; tail -1 ungrib_run.log
./metgrid.exe > metgrid_run.log 2>&1; tail -1 metgrid_run.log
ls met_em.d0* | wc -l

# 3. [HYDRO] GIS: DEM 30 m + geo_em.d02 -> grid routing 250 m (Fulldom_hires.nc dkk) -> run/DOMAIN
cd $G
cp $W/geo_em.d02.nc .
source ~/miniforge3/bin/activate wrfh_gis_env
python ~/DATA/dem/unduh_dem.py geo_em.d02.nc                  # ubin FABDEM -> ~/DATA/dem/tiles (yang sudah ada dilewati)
BB=\$(python -c "import netCDF4 as nc; d=nc.Dataset('geo_em.d02.nc'); la=d['XLAT_M'][0]; lo=d['XLONG_M'][0]; print(float(lo.min())-0.05, float(la.max())+0.05, float(lo.max())+0.05, float(la.min())-0.05)")
echo \$BB                                                       # kotak d02 + 0.05 derajat: W N E S
gdalbuildvrt -overwrite dem.vrt ~/DATA/dem/tiles/*_FABDEM_V1-2.tif
gdal_translate -co COMPRESS=LZW -projwin \$BB dem.vrt dem_d02.tif
python $GISTOOL -i geo_em.d02.nc -d dem_d02.tif -R $RFAC   # -R = dx d02 / DXRT (1000/250); -t 200 & nama zip bawaan
rm -rf $R/DOMAIN && mkdir $R/DOMAIN                            # kosongkan: hydro2dtbl.nc domain lama tak boleh tertinggal
cd $R/DOMAIN
python -m zipfile -e $G/WRF_Hydro_routing_grids.zip .
cp $W/geo_em.d02.nc .
conda deactivate
ls                                                             # Fulldom_hires.nc, GWBASINS.nc, GWBUCKPARM.nc, GEOGRID_LDASOUT_Spatial_Metadata.nc, geo_em.d02.nc

# 4. real.exe (+ cadangan IC/BC tanpa DA) (sama dengan WRF-ARW)
cd $R
ln -sf $W/met_em.d0* .
mpirun -np 10 ./real.exe && tail -1 rsl.error.0000
cp wrfinput_d01 wrfinput_d01.tanpaDA
cp wrfbdy_d01 wrfbdy_d01.tanpaDA

# 5. (opsional) WRFDA 3DVAR CV3, d01 (sama dengan WRF-ARW)
cd $V/obsproc
cat ~/DATA/obs/surface/SURFACE_OBS:$obh ~/DATA/obs/upper/OBS:$obh > obs.$obh
./obsproc.exe >& obsproc.log && tail -20 obsproc.log
cd $V/run
cp $V/obsproc/obs_gts_$ob.3DVAR ob.ascii
./da_wrfvar.exe > da_wrfvar.log 2>&1
grep -h "WRF-Var completed" da_wrfvar.log rsl.out.0000
./da_update_bc.exe > da_update_bc.log 2>&1; tail -2 da_update_bc.log
cp wrfvar_output $R/wrfinput_d01

# 6. WRF + Hydro (perintah sama dengan WRF-ARW; [HYDRO] wrf.exe membaca hydro.namelist + DOMAIN/)
cd $R
nohup mpirun -np 10 ./wrf.exe > wrf_run.log 2>&1 & disown    # [HYDRO] run/wrf.exe = pembungkus btl self,tcp (lihat isi: cat wrf.exe)
tail -f rsl.error.0000                                         # selesai: SUCCESS COMPLETE WRF
tail -20 diag_hydro.00000                                      # [HYDRO] log bagian hidrologi
# [HYDRO] keluaran tambahan: *.CHRTOUT_DOMAIN1 (debit sungai), *.CHRTOUT_GRID1 (debit grid), *.RTOUT_DOMAIN1 (genangan),
#         *.GWOUT_DOMAIN1 (air tanah)

# GANTI DOMAIN / TANGGAL: edit namelist.wps, namelist.input (run), namelist.obsproc & namelist.input WRFDA (var/run),
#   lalu ulangi langkah 1-6 (GIS langkah 3 wajib diulang karena geo_em.d02 berubah).
# [HYDRO] WADUK (sebelum langkah 6):
#  a. taruh waduk.shp + .shx + .dbf + .prj di $G/  (poligon harus memotong sungai)
#  b. langkah 3 dengan tambahan  -l waduk.shp  di baris Build_Routing_Stack  -> LAKEPARM.nc ikut di run/DOMAIN
#  c. nano $R/hydro.namelist  -> hapus ! di depan route_lake_f, dan outlake = 1  (baris bertanda WADUK:)
EOF
  echo "  ditulis: $R/LANGKAH_RUN.txt"
}

tahap "1/3 build WRF-4.6.1-Hydro"                       t_build
tahap "2/3 alat GIS (git, Miniforge, wrfh_gis_env, NCAR)" t_gis_alat
tahap "3/3 namelist kasus $KASUS -> folder standar"     t_namelist
t_rapikan | tee -a "$LOG"
t_langkah

echo; echo "================ RINGKASAN pasang_hydro ================"
echo "$HASIL"
echo "Langkah berikutnya: $R/LANGKAH_RUN.txt"
