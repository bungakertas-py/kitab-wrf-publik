FINN = Fire INventory from NCAR: emisi kebakaran harian per titik api (satelit MODIS+VIIRS), input fire_emis.
Rantai: FINN .txt -> fire_emis < fire.inp (baca grid wrfinput) -> wrffirechemi_d0X_<tanggal> (per jam)
        -> wrf.exe dg biomass_burn_opt=2 (MOZCART) + auxinput7 + plumerisefire_frq.

Unduh:  bash ~/DATA/finn/unduh.sh --mulai 20260914 --sampai 20260920     (atau tanpa argumen = interaktif)
File :  FINNv2.9.1_NRTmodvrs_MOZART_YYYYMMDD.txt.gz  (kolom: DAY,POLYID,FIREID,GENVEG,LATI,LONGI,AREA,BMASS,CO2,CO,...,PM25,OC,BC,...)
        fire_emis membaca .txt biasa -> sebelum dipakai: gunzip -k FINNv2.9.1_NRTmodvrs_MOZART_202609*.txt.gz
Speciasi "MOZART" FINN v2.x = MOZART-T1 -> petakan ke spesies MOZCART di glb2fire_map fire.inp
        (contoh repo: .../fire_emiss/run/example_finn2_mozT1_*.inp).

Ketersediaan (cek 22 Des 2026):
  - NRT v2.9.1 : https://www.acom.ucar.edu/acresp/MODELING/finn_emis_txt/FINN2.9/txt/  (2026-05-01 .. 2026-12-19)
  - NRT v2.5.1 : .../finn_emis_txt/FINN2nrt_2026/  (2026-01-01 .. 2026-08-28), tidak dipakai skrip
  - Arsip v2.5 2002-2025 (file tahunan): https://gdex.ucar.edu/datasets/d312009/  (manual)
  - Arsip v2.9.2 : https://gdex.ucar.edu/datasets/d555105/

WAJIB untuk WRF (sekali, statis): 4 file fraksi vegetasi di folder ini (= fire_directory fire.inp):
  tempfor_from_img.nc  tropfor_from_img.nc  shrub_from_img.nc  grass_from_img.nc
  fire_emis (is_wrf) SELALU membacanya (src/fire_srf_types.f90: plant_type) -> tanpa ini berhenti:
  "fire_srf_types: Failed to open .../tempfor_from_img.nc ... STOP netcdf error".
  SUDAH ADA DI KIT: BuildWRF/WRF-ALL/data/finn_veg/*.nc.tgz -> dipasang otomatis pasca_install.sh tahap 3b (±15 GB).
  Sumber asli (bila kit hilang): https://www.acom.ucar.edu/Data/fire/ -> "vegetation data files used in creating
  WRF-Chem gridded emissions" (FORMULIR: nama/institusi/email; tidak ada link langsung, tidak di GitHub NCAR).
