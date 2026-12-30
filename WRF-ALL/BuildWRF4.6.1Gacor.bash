#!/bin/bash
##############################################################################
#   BuildWRF4.6.1Gacor.bash
#   Pemasang WRF 4.6.1 + WPS 4.6.0  (+ OPSIONAL WRFDA 4.6.1)  (+ OPSIONAL CAMx)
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
#   ==== TAMBAHAN CAMx v7.32 + 4 ALAT BANTU (opsi -camx / -all) ================
#   Sumber CAMx = TARBALL LOKAL (camx.com butuh registrasi -> tak bisa wget).
#   Taruh keenam .tgz di  /mnt/c/BuildWRF/WRF-ALL/camx_tarballs/  (atau di lokasi box
#   lama ~/Build_WRF/WRF-CAMx/tarballs/). Versi DIPATOK:
#     CAMx_v7.32.src.250801        wrfcamx_v5.2.10Jan22
#     v7.32.specific.inputs.250801 o3map.31may20
#     tuv4.8.camx7.30.24jun24      mozart2camx.26mar24
#   Semua bug/isu yang kita temui saat kompilasi manual sudah diotomatiskan:
#     [CAMX-FIX-1] CAMx  Makefile NCF_INST=/usr/local/netcdf -> /usr (netCDF apt)
#     [CAMX-FIX-2] gfortran 10+ tolak type-mismatch -> tambah
#                  -fallow-argument-mismatch (CAMx inti, WRFCAMx, O3MAP, TUV,
#                  MOZART) -- sama seperti yang WRF butuhkan
#     [CAMX-FIX-3] BUG SUMBER CAMx v7.32  CAMx/pnt_update.f: 'abs(hstk(n) .LT.'
#                  kurung kurang -> abs() membungkus logika -> perbaiki kurung
#     [CAMX-FIX-4] Kompilasi noMPI SERIAL (NCF=NCF4_C); JANGAN gfortranomp --
#                  OpenMP memecah ISORROPIA. Pakai HDF5 SERIAL (bukan openmpi).
#     [CAMX-FIX-5] Helper (WRFCAMx/O3MAP/TUV/MOZART) pilih compiler dg MENGEDIT
#                  baris FC/F90 (tak ada target 'make gfortran'); teks Makefile
#                  asli sudah diverifikasi, sed di bawah cocok persis.
#     [CAMX-FIX-6] Pohon sumber diekstrak SEGAR tiap jalan -> TIDAK memanggil
#                  'make clean' (di pohon segar 'rm *.o' tanpa -f akan error).
#     [CAMX-FIX-7] O3MAP arsip TARBOMB -> diekstrak di src/ (jadi src_v3.1/),
#                  makefile HURUF KECIL.
#     [CAMX-FIX-8] MOZART target = nama mekanisme 'CB6r4_CF__WACCM' (BUKAN
#                  'make'; make polos hanya cetak menu). Butuh -J$(MOD_DIR)
#                  agar ncf_iodat.mod ketemu.
#     [CAMX-FIX-9] MOZART F90_OPTS PGF terbelah 3 baris ('\'=sambung). Kita
#                  TIMPA dg satu baris gfortran disisipkan sebelum PROGRAM=
#                  (make pakai assignment terakhir) -> hindari edit 3-baris rapuh.
#     [CAMX-FIX-10] BUG SUMBER MOZART IO_NCF/ncf_set_tstep.f: 'date_now' tak
#                  di-update dalam loop -> TFLAG BC beku setelah hari-1 -> CAMx
#                  tolak BC non-monotonik. Sisipkan 'date_now = this_date'.
#     [CAMX-FIX-11] Verifikasi via EKSISTENSI executable (warning Rank/Type
#                  mismatch tidak berbahaya; hanya 'Error:' yang menghentikan make).
#     [CAMX-FIX-12] O3MAP floor ozon 250 DU (asumsi lintang-menengah) menolak
#                  kolom tropis/ekuator nyata (~210-260 DU) -> domain di ekuator
#                  gagal 'No Ozone Data ... Stopping'. Turunkan ambang bawah
#                  250->200 di TOMSprep.f (2x) + o3map.f (3x); floor 0/junk tetap.
#     [CAMX-FIX-13] BUG SUMBER MOZART2CAMx: proyeksi MERCATOR (iproj=5) ditolak
#                  'Invalid projection type: 5'. Port subroutine mrcgeo (dari
#                  WRFCAMx) -> +cabang iproj==5 (proj block) + gdtyp==7 (loop
#                  cell-center, mirip pspgeo) + salin mrcgeo.f90 + OBJ Makefile.
#                  (Sisi output sudah siap: lmerc/ncf_set_global.f sudah ada.)
#     [CAMX-FIX-14] CAMx core readpht.f meng-hardcode rentang kolom ozon 250-600
#                  DU -> STOP 7005 utk domain tropis (referensi TUV 225-255 DU,
#                  pasangan [CAMX-FIX-12]). Turunkan batas bawah 250->200 di
#                  readpht.f + perbaiki cetak REAL salah format ('(a,a)'->f8.1).
#     [CAMX-FIX-15] MOZART2CAMx hours_to_run: nhours_met=NSTEPS (cacah record)
#                  diperlakukan sbg JAM -> met NON-per-jam (mis. output 3-jam-an,
#                  25 rec=72h) dikira 24h -> BC cuma 1 hari -> CAMx STOP di
#                  NCF_CHK_TSTEP. Hitung span pakai atribut TSTEP met (met_dt_hr);
#                  backward-compatible (met per-jam -> met_dt_hr=1).
#
#   ==== TAMBAHAN ARWpost V3.1 (opsi -arwpost / -all) =========================
#   Pasca-pemroses wrfout -> GrADS (.ctl/.dat). Diunduh otomatis (URL publik).
#   Tiga fix agar terbangun di Debian trixie + gfortran/cpp >= 14:
#     [ARWPOST-FIX-1] gfortran >=10 tolak type/rank mismatch -> tambah
#                  -fallow-argument-mismatch -fallow-invalid-boz ke FFLAGS &
#                  F77FLAGS di configure.arwp (SAMA seperti WRF/CAMx).
#     [ARWPOST-FIX-2] gcc14 auto-menyisipkan stdc-predef.h; baris CPP memakai
#                  '/lib/cpp -C' (-C = simpan komentar C) -> komentar '/* */'
#                  bocor ke berkas .f -> "Invalid character in name". Buang -C.
#     [ARWPOST-FIX-3] netCDF C & Fortran terpisah di Debian -> 'undefined
#                  reference nf_*' saat link. Tambah -lnetcdff (+path) ke
#                  src/Makefile (BUKAN configure.arwp; Makefile tak ditimpa
#                  ./configure -> fix permanen).
#   Catatan: nama berkas config = configure.arwp (bukan .arwpost); FFLAGS/CPP
#   di-fix SETELAH ./configure (configure menimpanya); NETCDF=/usr wajib.
#
#   Opsi:
#     -arw    (default) : WRF-ARW + WPS
#     -chem             : WRF-Chem + WPS (+ PREP-CHEM-SRC opsional)
#     -hydro            : WRF-ARW + WPS + WRF-Hydro coupled (folder terpisah
#                         WRF-4.6.1-Hydro; WPS dibangun sekali) + alat GIS
#                         + WRF-Hydro offline/standalone v5.3.0 (WRF-Hydro-5.3.0-offline)
#     -hydro-online     : seperti -hydro TANPA offline (coupled saja)
#     -hydro-offline    : HANYA WRF-Hydro offline/standalone (tak membangun WRF)
#     -wrfda            : WRF-ARW + WPS + WRFDA (3DVAR/OBSPROC, serial)
#     -arwpost          : HANYA ARWpost V3.1 (pasca-pemroses; tak membangun WRF)
#     -camx             : HANYA CAMx v7.32 + 4 alat bantu (di atas WRF yg sudah
#                         ada / atau berdiri sendiri; tak membangun WRF)
#     -all              : WRF-ARW + WPS + WRFDA + ARWpost + CAMx + WRF-Hydro coupled & offline (sekaligus)
#   Contoh: bash BuildWRF4.6.1Gacor.bash -all
##############################################################################
WRFversion="4.6.1"
WPSversion="4.6.0"
type="ARW"
build_wrfda="no"
build_wrf="yes"     # dibuat "no" oleh -camx / -arwpost
build_camx="no"     # dibuat "yes" oleh -camx / -all
build_arwpost="no"  # dibuat "yes" oleh -arwpost / -all
build_hydro="no"    # dibuat "yes" oleh -hydro / -hydro-online / -all: WRF-4.6.1-Hydro + Miniforge env GIS + alat GIS NCAR
build_hydro_offline="no"  # dibuat "yes" oleh -hydro / -hydro-offline / -all: WRF-Hydro-5.3.0-offline (pasang_hydro_offline.sh)
run_pasca="no"      # "yes" oleh -all: WRF-Chem + data + config + WRFDA Senyar + CAMx Modul Bersih (pasca_install.sh)

