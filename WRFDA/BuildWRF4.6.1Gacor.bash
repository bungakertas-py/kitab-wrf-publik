#!/bin/bash
##############################################################################
#   BuildWRF4.6.1Gacor.bash
#   Pemasang WRF 4.6.1 + WPS 4.6.0  (+ OPSIONAL WRFDA 4.6.1)
#   Berbasis "WRF Install Script" (Umur Dinc), ditambah perbaikan agar
#   langsung jalan di gfortran/gcc BARU (>= 13/14, mis. Debian 13) TANPA
#   perlu perbaikan manual lagi:
#     [FIX-1] Jasper  : CFLAGS gcc14 -> libjasper.a terbangun -> ungrib.exe OK
#     [FIX-2] WPS     : hapus -O di configure.wps -> metgrid TIDAK menulis
#                        met_em kosong (bug NUM_FIELDS pada gfortran >= 13)
#     [FIX-3] WRFDA   : tambah -lnetcdff ke LIB_EXTERNAL -> da_update_bc.exe,
#                        gen_be_*, da_verif_* dll. berhasil ditautkan
#   (Perbaikan -fallow-argument-mismatch untuk gcc>=10 sudah otomatis dari
#    configure WRF/WRFDA 4.6.1.)
#
#   Opsi:
#     -arw    (default) : WRF-ARW + WPS
#     -chem             : WRF-Chem + WPS (+ PREP-CHEM-SRC opsional)
#     -hydro            : WRF-Hydro + WPS
#     -wrfda            : WRF-ARW + WPS + WRFDA (3DVAR/OBSPROC, serial)
#   Contoh: bash BuildWRF4.6.1Gacor.bash -wrfda
##############################################################################
WRFversion="4.6.1"
WPSversion="4.6.0"
type="ARW"
build_wrfda="no"

if [ -n "$1" ]; then
    case "$1" in
        -chem)  type="Chem" ;;
        -arw)   type="ARW" ;;
        -hydro) type="Hydro" ;;
        -wrfda) type="ARW"; build_wrfda="yes" ;;
        *)
            echo "Opsi tidak dikenal. Jalankan sebagai salah satu:"
            echo "  WRF-ARW          : bash BuildWRF${WRFversion}Gacor.bash -arw"
            echo "  WRF-Chem         : bash BuildWRF${WRFversion}Gacor.bash -chem"
            echo "  WRF-Hydro        : bash BuildWRF${WRFversion}Gacor.bash -hydro"
            echo "  WRF-ARW + WRFDA  : bash BuildWRF${WRFversion}Gacor.bash -wrfda"
            exit
            ;;
    esac
fi
echo "Akan memasang WRF${WRFversion}-${type}$([ "$build_wrfda" = "yes" ] && echo ' + WRFDA')"
echo "Proses ini bisa beberapa jam & butuh puluhan GB ruang disk."
##############################################################################
#   Kontrol lingkungan                                                       #
##############################################################################
if [ "$EUID" -eq 0 ]; then
  echo "Jangan jalankan skrip ini sebagai root/sudo."
  exit
fi
osbit=$(uname -m)
if [ "$osbit" = "x86_64" ]; then
  echo "Sistem 64-bit terdeteksi."
else
  echo "Maaf, skrip ini untuk sistem operasi 64-bit."
  exit
fi
packagemanagement=$(which apt)
if [ -n "$packagemanagement" ]; then
  echo "Sistem memakai package manager apt."
else
  echo "Maaf, skrip ini untuk distro berbasis apt (Debian/Ubuntu/Mint dll.)."
  exit
fi
##############################################################################
#   Pemasangan paket sistem                                                  #
##############################################################################
if [ "$type" = "Chem" ]; then
  extra_packages="flex bison"
