#!/usr/bin/env bash
# =====================================================================
# audit_server.sh — potret kondisi server WRF (BACA-SAJA) untuk disalin ke repo.
#   Hasil: ~/audit_<host>_<tgl>.tar.gz  (LAPORAN.txt + salinan semua file config/teks yang relevan)
#   Tidak mengubah apa pun di luar folder audit. Tidak menyalin ~/.ssh, token gh, .netrc, .cdsapirc.
# Pakai: bash audit_server.sh          (folder keluaran bisa diganti: AUDIT_DIR=/tmp bash audit_server.sh)
# =====================================================================
set -u
TS=$(date +%Y%m%d_%H%M)
BASE="${AUDIT_DIR:-$HOME}"
OUT="$BASE/audit_$(hostname)_$TS"
mkdir -p "$OUT/files"
B=$HOME/Build_WRF; D=$HOME/DATA; K=$HOME/BuildWRF; C=$HOME/CAMx
T=$B/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main
R="$OUT/LAPORAN.txt"
RAHASIA='(TOKEN|SECRET|PASSW|API_?KEY|ghp_|github_pat_)'

sec() { printf '\n===== %s =====\n' "$*" >> "$R"; }
run() { printf '$ %s\n' "$*" >> "$R"; bash -c "$*" >> "$R" 2>&1; }
ambil() {   # salin file teks kecil (<2 MB) ke files/ dengan path relatif $HOME; abaikan rahasia
  local f
  for f in "$@"; do
    [ -f "$f" ] || continue
    case "$f" in */.ssh/*|*/.config/gh/*|*/.netrc|*/.cdsapirc|*/.git-credentials) continue;; esac
    [ "$(stat -c %s "$f")" -lt 2000000 ] || continue
    grep -Iq . "$f" 2>/dev/null || continue                      # hanya file teks
    mkdir -p "$OUT/files/$(dirname "${f#$HOME/}")"
    grep -Ev "$RAHASIA" "$f" > "$OUT/files/${f#$HOME/}" 2>/dev/null
  done
}

echo "Audit server -> $OUT"
sec SISTEM
run 'date; hostname; uname -a; grep PRETTY_NAME /etc/os-release'
run 'nproc; free -h; ulimit -s; df -h ~'
run 'gfortran --version | head -1; gcc --version | head -1; mpirun --version | head -1; nc-config --version; nf-config --version'
run 'for x in aria2c ncks ncdump gh tmux wget curl python3 pdftotext; do printf "%-10s %s\n" $x "$(command -v $x || echo -)"; done'
run 'python3 -c "import numpy, netCDF4; print(\"numpy\", numpy.__version__, \"netCDF4\", netCDF4.__version__)"'

sec PAKET_APT_MANUAL
run 'apt-mark showmanual | sort | tr "\n" " "; echo'

sec BASHRC_TAMBAHAN
run "grep -nE 'export|ulimit|alias|source|PATH' ~/.bashrc | grep -Ev '$RAHASIA'"
run 'crontab -l 2>&1 | head -20'

sec STRUKTUR_FOLDER
for top in "$B" "$K" "$D" "$C"; do
  [ -d "$top" ] || { echo "(tidak ada) $top" >> "$R"; continue; }
  run "cd '$top' && du -sh --apparent-size * 2>/dev/null | sort -k2"
  run "find '$top' -maxdepth 2 -type d -not -path '*/.git*' | sort | head -200"
done

sec EXECUTABLE
run "find '$B' '$C' -maxdepth 6 -type f -executable \\( -name '*.exe' -o -name anthro_emis -o -name megan_bio_emiss -o -name fire_emis -o -name mozbc -o -name exo_coldens -o -name wesely -o -name 'CAMx*' \\) -printf '%TY-%Tm-%Td %TH:%TM  %10s  %p\n' 2>/dev/null | sort -k3"

