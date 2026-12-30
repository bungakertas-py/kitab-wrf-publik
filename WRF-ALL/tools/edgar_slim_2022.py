#!/usr/bin/env python3
# ============================================================================
#  edgar_slim_2022.py
#  Bikin salinan RAMPING EDGAR v8.1 AP: HANYA member tahun 2022 dari tiap zip.
#
#  Kenapa: tiap zip berisi 23 tahun (2000-2022); CAMx & WRF-Chem cuma butuh
#  2022. Menyalin HANYA member _2022_ (tetap termampat deflate di dalam zip
#  baru) memangkas 65 GB -> ~2.84 GB, TANPA mengekstrak .nc mentah (311 MB/tahun).
#
#  Struktur & nama member DIPERTAHANKAN:
#     <SUBST>/bkl_<SECTOR>_emi_nc.zip  ->  member v8.1_FT2022_AP_<SUBST>_2022_...nc
#  sehingga edgar_to_camx.py (dan konverter WRF-Chem) tetap jalan; cukup arahkan
#  EDGAR_DIR ke folder ramping ini.
#
#  Pakai (di box WSL / Linux):
#     python3 edgar_slim_2022.py [SRC_DIR] [OUT_DIR]
#  Default:
#     SRC_DIR = /mnt/d/DATA EDGAR/v8.1_AP        (sumber 65 GB)
#     OUT_DIR = /mnt/c/BuildWRF/WRF-ALL/data/edgar_2022  (hasil ~2.84 GB, masuk kit)
#  Idempoten/resumable: zip keluaran yang sudah lengkap dilewati.
# ============================================================================
import os, sys, zipfile

SRC = sys.argv[1] if len(sys.argv) > 1 else "/mnt/d/DATA EDGAR/v8.1_AP"
OUT = sys.argv[2] if len(sys.argv) > 2 else "/mnt/c/BuildWRF/WRF-ALL/data/edgar_2022"
YEAR = "_2022_"
CHUNK = 8 * 1024 * 1024

if not os.path.isdir(SRC):
    sys.exit(f"SRC tidak ada: {SRC}")

# Kumpulkan semua zip sumber
zips = []
for root, _dirs, files in os.walk(SRC):
    for fn in files:
        if fn.endswith("emi_nc.zip"):
            zips.append(os.path.join(root, fn))
zips.sort()
if not zips:
    sys.exit(f"Tidak ada '*emi_nc.zip' di {SRC}")

print(f"Sumber : {SRC}")
print(f"Keluaran: {OUT}")
print(f"Zip ditemukan: {len(zips)}\n")

total_out = 0
done = 0
skipped = 0
for i, src_zip in enumerate(zips, 1):
    rel = os.path.relpath(src_zip, SRC)          # mis. NOx/bkl_TRANSPORT_emi_nc.zip
    dst_zip = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(dst_zip), exist_ok=True)

    with zipfile.ZipFile(src_zip) as zin:
        members = [n for n in zin.namelist() if YEAR in n]
        if not members:
            print(f"[{i}/{len(zips)}] LEWAT (tak ada member {YEAR}): {rel}")
            continue
        member = members[0]

        # Sudah ada & berisi member yang benar -> lewati (resumable)
        if os.path.isfile(dst_zip):
            try:
                with zipfile.ZipFile(dst_zip) as zchk:
                    if member in zchk.namelist():
                        total_out += os.path.getsize(dst_zip)
                        skipped += 1
                        print(f"[{i}/{len(zips)}] ada, lewati: {rel}")
                        continue
            except zipfile.BadZipFile:
                pass  # rusak -> tulis ulang

        info = zin.getinfo(member)
        tmp = dst_zip + ".part"
        with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zout:
            zi = zipfile.ZipInfo(member, date_time=info.date_time)
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.external_attr = info.external_attr
            with zin.open(member) as fin, zout.open(zi, "w") as fout:
                while True:
                    buf = fin.read(CHUNK)
                    if not buf:
                        break
                    fout.write(buf)
        os.replace(tmp, dst_zip)
        sz = os.path.getsize(dst_zip)
        total_out += sz
        done += 1
        print(f"[{i}/{len(zips)}] tulis {rel}  ({sz/1048576:.1f} MB)")

print(f"\nSelesai. Ditulis {done}, dilewati {skipped}.")
print(f"Total EDGAR-2022 ramping: {total_out/1073741824:.2f} GB  di {OUT}")
print("Berikutnya: set EDGAR_DIR di case.conf ke folder di atas.")
