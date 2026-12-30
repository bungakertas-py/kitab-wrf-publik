#!/usr/bin/env bash
# =====================================================================
# download_megan_data.sh — unduh + extract data input MEGAN (WRF-Chem)
#   URL : https://www.acom.ucar.edu/wrf-chem/megan.data.tar.gz  (~3.0 GB)
#         TANPA registrasi (HTTP 200 langsung). Extract jadi ~25 GB.
#   Isi : 19 file (17x *_30sec.nc EF/LAI/PFT 30 arc-detik + DSW.nc + TAS.nc)
#         -> TARBOMB (file langsung, tanpa subfolder).
#   Hasil: $DEST (= megan_dir di bioemis.inp).
#
# Jalankan (di Debian):
#   bash ~/DATA/megan/unduh_megan.sh
#
# ★ RESUME-AWARE: aman diputus di TENGAH extract. Skrip mendeteksi file
#   yang sudah utuh (via manifest ukuran di bawah), MELEWATINYA, hapus
#   file parsial, lalu extract hanya yang kurang (tar --skip-old-files).
#   Jadi mengulang skrip TIDAK menulis ulang belasan GB yang sudah benar.
# =====================================================================
set -u
URL="https://www.acom.ucar.edu/wrf-chem/megan.data.tar.gz"
DEST="${MEGAN_DIR:-$HOME/DATA/megan}"       # = megan_dir di bioemis.inp
TAR="$HOME/DATA/megan.data.tar.gz"          # simpan tarball di ~/DATA
SKIP_DOWNLOAD="${SKIP_DOWNLOAD:-0}"         # =1 utk langsung extract (tarball sudah ada)

# --- MANIFEST: nama<TAB>ukuran-byte ke-19 anggota arsip (dari tar tzvf) ---
#     dipakai utk deteksi file utuh vs parsial vs hilang tanpa perlu
#     men-dekompres arsip lebih dulu (hemat 1 pass gzip).
read -r -d '' MANIFEST <<'EOF'
btr200121_30sec.nc	1452000872
DSW.nc	3113304
hrb200121_30sec.nc	1452000888
isoall200021_30sec.nc	1452000776
laiv200301_30sec.nc	1452000816
laiv200302_30sec.nc	1452000816
laiv200303_30sec.nc	1452000816
laiv200304_30sec.nc	1452000816
laiv200305_30sec.nc	1452000816
laiv200306_30sec.nc	1452000816
laiv200307_30sec.nc	1452000816
laiv200308_30sec.nc	1452000816
laiv200309_30sec.nc	1452000816
laiv200310_30sec.nc	1452000816
laiv200311_30sec.nc	1452000816
laiv200312_30sec.nc	1452000816
ntr200121_30sec.nc	1452000872
shr200121_30sec.nc	1452000856
TAS.nc	3113300
EOF

mkdir -p "$HOME/DATA" "$DEST"

echo "############ DATA MEGAN (unduh + extract, resume-aware) ############"
echo "  URL : $URL"
echo "  tar : $TAR  (~3.0 GB, resumable)"
echo "  dest: $DEST  (~25 GB setelah extract, 19 file)"

# --- cek ruang disk (butuh >35 GB bebas utk skenario extract penuh) ---
FREEG=$(df -BG --output=avail "$HOME/DATA" 2>/dev/null | tail -1 | tr -dc "0-9")
# Di WSL df Linux = kapasitas virtual VHDX; ruang nyata = drive C: tempat VHDX disimpan.
if mountpoint -q /mnt/c 2>/dev/null; then
  CG=$(df -BG --output=avail /mnt/c | tail -1 | tr -dc "0-9"); [ "$CG" -lt "${FREEG:-0}" ] && FREEG=$CG
fi
echo ">> ruang bebas: ${FREEG:-?} GB"
if [ -n "${FREEG:-}" ] && [ "$FREEG" -lt 20 ]; then
  echo "!! PERINGATAN: <20 GB bebas; extract sisa mungkin gagal."