fi
echo "Masukkan password sudo untuk memasang paket yang diperlukan."
sudo apt-get update
mpich_repoversion=$(apt-cache policy mpich | grep Candidate | cut -d ':' -f 2 | cut -d '-' -f 1 | cut -c2)
if [ "$mpich_repoversion" -ge 4 ]; then
  mpirun_packages="libopenmpi-dev libhdf5-openmpi-dev"
else
  mpirun_packages="mpich libhdf5-mpich-dev"
fi
sudo apt-get install -y build-essential csh gfortran m4 curl perl ${mpirun_packages} libpng-dev netcdf-bin libnetcdff-dev e2fsprogs ${extra_packages}

package4checks="build-essential csh gfortran m4 curl perl ${mpirun_packages} libpng-dev netcdf-bin libnetcdff-dev ${extra_packages}"
for packagecheck in ${package4checks}; do
  packagechecked=$(dpkg-query --show --showformat='${db:Status-Status}\n' $packagecheck | grep not-installed)
  if [ "$packagechecked" = "not-installed" ]; then
    echo $packagecheck "$packagechecked"
    packagesnotinstalled=yes
  fi
done
if [ "$packagesnotinstalled" = "yes" ]; then
  echo "Sebagian paket gagal dipasang. Jalankan ulang skrip & masukkan password root saat diminta."
  exit
