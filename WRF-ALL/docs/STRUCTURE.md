# STRUKTUR FOLDER — Kit `C:\BuildWRF` & Hasil `~/Build_WRF`

Dua lokasi berbeda:
- **`C:\BuildWRF\`** (Windows) = **kit sumber** — installer + tarball + data. Ini
  yang di-`tar` untuk backup. Isinya tidak berubah saat script build jalan.
- **`~/Build_WRF/`** (dalam WSL/Linux) = **hasil instalasi** — dibuat & diisi oleh
  `BuildWRF4.6.1Gacor.bash`.

Alur: **kit `C:\BuildWRF` (statis)** → jalankan installer → **`~/Build_WRF` (terpasang)**
→ edit `case.conf` → `bash run_camx.sh case.conf`.

---

## A. Kit sumber — `C:\BuildWRF\`  (~5.6 GB tanpa WACCM)

```
C:\BuildWRF\
├── BuildWRF4.6.1Gacor.bash              installer utama (opsi -arw -wps -wrfda
│                                         -arwpost -camx -all; semua [FIX]/[CAMX-FIX]/
│                                         [ARWPOST-FIX] otomatis; offline-aware)
├── README.md                            panduan kit + tabel ukuran
├── camx_tarballs/                       (5.7 MB) 6 tarball CAMx -- camx.com butuh login
│   ├── CAMx_v7.32.src.250801.tgz
│   ├── v7.32.specific.inputs.250801.tgz
│   ├── wrfcamx_v5.2.10Jan22.tgz
│   ├── o3map.31may20.tgz
│   ├── tuv4.8.camx7.30.24jun24.tgz
│   └── mozart2camx.26mar24.tgz
├── src_tarballs/                        (2.7 GB) tarball sumber utk OFFLINE
│   ├── WRFV4.6.1.tar.gz                 (99 MB)
│   ├── WPSV4.6.0.TAR.gz                 (4.4 MB)
│   ├── jasper-1.900.1.tar.gz            (1.2 MB)
│   ├── ARWpost_V3.tar.gz               (192 KB)
│   └── geog_high_res_mandatory.tar.gz  (2.6 GB)
├── data/
│   ├── edgar_2022/                      (2.9 GB) EDGAR v8.1 AP tahun 2022 saja
│   │   │                                reusable CAMx & WRF-Chem; 71 zip
│   │   ├── BC/    bkl_{AGRICULTURE,BUILDINGS,FUEL_EXPLOITATION,IND_COMBUSTION,
│   │   │              IND_PROCESSES,POWER_INDUSTRY,TRANSPORT,WASTE}_emi_nc.zip
│   │   ├── CO/  NH3/  NMVOC/  NOx/      (masing-masing 8 sektor)
│   │   ├── OC/                          (7 sektor; IND_PROCESSES tak ada)
│   │   └── PM10/  PM2.5/  SO2/          (masing-masing 8 sektor)
│   │                                    tiap zip = 1 member v8.1_FT2022_AP_..._2022_...nc
│   └── waccm/                           (per-episode, manual) waccm-*.nc
├── camx_run/                            salinan referensi run CAMx
│   ├── run_camx.sh   case.conf   edgar_to_camx.py
├── namelist_templates/                  (Tahap C) template WRF "CAMx-safe"
│   ├── README.md                        aturan CAMx-safe + cara pakai + peta case.conf
│   ├── d01_9km_d02_3km/  namelist.wps + namelist.input   (rasio 3, dt 45 s)
│   ├── d01_5km_d02_1km/  namelist.wps + namelist.input   (rasio 5, dt 25 s)
│   └── d01_3km_d02_1km/  namelist.wps + namelist.input   (rasio 3, dt 15 s)
├── docs/
│   ├── TROUBLESHOOTING.md               rekap semua bug/fix build+run
│   └── STRUCTURE.md                     berkas ini
└── tools/
    ├── fetch_offline_tarballs.sh        isi src_tarballs (salin dari ~/Build_WRF / wget)
    ├── edgar_slim_2022.py               bikin EDGAR 2022 ramping (65 GB -> 2.84 GB)
    ├── verify_kit.sh                    cek kelengkapan+integritas sebelum tar
    └── compact_wrf.ps1                  susutkan D:\WSL\Debian\ext4.vhdx (util disk)
