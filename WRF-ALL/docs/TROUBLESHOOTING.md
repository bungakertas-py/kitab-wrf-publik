# TROUBLESHOOTING — WRF / WPS / WRFDA / ARWpost / CAMx

Rekap **semua** kendala compile/configure/run yang kita temui, beserta akar
masalah & perbaikan. Semua fix ber-kode `[FIX-*]`, `[ARWPOST-FIX-*]`,
`[CAMX-FIX-*]` **sudah diotomatiskan** di `BuildWRF4.6.1Gacor.bash` (build) dan
`camx_run/run_camx.sh` (run) — dokumen ini rujukan bila mau paham/perbaiki manual.

Lingkungan acuan: **Debian 13 (trixie), gfortran/gcc 14, netCDF apt** (C & Fortran
terpisah: `libnetcdf` + `libnetcdff` di `/usr/lib/x86_64-linux-gnu`), HDF5 serial.
Aturan umum gcc≥14: implicit-int/-function & incompatible-pointer jadi ERROR;
argument type-mismatch jadi ERROR (butuh `-fallow-argument-mismatch`).

---

## 1. WRF-ARW (em_real)

| Gejala | Sebab | Fix |
|---|---|---|
| `Type mismatch` / `Rank mismatch` saat compile | gfortran≥10 memperketat argumen | **Otomatis** oleh `configure.wrf` WRF 4.6.1 (FCCOMPAT auto-sisip `-fallow-argument-mismatch -fallow-invalid-boz` saat deteksi gcc≥10). Tak perlu sed manual. |
| netCDF tak ketemu / `-lnetcdff` | path Debian multiarch | `sed` `$NETCDF/lib` → `$NETCDF/lib/x86_64-linux-gnu`; `NETCDF=/usr`. |

Verifikasi: `WRF-4.6.1-ARW/main/wrf.exe` & `real.exe` ada.

## 2. WPS (geogrid/ungrib/metgrid)

| Gejala | Sebab | Fix |
|---|---|---|
| `ungrib.exe` TIDAK terbentuk, `cannot find -ljasper (ignored)` | Jasper 1.900.1 gagal build di gcc≥14 (implicit-int dll → `libjasper.a` tak jadi) | **[FIX-1]** build Jasper dg `CFLAGS="-O2 -fcommon -fpermissive"`. |
| `metgrid` lapor **"Successful"** TAPI `met_em` cuma ~16 KB tanpa data; nanti `real.exe` → *"Could not find matching time"* | gfortran≥13/14 + flag `-O` meng-optimasi `NUM_FIELDS` (tak terinisialisasi) jadi 0 | **[FIX-2]** hapus `-O` dari `FFLAGS`/`F77FLAGS` di `configure.wps`. |

Pelajaran: **jangan percaya "Successful", cek UKURAN met_em (~20 MB), bukan cuma pesan.**

## 3. WRFDA (3DVAR / OBSPROC / da_update_bc / gen_be)

| Gejala | Sebab | Fix |
|---|---|---|
| `da_wrfvar.exe` link OK tapi **utilitas** (`da_update_bc`, `gen_be_*`, `da_verif_*`) gagal `undefined reference to nf_inq_varid_/ncopn_` | `LIB_EXTERNAL` di `configure.wrf` WRFDA tak menyertakan `-lnetcdff` (hanya `-lwrfio_nf`+hdf5); `grep -c lnetcdff configure.wrf`=1 (di NETCDF4_DEP_LIB) TAK cukup | **[FIX-3]** proaktif: `sed 's#-lwrfio_nf#-lwrfio_nf -L/usr/lib/x86_64-linux-gnu -lnetcdff -lnetcdf#' configure.wrf`. |
| argument mismatch WRFDA | gfortran≥10 | **Otomatis** (FCCOMPAT, sama seperti WRF). Fallback manual: tambah `-fallow-argument-mismatch` ke FCFLAGS. |

Catatan: source WRFDA ada DI DALAM tarball WRF (`var/`), tak perlu unduh terpisah.
Verifikasi: `WRFDA-4.6.1/var/build/{da_wrfvar.exe,da_update_bc.exe}`, `var/run/be.dat.cv3`.