sec LINK_PENTING
run "ls -l '$B/WRFDA-4.6.1/var/run/be.dat' '$B/WRFDA-4.6.1/var/run/LANDUSE.TBL' '$B/WRFDA-4.6.1/var/run/da_wrfvar.exe' 2>&1"
run "ls -l '$B/WPS-4.6.0/Vtable' '$B/WPS-4.6.0/geogrid/GEOGRID.TBL' '$B/WPS-4.6.0/metgrid/METGRID.TBL' 2>&1"
for d in "$B/WRF-4.6.1-CHEM/run" "$B/WRF-4.6.1-ARW/run" "$B/WRF-4.6.1-Hydro/run" "$B/WRF-Hydro-5.3.0-offline/run" "$B/WRFDA-4.6.1/var/run" "$B/WRFDA-4.6.1/var/obsproc"; do
  [ -d "$d" ] || continue
  run "cd '$d' && find . -maxdepth 1 -type l -printf '%f -> %l\n' | grep -Ev '\\.TBL|_DATA|\\.formatted|\\.dat\$' | sort"
done

sec PATCH_DAN_SETELAN_KHUSUS
run "grep -n 'max_files *=' '$T/fire_emiss/src/fire_emis.f90' '$T/fire_emiss/src/fire_emis.base.f90'"
run "grep -n 'PATCH-BuildWRF' '$B/WRF-4.6.1-CHEM/chem/module_input_chem_data.F'"
run "ls -l --time-style=+%F_%R '$B/WRF-4.6.1-CHEM/chem/module_input_chem_data.o' '$B/WRF-4.6.1-CHEM/main/wrf.exe' '$B/WRF-4.6.1-CHEM/main/real.exe'"
run "cd '$B/WRF-4.6.1-CHEM/run' && ls -l namelist.input* 2>&1"

sec ISI_DATA
if [ -d "$D" ]; then
  for d in $(cd "$D" && find . -maxdepth 2 -type d | sort); do
    run "cd '$D/$d' && echo \"[\$(find . -maxdepth 1 -type f | wc -l) file, \$(du -sh --apparent-size . | cut -f1)] $d\"; ls | head -12"
  done
fi
run "ls -lh '$D'/WACCM/waccm_*.nc '$D'/finn/*_from_img.nc 2>&1"

sec RUN_TERAKHIR
run "cd '$B/WRF-4.6.1-CHEM/run' && ls -lh wrfout_d0* wrfinput_d0* wrfbdy_d01 2>&1 | head; tail -3 rsl.out.0000 2>&1; pgrep -c wrf.exe"

# ---- salin config & teks ------------------------------------------------------
ambil ~/.bashrc ~/.profile ~/.wslconfig
ambil "$B"/WPS-4.6.0/namelist.wps*
for d in "$B/WRF-4.6.1-CHEM/run" "$B/WRF-4.6.1-ARW/run" "$B/WRF-4.6.1-Hydro/run" "$B/WRF-Hydro-5.3.0-offline/run" "$B/WRFDA-4.6.1/var/run" "$B/WRFDA-4.6.1/var/obsproc" "$B/ARWpost" "$B/genbe"; do
  # Hydro: hydro.namelist, HYDRO.TBL, dan pembungkus wrf.exe / wrf_hydro.exe (skrip teks; biner otomatis dilewati ambil)
  [ -d "$d" ] && ambil $(find "$d/" -maxdepth 1 -type f \( -name '*namelist*' -o -name 'parame.in' -o -name '*.py' -o -name '*.sh' -o -name '*.snippet' -o -name 'HYDRO.TBL' -o -name 'LANGKAH_RUN.txt' -o -name 'wrf.exe' -o -name 'wrf_hydro.exe' \) 2>/dev/null)