```

Backup: `tar -cf /mnt/d/WRF-Kit.tar -C /mnt/c BuildWRF`  (isinya sudah termampat,
tak perlu gzip lagi).

---

## B. Hasil instalasi — `~/Build_WRF/`  (setelah `bash BuildWRF4.6.1Gacor.bash -all`)

```
~/Build_WRF/
├── LIBRARIES/
│   ├── grib2/                    jasper terpasang (lib/libjasper.a, include/, bin/)
│   └── jasper-1.900.1/           pohon build jasper
│
├── WRF-4.6.1-ARW/
│   ├── main/                     wrf.exe  real.exe  ndown.exe  tc.exe
│   ├── run/                      <- jalankan WRF: namelist.input, *.TBL, RRTMG_*,
│   │                               ozone*, link exe, wrfout_d0*
│   ├── test/em_real/             (alternatif run dir)
│   ├── dyn_em/ phys/ share/ frame/ chem/ var/   (sumber)
│   ├── external/ arch/ inc/ tools/ Registry/
│   └── configure.wrf  compile  clean  configure  Makefile
│
├── WPS-4.6.0/
│   ├── geogrid.exe -> geogrid/src/geogrid.exe
│   ├── ungrib.exe  -> ungrib/src/ungrib.exe
│   ├── metgrid.exe -> metgrid/src/metgrid.exe
│   ├── geogrid/  GEOGRID.TBL, src/
│   ├── ungrib/   Variable_Tables/ (Vtable.GFS dll), src/
│   ├── metgrid/  METGRID.TBL, src/
│   ├── util/     link_grib.csh, g1print/g2print, plotgrids...
│   └── namelist.wps  configure.wps  compile  clean
│
├── WRFDA-4.6.1/                  (tarball WRF diekstrak lagi, dibangun 'wrfda')
│   ├── var/
│   │   ├── build/                da_wrfvar.exe  da_update_bc.exe
│   │   │                          gen_be_stage0_wrf..gen_be_diags.exe
│   │   │                          da_verif_*.exe  da_bias_*.exe  (+~43 exe)
│   │   ├── run/                  <- folder kerja 3DVAR: be.dat.cv3, LANDUSE.TBL,
│   │   │                          da_wrfvar.exe & da_update_bc.exe (ter-link)
│   │   ├── obsproc/              obsproc.exe, obserr.txt, namelist.obsproc*, src/
│   │   ├── scripts/gen_be/       gen_be_wrapper.ksh, susunWRFOUT, fc/ (GEN_BE)
│   │   ├── da/                   (sumber WRFDA)
│   │   └── test/tutorial/        template namelist
│   ├── main/ phys/ share/ ...    (sumber WRF)
│   └── configure.wrf  compile  clean
│
├── WPS_GEOG/                     data statik geografi (~29 GB terekstrak)
│   ├── topo_gmted2010_30s/  modis_landuse_20class_30s/  soiltype_*  albedo_*
│   └── ... (puluhan dataset)
│
├── ARWpost/
│   ├── ARWpost.exe
│   ├── namelist.ARWpost
│   ├── src/                      (configure.arwp, Makefile, sumber)
│   ├── util/                     cbar.gs & skrip GrADS
│   └── configure  compile  clean
│
├── WRF-CAMx/                     <-- akar CAMx (CAMXROOT)
│   ├── src/
│   │   ├── src.v7.32/            CAMx.v7.32.noMPI.NCF4.gfortran (+ CAMx/, IO_NCF/, ...)
│   │   ├── v7.32.specific.inputs/
│   │   │   ├── inputs/           CAMx7.32.chemparam.CB6r4_CF3_COMPLX (+ varian)
│   │   │   └── runfiles/         contoh *.job
│   │   ├── wrfcamx_v5.2/         src/wrfcamx (+ mrcgeo.f90, readwrf.f90...)
│   │   ├── src_v3.1/             o3map (O3MAP)
│   │   ├── tuv4.8.camx7.30/      src/tuv + DATAE1/ DATAJ1/ (symlink)
│   │   └── mozart2camx_v4.2/     src/mozart2camx_CB6r4_CF__WACCM
│   ├── run/                      <- folder kerja simulasi (diisi run_camx.sh)
│   │   ├── met/                  camx.{lu,3d,2d}.d0*.nc, camx.kv.d0*.YSU
│   │   ├── emiss/                emiss.d0*.nc, edgar.log
│   │   ├── o3col/                o3map.*, o3map.log
│   │   ├── photo/                tuv.*, tuv_diag
│   │   ├── icbc/                 bc.d01.nc, ic.d01.nc, tc.d01.nc, mozart.log
│   │   ├── outputs/              CAMx.<case>.*.avrg.grd0*.nc (+depn/inst/mass/diag)
│   │   └── CAMx.in               (ditulis run_camx.sh tiap run)
│   ├── run_camx.sh               <- orkestrator (dari kit)
│   ├── case.conf                 <- config (TIDAK ditimpa kalau sudah ada)
│   ├── edgar_to_camx.py          <- konverter EDGAR
│   └── namelist_templates/       <- template namelist WRF CAMx-safe (dari kit)
│
└── (tarball tersimpan: WRFV4.6.1.tar.gz, WPSV4.6.0.TAR.gz, ARWpost_V3.tar.gz,
     geog_high_res_mandatory.tar.gz; jasper di LIBRARIES/)
```

**Catatan:**
- Subset opsi: `-arw` = WRF+WPS+GEOG; `-wrfda` = +WRFDA; `-arwpost` = ARWpost saja;
  `-camx` = WRF-CAMx saja; `-all` = semuanya.
- `run/` CAMx kosong tepat setelah build; terisi saat `run_camx.sh` dijalankan.
  Pola opsional `WRF-CAMx/run_otomatis/` = deploy manual terpisah agar kasus baru
  tak menimpa hasil `run/` lama.
- Data EDGAR & WACCM tetap di kit (`C:\BuildWRF\data\`), TIDAK disalin ke
  `~/Build_WRF`; `case.conf` menunjuk ke sana via `EDGAR_DIR` & `WACCM_FILE`.
- Re-run aman: `src/` CAMx lama -> `src-old-<ts>` (ekstraksi selalu segar);
  WRF/WPS/WRFDA lama -> `*-old`; `case.conf` tak pernah ditimpa.
- Yang disentuh sehari-hari: `WRF-4.6.1-ARW/run/`, `WPS-4.6.0/`,
  `WRFDA-4.6.1/var/run/`, `WRF-CAMx/` (`case.conf` + `run_camx.sh`).
