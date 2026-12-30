# Kit CAMx — panduan untuk teman (1 bash pasang, lalu run)

Kit ini memasang **CAMx v7.32 + 4 alat bantu** (WRFCAMx, O3MAP, TUV, MOZART2CAMx)
lengkap dengan **automasi run** dan **data EDGAR-2022 sudah dibundel**. Semua bug
build/run sudah dipatch otomatis. Target OS: **Debian/Ubuntu**.

> Kamu **hanya menyiapkan met/WRF sendiri**; sisanya otomatis. Satu-satunya data
> yang harus diunduh manual = **subset WACCM** (form web).

## Prasyarat
- Sudah bisa build/run WRF biasa (netCDF/HDF5/MPI/gfortran terpasang).
- Internet (untuk unduh WRF/WPS jika perlu + OMI otomatis) + hak `sudo` (apt).

## Langkah

### 1. Extract kit & pasang CAMx (satu bash)
```bash
tar xzf camx.tgz -C ~                  # -> ~/camx
cd ~/camx
bash build_camx_all.sh                 # SATU bash: install + arahkan EDGAR_DIR + verifikasi
```
`build_camx_all.sh` membangun CAMx + 4 helper ke `~/Build_WRF/WRF-CAMx/`, menggelar
**template `case.conf`** + `run_camx.sh`/`edgar_to_camx.py`/folder `run/`, dan
**mengarahkan `EDGAR_DIR` otomatis ke EDGAR bundel kit**. (Alternatif manual:
`bash BuildWRF4.6.1Gacor.bash -camx`.) Semua tarball CAMx sudah di dalam kit — tak
perlu unduh sumber. **Tidak ada berkas kasus terpisah** — Anda mengedit template
`case.conf` langsung (lihat langkah 4).

### 2. Buat wrfout Jakarta (met = urusanmu)
Pakai namelist **Jakarta d02-centered, CAMx-safe** yang sudah disertakan di
folder `namelist_jakarta/`:
```
namelist_jakarta/
    namelist.wps      (Jakarta di PUSAT d01 = pusat d02; Lambert, ref -6.230/106.845)
    namelist.input
```
(Varian resolusi lain + versi Mercator ada di `namelist_templates/`.)
Ganti **tanggal** (dan `num_metgrid_levels` sesuai met). Jalankan WRF seperti biasa
(`geogrid → ungrib → metgrid → real.exe → wrf.exe`). Aturan CAMx-safe (max_dom=2,
rasio 3, e_we=k·3+1, time_step=45, frames_per_outfile=1000, stand_lon=ref_lon,
truelat=ref_lat) **sudah tertanam** — jangan diubah. Detail: `namelist_templates/README.md`.

Salin/symlink hasilnya:
```bash
cp wrfout_d01_* ~/Build_WRF/WRF-CAMx/run/met/wrfout_d01_jakarta
cp wrfout_d02_* ~/Build_WRF/WRF-CAMx/run/met/wrfout_d02_jakarta
```

### 3. Unduh WACCM subset (SATU-SATUNYA langkah manual)
Form `acom.ucar.edu/waccm/download.shtml` — kotak lat/lon menutup d01 Jakarta
(≈ North −3, South −9, West 104, East 110) + rentang tanggal (periode + 1 hari).
Wajib memuat `P0, hyam, hybm, PS` + spesies. Simpan ke `~/DATA/WACCM/`.

### 4. Sesuaikan case.conf & jalankan
```bash
# case.conf sudah digelar + EDGAR_DIR sudah diarahkan oleh build_camx_all.sh.
nano ~/Build_WRF/WRF-CAMx/case.conf     # tinggal ganti <GANTI>:
#   START/END_YYYYMMDD, EDGAR_MONTH   -> sesuai episode
#   WACCM_FILE                         -> file WACCM langkah 3
#   D01/D02_WRFOUT                     -> path wrfout langkah 2
cd ~/Build_WRF/WRF-CAMx
bash run_camx.sh case.conf --setup-only            # cek grid+nest+semua input
bash run_camx.sh case.conf --test-run --minutes 10 # CAMx uji singkat (exit 124 = OK)
nohup bash run_camx.sh case.conf >& run.log &      # run penuh -> run/outputs/CAMx.*.nc
```

## Yang otomatis vs manual
| Otomatis (kit) | Manual (kamu) |
|---|---|
| build CAMx+4 helper (15 patch) | wrfout (jalankan WRF dg namelist Jakarta) |
| grid d01/d02 + gerbang nest | **subset WACCM** (form web) |
| OMI download + O3MAP + TUV | edit `case.conf` (dates, path) |
| konversi EDGAR-2022 → emisi | — |
| MOZART2CAMx IC/BC, CAMx.in | — |

## Kalau ERROR
Kirim ke **[nama kamu]** via Discord: (a) perintah yang dijalankan, (b) **ekor
log** (`run.log`, atau `run/*/*.log` yang gagal), (c) tahap mana. Jangan dipotong —
kirim ~40 baris terakhir. Nanti didiagnosa.

Rujukan: `namelist_templates/README.md` (aturan namelist), `docs/TROUBLESHOOTING.md`
(rekap bug), `camx_run/case.conf` (arti tiap kunci).