if [ -n "$1" ]; then
    case "$1" in
        -chem)    type="Chem" ;;
        -arw)     type="ARW" ;;
        -hydro)   type="ARW"; build_hydro="yes"; build_hydro_offline="yes" ;;
        -hydro-online)  type="ARW"; build_hydro="yes" ;;
        -hydro-offline) build_hydro_offline="yes"; build_wrf="no" ;;
        -wrfda)   type="ARW"; build_wrfda="yes" ;;
        -arwpost) build_arwpost="yes"; build_wrf="no" ;;
        -camx)    build_camx="yes"; build_wrf="no" ;;
        -all)     type="ARW"; build_wrfda="yes"; build_arwpost="yes"; build_camx="yes"; build_hydro="yes"; build_hydro_offline="yes"; run_pasca="yes" ;;
        *)
            echo "Opsi tidak dikenal. Jalankan sebagai salah satu:"
            echo "  WRF-ARW              : bash BuildWRF${WRFversion}Gacor.bash -arw"
            echo "  WRF-Chem             : bash BuildWRF${WRFversion}Gacor.bash -chem"
            echo "  WRF-ARW + WRF-Hydro coupled + offline : bash BuildWRF${WRFversion}Gacor.bash -hydro"
            echo "  WRF-ARW + WRF-Hydro coupled saja      : bash BuildWRF${WRFversion}Gacor.bash -hydro-online"
            echo "  WRF-Hydro offline saja                : bash BuildWRF${WRFversion}Gacor.bash -hydro-offline"
            echo "  WRF-ARW + WRFDA      : bash BuildWRF${WRFversion}Gacor.bash -wrfda"
            echo "  ARWpost saja         : bash BuildWRF${WRFversion}Gacor.bash -arwpost"
            echo "  CAMx saja            : bash BuildWRF${WRFversion}Gacor.bash -camx"
            echo "  Semua (WRF+WRFDA+ARWpost+CAMx+WRF-Hydro coupled & offline+WRF-Chem+data+config): bash BuildWRF${WRFversion}Gacor.bash -all"
            exit
            ;;
    esac
fi
echo "Akan memasang:$([ "$build_wrf" = "yes" ] && echo " WRF${WRFversion}-${type}")$([ "$build_wrfda" = "yes" ] && echo " + WRFDA")$([ "$build_hydro" = "yes" ] && echo " + WRF-Hydro coupled")$([ "$build_hydro_offline" = "yes" ] && echo " + WRF-Hydro offline")$([ "$build_arwpost" = "yes" ] && echo " + ARWpost")$([ "$build_camx" = "yes" ] && echo " + CAMx v7.32 (+4 alat bantu)")"
echo "Proses ini bisa beberapa jam & butuh puluhan GB ruang disk."
##############################################################################
#   Lokasi kit + fetch() offline-aware  (RESOLUSI SEBELUM cd apa pun)        #
#   Bila tarball ada di <kit>/src_tarballs (diisi tools/fetch_offline_        #
#   tarballs.sh), pakai salinan lokal (OFFLINE); jika tidak, wget spt biasa. #
##############################################################################
KIT_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
[ -z "$KIT_DIR" ] && KIT_DIR="$(pwd)"
SRC_TB_DIR="${SRC_TB_DIR:-$KIT_DIR/src_tarballs}"
fetch() {  # fetch <url> <outfile>
  local url="$1" out="$2" base
  base="$(basename "$out")"
  if [ -s "$SRC_TB_DIR/$base" ]; then
    echo "  [offline] pakai $SRC_TB_DIR/$base"
    cp "$SRC_TB_DIR/$base" "$out"
  else
    wget "$url" -O "$out"
  fi
}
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
# CAMx: sekalian pasang unzip + pustaka Python untuk tahap RUN (EDGAR->emisi),
# supaya box langsung siap dijalankan manual tanpa akses bantuan lagi.
if [ "$build_camx" = "yes" ]; then
  extra_packages="${extra_packages} unzip python3-numpy python3-netcdf4 python3-pyproj"
fi
# WRF-Hydro: git (clone alat GIS NCAR) + unzip (buka routing stack .zip)
if [ "$build_hydro" = "yes" ]; then
  extra_packages="${extra_packages} git unzip"
fi
echo "Masukkan password sudo untuk memasang paket yang diperlukan."
sudo apt-get update
mpich_repoversion=$(apt-cache policy mpich | grep Candidate | cut -d ':' -f 2 | cut -d '-' -f 1 | cut -c2)
if [ "$mpich_repoversion" -ge 4 ]; then
  mpirun_packages="libopenmpi-dev libhdf5-openmpi-dev"
else
  mpirun_packages="mpich libhdf5-mpich-dev"
fi
sudo apt-get install -y build-essential csh gfortran m4 curl wget perl ${mpirun_packages} libpng-dev netcdf-bin libnetcdff-dev e2fsprogs logsave ${extra_packages}

package4checks="build-essential csh gfortran m4 curl wget perl ${mpirun_packages} libpng-dev netcdf-bin libnetcdff-dev ${extra_packages}"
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
export PATH="$PATH:/usr/sbin:/sbin"   # logsave ada di /usr/sbin; user biasa Debian (mis. VM GCP) tak punya sbin di PATH
# Stack 8 MB bawaan Linux terlalu kecil: real.exe chem (make_chem_profile) & wrf.exe domain besar -> SIGSEGV.
ulimit -s unlimited 2>/dev/null
[[ -z $(grep "ulimit -s unlimited" ~/.bashrc) ]] && echo "ulimit -s unlimited   # WRF/WRF-Chem butuh stack besar" >> ~/.bashrc
if [ "$type" = "Chem" ]; then
  [[ -z $(grep "export FLEX_LIB_DIR=/usr/lib/x86_64-linux-gnu" ~/.bashrc) ]] && echo "export FLEX_LIB_DIR=/usr/lib/x86_64-linux-gnu" >> ~/.bashrc
  [[ -z $(grep "export YACC='yacc -d'" ~/.bashrc) ]] && echo "export YACC='yacc -d'" >> ~/.bashrc
  export FLEX_LIB_DIR=/usr/lib/x86_64-linux-gnu
  export YACC='yacc -d'
fi
##############################################################################
#   Jasper  [FIX-1: CFLAGS agar terbangun di gcc >= 13/14]  (hanya utk WRF)   #
##############################################################################
if [ "$build_wrf" = "yes" ]; then
[ -d "jasper-1.900.1" ] && mv jasper-1.900.1 jasper-1.900.1-old
[ -f "jasper-1.900.1.tar.gz" ] && mv jasper-1.900.1.tar.gz jasper-1.900.1.tar.gz-old
fetch https://www2.mmm.ucar.edu/wrf/OnLineTutorial/compile_tutorial/tar_files/jasper-1.900.1.tar.gz jasper-1.900.1.tar.gz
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
fi
##############################################################################
#   WRF                                                                      #
##############################################################################
if [ "$build_wrf" = "yes" ]; then
cd ..
[ -d "WRFV${WRFversion}" ] && mv WRFV${WRFversion} WRFV${WRFversion}-old
[ -f "WRFV${WRFversion}.tar.gz" ] && mv WRFV${WRFversion}.tar.gz WRFV${WRFversion}.tar.gz-old
fetch https://github.com/wrf-model/WRF/releases/download/v${WRFversion}/v${WRFversion}.tar.gz WRFV${WRFversion}.tar.gz
tar -zxvf WRFV${WRFversion}.tar.gz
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
fi
##############################################################################
#   WPS    [FIX-2: hapus -O agar metgrid tidak menulis met_em kosong]         #
##############################################################################
if [ "$build_wrf" = "yes" ]; then
[ -d "WPS-${WPSversion}" ] && mv WPS-${WPSversion} WPS-${WPSversion}-old
[ -f "WPSV${WPSversion}.TAR.gz" ] && mv WPSV${WPSversion}.TAR.gz WPSV${WPSversion}.TAR.gz-old
fetch https://github.com/wrf-model/WPS/archive/v${WPSversion}.tar.gz WPSV${WPSversion}.TAR.gz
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
fi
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
#   Data Geog (statik)   (hanya untuk WRF)                                   #
##############################################################################
if [ "$build_wrf" = "yes" ]; then
if [ -d "WPS_GEOG" ]; then
  echo "WRF & WPS terpasang. Folder WPS_GEOG sudah ada."
  echo "Unduh ulang & ekstrak WPS_GEOG? (ketik yes / no)"
  read GEOG_validation
  if [ "${GEOG_validation}" = "yes" ]; then
    fetch https://www2.mmm.ucar.edu/wrf/src/wps_files/geog_high_res_mandatory.tar.gz geog_high_res_mandatory.tar.gz
    tar -zxvf geog_high_res_mandatory.tar.gz
  else
    echo "Bisa diunduh nanti dari http://www2.mmm.ucar.edu/wrf/src/wps_files/geog_high_res_mandatory.tar.gz lalu diekstrak."
  fi
