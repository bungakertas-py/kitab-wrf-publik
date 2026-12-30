#!/usr/bin/env bash
# =====================================================================
# terbitkan_kitab_wrf.sh — salin kit (commit HEAD repo pribadi BuildWRF) ke repo salinan untuk dibagikan:
#   VARIAN=publik (bawaan) -> bungakertas-py/kitab-wrf-publik (PUBLIK) + Releases kitab-wrf.tar.gz
#                             (unduh tanpa git/login: .../releases/latest/download/kitab-wrf.tar.gz)
#   VARIAN=privat          -> bungakertas-py/kitab-wrf (private, untuk teman yang diundang)
#   Dibuang di keduanya: .claude/, Jualan/, semua pdf/tex/docx + sisa LaTeX + gambar modul, GIF hasil CAMx,
#     tarball CAMx (WRF-ALL/camx_tarballs, WRF-CAMx/*.tgz), CAMx User's Guide. EDGAR (Releases repo pribadi) tak ikut.
#   Tambahan publik: vegetasi FINN (formulir ACOM) dan batas provinsi DUKCAPIL. README disesuaikan per varian.
# Pakai (laptop, dari folder mana pun):
#   bash WRF-ALL/tools/terbitkan_kitab_wrf.sh                   -> siapkan & periksa salinan (belum dikirim)
#   KIRIM=1 bash WRF-ALL/tools/terbitkan_kitab_wrf.sh           -> + buat repo (sekali) + commit + push (+ rilis publik)
#   VARIAN=privat KIRIM=1 bash WRF-ALL/tools/terbitkan_kitab_wrf.sh
# =====================================================================
set -euo pipefail
SRC=$(cd "$(dirname "$0")/../.." && pwd)
VARIAN=${VARIAN:-publik}
case "$VARIAN" in
  publik) NAMA=kitab-wrf-publik; VIS=--public ;;
  privat) NAMA=kitab-wrf;        VIS=--private ;;
  *) echo "!! VARIAN harus publik atau privat"; exit 1 ;;
esac
REPO=bungakertas-py/$NAMA
DST=${DST:-$(dirname "$SRC")/$NAMA}
GH=${GH:-"/mnt/c/Program Files/GitHub CLI/gh.exe"}
[ -z "$(git -C "$SRC" status --porcelain --untracked-files=no)" ] || { echo "!! repo pribadi ada perubahan belum di-commit"; exit 1; }
HEADC=$(git -C "$SRC" rev-parse --short HEAD)

if [ ! -d "$DST/.git" ]; then
  git init -q -b main "$DST"
  git -C "$DST" remote add origin "https://github.com/$REPO.git"
  for k in user.name user.email credential.https://github.com.helper core.autocrlf core.filemode; do   # sama dgn repo pribadi
    v=$(git -C "$SRC" config --local --get "$k" || true); [ -n "$v" ] && git -C "$DST" config "$k" "$v"
  done
fi
KECUALI=(':(exclude).claude' ':(exclude)Jualan' ':(exclude)ss.png'
  ':(exclude)WRF-ALL/camx_tarballs' ':(exclude,glob)WRF-CAMx/*.tgz' ':(exclude)WRF-CAMx/UsersGuide_v7.30.txt'
  ':(exclude,glob)**/*.pdf' ':(exclude,glob)**/*.tex' ':(exclude,glob)**/*.docx' ':(exclude,glob)**/*.bib'
  ':(exclude,glob)**/*.bbl' ':(exclude,glob)**/*.bcf' ':(exclude,glob)**/*.blg' ':(exclude,glob)**/*.run.xml'
  ':(exclude,glob)**/*.listing' ':(exclude)WRF-CAMx/fig' ':(exclude)WRF-CAMx/Modul Bersih/figs' ':(exclude)WRF-CAMx/Post'
  ':(exclude)WRFDA/_docx_extract' ':(exclude,glob)WRFDA/*.jpeg' ':(exclude,glob)WRFDA/wget-log*')
[ "$VARIAN" = publik ] && KECUALI+=(':(exclude,glob)WRF-ALL/data/finn_veg/*.tgz'
  ':(exclude)WRFDA/BATAS PROVINSI DESEMBER 2019 DUKCAPIL' ':(exclude)WRFDA/BATAS PROVINSI DESEMBER 2019 DUKCAPIL.zip')
