# Template `namelist` WRF "CAMx-safe" (Tahap C)

Folder ini berisi **template `namelist.wps` + `namelist.input`** untuk membuat WRF
yang menghasilkan `wrfout` **siap dipakai CAMx** lewat pipeline `run_camx.sh`.
Tiga pasangan resolusi disediakan supaya tinggal salin — pilih yang paling dekat
dengan rencana Anda, lalu ganti nilai domain/tanggal.

```
namelist_templates/
├── d01_9km_d02_3km/            KONFIG A  (rasio 3)  time_step 45 s   [LAMBERT]
├── d01_5km_d02_1km/            KONFIG B  (rasio 5)  time_step 25 s   [LAMBERT]
├── d01_3km_d02_1km/            KONFIG C  (rasio 3)  time_step 15 s   [LAMBERT]
├── d01_9km_d02_3km_mercator/   KONFIG A  (rasio 3)  time_step 45 s   [MERCATOR]
├── d01_5km_d02_1km_mercator/   KONFIG B  (rasio 5)  time_step 25 s   [MERCATOR]
└── d01_3km_d02_1km_mercator/   KONFIG C  (rasio 3)  time_step 15 s   [MERCATOR]
     ├── namelist.wps
     └── namelist.input
```

## Dua proyeksi: Lambert vs Mercator

Tersedia **dua varian per konfig** dengan **spesifikasi identik** (rasio, resolusi,
`e_we/e_sn`, `time_step`, fisika) — hanya beda **proyeksi** di `namelist.wps &geogrid`
dan **contoh tanggal**:

| Varian | `map_proj` | Cocok untuk | Contoh tanggal |
|--------|-----------|-------------|----------------|
| `..._` (tanpa akhiran) | `lambert` | domain lintang menengah/jauh dari khatulistiwa | 24–27 Nov 2025 |
| `..._mercator` | `mercator` | **domain di khatulistiwa (mis. Jakarta)** | **13–16 Agu 2023** (studi kasus polusi puncak Jakarta) |

> **Penting:** proyeksi HANYA ada di `namelist.wps` (`&geogrid`). `namelist.input`
> versi Lambert & Mercator **identik** kecuali contoh tanggal — jadi bila mengganti
> proyeksi Anda cukup mengubah blok `&geogrid` di `namelist.wps`.

Parameter Mercator yang dipakai (khatulistiwa, terbukti jalan di CAMx pada kasus
"senyar" N-Sumatra): `map_proj='mercator'`, `truelat1=ref_lat`, `truelat2=0`,
`stand_lon=ref_lon`. Di `case.conf`: `MAP_PROJ=MERCATOR`, `PROJ_TLAT1=truelat1`,
`PROJ_TLAT2=0`.

## Kenapa perlu template khusus?

`run_camx.sh` bisa mengotomasi SEMUA dari `wrfout` ke bawah (grid, nest, O3MAP,
TUV, MOZART, EDGAR, CAMx.in). Yang **tidak bisa** diotomasi = **cara membuat WRF
itu sendiri**. Sebuah `wrfout` bisa lolos WRF tapi **gagal jadi nest CAMx** kalau
proyeksi/geometrinya tidak konsisten (dulu nest d02 Jakarta meleset 31 m dan
ditolak `NCF_CHK_GRIDDEF`). Template ini sudah mematuhi semua aturan CAMx.

## Aturan CAMx-safe yang sudah tertanam (JANGAN dilanggar)

| # | Aturan | Alasan |
|---|--------|--------|
| 1 | `max_dom = 2` | CAMx maksimum 2 domain; d03 butuh ubah kode CAMx. |
| 2 | `parent_grid_ratio` = **3 atau 5** saja | rasio lain tidak didukung nest CAMx. |
| 3 | `e_we/e_sn` nest **= k·ratio + 1** | nest jatuh pas di batas sel induk. |
| 4 | `time_step` **habis membagi 3600 s** | stempel waktu output SERAGAM. `time_step=54` (Jakarta) → 3600/54 tak bulat → waktu tak seragam. Template pakai 45/25/15 s (aman < 6·dx_km). |
| 5 | `frames_per_outfile = 1000` | 1 `wrfout` per domain untuk seluruh periode → WRFCAMx baca satu berkas. |
| 6 | `e_vert = 45` | ≥ `NLAYERS` CAMx + 1; cukup untuk `LAYER_MAP` s/d indeks 44. |
| 7 | `bl_pbl_physics = 1` (YSU) | sesuai `case.conf KV_METHOD=YSU`. |
| 8 | semua keluaran **UTC** | `case.conf TIME_ZONE=0` (jangan geser +7). |
| 9 | `stand_lon = ref_lon`, `truelat1=truelat2=ref_lat` | meridian CAMx = pusat domain → tak ada rotasi/misalign nest. |
| 10 | proyeksi **Lambert atau Mercator** saja | UTM/Polar/LatLon belum diuji end-to-end. |