else
  fetch https://www2.mmm.ucar.edu/wrf/src/wps_files/geog_high_res_mandatory.tar.gz geog_high_res_mandatory.tar.gz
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
fi
##############################################################################
#   WRF-Hydro: build + alat GIS + namelist Jakarta di folder standar         #
#   (geogrid/GIS/run oleh pengguna) -- satu sumber logika: pasang_hydro.sh  #
##############################################################################
if [ "$build_hydro" = "yes" ]; then
  bash "$KIT_DIR/pasang_hydro.sh" || echo "PERINGATAN: pasang_hydro.sh ada tahap GAGAL -- lihat ~/Build_WRF/pasang_hydro.log"
fi
# WRF-Hydro offline/standalone v5.3.0 (spin-up panjang dgn forcing ERA5+IMERG): HANYA build, run oleh pengguna
if [ "$build_hydro_offline" = "yes" ]; then
  bash "$KIT_DIR/pasang_hydro_offline.sh" || echo "PERINGATAN: pasang_hydro_offline.sh GAGAL -- lihat ~/Build_WRF/pasang_hydro_offline.log"
fi
##############################################################################
#   PREP-CHEM-SRC (khusus Chem, opsional)                                    #
##############################################################################
if [ "$type" = "Chem" ] && [ "$build_wrf" = "yes" ]; then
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
#   ARWpost V3.1  (opsi -arwpost / -all) -- pasca-pemroses wrfout -> GrADS    #
#   [ARWPOST-FIX-1..3] diterapkan otomatis (lihat kepala berkas).            #
##############################################################################
if [ "$build_arwpost" = "yes" ]; then
  echo "============================================================"
  echo " Memasang ARWpost V3.1 (pasca-pemroses wrfout -> GrADS)"
  echo "============================================================"
  cd ~/Build_WRF                       # berdiri sendiri (jalan walau -arwpost tanpa WRF)
  export NETCDF=/usr                   # sesi non-interaktif tak load .bashrc
  [ -d "ARWpost" ] && mv ARWpost ARWpost-old-$(date +%s)
  [ -f "ARWpost_V3.tar.gz" ] && mv ARWpost_V3.tar.gz ARWpost_V3.tar.gz-old
  fetch https://www2.mmm.ucar.edu/wrf/src/ARWpost_V3.tar.gz ARWpost_V3.tar.gz
  tar -xzf ARWpost_V3.tar.gz
  cd ARWpost
  ./clean -a                           # bersih total (hapus .o/.mod/.exe + configure.arwp lama)

  # Deteksi nomor opsi "gfortran serial" dari menu configure (urutan bisa
  # berubah antar versi -> jangan hardcode). Beri newline + timeout supaya menu
  # tercetak lalu keluar; ambil baris gfortran NON-MPI pertama.
  ARWP_MENU=$(printf '\n' | timeout 20 ./configure 2>&1)
  ARWP_OPT=$(echo "$ARWP_MENU" | grep -iE 'gfortran' | grep -viE 'dmpar|dm-par|mpi|mpt|omp|openmp' | head -1 | grep -oE '^[[:space:]]*[0-9]+' | tr -dc '0-9')
  [ -z "$ARWP_OPT" ] && ARWP_OPT=$(echo "$ARWP_MENU" | grep -iE 'gfortran' | head -1 | grep -oE '^[[:space:]]*[0-9]+' | tr -dc '0-9')
  [ -z "$ARWP_OPT" ] && ARWP_OPT=3     # fallback wajar (gfortran serial pd ARWpost V3.1)
  echo "  configure ARWpost -> opsi gfortran serial = $ARWP_OPT"
  echo "$ARWP_OPT" | ./configure

  # [ARWPOST-FIX-1] gfortran >=10: izinkan type/rank mismatch (configure.arwp).
  cp configure.arwp configure.arwp.bak 2>/dev/null
  grep -q 'fallow-argument-mismatch' configure.arwp || {
    sed -i '/^FFLAGS/   s/$/ -fallow-argument-mismatch -fallow-invalid-boz/' configure.arwp
    sed -i '/^F77FLAGS/ s/$/ -fallow-argument-mismatch -fallow-invalid-boz/' configure.arwp
  }
  # [ARWPOST-FIX-2] gcc14: buang -C dari baris CPP (cegah bocoran stdc-predef.h).
  sed -i 's#/lib/cpp -C #/lib/cpp #' configure.arwp
  # [ARWPOST-FIX-3] Debian: tambah -lnetcdff (+path) ke src/Makefile (statis,
  #                 tak ditimpa ./configure). \b jaga agar -lnetcdff tak dobel.
  grep -q 'lnetcdff' src/Makefile || \
    sed -i 's#-lnetcdf\b#-L/usr/lib/x86_64-linux-gnu -lnetcdff -lnetcdf#' src/Makefile

  ./compile 2>&1 | tee compile_arwpost.log
  if [ -e "ARWpost.exe" ]; then
    echo "ARWpost berhasil: $(ls -lh ARWpost.exe | awk '{print $5}') -> ~/Build_WRF/ARWpost/ARWpost.exe"
  else
    echo "PERINGATAN: ARWpost.exe belum terbentuk. Periksa ARWpost/compile_arwpost.log."
    echo "  Cek: (1) FFLAGS/F77FLAGS ada -fallow-argument-mismatch di configure.arwp;"
    echo "       (2) baris CPP tanpa -C; (3) src/Makefile ada -lnetcdff; (4) NETCDF=/usr."
  fi
  cd ~/Build_WRF
fi
# Tarball CAMx (registrasi camx.com) tidak ada -> lewati CAMx saja, JANGAN hentikan -all (pasca_install tetap jalan)
if [ "$build_camx" = "yes" ] && [ ! -f "$KIT_DIR/camx_tarballs/CAMx_v7.32.src.250801.tgz" ] \
   && [ ! -f /mnt/c/BuildWRF/WRF-ALL/camx_tarballs/CAMx_v7.32.src.250801.tgz ] \
   && [ ! -f "$HOME/Build_WRF/WRF-CAMx/tarballs/CAMx_v7.32.src.250801.tgz" ]; then
  echo "PERINGATAN: tarball CAMx tidak ada di $KIT_DIR/camx_tarballs/ -> CAMx DILEWATI, tahap lain lanjut."
  echo "            Daftar di camx.com, taruh 6 file .tgz di sana, lalu: bash $KIT_DIR/BuildWRF4.6.1Gacor.bash -camx"
  build_camx="no"