fi
##############################################################################
#   Variabel lingkungan                                                      #
##############################################################################
cd ~
mkdir -p Build_WRF
cd Build_WRF
mkdir -p LIBRARIES
cd LIBRARIES
echo "" >> ~/.bashrc
bashrc_exports=("#WRF Variables" "export DIR=$(pwd)" "export CC=gcc" "export CXX=g++" "export FC=gfortran" "export FCFLAGS=-m64" "export F77=gfortran" "export FFLAGS=-m64"
                "export NETCDF=/usr" "export HDF5=/usr/lib/x86_64-linux-gnu/hdf5/serial" "export LDFLAGS="\""-L/usr/lib/x86_64-linux-gnu/hdf5/serial/ -L/usr/lib"\"""
                "export CPPFLAGS="\""-I/usr/include/hdf5/serial/ -I/usr/include"\""" "export LD_LIBRARY_PATH=/usr/lib")
for bashrc_export in "${bashrc_exports[@]}" ; do
  [[ -z $(grep "${bashrc_export}" ~/.bashrc) ]] && echo "${bashrc_export}" >> ~/.bashrc
done
DIR=$(pwd)
export CC=gcc
export CXX=g++
export FC=gfortran
export FCFLAGS=-m64
export F77=gfortran
export FFLAGS=-m64
export NETCDF=/usr
export HDF5=/usr/lib/x86_64-linux-gnu/hdf5/serial
export LDFLAGS="-L/usr/lib/x86_64-linux-gnu/hdf5/serial/ -L/usr/lib"
export CPPFLAGS="-I/usr/include/hdf5/serial/ -I/usr/include"
export LD_LIBRARY_PATH=/usr/lib
if [ "$type" = "Chem" ]; then
  [[ -z $(grep "export FLEX_LIB_DIR=/usr/lib/x86_64-linux-gnu" ~/.bashrc) ]] && echo "export FLEX_LIB_DIR=/usr/lib/x86_64-linux-gnu" >> ~/.bashrc
  [[ -z $(grep "export YACC='yacc -d'" ~/.bashrc) ]] && echo "export YACC='yacc -d'" >> ~/.bashrc
  export FLEX_LIB_DIR=/usr/lib/x86_64-linux-gnu
  export YACC='yacc -d'
fi
##############################################################################
#   Jasper  [FIX-1: CFLAGS agar terbangun di gcc >= 13/14]                    #
##############################################################################
[ -d "jasper-1.900.1" ] && mv jasper-1.900.1 jasper-1.900.1-old
[ -f "jasper-1.900.1.tar.gz" ] && mv jasper-1.900.1.tar.gz jasper-1.900.1.tar.gz-old
wget https://www2.mmm.ucar.edu/wrf/OnLineTutorial/compile_tutorial/tar_files/jasper-1.900.1.tar.gz -O jasper-1.900.1.tar.gz
tar -zxvf jasper-1.900.1.tar.gz
cd jasper-1.900.1/
# [FIX-1] gcc>=14 menjadikan implicit-int / implicit-function-declaration /
#         incompatible-pointer sebagai ERROR, dan default -fno-common.
#         -fpermissive menurunkannya kembali jadi warning; -fcommon perbaiki
#         "multiple definition". Tanpa ini, libjasper.a TIDAK terbangun dan
#         ungrib.exe (& g2print) gagal ditautkan (-ljasper not found).
./configure --prefix=$DIR/grib2 CFLAGS="-O2 -fcommon -fpermissive"
make
make install
if [ ! -f "$DIR/grib2/lib/libjasper.a" ]; then
  echo "PERINGATAN: libjasper.a tidak terbentuk -- ungrib bisa gagal. Periksa log Jasper."
fi
[[ -z $(grep "export JASPERLIB=$DIR/grib2/lib" ~/.bashrc) ]] && echo "export JASPERLIB=$DIR/grib2/lib" >> ~/.bashrc
[[ -z $(grep "export JASPERINC=$DIR/grib2/include" ~/.bashrc) ]] && echo "export JASPERINC=$DIR/grib2/include" >> ~/.bashrc
export JASPERLIB=$DIR/grib2/lib
export JASPERINC=$DIR/grib2/include
cd ..
##############################################################################
#   WRF                                                                      #
##############################################################################
cd ..
[ -d "WRFV${WRFversion}" ] && mv WRFV${WRFversion} WRFV${WRFversion}-old
[ -f "WRFV${WRFversion}.tar.gz" ] && mv WRFV${WRFversion}.tar.gz WRFV${WRFversion}.tar.gz-old
wget https://github.com/wrf-model/WRF/releases/download/v${WRFversion}/v${WRFversion}.tar.gz -O WRFV${WRFversion}.tar.gz
tar -zxvf WRFV${WRFversion}.tar.gz
if [ "$type" = "Hydro" ]; then
  export WRF_HYDRO=1
  [ -f "v5.3.0.tar.gz" ] && mv v5.3.0.tar.gz v5.3.0.tar.gz-old
  wget https://github.com/NCAR/wrf_hydro_nwm_public/archive/refs/tags/v5.3.0.tar.gz -O v5.3.0.tar.gz
  tar -zxvf v5.3.0.tar.gz
  /bin/cp -rf wrf_hydro_nwm_public-5.3.0/trunk/NDHMS/* WRFV${WRFversion}/hydro/
  rm v5.3.0.tar.gz
  rm -r wrf_hydro_nwm_public-5.3.0
fi
cd WRFV${WRFversion}
if [ "$type" = "Chem" ]; then
  export WRF_CHEM=1
  export WRF_KPP=1
fi
# Path pustaka netCDF di Debian ada di /usr/lib/x86_64-linux-gnu
sed -i 's#$NETCDF/lib#$NETCDF/lib/x86_64-linux-gnu#g' configure
# Opsi 34 = GNU gfortran (dmpar); 1 = basic nesting
( echo 34 ; echo 1 ) | ./configure
sed -i 's#-L/usr/lib -lnetcdff -lnetcdf#-L/usr/lib/x86_64-linux-gnu -lnetcdff -lnetcdf#g' configure.wrf
gfortversion=$(gfortran -dumpversion | cut -d '.' -f 1)
if [ "$gfortversion" -lt 8 ] && [ "$gfortversion" -ge 6 ]; then
  sed -i '/-DBUILD_RRTMG_FAST=1/d' configure.wrf
fi
logsave compile.log ./compile em_real
if [ -n "$(grep "Problems building executables, look for errors in the build log" compile.log)" ]; then
  echo "Maaf, ada error saat membangun WRF. Periksa compile.log."
  exit
fi
cd ..
[ -d "WRF-${WRFversion}-${type}" ] && mv WRF-${WRFversion}-${type} WRF-${WRFversion}-${type}-old
mv WRFV${WRFversion} WRF-${WRFversion}-${type}
##############################################################################
#   WPS    [FIX-2: hapus -O agar metgrid tidak menulis met_em kosong]         #
##############################################################################
[ -d "WPS-${WPSversion}" ] && mv WPS-${WPSversion} WPS-${WPSversion}-old
[ -f "WPSV${WPSversion}.TAR.gz" ] && mv WPSV${WPSversion}.TAR.gz WPSV${WPSversion}.TAR.gz-old
wget https://github.com/wrf-model/WPS/archive/v${WPSversion}.tar.gz -O WPSV${WPSversion}.TAR.gz
tar -zxvf WPSV${WPSversion}.TAR.gz
cd WPS-${WPSversion}
./clean
sed -i '163s/.*/    NETCDFF="-lnetcdff"/' configure
sed -i "s/standard_wrf_dirs=.*/standard_wrf_dirs=\"WRF-${WRFversion}-${type} WRF WRF-4.0.3 WRF-4.0.2 WRF-4.0.1 WRF-4.0 WRFV3\"/" configure
# Opsi 3 = GNU gfortran (serial)
echo 3 | ./configure
# [FIX-2] Pada gfortran >= 13/14, flag -O membuat variabel NUM_FIELDS
#         (metgrid/src/output_module.F) dioptimalkan jadi 0 -> metgrid lapor
#         "Successful completion" TAPI met_em hanya ~16 KB tanpa data.
#         Menghapus -O dari FFLAGS & F77FLAGS memperbaikinya.
sed -i '/^FFLAGS/s/ -O / /; /^F77FLAGS/s/ -O / /' configure.wps
logsave compile.log ./compile
sed -i "s# geog_data_path.*# geog_data_path = '../WPS_GEOG/'#" namelist.wps
# Verifikasi cepat: ketiga *.exe WPS harus ada (ungrib paling sering gagal)
for wpsx in geogrid.exe ungrib.exe metgrid.exe; do
  [ ! -e "$wpsx" ] && echo "PERINGATAN: $wpsx tidak terbentuk -- periksa WPS-${WPSversion}/compile.log"
done
cd ..
##############################################################################
#   WRFDA   [FIX-3: tambah -lnetcdff ke LIB_EXTERNAL -> utilitas tertaut]      #
##############################################################################
if [ "$build_wrfda" = "yes" ]; then
  echo "Memulai pemasangan WRFDA (3DVAR/OBSPROC, serial)..."
  [ -d "WRFDA-${WRFversion}" ] && mv WRFDA-${WRFversion} WRFDA-${WRFversion}-old
  # Pakai ulang tarball WRF yang sudah diunduh (source WRFDA ada di dalamnya, folder var/)
  tar -zxvf WRFV${WRFversion}.tar.gz
  mv WRFV${WRFversion} WRFDA-${WRFversion}
  cd WRFDA-${WRFversion}
  sed -i 's#$NETCDF/lib#$NETCDF/lib/x86_64-linux-gnu#g' configure
  # Opsi 32 = GNU gfortran (serial) untuk WRFDA. (Jika menu beda, sesuaikan.)
  echo 32 | ./configure wrfda
  # Path netCDF Debian
  sed -i 's#-L/usr/lib -lnetcdff -lnetcdf#-L/usr/lib/x86_64-linux-gnu -lnetcdff -lnetcdf#g' configure.wrf
  # [FIX-3] LIB_EXTERNAL WRFDA tidak menyertakan -lnetcdff, sehingga
  #         da_wrfvar.exe tetap tertaut TAPI utilitas (da_update_bc, gen_be_*,
  #         da_verif_*) GAGAL: "undefined reference to nf_inq_varid_/ncopn_".
  #         Tambahkan -lnetcdff (-lnetcdf) ke baris yang memakai -lwrfio_nf.
  sed -i 's#-lwrfio_nf#-lwrfio_nf -L/usr/lib/x86_64-linux-gnu -lnetcdff -lnetcdf#' configure.wrf
  ulimit -s unlimited
  logsave compile_wrfda.log ./compile all_wrfvar
  cd ..
  # Verifikasi WRFDA
  if [ -e "WRFDA-${WRFversion}/var/build/da_wrfvar.exe" ] && [ -e "WRFDA-${WRFversion}/var/build/da_update_bc.exe" ]; then
    echo "WRFDA berhasil: da_wrfvar.exe & da_update_bc.exe terbentuk."
  else
    echo "PERINGATAN: WRFDA belum lengkap (cek da_wrfvar.exe & da_update_bc.exe). Lihat compile_wrfda.log."
    echo "Jika error 'undefined reference to nf_*', pastikan [FIX-3] terterap di configure.wrf."
  fi
  # Link executable WRFDA ke var/run = folder kerja 3DVAR & da_update_bc.
  # (be.dat.cv3 sudah ada di var/run) -> setelah build, semua siap di satu folder.
  ln -sf ../build/da_wrfvar.exe    WRFDA-${WRFversion}/var/run/da_wrfvar.exe
  ln -sf ../build/da_update_bc.exe WRFDA-${WRFversion}/var/run/da_update_bc.exe
  echo "da_wrfvar.exe & da_update_bc.exe ter-link di WRFDA-${WRFversion}/var/run/ (folder kerja)."
fi
##############################################################################
#   Data Geog (statik)                                                       #
##############################################################################
if [ -d "WPS_GEOG" ]; then
  echo "WRF & WPS terpasang. Folder WPS_GEOG sudah ada."
  echo "Unduh ulang & ekstrak WPS_GEOG? (ketik yes / no)"
  read GEOG_validation
  if [ "${GEOG_validation}" = "yes" ]; then
    wget https://www2.mmm.ucar.edu/wrf/src/wps_files/geog_high_res_mandatory.tar.gz -O geog_high_res_mandatory.tar.gz
    tar -zxvf geog_high_res_mandatory.tar.gz
  else
    echo "Bisa diunduh nanti dari http://www2.mmm.ucar.edu/wrf/src/wps_files/geog_high_res_mandatory.tar.gz lalu diekstrak."
  fi
else
  wget https://www2.mmm.ucar.edu/wrf/src/wps_files/geog_high_res_mandatory.tar.gz -O geog_high_res_mandatory.tar.gz
  tar -zxvf geog_high_res_mandatory.tar.gz
fi
if [ "$type" = "Chem" ]; then
  cd WPS_GEOG
  Chem_Geog="modis_landuse_21class_30s soiltype_top_2m soiltype_bot_2m albedo_ncep maxsnowalb erod clayfrac_5m sandfrac_5m"
  for i in ${Chem_Geog}; do
    if [ ! -d $i ]; then
      echo $i
      wget https://www2.mmm.ucar.edu/wrf/src/wps_files/${i}.tar.bz2 -O ${i}.tar.bz2
      tar -xvf ${i}.tar.bz2
      rm ${i}.tar.bz2
    fi
  done
  cd ..
fi
##############################################################################
#   PREP-CHEM-SRC (khusus Chem, opsional)                                    #
##############################################################################
if [ "$type" = "Chem" ]; then
  echo "Pasang PREP-CHEM-SRC (penyiap emisi WRF-Chem)? (ketik yes / no)"
  read prep_chem_validation
  if [ "${prep_chem_validation}" = "yes" ]; then
    echo "Mengkompilasi convert_emiss.exe lebih dulu..."
    cd WRF-${WRFversion}-${type}
    logsave convert_emi.log ./compile emi_conv
    cd ..
    [ -d "PREP-CHEM-SRC-1.5" ] && mv PREP-CHEM-SRC-1.5 PREP-CHEM-SRC-1.5-old
    [ -f "prep_chem_sources_v1.5_24aug2015.tar.gz" ] && mv prep_chem_sources_v1.5_24aug2015.tar.gz prep_chem_sources_v1.5_24aug2015.tar.gz-old
    wget ftp://aftp.fsl.noaa.gov/divisions/taq/global_emissions/prep_chem_sources_v1.5_24aug2015.tar.gz -O prep_chem_sources_v1.5_24aug2015.tar.gz
    tar -zxvf prep_chem_sources_v1.5_24aug2015.tar.gz
    cd PREP-CHEM-SRC-1.5/bin/build
    sed -i "s#NETCDF=.*#NETCDF=/usr#" include.mk.gfortran.wrf
    sed -i 's#-L$(NETCDF)/lib#-L/usr/lib/x86_64-linux-gnu#' include.mk.gfortran.wrf
    sed -i "s#HDF5=.*#HDF5=/usr/lib/x86_64-linux-gnu/hdf5/serial#" include.mk.gfortran.wrf
    sed -i "s#HDF5_INC=.*#HDF5_INC=-I/usr/include/hdf5/serial#" include.mk.gfortran.wrf
    sed -i 's#-L$(HDF5)/lib#-L/usr/lib/x86_64-linux-gnu/hdf5/serial#' include.mk.gfortran.wrf
    gfortversion=$(gfortran -dumpversion | cut -d '.' -f 1)
    if [ "$gfortversion" -ge 10 ]; then
      sed -i 's#F_OPTS=.*#F_OPTS=  -Xpreprocessor -D$(CHEM) -O2 -fconvert=big-endian -frecord-marker=4 -fallow-argument-mismatch#' include.mk.gfortran.wrf
    fi
    sed -i "s#-L/scratchin/grupos/catt-brams/shared/libs/gfortran/zlib-1.2.8/lib#-L/usr/lib#" include.mk.gfortran.wrf
    sed -i "842s#.*#    'ENERGY     ',\&#" ../../src/edgar_emissions.f90
    sed -i "843s#.*#    'INDUSTRY   ',\&#" ../../src/edgar_emissions.f90
    sed -i "845s#.*#    'TRANSPORT  '/)#" ../../src/edgar_emissions.f90
    make OPT=gfortran.wrf CHEM=RADM_WRF_FIM
    cd ..
    mkdir datain
    cd datain
    wget ftp://aftp.fsl.noaa.gov/divisions/taq/global_emissions/global_emissions_v3_24aug2015.tar.gz -O global_emissions_v3_24aug2015.tar.gz
    tar -zxvf global_emissions_v3_24aug2015.tar.gz
    mv Global_emissions_v3/* .
    rm -r Global_emissions_v3
    mv Emission_data/ EMISSION_DATA
    mv surface_data/ SURFACE_DATA
    cd ../../..
    echo "PREP-CHEM-SRC selesai."
  fi
fi
##############################################################################
#   Selesai                                                                  #
##############################################################################
echo "================================================================"
echo "Instalasi selesai: WRF${WRFversion}-${type}$([ "$build_wrfda" = "yes" ] && echo ' + WRFDA')"
echo "Ringkasan perbaikan yang sudah diterapkan otomatis:"
echo "  [FIX-1] Jasper CFLAGS gcc14  -> ungrib.exe terbangun"
echo "  [FIX-2] WPS hapus -O         -> metgrid menulis met_em berisi data"
[ "$build_wrfda" = "yes" ] && echo "  [FIX-3] WRFDA -lnetcdff      -> da_update_bc.exe & utilitas terbangun"
[ "$build_wrfda" = "yes" ] && echo "  da_wrfvar.exe & da_update_bc.exe sudah ter-link di WRFDA-${WRFversion}/var/run/"
echo "Lokasi: ~/Build_WRF/"
echo "================================================================"
exec bash
exit