done
[ -d "$B/WRF-CAMx" ] && ambil $(find "$B/WRF-CAMx" -maxdepth 2 -type f -size -2048k \( -name '*.conf' -o -name '*.sh' -o -name '*.py' -o -name '*.job' -o -name '*.inp' \) -not -path '*/src/*' 2>/dev/null)
[ -d "$T" ] && ambil $(find "$T" -maxdepth 3 -type f \( -name '*.inp' -o -name '*.sh' \) 2>/dev/null)
[ -d "$C" ] && ambil $(find "$C" -maxdepth 4 -type f -size -2048k \( -name '*.conf' -o -name '*.sh' -o -name '*.py' -o -name '*.in' -o -name '*.inp' -o -name 'namelist*' -o -name '*.txt' -o -name '*.md' -o -name 'job*' \) -not -path '*/src/*' 2>/dev/null)
[ -d "$D" ] && ambil $(find "$D" -maxdepth 3 -type f -size -2048k \( -name '*.sh' -o -name '*.py' -o -name 'README*' -o -name '*.txt' -o -name '*.inp' \) 2>/dev/null)

# file teks yang DIUBAH/DITAMBAH setelah build awal (acuan: wrf.exe ARW) -> tangkap yang lupa diceritakan
REF="$B/WRF-4.6.1-ARW/main/wrf.exe"
sec FILE_TEKS_BERUBAH_SETELAH_BUILD
if [ -e "$REF" ]; then
  echo "acuan: $(ls -l --time-style=+%F_%R "$REF")" >> "$R"
  find "$B" "$C" "$D" "$K" -type f -newer "$REF" -size -1024k -not -empty \
       -not -regex '.*\(LDASIN\|LDASOUT\|CHRTOUT\|CHANOBS\|RTOUT\|GWOUT\|LAKEOUT\|HYDRO_RST\|/RESTART\.\|diag_hydro\|/FORCING/\|/hasil_\|wrfout\|wrfrst\|met_em\|geo_em\|rsl\.\|FILE:\|PFILE\|GRIBFILE\|wrfchemi\|wrffirechemi\|wrfbiochemi\|exo_coldens\|wrf_season\|wrfinput\|wrfbdy\|wrfvar_output\|ob\.ascii\|obs_gts\|namelist.input.backup\).*' \
       -not -regex '.*\.\(o\|mod\|a\|exe\|nc\|grib2\|tgz\|gz\|zip\|tar\|log\|out\|txt\.gz\)$' \
       -not -path '*/.git/*' -printf '%TY-%Tm-%Td %TH:%TM  %8s  %p\n' 2>/dev/null | sort > "$OUT/file_berubah.txt"
  echo "$(wc -l < "$OUT/file_berubah.txt") file -> file_berubah.txt (teks di antaranya ikut disalin)" >> "$R"
  ambil $(awk '{print $4}' "$OUT/file_berubah.txt" | tail -2000)   # daftar urut tanggal: ambil 2000 TERBARU
else
  echo "(acuan $REF tidak ada)" >> "$R"
fi

# sidik jari kit di server, untuk dibandingkan dengan kit di laptop
sec SIDIK_JARI_KIT_SERVER
: > "$OUT/kit_sha1.txt"
[ -d "$K" ] && (cd "$K" && find . -type f -size -50M -not -path '*/.git/*' -print0 | sort -z | xargs -0 sha1sum) > "$OUT/kit_sha1.txt" 2>/dev/null
echo "$(wc -l < "$OUT/kit_sha1.txt" 2>/dev/null || echo 0) file -> kit_sha1.txt" >> "$R"

tar czf "$OUT.tar.gz" -C "$BASE" "$(basename "$OUT")" && rm -rf "$OUT"
echo "SELESAI: $OUT.tar.gz ($(du -h "$OUT.tar.gz" | cut -f1))"
echo "Bawa ke laptop (jalankan di terminal Debian LAPTOP):"
echo "  scp -i ~/.ssh/gcp_wrf $(whoami)@<IP>:$OUT.tar.gz /mnt/c/Virtual_Machine/"
