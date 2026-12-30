# KITAB WRF — by Farras Ghaly

> Salinan publik, dibuat otomatis dari repo pribadi `BuildWRF` (commit `4c7d142`) oleh `WRF-ALL/tools/terbitkan_kitab_wrf.sh`. Tidak memuat memory Claude, materi modul/tutorial, dan perangkat lunak/data berlisensi (CAMx, vegetasi FINN, EDGAR, batas DUKCAPIL).

Satu repo untuk seluruh ekosistem WRF: **WRF-ARW, WPS, WRFDA (3DVAR), WRF-Chem (MOZCART + EDGAR + MEGAN + FINN + WACCM),
CAMx v7.32, ARWpost, WRF-Hydro coupled (v5.3.0) dan WRF-Hydro offline/standalone (v5.3.0, forcing ERA5 + IMERG)**.
Clone + installer = kondisi **sama dengan server produksi terakhir** (config hasil tuning, patch, link, data statis), bukan
template NCAR. Potret persis namelist yang terpasang di setiap folder run server ada di **[`kondisi_vm/`](kondisi_vm/README.md)**.
Per studi kasus cukup unduh data per kasus + ganti tanggal/domain.

**Status (30 Des 2026):** banjir Jakarta 21-24 Jan 2026 selesai dijalankan sebagai WRF-Hydro coupled (28 Des) dan offline
(spin-up 1 tahun 1 Jan 2025 -> 21 Jan 2026, run banjir dari restart, pembanding cold start). Berikutnya: perbandingan spasial
coupled vs offline, HEC-RAS (luapan Ciliwung), modul Hydro, lalu WRF-Fire.

## Mulai di device baru (Windows)
PowerShell biasa:
```powershell
$env:WRF_REPO = "bungakertas-py/kitab-wrf-publik"   # repo ini (bawaan bootstrap = repo pribadi)
irm https://raw.githubusercontent.com/bungakertas-py/wrf-bootstrap/main/bootstrap.ps1 | iex
```
Bootstrap memasang WSL **Debian 13** (`Debian13-WRF`), membuat user, login GitHub (`gh`), clone repo ini ke `~/BuildWRF`,
lalu menjalankan installer di tmux `build` (berjam-jam). Pantau: `wsl -d Debian13-WRF` → `tmux attach -t build`.

Sudah punya Linux / server (teruji di Debian 13)? Pilih salah satu, keduanya tanpa login:

**Cara 1, git** (update kit cukup `git -C ~/BuildWRF pull`):
```bash
sudo apt-get install -y git tmux && git clone https://github.com/bungakertas-py/kitab-wrf-publik.git ~/BuildWRF
```
**Cara 2, unduh tar.gz** (tanpa git; versi terbaru di [Releases](https://github.com/bungakertas-py/kitab-wrf-publik/releases)):
```bash
sudo apt-get install -y wget tmux && cd ~ && wget https://github.com/bungakertas-py/kitab-wrf-publik/releases/latest/download/kitab-wrf.tar.gz && tar -xzf kitab-wrf.tar.gz
```
Lalu jalankan installer (folder kit = `~/BuildWRF`):
```bash
tmux new -s build 'bash ~/BuildWRF/WRF-ALL/BuildWRF4.6.1Gacor.bash -all'
```

## Pasang terpisah (selain `-all`)
Installer membaca **satu opsi per perintah**; jalankan di tmux karena bisa berjam-jam:
`tmux new -s build 'bash ~/BuildWRF/WRF-ALL/BuildWRF4.6.1Gacor.bash <opsi>'`

| Opsi | Yang dipasang |
|---|---|
| `-arw` (bawaan bila tanpa opsi) | WRF-ARW + WPS |
| `-chem` | WRF-Chem + WPS (+ PREP-CHEM-SRC opsional) |
| `-hydro` | WRF-ARW + WPS + WRF-Hydro coupled (`WRF-4.6.1-Hydro`, WPS dibangun sekali) + alat GIS NCAR + env `wrfh_gis_env` (`pasang_hydro.sh`) **+ WRF-Hydro offline** (`pasang_hydro_offline.sh`) |
| `-hydro-online` | seperti `-hydro` tanpa offline (coupled saja) |
| `-hydro-offline` | **hanya** WRF-Hydro offline/standalone v5.3.0 (tidak membangun WRF). `DOMAIN/` dan `wrfinput` tetap butuh geogrid (WPS) + alat GIS dari `-hydro`/`-hydro-online` |
| `-wrfda` | WRF-ARW + WPS + WRFDA (3DVAR/OBSPROC, serial) |
| `-arwpost` | **hanya** ARWpost V3.1 (tidak membangun WRF) |
| `-camx` | **hanya** CAMx v7.32 + 4 alat bantu (tidak membangun WRF) |
| `-all` | WRF-ARW + WPS + WRFDA + ARWpost + CAMx + WRF-Hydro coupled & offline, lalu `pasca_install.sh` |

Skrip pelengkap (jalankan sesudah installer; aman diulang, editan pengguna tidak ditimpa):

| Perintah | Fungsi |
|---|---|
| `bash ~/BuildWRF/WRF-ALL/pasca_install.sh` | WRF-Chem + geog chem, MEGAN, EDGAR→MOZCART, alat Chem, TUV, config Chem, WRFDA Senyar, CAMx Modul Bersih, kerangka `~/DATA` (13 tahap; prasyarat ARW, WPS, WRFDA, ARWpost, CAMx sudah ada). Sudah termasuk di `-all` |
| `bash ~/BuildWRF/WRF-ALL/pasang_hydro.sh` | WRF-Hydro coupled siap-run (namelist kasus, `run/wrf.exe` pembungkus, `LANGKAH_RUN.txt`). Sudah termasuk di `-hydro`, `-hydro-online`, `-all`; kasus lain: `KASUS=nama VN_KASUS=/path/folder_namelist bash pasang_hydro.sh` |
| `bash ~/BuildWRF/WRF-ALL/pasang_hydro_offline.sh` | WRF-Hydro offline/standalone v5.3.0 di `~/Build_WRF/WRF-Hydro-5.3.0-offline`. Sudah termasuk di `-hydro`, `-hydro-offline`, `-all` |

## Hasil instalasi
| Lokasi | Isi |
|---|---|
| `~/Build_WRF/` | WRF-4.6.1-ARW, WRF-4.6.1-CHEM (+patch), WPS-4.6.0 (+WPS_GEOG, geog chem, Vtable), WRFDA-4.6.1 (be.dat, LANDUSE, config), ARWpost, WRF-CAMx, WRF-4.6.1-Hydro (+WRF-Hydro-GIS NCAR; env conda `wrfh_gis_env` di `~/miniforge3`, aktifkan: `source ~/miniforge3/bin/activate wrfh_gis_env`), WRF-Chem-Tools (anthro/megan/fire/mozbc/wes_coldens + .inp), `Variasi_Namelist/` |
| `~/Build_WRF/WRF-Hydro-5.3.0-offline/` | WRF-Hydro offline/standalone v5.3.0 (`-all`, `-hydro`, `-hydro-offline`); jalankan `run/wrf_hydro.exe` |
| `~/DATA/` | data statis (EDGAR mentah & EDGAR→MOZCART, MEGAN, vegetasi FINN) + skrip unduh per folder untuk data per kasus (salinan `WRF-ALL/DATA_skel`) |
| `~/CAMx/` | struktur Modul CAMx Bersih (src, data, run, modul) |

Ringkasan OK/GAGAL tahap pasca-instal: `~/Build_WRF/pasca_install.log`.

## Per studi kasus
1. Unduh data kasus: `~/DATA/{gfs,obs/upper,obs/surface,finn,WACCM,OMI}/unduh.sh` (interaktif + penjelasan).
2. Domain: pilih/buat di `~/Build_WRF/Variasi_Namelist` (`buat_domain.py`: simetris rasio 3, pulau/provinsi/kota).
3. Jalankan langkah demi langkah: **[`PANDUAN_RUN.txt`](PANDUAN_RUN.txt)** (WPS, ARW, WRFDA, Chem, CAMx, ARWpost +
   masalah yang pernah terjadi & solusinya + tabel "ganti ini → jadi ini").
4. WRF-Hydro coupled: `WRF-ALL/pasang_hydro.sh` hanya menyiapkan wadah (build, alat GIS, namelist kasus di folder standar).
   Langkah run (geogrid → [HYDRO] GIS → ungrib/metgrid → real → DA → wrf) ditulis ke `~/Build_WRF/WRF-4.6.1-Hydro/run/LANGKAH_RUN.txt`.
   Perintah run sama dengan ARW: `run/wrf.exe` adalah pembungkus yang memaksa OpenMPI `btl self,tcp` (konfigurasi run
   teruji 28 Des; penyebab crash saat itu kemungkinan besar bug `ov_rough` di bawah: kodenya sama, terbukti di offline).
5. WRF-Hydro offline (spin-up panjang tanpa atmosfer, contoh di `Variasi_Namelist/4_banjir_jakarta/offline/`):

   | Langkah | Alat |
   |---|---|
   | Build | otomatis lewat `-all`/`-hydro`/`-hydro-offline` (atau `WRF-ALL/pasang_hydro_offline.sh`) |
   | `DOMAIN/` | salin dari run coupled (Fulldom, GWBASINS, GWBUCKPARM, Spatial_Metadata, geo_em d02) + `wrfinput` dari `Create_wrfinput_from_Geogrid.py` NCAR |
   | Forcing | `~/DATA/era5/unduh_era5.py` (GDEX, tanpa login) + `~/DATA/imerg/unduh_imerg.py` (Earthdata, `~/.netrc`) → `WRF-ALL/buat_ldasin.py` → `run/FORCING/*.LDASIN_DOMAIN1` |
   | Spin-up | `offline/namelist.hrldas` + `hydro.namelist` (cold start, output harian); cek kestabilan: `WRF-ALL/cek_spinup_hydro.py` |
   | Run kejadian | `offline/banjir_dari_restart/` (START = tanggal restart, `RESTART_FILENAME_REQUESTED`, `RESTART_FILE`, `GW_RESTART = 1`); pembanding: `offline/banjir_coldstart/` |
   | Jalankan | `mpirun -np 10 ./wrf_hydro.exe` (hasil np 10 identik bit-per-bit dengan np 1; np 1 ±70 detik per hari simulasi) |

   **Bug `ov_rough` WRF-Hydro v5.3.0 (offline & coupled), ditambal otomatis oleh `pasang_hydro.sh` dan
   `pasang_hydro_offline.sh`:** `Data_Rec/rt_include.inc` mendeklarasikan `ov_rough(50)`, tetapi saat `HYDRO.TBL` dibaca
   isinya disebar ke semua proses sepanjang 100 -> proses selain rank 0 menimpa memori -> segfault multi-proses
   (`get_dist_lsm`) **hanya pada run yang membuat `DOMAIN/hydro2dtbl.nc`**. Build lama tanpa tambalan: offline
   `PERBARUI=1 bash ~/BuildWRF/WRF-ALL/pasang_hydro_offline.sh`; coupled cukup pastikan `hydro2dtbl.nc` sudah ada
   (run pertama `-np 1`).

   Catatan: run yang **membuat** `hydro2dtbl.nc` memakai parameter tanah perkotaan berbeda dari run yang **membacanya**
   (perilaku bawaan v5.3.0 dengan `IMPERV_OPTION = 9`). Untuk eksperimen yang dibandingkan, buat file itu dulu dengan run
   singkat (mis. 1 jam), lalu semua run sungguhan membaca file yang sama.

## Sinkron repo ↔ server
- `~/BuildWRF` di server = **salinan git** repo ini (deploy key baca-saja). Ambil versi terbaru:
  `git -C ~/BuildWRF fetch origin main && git -C ~/BuildWRF reset --hard origin/main`
  (pakai `reset --hard`, bukan `pull`, bila ada file `??` bernama sama).
- Skrip `~/DATA` disalin installer dengan `cp -n` (tidak menimpa), jadi segarkan manual sesudah update kit:
  `cp -r ~/BuildWRF/WRF-ALL/DATA_skel/. ~/DATA/` (isi `DATA_skel` hanya skrip & README, data tidak tersentuh).
- Sunting kit **di repo** (commit → push → server ambil). Yang disunting langsung di server hanya namelist folder run,
  lalu dipotret: server `bash ~/BuildWRF/WRF-ALL/tools/audit_server.sh` → laptop
  `bash WRF-ALL/tools/salin_kondisi_vm.sh audit_<host>_<tgl>.tar.gz` → commit `kondisi_vm/`.

## Struktur repo
```
BuildWRF/
├── WRF-ALL/            installer (BuildWRF4.6.1Gacor.bash -all), pasca_install.sh, pasang_hydro.sh, pasang_hydro_offline.sh,
│                       buat_ldasin.py, cek_spinup_hydro.py, DATA_skel (skrip unduh per data, termasuk era5/imerg),
│                       data/finn_veg, camx_tarballs, camx_run, namelist_templates,
│                       tools (audit_server.sh, salin_kondisi_vm.sh, siapkan_rilis_edgar.sh)
├── WRF-Chem-upgrade/   build & config WRF-Chem: namelist, *.inp, patch_chem_profile.sh, cek_mozbc.py, build_*.sh, plot
├── WRF-Hydro-olah/     olah hasil WRF-Hydro: peta genangan (plot_genangan.py)
├── WRFDA/              modul + namelist_senyar (OBSPROC, 3DVAR, gen_be)
├── WRF-CAMx/           CAMx: modul, Modul Bersih (skrip generator), otomatisasi
├── Variasi_Namelist/   generator & variasi domain simetris; 4_banjir_jakarta = coupled + offline
├── kondisi_vm/         potret apa adanya konfigurasi server (namelist tiap folder run, ~/DATA, .bashrc, laporan audit)
├── bootstrap_publik/   bootstrap.ps1 (disalin ke repo PUBLIK wrf-bootstrap)
└── PANDUAN_RUN.txt     sintaks semua langkah run
```

## Data & lisensi
| Data | Disimpan di |
|---|---|
| WRF/WPS source, WPS_GEOG, geog chem, MEGAN, TUV, WRF-Chem tools, WRF-Hydro v5.3.0 | diunduh installer dari sumber resmi |
| EDGAR v8.1 AP 2022 mentah (71 zip, 3 GB) | **tidak disertakan** (hanya untuk WRF-Chem/CAMx): taruh 71 zip sendiri di `~/DATA/edgar_2022`; tanpa itu tahap EDGAR di `pasca_install.sh` GAGAL, tahap lain lanjut |
| Vegetasi FINN untuk fire_emis (form ACOM) | **tidak disertakan**: minta lewat formulir ACOM (lihat `WRF-ALL/data/finn_veg/README.txt`), taruh 4 file `*_from_img.nc.tgz` di folder itu lalu jalankan ulang `pasca_install.sh` |
| Tarball CAMx (registrasi camx.com) | **tidak disertakan**: daftar sendiri, lihat `WRF-ALL/camx_tarballs/BACA.txt` (tanpa itu tahap CAMx dilewati) |
| GFS, obs little_r, FINN harian, WACCM, OMI | **per kasus**, lewat `~/DATA/*/unduh.sh` |
| ERA5 per jam (GDEX d633000) dan IMERG 30 menit (NASA, akun Earthdata) | **per kasus**, `~/DATA/era5/unduh_era5.py`, `~/DATA/imerg/unduh_imerg.py`; dipotong ke kotak domain |

Repo **publik**: perangkat lunak/data berlisensi (CAMx, vegetasi FINN, EDGAR, batas DUKCAPIL) TIDAK disertakan. Jangan commit kunci/token
(termasuk `~/.netrc` Earthdata).