(cd "$DST" && git ls-files -z | xargs -0 -r rm -f)          # isi lama diganti total (file yang dihapus ikut hilang)
git -C "$SRC" archive HEAD -- . "${KECUALI[@]}" | tar -x -C "$DST"
find "$DST" -mindepth 1 -type d -empty -not -path "$DST/.git*" -delete

mkdir -p "$DST/WRF-ALL/camx_tarballs"
cat > "$DST/WRF-ALL/camx_tarballs/BACA.txt" <<'EOF'
Tarball CAMx TIDAK disertakan (perangkat lunak berlisensi, registrasi per pengguna di https://www.camx.com).
Daftar sendiri, unduh 6 file berikut, taruh di folder ini, lalu: bash ~/BuildWRF/WRF-ALL/BuildWRF4.6.1Gacor.bash -camx
  CAMx_v7.32.src.250801.tgz   v7.32.specific.inputs.250801.tgz   wrfcamx_v5.2.10Jan22.tgz
  o3map.31may20.tgz           tuv4.8.camx7.30.24jun24.tgz        mozart2camx.26mar24.tgz
Tanpa file ini, -all tetap jalan: tahap CAMx dilewati dengan peringatan.
EOF

HEADC="$HEADC" VARIAN="$VARIAN" REPO="$REPO" python3 - "$DST/README.md" <<'EOF'
import os, sys
p = sys.argv[1]; s = open(p).read()
V, R, H = os.environ["VARIAN"], os.environ["REPO"], os.environ["HEADC"]
def ganti(a, b):
    global s
    assert s.count(a) == 1, f"README berubah, pola tak ditemukan: {a[:60]!r}"
    s = s.replace(a, b)
tak_ikut = ("perangkat lunak/data berlisensi (CAMx, vegetasi FINN, EDGAR, batas DUKCAPIL)" if V == "publik"
            else "tarball CAMx berlisensi, dan data EDGAR")
ganti("# KITAB WRF — by Farras Ghaly\n", f"# KITAB WRF — by Farras Ghaly\n\n> Salinan {V}, dibuat otomatis dari repo pribadi "
      f"`BuildWRF` (commit `{H}`) oleh `WRF-ALL/tools/terbitkan_kitab_wrf.sh`. Tidak memuat memory Claude, materi "
      f"modul/tutorial, dan {tak_ikut}.\n")
ganti("irm https://raw.githubusercontent.com/bungakertas-py/wrf-bootstrap/main/bootstrap.ps1 | iex\n```\n",
      f"$env:WRF_REPO = \"{R}\"   # repo ini (bawaan bootstrap = repo pribadi)\n"
      "irm https://raw.githubusercontent.com/bungakertas-py/wrf-bootstrap/main/bootstrap.ps1 | iex\n```\n")
if V == "publik":
    ganti("""Sudah punya Debian 13 / VM Linux? Cukup:
```bash
sudo apt-get install -y git gh tmux && gh auth login && gh repo clone bungakertas-py/BuildWRF ~/BuildWRF
tmux new -s build 'bash ~/BuildWRF/WRF-ALL/BuildWRF4.6.1Gacor.bash -all'
```
""", f"""Sudah punya Linux / server (teruji di Debian 13)? Pilih salah satu, keduanya tanpa login:

**Cara 1, git** (update kit cukup `git -C ~/BuildWRF pull`):
```bash
sudo apt-get install -y git tmux && git clone https://github.com/{R}.git ~/BuildWRF
```
**Cara 2, unduh tar.gz** (tanpa git; versi terbaru di [Releases](https://github.com/{R}/releases)):
```bash
sudo apt-get install -y wget tmux && cd ~ && wget https://github.com/{R}/releases/latest/download/kitab-wrf.tar.gz && tar -xzf kitab-wrf.tar.gz
```
Lalu jalankan installer (folder kit = `~/BuildWRF`):
```bash
tmux new -s build 'bash ~/BuildWRF/WRF-ALL/BuildWRF4.6.1Gacor.bash -all'
```
""")
    ganti("| Vegetasi FINN untuk fire_emis (form ACOM) | `WRF-ALL/data/finn_veg/` (4 × < 50 MB) |",
          "| Vegetasi FINN untuk fire_emis (form ACOM) | **tidak disertakan**: minta lewat formulir ACOM (lihat `WRF-ALL/data/finn_veg/README.txt`), taruh 4 file `*_from_img.nc.tgz` di folder itu lalu jalankan ulang `pasca_install.sh` |")
    ganti("Repo **PRIVATE**: berisi perangkat lunak/data berlisensi (CAMx, vegetasi FINN non-komersial).",
          "Repo **publik**: perangkat lunak/data berlisensi (CAMx, vegetasi FINN, EDGAR, batas DUKCAPIL) TIDAK disertakan.")
else:
    ganti("gh repo clone bungakertas-py/BuildWRF ~/BuildWRF", f"gh repo clone {R} ~/BuildWRF")
ganti("| EDGAR v8.1 AP 2022 mentah (71 zip, 3 GB) | GitHub **Releases** `data-edgar-2022` (diunduh & dicek sha256 otomatis) |",
      "| EDGAR v8.1 AP 2022 mentah (71 zip, 3 GB) | **tidak disertakan** (hanya untuk WRF-Chem/CAMx): taruh 71 zip sendiri di `~/DATA/edgar_2022`; tanpa itu tahap EDGAR di `pasca_install.sh` GAGAL, tahap lain lanjut |")
ganti("| Tarball CAMx (registrasi camx.com) | `WRF-ALL/camx_tarballs/` |",
      "| Tarball CAMx (registrasi camx.com) | **tidak disertakan**: daftar sendiri, lihat `WRF-ALL/camx_tarballs/BACA.txt` (tanpa itu tahap CAMx dilewati) |")
for baris in ("├── Jualan/             materi modul\n", "├── .claude/            memory & transkrip Claude Code (konteks kerja)\n"):
    ganti(baris, "")
i = s.find("\n## Memory Claude Code"); assert i > 0, "bagian Memory Claude Code tak ditemukan"
s = s[:i + 1]
open(p, "w").write(s)
EOF

# periksa: tidak ada yang bocor
POLA=(-name '.claude' -o -name 'Jualan' -o -name '*.pdf' -o -name '*.tex' -o -name '*.docx' -o -name '*.bbl' -o -name '*.jpeg'
      -o -name 'UsersGuide*' -o \( -name '*.tgz' -path '*CAMx*' \) -o \( -name '*.tgz' -path '*camx_tarballs*' \))
[ "$VARIAN" = publik ] && POLA+=(-o -name '*.tgz' -o -iname '*DUKCAPIL*')
BOCOR=$(cd "$DST" && find . -path ./.git -prune -o \( "${POLA[@]}" \) -print)
[ -z "$BOCOR" ] || { echo "!! masih ada yang seharusnya dibuang:"; echo "$BOCOR"; exit 1; }
if grep -rIlE "ghp_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{22,}|BEGIN (OPENSSH|RSA) PRIVATE" "$DST" --exclude-dir=.git; then echo "!! pola rahasia"; exit 1; fi
git -C "$DST" add -A
echo "$NAMA ($VARIAN) disiapkan dari $HEADC di $DST: $(git -C "$DST" ls-files | wc -l) file, $(du -sh --exclude=.git "$DST" | cut -f1)"
git -C "$DST" status --short | awk '{print $1}' | sort | uniq -c

if [ "${KIRIM:-0}" = 1 ]; then
  "$GH" repo view "$REPO" >/dev/null 2>&1 || "$GH" repo create "$REPO" "$VIS" \
      --description "KITAB WRF: installer WRF/WPS/WRFDA/WRF-Chem/CAMx/WRF-Hydro (coupled & offline) + skrip + namelist"
  if git -C "$DST" diff --cached --quiet; then echo "tidak ada perubahan untuk dikirim"; exit 0; fi
  git -C "$DST" commit -q -m "Sinkron dari repo pribadi BuildWRF $HEADC"
  git -C "$DST" push -u origin main
  if [ "$VARIAN" = publik ]; then
    # nama aset TETAP kitab-wrf.tar.gz -> .../releases/latest/download/kitab-wrf.tar.gz selalu versi terbaru
    TARF="$DST/.git/kitab-wrf.tar.gz"                        # di dalam .git: tak ikut ter-commit
    git -C "$DST" archive --prefix=BuildWRF/ -o "$TARF" HEAD
    TAG="kit-$(date +%Y%m%d)-$HEADC"
    "$GH" release create "$TAG" "$(wslpath -w "$TARF")" -R "$REPO" --title "KITAB WRF $(date +%Y-%m-%d) ($HEADC)" \
        --notes "Unduh, ekstrak ke home (jadi ~/BuildWRF), jalankan: bash ~/BuildWRF/WRF-ALL/BuildWRF4.6.1Gacor.bash -all"
    rm -f "$TARF"
  fi
fi
