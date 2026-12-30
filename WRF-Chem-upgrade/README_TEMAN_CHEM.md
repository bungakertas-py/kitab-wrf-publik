# Kit WRF-Chem-upgrade — panduan untuk teman (1 bash pasang + data)

Kit ini memasang **seluruh toolchain WRF-Chem** (WRF-4.6.1-CHEM MOZCART+KPP,
`anthro_emis`, `megan_bio_emiss`, `mozbc`) **dan menyiapkan semua data** (data
MEGAN diunduh, emisi EDGAR-2022 dikonversi dari data bundel). Target OS:
**Debian/Ubuntu**. Emisi = **EDGAR v8.1 2022** (upgrade dari 2010).

> Satu-satunya yang manual = **subset WACCM** (untuk IC/BC via mozbc) + tentu saja
> **met/WRF** untuk wrfout (met = urusanmu).

## Prasyarat
- Sudah bisa build/run WRF biasa (netCDF/HDF5/MPI/gfortran terpasang).
- Internet + hak `sudo` (apt). Disk **~40 GB** bebas (MEGAN ~25 GB + EDGAR ~6 GB).
- Waktu: **~1.5–2 jam** (build WRF-Chem ~70 mnt + unduh MEGAN + konversi EDGAR).

## Langkah 1 — extract & jalankan SATU bash
```bash
tar xzf chem-upgrade.tgz -C ~         # -> ~/chem-upgrade
cd ~/chem-upgrade
bash build_chem_all.sh                # 10 tahap; laporan PASS/GAGAL per tahap
```
Semua tarball besar/ter-gate sudah di dalam kit (source WRF + EDGAR-2022 bundel).
Internet hanya untuk: repo tool NCAR (kecil), data MEGAN (~3 GB), dan apt.
Yang dikerjakan otomatis:
1. apt: `flex bison unzip python3-numpy python3-netcdf4` (khusus chem + converter)
2. build **WRF-4.6.1-CHEM** (MOZCART 112 + KPP) → `~/Build_WRF/WRF-4.6.1-CHEM`
3. build **anthro_emis**, **megan_bio_emiss**, **mozbc**
4. unduh + extract **DATA MEGAN** (~25 GB) → `~/DATA/megan`
5. konversi **EDGAR-2022** (bundel) → 20 file emisi MOZART → `~/DATA/EDGAR2022_MOZART`
6. gelar template `mozcart.inp` / `bioemis.inp` / `mozbc.inp` + verifikasi

> Aman diputus & diulang. Lewati tahap berat: `SKIP_MEGAN=1 SKIP_EDGAR=1 bash build_chem_all.sh`.
> Cek hasil kapan saja: `bash verify_chem_toolchain.sh`.

## Langkah 2 — buat wrfout (met = urusanmu)
Pakai namelist Jakarta d02-centered di folder `namelist_jakarta/` (3 berkas):
```
namelist_jakarta/
    namelist.wps          (dipakai real.exe & wrf.exe; sama utk met & chem)
    namelist.input        (MET saja, chem_opt=0 -> real.exe langkah 2)
    namelist_chem.input   (blok kimia chem_opt=112 -> wrf.exe langkah 4;
                           saat run chem: rename jadi namelist.input)
```
Ganti tanggal sesuai episode. **Khusus chem di WPS:** sebelum `geogrid.exe`,
tukar tabel:
```bash
cd WPS-4.6.0/geogrid && ln -sf GEOGRID.TBL.ARW_CHEM GEOGRID.TBL && cd ../..
```
Lalu `geogrid → ungrib → metgrid → real.exe (chem_opt=0)` → `wrfinput_d0X` + `wrfbdy_d01`.

## Langkah 3 — WACCM subset (manual, untuk mozbc IC/BC)
Form `acom.ucar.edu/waccm/download.shtml`: kotak menutup d01 Jakarta + tanggal,
memuat `P0,hyam,hybm,PS` + spesies → `~/DATA/WACCM/`. Set di `mozbc.inp`:
`dir_moz`, `fn_moz`, dan **verifikasi `spc_map`** vs `ncdump -h <file WACCM>`.

## Langkah 4 — siapkan emisi & IC/BC, lalu run
Di folder run yang berisi `wrfinput_d0X` (dari langkah 2):
```bash
# edit dulu: bioemis.inp (start/end_lai_mnth=8 utk Agustus);
#            mozcart.inp (data_yrs_offset = tahun_sim - 2022, mis. 2023 -> 1)
./anthro_emis      < mozcart.inp     # -> wrfchemi_00z/12z_d0X  (auxinput5)
./megan_bio_emiss  < bioemis.inp     # -> wrfbiochemi_d0X       (auxinput6)
./mozbc            < mozbc.inp       # -> update wrfinput/wrfbdy (IC/BC; ulang utk d02, do_bc=.false.)
# lalu di namelist.input: chem_opt=112, emiss_opt/bio_emiss_opt on, have_bcs_chem=.true.,
# auxinput5/6 diset -> real.exe (chem_opt=112) -> wrf.exe -> wrfout -> ARWpost
```
(exe tool ada di `~/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/*/`.)

## Yang otomatis vs manual
| Otomatis (kit) | Manual (kamu) |
|---|---|
| build 4 tool + WRF-Chem (KPP) | wrfout (WRF; WPS pakai GEOGRID.TBL.ARW_CHEM) |
| unduh + extract MEGAN | **subset WACCM** + verif `spc_map` mozbc.inp |
| konversi EDGAR-2022 → emisi | set bulan LAI (=8) & `data_yrs_offset` |
| template .inp + verifikasi | jalankan anthro/megan/mozbc/wrf |

## Kalau ERROR
Kirim ke **[nama kamu]** via Discord: (a) tahap mana (nomor di ringkasan
`build_chem_all.sh`), (b) **ekor `build_chem_all.log`** (~40 baris), (c) perintah.
Nanti didiagnosa. Detail teknis toolchain: `README.md` di kit ini.