fi
##############################################################################
#   CAMx v7.32 + 4 ALAT BANTU  (opsi -camx / -all)                           #
#   Semua [CAMX-FIX-*] di kepala berkas diterapkan otomatis di bawah ini.     #
##############################################################################
if [ "$build_camx" = "yes" ]; then
  echo "============================================================"
  echo " Memasang CAMx v7.32 + WRFCAMx + O3MAP + TUV + MOZART2CAMx"
  echo "============================================================"

  # ---- Cari tarball CAMx: bundle /mnt/c dulu, lalu lokasi box lama ----------
  CAMX_TB=""
  for cand in "$KIT_DIR/camx_tarballs" /mnt/c/BuildWRF/WRF-ALL/camx_tarballs "$HOME/Build_WRF/WRF-CAMx/tarballs"; do
    if [ -f "$cand/CAMx_v7.32.src.250801.tgz" ]; then CAMX_TB="$cand"; break; fi
  done
  if [ -z "$CAMX_TB" ]; then
    echo "GAGAL: tarball CAMx tidak ditemukan. Taruh keenam .tgz di salah satu:"
    echo "   /mnt/c/BuildWRF/WRF-ALL/camx_tarballs/   atau   ~/Build_WRF/WRF-CAMx/tarballs/"
    echo "Berkas yang dibutuhkan:"
    echo "   CAMx_v7.32.src.250801.tgz   v7.32.specific.inputs.250801.tgz"
    echo "   wrfcamx_v5.2.10Jan22.tgz    o3map.31may20.tgz"
    echo "   tuv4.8.camx7.30.24jun24.tgz mozart2camx.26mar24.tgz"
    exit
  fi
  echo "Tarball CAMx dibaca dari: $CAMX_TB"

  # ---- Cek keenam tarball lengkap ------------------------------------------
  CAMX_MISS="no"
  for tb in CAMx_v7.32.src.250801.tgz v7.32.specific.inputs.250801.tgz \
            wrfcamx_v5.2.10Jan22.tgz o3map.31may20.tgz \
            tuv4.8.camx7.30.24jun24.tgz mozart2camx.26mar24.tgz; do
    [ ! -f "$CAMX_TB/$tb" ] && { echo "  KURANG: $tb"; CAMX_MISS="yes"; }
  done
  [ "$CAMX_MISS" = "yes" ] && { echo "Lengkapi tarball dulu, lalu ulangi."; exit; }

  CAMXROOT="$HOME/Build_WRF/WRF-CAMx"
  # ekstraksi SEGAR: simpan src lama agar patch selalu kena teks pristine [CAMX-FIX-6]
  [ -d "$CAMXROOT/src" ] && mv "$CAMXROOT/src" "$CAMXROOT/src-old-$(date +%s)"
  mkdir -p "$CAMXROOT/src"
  # kerangka folder kerja (dipakai orkestrator run_camx.sh di Tahap berikutnya)
  mkdir -p "$CAMXROOT/run/met" "$CAMXROOT/run/emiss" "$CAMXROOT/run/o3col" \
           "$CAMXROOT/run/photo" "$CAMXROOT/run/icbc" "$CAMXROOT/run/outputs"
  cd "$CAMXROOT/src"

  echo "--- Ekstrak keenam arsip ---"
  tar -xzf "$CAMX_TB/CAMx_v7.32.src.250801.tgz"                                    # -> src.v7.32/
  mkdir -p v7.32.specific.inputs && tar -xzf "$CAMX_TB/v7.32.specific.inputs.250801.tgz" -C v7.32.specific.inputs
  tar -xzf "$CAMX_TB/wrfcamx_v5.2.10Jan22.tgz"                                     # -> wrfcamx_v5.2/
  tar -xzf "$CAMX_TB/o3map.31may20.tgz"                                            # TARBOMB -> src_v3.1/  [CAMX-FIX-7]
  tar -xzf "$CAMX_TB/tuv4.8.camx7.30.24jun24.tgz"                                  # -> tuv4.8.camx7.30/
  tar -xzf "$CAMX_TB/mozart2camx.26mar24.tgz"                                      # -> mozart2camx_v4.2/

  # =========================================================================
  # (1) CAMx INTI v7.32
  # =========================================================================
  echo "--- [1/5] CAMx inti v7.32 ---"
  cd "$CAMXROOT/src/src.v7.32"
  cp Makefile Makefile.orig
  sed -i 's|^NCF_INST = .*|NCF_INST = /usr|' Makefile                              # [CAMX-FIX-1]
  grep -q 'fallow-argument-mismatch' Makefile || \
    sed -i 's/-ffixed-line-length-0/& -fallow-argument-mismatch/' Makefile        # [CAMX-FIX-2]
  cp CAMx/pnt_update.f CAMx/pnt_update.f.orig
  sed -i 's/abs(hstk(n) .LT./abs(hstk(n)) .LT./' CAMx/pnt_update.f                 # [CAMX-FIX-3]
  sed -i 's/vstk(n) .LT. 0.01 ) ) then/vstk(n) .LT. 0.01 ) then/' CAMx/pnt_update.f
  # [CAMX-FIX-14] Domain tropis/ekuator: kolom ozon nyata ~210-260 DU < floor
  # 250 DU (asumsi lintang-menengah) di readpht.f -> STOP 7005. Turunkan ke 200
  # (pasangan dari [CAMX-FIX-12] O3MAP). Juga perbaiki cetak REAL salah format.
  cp CAMx/readpht.f CAMx/readpht.f.orig
  grep -q 'ozcl(iozn).lt.200.' CAMx/readpht.f || \
    sed -i 's/ozcl(iozn)\.lt\.250\./ozcl(iozn).lt.200./' CAMx/readpht.f
  sed -i "s/write(iout,'(a,a)') '       Found: ',ozcl(iozn)/write(iout,'(a,f8.1)') '       Found: ',ozcl(iozn)/" CAMx/readpht.f
  make COMPILER=gfortran NCF=NCF4_C 2>&1 | tee build_camx_core.log                # [CAMX-FIX-4]
  CAMXEXE=$(ls CAMx.v7.32.noMPI.NCF4.gfortran 2>/dev/null)

  # =========================================================================
  # (2) WRFCAMx v5.2   (memakai NetCDF)
  # =========================================================================
  echo "--- [2/5] WRFCAMx v5.2 ---"
  cd "$CAMXROOT/src/wrfcamx_v5.2/src"
  cp Makefile Makefile.orig
  sed -i 's|^FC = pgf90|#FC = pgf90|' Makefile
  sed -i 's|^FLGS = -O2 -Mnoframe|#FLGS = -O2 -Mnoframe|' Makefile
  sed -i 's|^###FC = gfortran|FC = gfortran|' Makefile
  sed -i 's|^###FLGS = -O2 -fno-align-commons.*|FLGS = -O2 -fno-align-commons -frecord-marker=4 -ffixed-line-length-0 -fallow-argument-mismatch|' Makefile   # [CAMX-FIX-2/5]
  sed -i 's|^LIBS  = -L/usr/local/netcdf/lib.*|LIBS  = -L/usr/lib/x86_64-linux-gnu|' Makefile
  sed -i 's|^INC   = -I/usr/local/netcdf/include.*|INC   = -I/usr/include|' Makefile
  make 2>&1 | tee build_wrfcamx.log
  WRFCAMXEXE=$(ls wrfcamx 2>/dev/null)

  # =========================================================================
  # (3) O3MAP v3.1   (tanpa NetCDF; makefile huruf kecil; tarbomb -> src_v3.1/)
  # =========================================================================
  echo "--- [3/5] O3MAP v3.1 ---"
  cd "$CAMXROOT/src/src_v3.1"
  cp makefile makefile.orig
  sed -i 's|^FC  = pgf90|#FC  = pgf90|' makefile
  sed -i 's|^###FC = gfortran|FC = gfortran|' makefile
  sed -i 's|^###FLGS =.*|FLGS = -O2 -ffixed-line-length-0 -fallow-argument-mismatch|' makefile   # [CAMX-FIX-2/5]
  # [CAMX-FIX-12] Domain tropis/ekuator: kolom ozon OMI nyata ~210-260 DU < floor
  #   250 bawaan O3MAP -> semua sel dianggap "hilang" -> STOP "No Ozone Data".
  #   Turunkan ambang bawah 250->200 (tetap tolak fill=0 & nilai janggal <200).
  sed -i 's/ozone(i,j).lt.250 /ozone(i,j).lt.200 /'   TOMSprep.f                     # tanda "hilang"
  sed -i 's/rozone(i,j).ge.250\./rozone(i,j).ge.200./' TOMSprep.f                    # tetangga valid interp
  sed -i 's/ozmin.lt.250\.0/ozmin.lt.200.0/'          o3map.f                        # batas bawah kolom ref
  sed -i 's/ozmin = 250\.0/ozmin = 200.0/'            o3map.f
  sed -i 's/iozsim(i,j,nda).lt.250) iozsim(i,j,nda) = 250/iozsim(i,j,nda).lt.200) iozsim(i,j,nda) = 200/' o3map.f  # klem keluaran
  make 2>&1 | tee build_o3map.log
  O3MAPEXE=$(ls o3map 2>/dev/null)

  # =========================================================================
  # (4) TUV v4.8   (tanpa NetCDF; aktifkan blok GNU, matikan blok PGF)
  # =========================================================================
  echo "--- [4/5] TUV v4.8 ---"
  cd "$CAMXROOT/src/tuv4.8.camx7.30/src"
  cp Makefile Makefile.orig
  sed -i 's|^FFLAGS = -O2 -Mextend -Kieee|#FFLAGS = -O2 -Mextend -Kieee|' Makefile
  sed -i 's|^FC = pgf90|#FC = pgf90|' Makefile
  sed -i 's|^#FFLAGS = -O2 -frecord-marker=4 -ffixed-line-length-0|FFLAGS = -O2 -frecord-marker=4 -ffixed-line-length-0 -fallow-argument-mismatch|' Makefile   # [CAMX-FIX-2/5]
  sed -i 's|^#FC = gfortran|FC = gfortran|' Makefile
  make 2>&1 | tee build_tuv.log
  TUVEXE=$(ls tuv 2>/dev/null)

  # =========================================================================
  # (5) MOZART2CAMx v4.2   (memakai NetCDF; target = nama mekanisme)
  # =========================================================================
  echo "--- [5/5] MOZART2CAMx v4.2 ---"
  cd "$CAMXROOT/src/mozart2camx_v4.2/src"
  cp Makefile Makefile.orig
  sed -i 's|^NETCDF_DIR = /usr/local/netcdf$|NETCDF_DIR = /usr|' Makefile          # [CAMX-FIX-1]
  sed -i 's|^F90 = pgf90|F90 = gfortran|' Makefile
  # [CAMX-FIX-9] timpa F90_OPTS PGF (terbelah 3 baris) dg satu baris gfortran
  #             disisipkan sebelum 'PROGRAM =' -> make memakai assignment terakhir.
  grep -q 'fconvert=big-endian.*fallow-argument-mismatch' Makefile || \
    sed -i '/^PROGRAM = mozart2camx/i F90_OPTS = -O2 -fconvert=big-endian -frecord-marker=4 -ffixed-line-length-0 -fallow-argument-mismatch -I$(MOD_DIR) -J$(MOD_DIR) $(INCLUDE) $(CHUNK)' Makefile
  # [CAMX-FIX-10] tambal bug sumber ncf_set_tstep.f (TFLAG BC beku hari-2+)
  cd "$CAMXROOT/src/mozart2camx_v4.2/src/IO_NCF"
  cp ncf_set_tstep.f ncf_set_tstep.f.bak
  grep -q 'date_now = this_date' ncf_set_tstep.f || \
    sed -i '/ncf_tflag(1,this_tstep) = this_date/i\         date_now = this_date' ncf_set_tstep.f
  # [CAMX-FIX-13] BUG SUMBER MOZART: hanya kenal iproj 0/1/2/4 -> domain MERCATOR
  #             (mis. wrfout MAP_PROJ=3, N-Sumatra) ditolak "Invalid projection
  #             type: 5". Port subroutine mrcgeo (dari WRFCAMx) mirip cara pspgeo
  #             dipakai utk Polar(gdtyp==6). Sisi OUTPUT sudah siap (logical lmerc
  #             + ncf_set_global.f lmerc->cproj=5,gdtyp=7 sudah ada). 3 edit:
  MZF="$CAMXROOT/src/mozart2camx_v4.2/src/mozart2camx.f"
  MZMK="$CAMXROOT/src/mozart2camx_v4.2/src/Makefile"
  # (1) blok proyeksi: +cabang iproj==5 setelah 'lpolar = .TRUE.'
  grep -q 'iproj .EQ. 5' "$MZF" || awk '
    { print }
    (!d1 && index($0,"lpolar = .TRUE.")>0) {
      print "      elseif( iproj .EQ. 5 ) then"; print "         gdtyp = 7"
      print "         lmerc = .TRUE."; d1=1 }
  ' "$MZF" > "$MZF.t" && [ -s "$MZF.t" ] && mv "$MZF.t" "$MZF" || rm -f "$MZF.t"
  # (2) loop cell-center: +cabang gdtyp==7 panggil mrcgeo (lat_lon.f tak dukung 7)
  grep -q 'call mrcgeo' "$MZF" || awk '
    { print }
    (!d2 && index($0,"AMAX1(p_bet,p_alp),xloc")>0) {
      print "          elseif( gdtyp .EQ. 7 ) then"
      print "            xloc = (xorig+(i-0.5)*xcell)/1000."
      print "            yloc = (yorig+(j-0.5)*ycell)/1000."
      print "            call mrcgeo(1,p_gam,ycent,p_alp,"
      print "     &            xloc,yloc,rlon(i,j),rlat(i,j))"; d2=1 }
  ' "$MZF" > "$MZF.t" && [ -s "$MZF.t" ] && mv "$MZF.t" "$MZF" || rm -f "$MZF.t"
  # (3) salin mrcgeo.f90 (self-contained) + tambah mrcgeo.o ke OBJ Makefile
  [ -f "$CAMXROOT/src/mozart2camx_v4.2/src/mrcgeo.f90" ] || \
    cp "$CAMXROOT/src/wrfcamx_v5.2/src/mrcgeo.f90" "$CAMXROOT/src/mozart2camx_v4.2/src/mrcgeo.f90"
  grep -q '^mrcgeo.o' "$MZMK" || awk '
    { print } (!d3 && $0 ~ /^pspgeo\.o \\$/) { print "mrcgeo.o \\"; d3=1 }
  ' "$MZMK" > "$MZMK.t" && [ -s "$MZMK.t" ] && mv "$MZMK.t" "$MZMK" || rm -f "$MZMK.t"
  # [CAMX-FIX-15] hours_to_run salah utk met NON-per-jam (mis. wrfout output 3h):
  #             mozart2camx.f pakai nhours_met=NSTEPS (cacah record met) seolah
  #             = jam -> met 3-jam-an (25 rec=72h) dikira 24h -> BC cuma 1 hari
  #             -> CAMx STOP 'NCF_CHK_TSTEP: did not find suitable timesteps'.
  #             Hitung span jam pakai atribut TSTEP met (met_dt_hr). Backward-
  #             compatible: met per-jam -> met_dt_hr=1, hasil identik lama.
  grep -q 'met_dt_hr' "$MZF" || python3 - "$MZF" <<'PYFIX15'
