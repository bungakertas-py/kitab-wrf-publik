# Rencana uji WRF-Chem: kebakaran hutan Kalimantan 2026 (dijalankan MANUAL oleh Farras)

Disusun 22 Des 2026. Toolchain di Debian13-WRF sudah siap (verify 13/13): WRF-4.6.1-CHEM, anthro_emis,
megan_bio_emiss, mozbc, fire_emis, EDGAR2022_MOZART (21 file), MEGAN 19/19, geog + 8 geog chem.

## 1. Kapan puncaknya (bukti)
- **FINN v2.9.1 (satelit MODIS+VIIRS), dihitung sendiri** (`finn_borneo_harian_2026.txt`):
  - Hari tertinggi Borneo: **19 Sep 2026**: 5.220 api, PM2.5 ±115 ribu ton/hari (Kalteng 79 ribu t).
  - Pekan terkuat: **29 Agu–4 Sep** (rata-rata 82 ribu t/hari; puncak 29 Agu–1 Sep).
  - Pekan kedua: **19–25 Sep** (77 ribu t/hari). Gelombang ketiga **13–14 & 22–23 Okt** (Kalteng tertinggi, 87 ribu t).
- **Berita/CAMS** (cocok dengan FINN):
  - Hotspot harian Kalimantan memuncak 19 Sep 2026 (8.977 titik/24 jam, Databoks via bsinews; halaman asli tak bisa dibuka).
  - ISPU Palangka Raya 960 pada 10 Sep 2026 (kaltenginfo); Kalteng tanggap darurat s/d 29 Sep.
  - CAMS: emisi Kalbar/Kalteng naik sejak akhir Juli, September Indonesia ±77 Mt C (ke-3 tertinggi), Kalbar rekor tahunan.

## 2. Episode yang diusulkan
**17 Sep 2026 00Z – 21 Sep 2026 00Z (96 jam)**: 17 Sep = spin-up, 18–20 Sep = analisis, puncak 19 Sep di tengah.
Alternatif: 29 Agu–2 Sep (pekan terkuat) atau 12–15 Okt (Kalteng terpekat).
Domain (DIPUTUSKAN 23 Des 2026, `namelist.wps` di folder ini + terpasang di ~/Build_WRF/WPS-4.6.0):
- Mercator, ref 1.5/114.0, truelat1 = ref_lat, stand_lon = ref_lon, rasio 3. (Revisi 3, 23 Des: SIMETRIS -- d02 tepat di tengah d01,
  margin 100 sel d01 = 900 km di keempat sisi; dicek di WRF Domain Wizard.)
- d01 9 km 357x373: 13.4S-16.3N, 99.6-128.4E (Sumatra timur, Singapura, KL, Jawa-NTB, Borneo, Sulawesi, Filipina & Vietnam sel.) = jangkauan asap.
- d02 3 km 469x517 (i/j_parent_start 101/101): 5.46S-8.43N, 107.7-120.3E = SELURUH Borneo + ±1 derajat laut tiap sisi
  (Kalimantan, Sarawak, Brunei, Sabah); 99,9% emisi api sisi Borneo 17-21 Sep. Parse-check gfortran + nest k*3+1 OK.
- RAM taksiran WRF-Chem (±2 KB/sel, 45 level): d01 ±6,3 GB, d02 ±18,6 GB -> 2 domain hanya di VM (c3d 64 GB);
  lokal (WSL 7,7 GB) uji rantai dg max_dom=1, itupun mepet. Angka RAM = taksiran, belum diukur.
- Kotak form WACCM (d01 + margin 3°): N 20, S -17, W 96, E 132.

## 3. Data yang perlu diunduh (episode 17–21 Sep 2026)
| Data | Cara | Catatan |
|---|---|---|
| GFS 0.25 | `bash ~/DATA/gfs/unduh.sh` | siklus/jam ramalan ditentukan saat WPS |
| FINN | `bash ~/DATA/finn/unduh.sh --mulai 20260916 --sampai 20260921` | ±50 MB; lalu `gunzip -k` |
| WACCM | **form** acom.ucar.edu/waccm/download.shtml (TUTORIAL_WACCM.txt) | arsip langsung 8,6 GB/hari terlalu besar; minta subset N 20, S -17, W 96, E 132, 16–21 Sep |
| EDGAR | sudah (21 file) | `data_yrs_offset = 4` (2026 − 2022) |
| MEGAN | sudah | bulan LAI = 9 di bioemis.inp |

## 4. File & urutan run
SATU set file umum (kit `C:\BuildWRF\WRF-Chem-upgrade\` = sumber; isi contoh = kasus Kalimantan ini):
- `namelist.wps`  -> terpasang di `~/Build_WRF/WPS-4.6.0/`
- `namelist.input` -> `~/Build_WRF/WRF-4.6.1-CHEM/run/` (bawaan WRF -> namelist.input.bawaan)
- tiap .inp di folder tool-nya (T = ~/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main):
  T/anthro_emiss/src/mozcart.inp (contoh NCAR -> mozcart.inp.contoh_ncar), T/megan_bio_emiss/bioemis.inp,
  T/fire_emiss/src/fire.inp, T/mozbc/mozbc.inp. Pola: link wrfinput masuk -> jalankan -> link hasil ke run.
  Path DATA relatif thd folder tool -> sama di VM.
Urutan lengkap ada di header `namelist.input`. Ringkas:
0. sekali: `bash /mnt/c/BuildWRF/WRF-Chem-upgrade/build_wes_coldens.sh`; `bash ~/DATA/EDGAR2022_MOZART/buat_edgar_mozcart.sh` (23 file);
   di folder run `wget https://www.acom.ucar.edu/wrf-chem/TUV.phot.bz2 && tar xjf TUV.phot.bz2`
1. WPS (GEOGRID.TBL tetap .ARW: di WPS 4.6.0 ARW_CHEM hanya subset ARW) -> geogrid -> ungrib -> metgrid; link met_em ke folder run
2. real.exe (chem_opt = 0)
3. di folder tool masing-masing: anthro_emis / megan_bio_emiss / fire_emis / exo_coldens+wesely (perintah di header tiap .inp)
4. chem_opt = 112 -> real.exe ke-2
5. mozbc (d01 IC+BC, d02 IC) — setelah real ke-2
6. wrf.exe
Lokal: max_dom = 1 di namelist.wps & namelist.input. Penuh 2 domain di VM.

## 5. Sebelum run
- WACCM: kirim form (N 20, S -17, W 96, E 132; 2026-09-16..21) -> isi `fn_moz` di mozbc.inp; cek nama var dg ncdump -h
- FINN: `bash ~/DATA/finn/unduh.sh --mulai 20260917 --sampai 20260921` lalu gunzip -k
- GFS: `bash ~/DATA/gfs/unduh.sh --mulai 2026091700 --sampai 2026092100 --tiap 6 --jam 0-3 --langkah 3` (cek dulu dg --cek)
- num_metgrid_levels = 34: cocokkan dg ncdump -h met_em setelah metgrid