### 3b. GEN_BE (cv7, tahap lanjut)
- `#!/bin/ksh` → `sudo apt-get install -y ksh`.
- `WRFVAR_DIR` di `gen_be_wrapper.ksh` masih path NCAR `/glade/...` → ganti `$HOME/Build_WRF/WRFDA-4.6.1`.
- `FC_DIR` typo `var/script/gen_be/fc` (tunggal) → `var/scripts/gen_be/fc` (jamak).
- `be.dat` asli ada di subfolder `gen_be5_cv7/working/be.dat`.
- **`NL_CV_OPTIONS` harus di-set 7** (default 5) — nama folder `gen_be5_cv7` menyesatkan.
- **BE cv5/cv7 TERIKAT GRID** (`ni,nj,nk = e_we-1,e_sn-1,e_vert-1`): be.dat cv7 d01 TAK bisa untuk d02 → d02 pakai `be.dat.cv3` (cv_options=3). Hanya cv3 grid-independent.
- be.dat = big-endian. NMC butuh 14 init (maju 12 jam, 00Z & 12Z), tiap valid-T pasangan fcst 24j vs 12j.

## 4. ARWpost V3.1 (pasca-pemroses → GrADS)

Nama config = **`configure.arwp`** (bukan `.arwpost`). Fix #1/#2 SETELAH `./configure`
(configure menimpanya); `src/Makefile` statis (fix #3 permanen). `NETCDF=/usr` wajib.

| Gejala | Sebab | Fix |
|---|---|---|
| `Type/rank mismatch` compile | gfortran≥10 | **[ARWPOST-FIX-1]** tambah `-fallow-argument-mismatch -fallow-invalid-boz` ke `FFLAGS`&`F77FLAGS` di `configure.arwp`. |
| **`Invalid character in name`** + bocoran `/* ... wchar_t ... */` di `.f`; hanya kena `.F90` (huruf besar) | gcc14 auto-sisip `stdc-predef.h`; baris `CPP = /lib/cpp -C ...` (`-C`=simpan komentar C) → komentar `/* */` bocor ke Fortran | **[ARWPOST-FIX-2]** buang `-C`: `sed 's#/lib/cpp -C #/lib/cpp #' configure.arwp`. |
| `undefined reference nf_*` saat link | netCDF C/Fortran terpisah | **[ARWPOST-FIX-3]** `sed 's#-lnetcdf\b#-L/usr/lib/x86_64-linux-gnu -lnetcdff -lnetcdf#' src/Makefile`. |

Pelajaran: `cannot find *.o` saat LINK = gejala lanjutan; baca `Error 1` paling ATAS
(itu `.o` gagal dibuat saat compile karena #2). Urutan bersih: `./clean -a` →
`./configure` → 3 fix → `./compile`.

---

## 5. CAMx v7.32 inti + 4 alat bantu (compile)

| Kode | Gejala/Sebab → Fix |
|---|---|
| **[CAMX-FIX-1]** | `Makefile` `NCF_INST=/usr/local/netcdf` → `/usr` (netCDF apt). |
| **[CAMX-FIX-2]** | gfortran≥10 tolak type-mismatch → tambah `-fallow-argument-mismatch` (inti + WRFCAMx/O3MAP/TUV/MOZART). |
| **[CAMX-FIX-3]** | **BUG SUMBER** `CAMx/pnt_update.f`: `abs(hstk(n) .LT. 0.01` kurang kurung → `abs()` bungkus logika → perbaiki jadi `abs(hstk(n)) .LT.`. |
| **[CAMX-FIX-4]** | Compile **noMPI SERIAL** (`make COMPILER=gfortran NCF=NCF4_C`); JANGAN `gfortranomp` (OpenMP pecah ISORROPIA); pakai HDF5 **serial**. |
| **[CAMX-FIX-5]** | Helper pilih compiler dg **mengedit baris `FC`/`F90`** (tak ada target `make gfortran`). |
| **[CAMX-FIX-6]** | Ekstrak sumber SEGAR tiap jalan; JANGAN `make clean` di pohon segar (`rm *.o` tanpa `-f` error). |
| **[CAMX-FIX-7]** | O3MAP arsip **TARBOMB** → ekstrak jadi `src_v3.1/`, makefile huruf kecil. |
| **[CAMX-FIX-8]** | MOZART target = **`make CB6r4_CF__WACCM`** (bukan `make`), butuh `-J$(MOD_DIR)`. |
| **[CAMX-FIX-9]** | MOZART `F90_OPTS` PGF terbelah 3 baris → timpa 1 baris gfortran sebelum `PROGRAM=`. |
| **[CAMX-FIX-10]** | **BUG SUMBER** MOZART `IO_NCF/ncf_set_tstep.f`: `date_now` tak di-update di loop → TFLAG BC beku setelah hari-1 → sisipkan `date_now = this_date`. |
| **[CAMX-FIX-11]** | Verifikasi via **eksistensi executable** (warning Rank/Type tak berbahaya; hanya `Error:` yang menghentikan make). |

## 6. CAMx — masalah RUN (tropis/proyeksi/nest) → di `run_camx.sh`

| Kode | Gejala/Sebab → Fix |
|---|---|
| **[CAMX-FIX-12]** | O3MAP floor ozon **250 DU** (asumsi lintang-menengah) menolak kolom tropis/ekuator nyata (~210–260 DU) → `No Ozone Data ... Stopping`. Turunkan 250→**200** di `TOMSprep.f`(2×)+`o3map.f`(3×). |
| **[CAMX-FIX-13]** | **BUG SUMBER** MOZART2CAMx: proyeksi **MERCATOR** (iproj=5) ditolak `Invalid projection type: 5`. Port subroutine `mrcgeo` (dari WRFCAMx) + cabang `iproj==5` + `gdtyp==7` + salin `mrcgeo.f90` + OBJ Makefile. |
| **[CAMX-FIX-14]** | CAMx core `readpht.f` hardcode kolom ozon **250–600 DU** → `STOP 7005` domain tropis (ref TUV 225–255). Turunkan 250→**200** + perbaiki cetak REAL (`(a,a)`→`f8.1`). Pasangan [CAMX-FIX-12]. |
| **[CAMX-FIX-15]** | MOZART2CAMx `hours_to_run`: `nhours_met=NSTEPS` (cacah record) dianggap JAM → met **non-per-jam** (mis. 3-jam-an, 25 rec=72h) dikira 24h → BC cuma 1 hari → `STOP NCF_CHK_TSTEP`. Hitung span pakai atribut `TSTEP` met (`met_dt_hr`); backward-compatible (per-jam → `met_dt_hr=1`). |
| nest-buffer | CAMx harap d02 met/emiss **buffered +2 sel** (`dims=interior*mesh+2`, `origin=interior_SW − dx_fine`). `run_camx.sh` hitung `D02B_SW=D02_SW−D02_DX`, `D02B_NX=D02_NX+2` untuk WRFCAMx d02 & EDGAR d02; indeks nest CAMx.in tetap interior. |
| pipe kolom-20 | O3MAP/TUV/MOZART stdin format `(20x,a)` → `|` HARUS di kolom 20 (printf `%-19s|%s`); TAB merusak (dihitung 1 char). |
| CAMx.in | Output species `POA`→**`HOA`** (COMPLX-SOA); `Inline_Ix_Emissions='BYPASS'` (iodine CB6r4); `Diagnostic_Error_Check .true.`(cek)→`.false.`(run). |
| grid WRFCAMx | proyeksi pakai **STAND_LON** (bukan CEN_LON); windowing `SW=SW_WRF+N·DX` (integer); auto dari origin yang DICETAK WRFCAMx (toleransi align 0.01 sel). |
| MOZART umum | ONE run `ProcessDate=hari met pertama` menutup seluruh periode (bukan per-hari+concat); `rm -f` output MOZART dulu (output-exists→STOP 7001); IC/BC master-grid d01 saja; WACCM **wajib** punya `P0/hyam/hybm`. |

---

## 7. WRFDA — masalah RUN

- **metgrid `-O`** (lihat #2) muncul sebagai `met_em` 16 KB → `real.exe` "Could not find matching time".
- **Vtable** harus di-link manual: `ln -sf ungrib/Variable_Tables/Vtable.GFS Vtable`.
- **Tanggal namelist**: edit yang DIBACA WPS (`~/Build_WRF/WPS-4.6.0/namelist.wps`), bukan salinan Windows.
- **be.dat vs cv_options** harus cocok (cv3↔be.dat.cv3; cv7↔be.dat cv7 grid d01). Salah → header sampah, fatal.
- **date GNU coreutils 9.7**: `date -d "...00:00 + 24 hours"` salah baca `+24` sbg zona → sisipkan `UTC`: `date -u -d "... UTC + 24 hours"`.
- **Urutan wajib**: metgrid → real (menimpa wrfinput/wrfbdy) → DA → wrf. Jangan DA sebelum real penuh.

## 8. Disk (WSL ext4.vhdx)
`rm` di Linux langsung bebas ruang tapi **vhdx tak auto-menyusut**. Menyusutkan
WAJIB dari Windows Administrator: fstrim → `wsl --shutdown` → `diskpart` (`attach
readonly` + `compact vdisk`). Lihat `compact_wrf.ps1` (di C:\WRFDA).
