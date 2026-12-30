#!/usr/bin/env bash
# =====================================================================
# salin_kondisi_vm.sh — perbarui folder kondisi_vm/ di kit dari hasil audit_server.sh:
#   cermin APA ADANYA konfigurasi yang terpasang di server (namelist di tiap folder run, WPS, WRFDA, CAMx,
#   alat Chem, Hydro coupled + offline, skrip ~/DATA, .bashrc), path relatif $HOME server dipertahankan.
#   Kode sumber WRF yang ikut berubah saat build (inc/, chem/, main/ ...) TIDAK disalin.
# Pakai (di laptop, dari folder mana pun):
#   bash WRF-ALL/tools/salin_kondisi_vm.sh /mnt/c/Virtual_Machine/audit_wrf-ras_YYYYMMDD_HHMM.tar.gz
# Isi lama kondisi_vm/ diganti seluruhnya (folder ini memang potret, bukan tempat menyunting).
# =====================================================================
set -euo pipefail
TAR=${1:?pakai: bash salin_kondisi_vm.sh audit_<host>_<tgl>.tar.gz}
KIT=$(cd "$(dirname "$0")/../.." && pwd)
OUT="$KIT/kondisi_vm"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
tar -xzf "$TAR" -C "$TMP"
SRC=$(echo "$TMP"/audit_*); F="$SRC/files"
[ -d "$F" ] && [ -f "$SRC/LAPORAN.txt" ] || { echo "!! $TAR bukan hasil audit_server.sh"; exit 1; }

rm -rf "$OUT"; mkdir -p "$OUT"
cd "$F"
# find -path: '*' juga melewati '/', jadi */run/* = semua folder run (WRF, WRFDA var/run, offline run)
find . -type f \( -path './.bashrc' -o -path './.profile' \
  -o -path './Build_WRF/*/run/*' -o -path './Build_WRF/WPS-4.6.0/namelist.wps*' \
  -o -path './Build_WRF/WRFDA-4.6.1/var/obsproc/*' -o -path './Build_WRF/ARWpost/*' -o -path './Build_WRF/genbe/*' \
  -o -path './Build_WRF/WRF-CAMx/*' -o -path './Build_WRF/WRF-Chem-Tools/*' -o -path './Build_WRF/Variasi_Namelist/*' \
  -o -path './Build_WRF/WRF-Hydro-GIS/jakarta/*' -o -path './Build_WRF/WRF-4.6.1-Hydro/hydro/*' \
  -o -path './Build_WRF/WRF-Hydro-5.3.0-offline/trunk/NDHMS/macros' \
  -o -path './Build_WRF/WRF-Hydro-5.3.0-offline/trunk/NDHMS/Makefile*' \
  -o -path './Build_WRF/WRF-Hydro-5.3.0-offline/trunk/NDHMS/Land_models/NoahMP/user_build_options' \
  -o -path './CAMx/*' -o -path './DATA/*' \) -print0 | sort -z | xargs -0 -r cp --parents -t "$OUT"
cp "$SRC/LAPORAN.txt" "$OUT/LAPORAN_AUDIT.txt"

N=$(find "$OUT" -type f | wc -l)
{
  echo "# kondisi_vm — potret konfigurasi server"
  echo
  echo "Sumber: \`$(basename "$TAR")\` (dibuat \`audit_server.sh\` di server; jam di nama file = jam server)."
  echo "Disalin: $(date '+%Y-%m-%d %H:%M %Z') oleh \`WRF-ALL/tools/salin_kondisi_vm.sh\`, $N file."
  echo
  echo "- Path di sini = path relatif \`\$HOME\` server, mis. \`Build_WRF/WRF-Hydro-5.3.0-offline/run/namelist.hrldas\`"
  echo "  = \`~/Build_WRF/WRF-Hydro-5.3.0-offline/run/namelist.hrldas\` di server."
  echo "- Isi APA ADANYA, termasuk cadangan (\`.lama\`, \`.bawaan\`), KECUALI baris yang mengandung TOKEN, SECRET,"
  echo "  PASSW, API_KEY, ghp_, github_pat_ dibuang oleh audit (mis. baris contoh \`.netrc\` di \`DATA/imerg/unduh_imerg.py\`)."
  echo "- Versi lengkap & terdokumentasi skrip/namelist ada di folder kit (\`WRF-ALL/\`, \`Variasi_Namelist/\`)."
  echo "- Memulihkan satu file ke server: \`scp kondisi_vm/<path> user@IP:~/<path>\`."
  echo "- \`LAPORAN_AUDIT.txt\` = versi compiler/MPI/netCDF, paket apt, struktur folder, executable, isi DATA."
  echo "- Jangan disunting di sini; jalankan audit ulang lalu skrip ini lagi."
} > "$OUT/README.md"
echo "kondisi_vm/ diperbarui: $N file dari $(basename "$TAR")"
