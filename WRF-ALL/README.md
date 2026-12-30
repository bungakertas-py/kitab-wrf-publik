# C:\BuildWRF — Kit Backup WRF + WRFDA + ARWpost + CAMx (portabel)

**Satu folder** berisi semua yang dibutuhkan untuk memasang seluruh tool WRF **+
CAMx** di mesin lain (Debian/Ubuntu WSL, apt), dengan **semua bug/patch yang
pernah kita temui sudah diotomatiskan**. Tujuan: `tar -czf` folder ini → simpan
sebagai backup → di komputer baru tinggal ekstrak, jalankan skrip, semua terpasang.

## Isi folder
```
BuildWRF4.6.1Gacor.bash    Skrip pemasang utama (WRF/WPS/WRFDA/ARWpost/CAMx)
camx_tarballs/             6 tarball CAMx (camx.com butuh login -> DIBUNDEL, ~5.7 MB)
src_tarballs/              (offline) WRF/WPS/Jasper/ARWpost/geog -> isi via tools/
data/
  edgar_2022/              EDGAR v8.1 AP tahun 2022 saja (~2.84 GB) -> untuk CAMx & Chem
  waccm/                   (kamu isi manual) subset WACCM per episode -> IC/BC CAMx
camx_run/                  Referensi: run_camx.sh, case.conf, edgar_to_camx.py
namelist_templates/        (Tahap C) template WRF "CAMx-safe": 3 konfig resolusi
docs/
  TROUBLESHOOTING.md       Rekap SEMUA kendala compile/configure/run + fix
tools/
  fetch_offline_tarballs.sh  Unduh tarball sumber -> src_tarballs (untuk offline)
  edgar_slim_2022.py         Bikin EDGAR 2022 ramping (65 GB -> 2.84 GB)
README.md                  Berkas ini
```

## Opsi skrip build
```bash
bash BuildWRF4.6.1Gacor.bash -arw       # WRF-ARW + WPS
bash BuildWRF4.6.1Gacor.bash -wrfda     # + WRFDA (3DVAR/OBSPROC)
bash BuildWRF4.6.1Gacor.bash -arwpost   # ARWpost saja (pasca-pemroses)
bash BuildWRF4.6.1Gacor.bash -camx      # CAMx saja (di atas WRF yg ada)
bash BuildWRF4.6.1Gacor.bash -all       # WRF+WPS+WRFDA+ARWpost+CAMx (semua)
bash BuildWRF4.6.1Gacor.bash -chem      # WRF-Chem (+PREP-CHEM opsional)
bash BuildWRF4.6.1Gacor.bash -hydro     # WRF-Hydro
```
Jalankan di WSL/Debian sebagai user biasa (BUKAN root). Hasil di `~/Build_WRF/`.

## Offline (opsional, agar tak butuh internet di mesin baru)
Skrip otomatis memakai tarball di `src_tarballs/` bila ada (fungsi `fetch()`);
kalau kosong ia `wget` seperti biasa. Untuk menyiapkan bundel offline **sekali**
(butuh internet):
```bash
bash tools/fetch_offline_tarballs.sh            # semua + WPS_GEOG (~2.75 GB)
bash tools/fetch_offline_tarballs.sh --no-geog  # tanpa geog (hemat 2.64 GB)
```
CAMx tak diunduh di sini (sudah di `camx_tarballs/`).

Perkiraan ukuran kit setelah semua diisi (untuk di-`tgz`):
| Isi | Ukuran |
|---|---|
| Tarball sumber (WRF+WPS+Jasper+ARWpost+CAMx) | ~112 MB |
| WPS_GEOG mandatory | 2.64 GB |
| EDGAR 2022 (9 subst × 8 sektor) | 2.84 GB |
| Skrip + docs | <5 MB |
| **Total (tanpa WACCM)** | **~5.6 GB** |

Tanpa geog (di-wget lagi saat install): ~3 GB. WACCM (manual) +beberapa ratus MB–2 GB.

## Data
- **EDGAR** (reusable CAMx **dan** WRF-Chem — data mentah per-substansi, mekanisme-
  agnostik). Bikin salinan ramping 2022-only di box:
  ```bash
  python3 tools/edgar_slim_2022.py "/mnt/d/DATA EDGAR/v8.1_AP" /mnt/c/BuildWRF/WRF-ALL/data/edgar_2022
  ```
  Lalu set `EDGAR_DIR` di `case.conf` (CAMx) ke `data/edgar_2022`.
- **WACCM** (IC/BC CAMx) = **kamu unduh manual** per episode (form
  acom.ucar.edu/waccm/download.shtml), simpan ke `data/waccm/`, set `WACCM_FILE`
  di `case.conf`. WACCM terikat tanggal+domain → tak bisa satu-untuk-semua.

## CAMx: langsung run setelah install
Skrip meng-deploy `run_camx.sh` + `case.conf` + `edgar_to_camx.py` ke
`~/Build_WRF/WRF-CAMx/`. Edit `case.conf` (wrfout, tanggal, proyeksi, WACCM, EDGAR),
lalu:
```bash
cd ~/Build_WRF/WRF-CAMx && bash run_camx.sh case.conf --test-run --minutes 10
bash run_camx.sh case.conf            # run penuh
```
Salinan referensi ketiga berkas ada di `camx_run/`.

## Membuat WRF yang "CAMx-safe" (Tahap C)
`run_camx.sh` mengotomasi semua dari `wrfout` ke bawah, tapi WRF-nya harus dibuat
dengan geometri/proyeksi yang konsisten agar nest d02 diterima CAMx. Template siap
pakai ada di `namelist_templates/` (juga ter-deploy ke `~/Build_WRF/WRF-CAMx/`):
| Konfig | d01 | d02 | rasio |
|---|---|---|---|
| A | 9 km | 3 km | 3 |
| B | 5 km | 1 km | 5 |
| C | 3 km | 1 km | 3 |
Salin `namelist.wps`+`namelist.input` pilihan, ganti tanggal/pusat-domain/ukuran,
jalankan WPS→real→wrf. Detail aturan + peta ke `case.conf`: `namelist_templates/README.md`.

## Semua bug/isu terdokumentasi
- Kepala `BuildWRF4.6.1Gacor.bash`: `[FIX-1..3]` (WRF/WPS/WRFDA), `[ARWPOST-FIX-1..3]`,
  `[CAMX-FIX-1..15]`.
- `docs/TROUBLESHOOTING.md`: rekap lengkap gejala → sebab → fix (build & run),
  termasuk argument-mismatch gfortran baru, Jasper/ungrib, metgrid `-O`, netcdff,
  proyeksi Mercator, ozon tropis, nest-buffer, GEN_BE, disk vhdx, dll.