fi

# --- 1. unduh (resumable) ; lewati bila tarball sudah lengkap ---
if [ "$SKIP_DOWNLOAD" != "1" ]; then
  if [ -f "$TAR" ] && gzip -t "$TAR" 2>/dev/null; then
    echo ">> tarball sudah ada & lolos gzip -t -> lewati unduh."
  else
    echo ">> wget -c ... (Ctrl-C aman; ulangi skrip untuk lanjut)"
    wget -c -O "$TAR" "$URL" || { echo "FATAL: unduh gagal (ulangi skrip utk lanjut)"; exit 1; }
  fi
fi

# --- 2. verifikasi integritas tarball ---
echo ">> verifikasi gzip -t ..."
if ! gzip -t "$TAR" 2>/dev/null; then
  echo "FATAL: tarball korup/belum lengkap. Ulangi skrip (wget -c melanjutkan)."; exit 1
fi
SZ=$(stat -c%s "$TAR" 2>/dev/null)
echo ">> ukuran tar: $SZ B (harus ~3196010851)"

# --- 3. RESUME: cek tiap file thd manifest; buang yg parsial, hitung yg kurang ---
echo ">> memeriksa file yang sudah ter-extract (utuh / parsial / hilang) ..."
NEED=0; OK=0; BAD=0
while IFS=$'\t' read -r fname fsize; do
  [ -z "$fname" ] && continue
  f="$DEST/$fname"
  if [ -f "$f" ]; then
    cur=$(stat -c%s "$f" 2>/dev/null)
    if [ "$cur" = "$fsize" ]; then
      OK=$((OK+1))                       # utuh -> --skip-old-files akan lewati
    else
      echo "   parsial/rusak: $fname ($cur != $fsize B) -> hapus"
      rm -f "$f"; BAD=$((BAD+1)); NEED=$((NEED+1))
    fi
  else
    NEED=$((NEED+1))                      # hilang -> perlu di-extract
  fi
done <<< "$MANIFEST"
echo ">> utuh=$OK  parsial-dihapus=$BAD  perlu-extract=$NEED  (total 19)"

if [ "$NEED" -eq 0 ]; then
  echo ">> semua 19 file sudah utuh -> tidak perlu extract."
else
  # --skip-old-files: file utuh yg masih ada DILEWATI (tak ditulis ulang);
  # file yg hilang / baru dihapus akan ditulis. Tetap 1 pass dekompres gzip.
  echo ">> extract HANYA yang kurang ($NEED file) via --skip-old-files ..."
  tar xzf "$TAR" --skip-old-files -C "$DEST" \
    || { echo "FATAL: extract gagal (cek ruang disk)"; exit 1; }
fi

# --- 4. verifikasi hasil akhir thd manifest ---
echo
echo "=================== HASIL ==================="
FAIL=0; GOOD=0
while IFS=$'\t' read -r fname fsize; do
  [ -z "$fname" ] && continue
  cur=$(stat -c%s "$DEST/$fname" 2>/dev/null || echo 0)
  if [ "$cur" = "$fsize" ]; then GOOD=$((GOOD+1)); else
    echo "   GAGAL: $fname (ukuran $cur != $fsize)"; FAIL=$((FAIL+1)); fi
done <<< "$MANIFEST"
echo ">> file utuh: $GOOD / 19   (gagal: $FAIL)"
du -sh "$DEST" 2>/dev/null
echo
if [ "$FAIL" -eq 0 ]; then
  echo ">> SUKSES. Set di bioemis.inp:  megan_dir = '$DEST'"
  echo ">> (opsional hemat 3 GB:  rm -f $TAR )"
else
  echo ">> BELUM LENGKAP: $FAIL file gagal. Ulangi skrip (akan lanjut yg kurang)."
  exit 1
fi
echo "============================================="