## Cara pakai (ringkas)

1. **Pilih konfig** (A/B/C) dan salin isinya:
   - `namelist.wps` → folder `WPS-4.6.0/`
   - `namelist.input` → folder `WRF-4.6.1-ARW/run/`
2. **Ganti** yang bertanda `<GANTI>` di header tiap berkas:
   - `start_date`/`end_date` (WPS) & `start_*`/`end_*` (input) → periode Anda.
   - `ref_lat`, `ref_lon` (+ `stand_lon = ref_lon`, `truelat1=truelat2=ref_lat`)
     → pusat domain Anda. Untuk domain di khatulistiwa, pakai blok **MERCATOR**
     yang sudah dikomentari di bawah `&geogrid`.
   - `e_we`/`e_sn` (ukuran domain) & `i/j_parent_start` (posisi nest). Kalau
     mengubah ukuran nest, jaga rumus `e_we(d02) = k·ratio + 1`.
   - `num_metgrid_levels` → sesuai data met (GFS = 34).
3. **Jalankan WRF** seperti biasa: `geogrid → ungrib → metgrid → real.exe → wrf.exe`.
   Hasilnya `wrfout_d01_*` dan `wrfout_d02_*` (masing-masing satu berkas).
4. **Samakan `case.conf`** dengan konfig yang dipakai:

| `case.conf` | Konfig A (9/3) | Konfig B (5/1) | Konfig C (3/1) |
|-------------|:---:|:---:|:---:|
| `NEST_RATIO` | 3 | 5 | 3 |
| `D01_DX` | 9. | 5. | 3. |
| `D02_DX` | 3. | 1. | 1. |
| `D01_FREQ` / `D02_FREQ` | 60 / 60 | 60 / 60 | 60 / 60 |
| `MAP_PROJ` | LAMBERT / MERCATOR* | LAMBERT / MERCATOR* | LAMBERT / MERCATOR* |
| `PROJ_LON0` = `stand_lon`, `PROJ_LAT0` = `ref_lat` | ikut namelist | ikut namelist | ikut namelist |
| `PROJ_TLAT1` = `truelat1`, `PROJ_TLAT2` | Lambert: `=truelat` · Mercator: **0** | idem | idem |

  \* **Sesuaikan dengan folder yang Anda salin:** varian `..._mercator` → `MAP_PROJ=MERCATOR`
  (`PROJ_TLAT2=0`); varian Lambert → `MAP_PROJ=LAMBERT` (`PROJ_TLAT1=PROJ_TLAT2=truelat`).
  `SW/NX/NY` tetap `AUTO` — `run_camx.sh` menurunkannya sendiri dari WRFCAMx.

5. **Uji cepat tanpa run panjang:**
   `bash run_camx.sh case.conf --setup-only` (menyiapkan semua input + gerbang
   nest), lalu `--test-run --minutes 10` (CAMx di bawah `timeout`, exit 124 = OK),
   baru run penuh.

## Catatan meteorologi per konfig

- **A (9/3 km):** kumulus aktif di d01 (`cu_physics=16`, Tiedtke skala-sadar),
  mati di nest 3 km.
- **B (5/1 km):** kumulus aktif di d01 5 km (skala-sadar); mati di nest 1 km.
  Bila ragu boleh `cu_physics = 0,0`.
- **C (3/1 km):** kedua domain sudah "grey-zone" → konveksi **eksplisit**,
  `cu_physics = 0,0`, `gwd_opt = 0,0`.

Fisika lain (mp=WSM6, radiasi RRTMG, PBL=YSU, Noah LSM, urban) identik dengan
setup Jakarta/senyar yang sudah terbukti jalan di CAMx.

## Batasan yang HARUS Anda siapkan sendiri (tak bisa diotomasi)

1. `wrfout` (jalankan WRF pakai template ini).
2. **Subset WACCM** yang menutupi lat/lon d01 + periode (form
   `acom.ucar.edu/waccm/download.shtml`; wajib ada `P0,hyam,hybm,PS`+spesies).
3. EDGAR (sudah ada di kit, global 2022, dipakai ulang).
4. OMI umumnya otomatis.

Lihat `docs/TROUBLESHOOTING.md` untuk rekap bug build/run, dan `camx_run/case.conf`
untuk arti tiap kunci.