import sys, re
f=sys.argv[1]; lines=open(f).read().split("\n")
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
assert decl and ins, "FIX-15 anchor tak ketemu"
open(f,"w").write(new)
PYFIX15
  cd "$CAMXROOT/src/mozart2camx_v4.2/src"
  make CB6r4_CF__WACCM 2>&1 | tee build_mozart.log                                 # [CAMX-FIX-8]
  MOZARTEXE=$(ls mozart2camx_CB6r4_CF__WACCM 2>/dev/null)

  # =========================================================================
  #   Verifikasi CAMx  [CAMX-FIX-11: cek eksistensi executable]
  # =========================================================================
  echo "============================================================"
  echo " RINGKASAN BUILD CAMx (harus semua [OK]):"
  chk () { if [ -n "$2" ] && [ -x "$1/$2" ]; then echo "  [OK]    $3  ->  $1/$2"; else echo "  [GAGAL] $3  (cek log build di folder src-nya)"; CAMXOK="no"; fi; }
  CAMXOK="yes"
  chk "$CAMXROOT/src/src.v7.32"                    "$CAMXEXE"    "CAMx inti"
  chk "$CAMXROOT/src/wrfcamx_v5.2/src"             "$WRFCAMXEXE" "WRFCAMx"
  chk "$CAMXROOT/src/src_v3.1"                     "$O3MAPEXE"   "O3MAP"
  chk "$CAMXROOT/src/tuv4.8.camx7.30/src"          "$TUVEXE"     "TUV"
  chk "$CAMXROOT/src/mozart2camx_v4.2/src"         "$MOZARTEXE"  "MOZART2CAMx"
  if [ "$CAMXOK" = "yes" ]; then
    echo "  Semua executable CAMx terbentuk. Alat siap dipakai."
  else
    echo "  Ada yang GAGAL -- buka build_*.log di folder src masing-masing."
    echo "  (Warning 'Rank/Type mismatch' TIDAK menghentikan; cari baris 'Error:'.)"
  fi
  echo "  Lokasi: $CAMXROOT/  (src/ = sumber+exe, run/ = folder kerja simulasi)"
  echo "============================================================"
  echo "--- Menggelar lingkungan run otomatis di $CAMXROOT/ ---"
  cat > "$CAMXROOT/run_camx.sh" << 'RUNCAMX_EOF'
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
RUNCAMX_EOF
  chmod +x "$CAMXROOT/run_camx.sh"
  cat > "$CAMXROOT/edgar_to_camx.py" << 'EDGARPY_EOF'
#!/usr/bin/env python3
# =====================================================================
# EDGAR v8.1 AP (2022, November)  ->  CAMx gridded emissions (CB6r4_CF)
# Grid d01 (9 km, 65x65) DAN d02 (3 km, 44x44), master + nest.
#
# Pipeline (tervalidasi di Tahap 2): ton/bulan/sel -> fluks -> regrid
# bilinear ke sel CAMx -> x luas sel -> /jam -> speciasi -> mol/jam (gas)
# atau g/jam (aerosol) -> tulis NetCDF format emisi CAMx (IOAPI, FTYPE=1).
#
# CATATAN SPECIASI VOC: profil per-arketipe-sektor (pembakaran/transport/
# solven) berbasis kerangka Huang et al. 2017 (ACP) = metodologi EDGAR
# VOC-spec + penetapan CB6 standar. Nilai representatif, DITANDAI jelas
# dan mudah diganti bila kelak dipakai data gridded EDGAR VOC_spec eksak.
#
# Jalankan:  python3 /mnt/c/ModulCAMx/edgar_to_camx.py
# Output  :  run/emiss/emiss.d01.nc , run/emiss/emiss.d02.nc
# =====================================================================
import os
import calendar
import datetime
import zipfile
import numpy as np
import netCDF4 as nc
from pyproj import CRS, Transformer

# =====================================================================
# KONFIGURASI dari environment (di-set oleh run_camx.sh). Bila dijalankan
# manual tanpa env, memakai default kasus Jakarta d01+d02 Nov 2025.
# =====================================================================
R       = 6370000.0
BASE    = os.environ.get("EDG_EDGAR_DIR", "/mnt/d/DATA EDGAR/v8.1_AP")
OUTDIR  = os.environ.get("EDG_OUT",       "/home/ayas/Build_WRF/WRF-CAMx/run/emiss")
PRODUCT = os.environ.get("EDG_PRODUCT",   "FT2022")   # nama produk v8.1 AP (tetap)
YEAR    = int(os.environ.get("EDG_YEAR",  "2022"))    # tahun data (v8.1 AP <= 2022)
MONTH   = int(os.environ.get("EDG_MONTH", "11"))      # bulan episode (Nov=11)
MONIDX  = MONTH - 1                                    # indeks 0-based di var emissions
HOURS   = calendar.monthrange(YEAR, MONTH)[1] * 24    # jam dalam bulan itu
NDOM    = int(os.environ.get("EDG_NDOM",  "2"))
OM_OC_E = float(os.environ.get("EDG_OM_OC", "1.4"))
NOXNO_E = float(os.environ.get("EDG_NOX_NO", "0.9"))

# proyeksi: "lon0,lat0,tlat1,tlat2" (tlat1=tlat2 utk tangent)
_pj = os.environ.get("EDG_PROJ", "106.845,-6.230,-6.998,-6.998").split(",")
XCENT, YCENT, TRUELAT = float(_pj[0]), float(_pj[1]), float(_pj[2])

