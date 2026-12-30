# WRF-Chem (upgrade EDGAR 2010 → 2022)

Bab [soon] KITAB WRF. Skrip **dev** toolchain WRF-Chem (belum dibakukan ke
`../WRF-ALL/BuildWRF4.6.1Gacor.bash` — sengaja terpisah dulu; opsi `-chem` di
main script baru kerangka: WRF-Chem core + geog + PREP-CHEM lama).

## Kasus (PIVOT 2026-07-11)
- **Episode:** 13–16 Agustus 2023 (kemarau + El Niño = puncak polusi).
- **Domain:** Jakarta 2-domain nested (reuse template `../WRF-ALL/namelist_templates/d01_9km_d02_3km/`).
- **Mekanisme:** MOZCART (**chem_opt = 112** — CONFIRMED, bukan 301/RACM). Naik ke
  201 MOZART-MOSAIC nanti (gas MOZART sama → speciation VOC dipakai ulang).
- **IC/BC kimia:** pakai **mozbc + WACCM** (`have_bcs_chem=.true.`) — supaya adil
  dibanding CAMx yang juga IC/BC dari WACCM.
- **Tujuan:** BANDINGKAN WRF-Chem vs CAMx (CAMx di-run-ulang utk episode sama).
- `data_yrs_offset = 1` (sim 2023 − EDGAR 2022); bulan LAI MEGAN = 8 (Agustus).

## Alur (dikonfirmasi)
```
WPS (tukar GEOGRID.TBL → GEOGRID.TBL.ARW_CHEM)
  → real.exe (chem_opt=0)         → wrfinput_d0X + wrfbdy_d01 (met+grid saja)
  → anthro_emis < mozcart.inp     → wrfchemi_00z/12z_d0X  (auxinput5)
  → megan_bio_emiss < bioemis.inp → wrfbiochemi_d0X       (auxinput6)
  → mozbc < mozbc.inp             → update wrfinput/wrfbdy (IC/BC kimia)
  → wrf.exe (chem_opt=112, emiss/bio on) → wrfout
  → ARWpost
```
`real.exe` dijalankan **sebelum** emisi disiapkan (chem_opt=0) supaya
anthro_emis/megan mendapat grid dari `wrfinput`.

## Isi folder — skrip dev

### Build toolchain (urut, jalankan di box `Debian-WRF`)
| # | Skrip | Hasil | Catatan |
|---|-------|-------|---------|
| 0 | `recon_wrfchem.sh` | (read-only) peta box | opsional, cek registry.chem |
| 1 | `build_wrfchem.sh` | `WRF-4.6.1-CHEM/main/{real,wrf}.exe` | perlu `apt install flex bison` dulu; ~70 mnt |
| 2 | `build_anthro_emis.sh` | `.../anthro_emiss/src/anthro_emis` | unduh repo NCAR sekalian |
| 3 | `build_megan_bio_emiss.sh` | `.../megan_bio_emiss/megan_bio_emiss` | repo dari langkah 2 |
| 4 | `build_mozbc.sh` | `.../mozbc/mozbc` | **BARU (pivot)**; repo dari langkah 2 |
| ✓ | `verify_chem_toolchain.sh` | ringkasan OK/GAGAL/WARN | jalankan kapan saja |

### Template namelist (siap-pakai, edit blok "EDIT PER KASUS")
- `mozcart.inp` — anthro_emis (EDGAR-2022 → MOZART, 20 spp incl NO). Set
  `data_yrs_offset=1`, `start_output_time` bulan Agustus.
- `bioemis.inp` — megan_bio_emiss (MEGAN). Set `start/end_lai_mnth = 8`.
- `mozbc.inp` — **BARU**; IC/BC WACCM → WRF-Chem. ⚠ verifikasi `spc_map`
  vs `ncdump -h` file WACCM + contoh .inp bawaan repo.

### Data & converter
- `edgar_to_wrfchem.py` — EDGAR v8.1 2022 → 20 file `EDGAR_2022_emi_*.0.1x0.1.nc`
  (format HTAP-MOZART global 0.1°, aset reusable). Env `EDG_*`.
- `download_megan_data.sh` — unduh + extract `megan.data.tar.gz` (~28 GB).
  ⚠ extract ke `/mnt/c` dulu (aturan pasca-insiden disk), baru salin.

### Helper diagnosa (bisa diabaikan)
`_check_toolchain.sh`, `_diag_build.sh`, `_verify_chem.sh`, `_probe_*.sh`,
`_check_conv.py`, `_check_megan_url.sh`, `_peek_megan_tar.sh`,
`_test_mozcart_parse.sh` — dipakai saat membangun toolchain; bukan alur utama.

## Status (2026-07-12)
- **Tahap 1 (toolchain) SELESAI & verified:** WRF-4.6.1-CHEM, anthro_emis,
  megan_bio_emiss. **mozbc = build_mozbc.sh baru (belum dijalankan user).**
- **Emisi antropogenik:** 20 file EDGAR-2022-MOZART sudah jadi.
- **PENDING:** (a) build mozbc; (b) data MEGAN extract-ulang (3 file sisa) +
  set bulan 8; (c) **met GFS/FNL + WACCM utk 13–16 Agu 2023 belum diunduh**;
  (d) Tahap 2 (run) — TERBLOKIR sampai ada target tulis andal (enclosure baru).

Detail & sejarah keputusan: memory `project-wrfchem-upgrade`,
`wrfchem-vhdx-disk-failure`, `camx-automation`.