# SDATE (YYYYDDD) = hari pertama simulasi, dari EDG_START (YYYYMMDD)
_s = os.environ.get("EDG_START", "20251124")
_sd = datetime.date(int(_s[:4]), int(_s[4:6]), int(_s[6:8]))
SDATE = _sd.year * 1000 + _sd.timetuple().tm_yday

# grid CAMx dari env "SW_X,SW_Y,DX,NX,NY" (KM) -> XORIG/YORIG/XCELL (meter)
def _parse_grid(env):
    sx, sy, dx, ncx, nry = env.split(",")
    return dict(XORIG=float(sx) * 1000.0, YORIG=float(sy) * 1000.0,
                XCELL=float(dx) * 1000.0, NCOLS=int(ncx), NROWS=int(nry))

GRIDS = {"d01": _parse_grid(os.environ.get(
    "EDG_D01", "-294.48884375,-292.46484375,9.,65,65"))}
if NDOM >= 2:
    GRIDS["d02"] = _parse_grid(os.environ.get(
        "EDG_D02", "-63.4902578125,-61.43359375,3.,44,44"))

# ---- konversi (X,Y meter) -> (lon,lat) sesuai proyeksi ----
EDG_MAP_PROJ = os.environ.get("EDG_MAP_PROJ", "LAMBERT").upper()
EDG_MET      = os.environ.get("EDG_MET", "")   # file met d01 -> salin atribut proyeksi IOAPI

if EDG_MAP_PROJ.startswith("MERC"):
    _clain = np.cos(np.radians(TRUELAT)); _dlon = 1.0 / (6370.0 * _clain)
    _r0 = 0.0 if YCENT == 0 else np.log(np.tan(0.5 * np.radians(YCENT + 90.0))) / _dlon
    def to_lonlat(X, Y):            # replika mrcgeo.f90 (WRFCAMx); X,Y meter
        xkm = X / 1000.0; ykm = Y / 1000.0
        lat = np.degrees(2.0 * np.arctan(np.exp(_dlon * (_r0 + ykm)))) - 90.0
        lon = xkm * _dlon * (180.0 / np.pi) + XCENT
        return lon, lat
else:
    _CRS = CRS.from_proj4(
        f"+proj=lcc +lat_1={TRUELAT} +lat_2={TRUELAT} +lat_0={YCENT} "
        f"+lon_0={XCENT} +x_0=0 +y_0=0 +R={R} +units=m +no_defs")
    _TO = Transformer.from_crs(_CRS, CRS.from_epsg(4326), always_xy=True)
    def to_lonlat(X, Y):
        return _TO.transform(X, Y)

# atribut proyeksi IOAPI utk output: SALIN dari file met (cocok persis dg grid
# CAMx pd proyeksi apa pun). Fallback = Lambert.
def _proj_attrs():
    d = dict(CPROJ=2, GDTYP=2, P_ALP=TRUELAT, P_BET=TRUELAT, P_GAM=XCENT,
             XCENT=XCENT, YCENT=YCENT, IUTM=0, ISTAG=0, ITZON=0)
    if EDG_MET and os.path.exists(EDG_MET):
        m = nc.Dataset(EDG_MET)
        for k in list(d):
            if k in m.ncattrs():
                d[k] = getattr(m, k)
        m.close()
    return d
PROJATTR = _proj_attrs()

# ---------------- data EDGAR ----------------
SUBST = ["NOx", "CO", "SO2", "NH3", "NMVOC", "BC", "OC", "PM2.5", "PM10"]
SECTORS = ["AGRICULTURE", "BUILDINGS", "FUEL_EXPLOITATION", "IND_COMBUSTION",
           "IND_PROCESSES", "POWER_INDUSTRY", "TRANSPORT", "WASTE"]

# ---------------- tabel speciasi ----------------
MW = dict(NO2=46.0055, CO=28.01, SO2=64.06, NH3=17.03)
NOX_NO, NOX_NO2 = NOXNO_E, 1.0 - NOXNO_E   # split molar NOx -> NO/NO2 (dari env)
OM_OC = OM_OC_E                             # rasio OM/OC (dari env)

# CB6 VOC: berat molekul efektif (g/mol). PAR = ikatan parafin 1-karbon (~14).
VOC_MW = dict(PAR=14., OLE=27., IOLE=56., ETH=28., ETHA=30., PRPA=44.,
              TOL=92., XYL=106., BENZ=78., FORM=30., ALD2=44., ACET=58.,
              KET=72., MEOH=32., ETOH=46.)

# Profil arketipe: FRAKSI MASSA total NMVOC -> spesies CB6 (jumlah ~1,0).
# (representatif; kerangka Huang 2017 / penetapan CB6. Ganti di sini bila perlu.)
PROF_COMB = dict(PAR=.30, ETH=.10, OLE=.07, FORM=.10, ALD2=.06, TOL=.08,
                 XYL=.05, BENZ=.08, ETHA=.04, MEOH=.04, ETOH=.03, KET=.03, IOLE=.02)
PROF_TRAN = dict(PAR=.40, TOL=.12, XYL=.08, BENZ=.06, OLE=.08, ETH=.06,
                 IOLE=.03, FORM=.04, ALD2=.03, ETHA=.05, PRPA=.03, ACET=.02)
PROF_SOLV = dict(PAR=.45, TOL=.12, XYL=.10, ETOH=.08, MEOH=.06, ACET=.05,
                 KET=.05, BENZ=.03, OLE=.03, PRPA=.03)
SECTOR_PROFILE = {
    "POWER_INDUSTRY": PROF_COMB, "IND_COMBUSTION": PROF_COMB, "BUILDINGS": PROF_COMB,
    "WASTE": PROF_COMB, "AGRICULTURE": PROF_COMB,
    "TRANSPORT": PROF_TRAN,
    "IND_PROCESSES": PROF_SOLV, "FUEL_EXPLOITATION": PROF_SOLV,
}

# daftar 54 spesies emisi CAMx (urutan VAR-LIST dari file test case)
CAMX_SPECIES = ["ACET","ALD2","ALDX","BENZ","BNZA","CH4","CL2","CO","CPRM","ECH4",
    "ETH","ETHA","ETHY","ETOH","FORM","FPRM","HONO","IOLE","ISOP","ISP","IVOA",
    "KET","MEOH","NA","NH3","NO","NO2","NVOL","OLE","PAL","PAR","PCA","PCL","PEC",
    "PFE","PH2O","PK","PMG","PMN","PNH4","PNO3","POA","PRPA","PSI","PSO4","PTI",
    "SO2","SULF","TERP","TOL","TOLA","TRP","UNR","XYL"]
AERO = {"CPRM","FPRM","NA","PAL","PCA","PCL","PEC","PFE","PH2O","PK","PMG","PMN",
        "PNH4","PNO3","POA","PSI","PSO4","PTI"}   # satuan g hr-1; sisanya mol hr-1

Rk = R / 1000.0

# ---------------- baca 1 sektor (in-memory dari zip) ----------------
def read_sector(subst, sector):
    zp = f"{BASE}/{subst}/bkl_{sector}_emi_nc.zip"
    member = f"v8.1_{PRODUCT}_AP_{subst}_{YEAR}_bkl_{sector}_emi.nc"
    with zipfile.ZipFile(zp) as z:
        data = z.read(member)
    ds = nc.Dataset("inmem.nc", memory=data)
    elat = np.asarray(ds["lat"][:], float)
    elon = np.asarray(ds["lon"][:], float)
    em = np.ma.filled(ds["emissions"][MONIDX], 0.0).astype(float)   # ton/bulan/sel
    ds.close()
    return elon, elat, em

def edgar_flux(em, elat):
    half = np.deg2rad(0.05)
    latr = np.deg2rad(elat)
    row_area = (Rk**2) * np.deg2rad(0.1) * (np.sin(latr + half) - np.sin(latr - half))
    return em / row_area[:, None]         # ton/km^2/bulan

def bilinear(fld, gx, gy, lon, lat):
    fx = (lon - gx[0]) / (gx[1] - gx[0]); fy = (lat - gy[0]) / (gy[1] - gy[0])
    ix = np.clip(np.floor(fx).astype(int), 0, len(gx) - 2)
    iy = np.clip(np.floor(fy).astype(int), 0, len(gy) - 2)
    dx = np.clip(fx - ix, 0, 1); dy = np.clip(fy - iy, 0, 1)
    return (fld[iy, ix]*(1-dx)*(1-dy) + fld[iy, ix+1]*dx*(1-dy) +
            fld[iy+1, ix]*(1-dx)*dy + fld[iy+1, ix+1]*dx*dy)

# ---------------- setup grid ----------------
def grid_geo(g):
    p = GRIDS[g]
    xc = p["XORIG"] + (np.arange(p["NCOLS"]) + 0.5) * p["XCELL"]
    yc = p["YORIG"] + (np.arange(p["NROWS"]) + 0.5) * p["XCELL"]
    X, Y = np.meshgrid(xc, yc)
    LON, LAT = to_lonlat(X, Y)
    area = (p["XCELL"] / 1000.0) * (p["XCELL"] / 1000.0)
    return LON, LAT, area

# akumulator per grid
acc = {}
for g in GRIDS:
    LON, LAT, area = grid_geo(g)
    acc[g] = dict(LON=LON, LAT=LAT, area=area,
                  reg={s: np.zeros(LON.shape) for s in SUBST if s != "NMVOC"},
                  voc={sp: np.zeros(LON.shape) for sp in VOC_MW})   # mol/jam

# ---------------- loop: baca 1x, regrid ke kedua grid ----------------
print("=== Membaca & regrid EDGAR (71 berkas, bisa beberapa menit) ===")
for subst in SUBST:
    for sector in SECTORS:
        try:
            elon, elat, em = read_sector(subst, sector)
        except (FileNotFoundError, KeyError):
            continue   # mis. OC x IND_PROCESSES tidak ada
        flux = edgar_flux(em, elat)
        for g in GRIDS:
            em_g = bilinear(flux, elon, elat, acc[g]["LON"], acc[g]["LAT"]) * acc[g]["area"]
            if subst == "NMVOC":
                g_hr = em_g * 1e6 / HOURS                 # g/jam total NMVOC
                for sp, frac in SECTOR_PROFILE[sector].items():
                    acc[g]["voc"][sp] += g_hr * frac / VOC_MW[sp]   # mol/jam
            else:
                acc[g]["reg"][subst] += em_g              # ton/bulan
    print(f"  selesai substansi {subst}")

# ---------------- rakit spesies CAMx + tulis NetCDF ----------------
def build_species(a):
    reg = a["reg"]
    out = {sp: np.zeros(a["LON"].shape) for sp in CAMX_SPECIES}
    # gas anorganik
    nox_mol = reg["NOx"] * 1e6 / HOURS / MW["NO2"]
    out["NO"]  = NOX_NO  * nox_mol
    out["NO2"] = NOX_NO2 * nox_mol
    out["CO"]  = reg["CO"]  * 1e6 / HOURS / MW["CO"]
    out["SO2"] = reg["SO2"] * 1e6 / HOURS / MW["SO2"]
    out["NH3"] = reg["NH3"] * 1e6 / HOURS / MW["NH3"]
    # VOC (sudah mol/jam)
    for sp, arr in a["voc"].items():
        out[sp] += arr
    # aerosol (g/jam)
    bc  = reg["BC"]    * 1e6 / HOURS
    oc  = reg["OC"]    * 1e6 / HOURS
    p25 = reg["PM2.5"] * 1e6 / HOURS
    p10 = reg["PM10"]  * 1e6 / HOURS
    out["PEC"]  = bc
    out["POA"]  = OM_OC * oc
    out["FPRM"] = np.maximum(0.0, p25 - OM_OC * oc - bc)   # sisa PM2.5 primer
    out["CPRM"] = np.maximum(0.0, p10 - p25)               # fraksi kasar
    return out

def write_camx(g, out):
    p = GRIDS[g]; nc_, nr_ = p["NCOLS"], p["NROWS"]
    path = f"{OUTDIR}/emiss.{g}.nc"
    ds = nc.Dataset(path, "w", format="NETCDF4_CLASSIC")
    ds.createDimension("TSTEP", None)
    ds.createDimension("DATE-TIME", 2)
    ds.createDimension("LAY", 1)
    ds.createDimension("VAR", len(CAMX_SPECIES))
    ds.createDimension("ROW", nr_)
    ds.createDimension("COL", nc_)
    NT = 24
    tflag = ds.createVariable("TFLAG", "i4", ("TSTEP", "VAR", "DATE-TIME"))
    tflag.units = "YYYYDDD,HHMMSS"; tflag.long_name = "Start time flag"
    tflag.var_desc = "Timestep start date and time"
    etflag = ds.createVariable("ETFLAG", "i4", ("TSTEP", "VAR", "DATE-TIME"))
    etflag.units = "YYYYDDD,HHMMSS"; etflag.long_name = "End time flag"
    etflag.var_desc = "Timestep end date and time"
    for t in range(NT):
        tflag[t, :, 0] = SDATE; tflag[t, :, 1] = t * 10000
        eh = (t + 1) % 24
        etflag[t, :, 0] = SDATE + (1 if t == 23 else 0); etflag[t, :, 1] = eh * 10000
    # spesies (24 jam identik = profil temporal datar)
    for sp in CAMX_SPECIES:
        v = ds.createVariable(sp, "f4", ("TSTEP", "LAY", "ROW", "COL"))
        v.long_name = f"{sp:<16}"; v.var_desc = f"{sp} emissions"
        v.units = "g hr-1" if sp in AERO else "mol hr-1"
        v.coordinates = "latitude longitude"
        field = out[sp].astype("f4")[None, None, :, :]
        v[:] = np.repeat(field, NT, axis=0)
    # global attributes (IOAPI/CAMx)
    ds.SDATE = SDATE; ds.STIME = 0; ds.TSTEP = 10000; ds.NSTEPS = NT
    ds.NCOLS = nc_; ds.NROWS = nr_; ds.NLAYS = 1; ds.NVARS = len(CAMX_SPECIES)
    ds.P_ALP = PROJATTR["P_ALP"]; ds.P_BET = PROJATTR["P_BET"]; ds.P_GAM = PROJATTR["P_GAM"]
    ds.XCENT = PROJATTR["XCENT"]; ds.YCENT = PROJATTR["YCENT"]
    ds.XORIG = p["XORIG"]; ds.YORIG = p["YORIG"]; ds.XCELL = p["XCELL"]; ds.YCELL = p["XCELL"]
    ds.CPROJ = PROJATTR["CPROJ"]; ds.GDTYP = PROJATTR["GDTYP"]; ds.IUTM = PROJATTR["IUTM"]; ds.ISTAG = PROJATTR["ISTAG"]; ds.ITZON = PROJATTR["ITZON"]
    ds.CAMx_NAME = "EMISSIONS"; ds.NOTE = "EMISSIONS"; ds.FILEDESC = "EDGAR v8.1 AP 2022 Nov -> CAMx"
    ds.FTYPE = 1; ds.NTHIK = 1; ds.VGTYP = 6; ds.VGTOP = np.float32(10000.0)
    ds.VGLVLS = np.array([0, 0], "f4")
    ds.GDNAM = f"{('CAMx_'+g):<16}"; ds.UPNAM = f"{'EDGAR2CAMx':<16}"
    ds.setncattr("VAR-LIST", "".join(f"{s:<16}" for s in CAMX_SPECIES))
    ds.close()
    return path

# ---------------- eksekusi + diagnostik ----------------
print("\n=== Rakit spesies & tulis NetCDF ===")
for g in GRIDS:
    out = build_species(acc[g])
    path = write_camx(g, out)
    # ringkas total domain (Gg/tahun kasar = ton/bulan x12/1000)
    NOx_gg = (out["NO"]*MW["NO2"] + out["NO2"]*MW["NO2"]).sum() * HOURS / 1e6 * 12 / 1e3
    CO_gg  = out["CO"].sum() * MW["CO"] * HOURS / 1e6 * 12 / 1e3
    SO2_gg = out["SO2"].sum() * MW["SO2"] * HOURS / 1e6 * 12 / 1e3
    NH3_gg = out["NH3"].sum() * MW["NH3"] * HOURS / 1e6 * 12 / 1e3
    voc_g  = sum(out[sp].sum() * VOC_MW[sp] for sp in VOC_MW)          # g/jam
    VOC_gg = voc_g * HOURS / 1e6 * 12 / 1e3
    pm25_gg = (out["PEC"] + out["POA"] + out["FPRM"]).sum() * HOURS / 1e6 * 12 / 1e3
    print(f"\n  [{g}] -> {path}")
    print(f"    Total domain (Gg/tahun, proyeksi kasar dari Nov):")
    print(f"      NOx(asNO2) {NOx_gg:8.1f} | CO {CO_gg:8.1f} | SO2 {SO2_gg:7.1f}"
          f" | NH3 {NH3_gg:6.1f} | NMVOC {VOC_gg:7.1f} | PM2.5(prim) {pm25_gg:6.1f}")
    print(f"    NO mol/jam max {out['NO'].max():.4g} | PEC g/jam max {out['PEC'].max():.4g}"
          f" | POA g/jam max {out['POA'].max():.4g}")

print("\nSELESAI. Cek: ncdump -h run/emiss/emiss.d01.nc | head")
print("(Profil temporal masih DATAR/24 jam identik; profil diurnal per-sektor = penyempurnaan berikutnya.)")
EDGARPY_EOF
  if [ ! -f "$CAMXROOT/case.conf" ]; then
  cat > "$CAMXROOT/case.conf" << 'CASECONF_EOF'
# =============================================================================
#  case.conf  --  Konfigurasi SATU kasus simulasi CAMx (di-source oleh run_camx.sh)
# -----------------------------------------------------------------------------
#  Alur pakai:
#    1. Buat WRF (edit namelist.wps + namelist.input -> jalankan WPS/real/wrf).
#    2. Siapkan DATA: wrfout, WACCM subset, EDGAR (sudah ada); OMI otomatis.
#    3. Edit berkas INI agar cocok domain & tanggal WRF Anda.
#    4. Jalankan:  bash run_camx.sh case.conf            (atau --setup-only)
#
#  Aturan tulis: TIDAK ada spasi mengelilingi '='. String berspasi -> pakai kutip.
#  CAMX_ROOT ditentukan OTOMATIS oleh run_camx.sh dari lokasi dirinya (portabel).
#  KAITAN NAMELIST diberi tanda  <== namelist:...  -> WAJIB sama dg WRF Anda.
#  run_camx.sh MEMVERIFIKASI keselarasan grid & nest sebelum menjalankan CAMx.
# =============================================================================

CASE=jakarta.nov2025            # nama pendek kasus (dipakai di nama berkas keluaran)

# ============================================================================
#  [A] PERIODE   (hari pertama = HARI MET PERTAMA; WACCM ProcessDate ikut ini)
# ============================================================================
START_YYYYMMDD=20251124         # <== namelist.input start_year/month/day (00Z)
END_YYYYMMDD=20251127           # <== namelist.input end_*  (hari berakhir)
END_HH=00                       # jam berakhir (biasanya 00)
TIME_ZONE=0                     # WRF SELALU UTC -> WAJIB 0 (JANGAN 7)

# ============================================================================
#  [B] DOMAIN / GRID
# ============================================================================
N_DOMAINS=2                     # <== max_dom (namelist.wps & namelist.input); 1 atau 2
NEST_RATIO=3                    # <== parent_grid_ratio(2) (WAJIB 3 atau 5 utk CAMx)

# Proyeksi peta: LAMBERT atau MERCATOR (samakan dg :MAP_PROJ wrfout: 1->LAMBERT, 3->MERCATOR).
MAP_PROJ=LAMBERT
# Parameter proyeksi dari ATRIBUT wrfout (PENTING: STAND_LON, BUKAN CEN_LON):
PROJ_LON0=106.845               # <== :STAND_LON
PROJ_LAT0=-6.230                # <== :MOAD_CEN_LAT
PROJ_TLAT1=-6.998               # <== :TRUELAT1
PROJ_TLAT2=-6.998               # <== :TRUELAT2

# ---- d01 (induk) ----
D01_WRFOUT=$CAMX_ROOT/met/wrfout_d01_jakarta   # <== hasil WRF domain 1
D01_DX=9.                       # km  <== namelist.wps dx(1)/1000
D01_MARGIN=2                    # sel yang disisip dari tepi WRF (biasanya 2)
# SW/NX/NY d01 = AUTO (run_camx.sh menurunkan dari ORIGIN cetakan WRFCAMx sendiri
# -> offset integer EKSAK, lolos toleransi 0.01 sel). Ganti ke angka utk override.
D01_SW_X=AUTO

# ---- d02 (nest) ---- (diabaikan bila N_DOMAINS=1)
D02_WRFOUT=$CAMX_ROOT/met/wrfout_d02_jakarta   # <== hasil WRF domain 2
D02_DX=3.                       # km = D01_DX / NEST_RATIO
D02_MARGIN=3                    # KELIPATAN NEST_RATIO -> otomatis selaras ke d01
# SW/NX/NY d02 = AUTO (di-snap ke grid d01: SW_d02 = SW_d01 + K*dx01).
D02_SW_X=AUTO

# ---- vertikal & met ----
NLAYERS=16                      # jumlah lapisan CAMx (<= bottom_top WRF)
LAYER_MAP=1,2,3,4,5,6,7,8,9,10,12,14,16,20,24,28   # kolaps lapisan WRF->CAMx (jml = NLAYERS)
KV_METHOD=YSU                   # <== bl_pbl_physics: 1=YSU 2=MYJ 5=MYNN2 ...
# Frekuensi output wrfout PER DOMAIN (menit) = jarak antar-Times di tiap wrfout.
# <== namelist.input history_interval(1)/(2). Utk nest, CAMx Met_Input_Frequency
# memakai D01_FREQ (master); IDEALNYA D01_FREQ = D02_FREQ agar met nest konsisten.
D01_FREQ=60
D02_FREQ=60

# ============================================================================
#  [C] DATA INPUT -- YANG HARUS ANDA SIAPKAN SENDIRI
# ============================================================================
OMI_DIR=$HOME/DATA/OMI          # kolom ozon; otomatis diunduh (fallback: manual)
OMI_AUTO_DOWNLOAD=yes
# WACCM subset MANUAL dari acom.ucar.edu/waccm/download.shtml (kotak lat/lon menutup
# d01 + rentang [A]+1). WAJIB memuat P0,hyam,hybm,PS + spesies (cek otomatis).
WACCM_FILE=$HOME/DATA/WACCM/GANTI_nama_file_waccm.nc
# EDGAR (global, dipakai ulang semua kasus). Path BERSPASI -> WAJIB pakai kutip.
EDGAR_DIR=$HOME/DATA/edgar_2022
EDGAR_YEAR=2022                 # v8.1 AP <= 2022 (proxy tahun mana pun)
EDGAR_MONTH=11                  # bulan episode (Nov=11)

# ============================================================================
#  [D] KIMIA & KELUARAN  -- default aman, jarang diubah
# ============================================================================
MECH=CB6r4_CF3_COMPLX
CHEMPARAM=$CAMX_ROOT/src/v7.32.specific.inputs/inputs/CAMx7.32.chemparam.CB6r4_CF3_COMPLX
TUV_MECH=CB6r4
TUV_RXN_N=23
TUV_RXN="94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 114, 115, 116, 111, 112, 113"
OM_OC=1.4                       # rasio OM/OC utk OC->POA
NOX_NO_FRAC=0.9                 # split molar NOx -> NO(0.9)/NO2(0.1)
# Nama output: HOA (BUKAN POA); iodine CB6r4 otomatis BYPASS.
OUTPUT_SPECIES="NO NO2 O3 CO SO2 HNO3 NH3 PNO3 PSO4 PNH4 PEC HOA FPRM CPRM"
CASECONF_EOF
    echo "  case.conf template ditulis (edit untuk kasus Anda)."
  else
    echo "  case.conf sudah ada -- TIDAK ditimpa (edit Anda aman)."
  fi
  # Template namelist WRF "CAMx-safe" (Tahap C) -- salin dari kit bila tersedia
  if [ -d "$KIT_DIR/namelist_templates" ]; then
    cp -r "$KIT_DIR/namelist_templates" "$CAMXROOT/" 2>/dev/null \
      && echo "  Template namelist WRF CAMx-safe -> $CAMXROOT/namelist_templates/"
  fi
  echo "  Lingkungan run siap: run_camx.sh + case.conf + edgar_to_camx.py"
fi
##############################################################################
#   Pasca-instal (-all): samakan dg box acuan -> WRF-Chem + tools + data      #
#   statis + config + WRFDA Senyar + CAMx Modul Bersih  (pasca_install.sh)    #
##############################################################################
if [ "$run_pasca" = "yes" ]; then
  if [ -f "$KIT_DIR/pasca_install.sh" ]; then bash "$KIT_DIR/pasca_install.sh"
  else echo "!! $KIT_DIR/pasca_install.sh tidak ada -> tahap pasca-instal dilewati"; fi
fi
##############################################################################
#   Selesai                                                                  #
##############################################################################
echo "================================================================"
echo "Instalasi selesai:$([ "$build_wrf" = "yes" ] && echo " WRF${WRFversion}-${type}")$([ "$build_wrfda" = "yes" ] && echo " + WRFDA")$([ "$build_hydro" = "yes" ] && echo " + WRF-Hydro coupled")$([ "$build_hydro_offline" = "yes" ] && echo " + WRF-Hydro offline")$([ "$build_camx" = "yes" ] && echo " + CAMx v7.32")"
echo "Ringkasan perbaikan yang sudah diterapkan otomatis:"
[ "$build_wrf" = "yes" ] && echo "  [FIX-1] Jasper CFLAGS gcc14  -> ungrib.exe terbangun"
[ "$build_wrf" = "yes" ] && echo "  [FIX-2] WPS hapus -O         -> metgrid menulis met_em berisi data"
[ "$build_wrfda" = "yes" ] && echo "  [FIX-3] WRFDA -lnetcdff      -> da_update_bc.exe & utilitas terbangun"
[ "$build_wrfda" = "yes" ] && echo "  da_wrfvar.exe & da_update_bc.exe sudah ter-link di WRFDA-${WRFversion}/var/run/"
[ "$build_camx" = "yes" ] && echo "  [CAMX-FIX-1..15] CAMx inti + WRFCAMx + O3MAP + TUV + MOZART2CAMx (Lambert/Mercator)"
[ "$build_camx" = "yes" ] && [ -d "$CAMXROOT/namelist_templates" ] && echo "  Template namelist CAMx-safe (Tahap C): $CAMXROOT/namelist_templates/"
echo "Lokasi: ~/Build_WRF/"
echo "================================================================"
exec bash
exit
