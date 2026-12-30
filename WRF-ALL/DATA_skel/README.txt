~/DATA  — data masukan WRF / WRFDA / CAMx / WRF-Chem (di filesystem Linux, BUKAN /mnt/c)
  unduh_data_wrf.sh    mesin unduh serba-guna (tanpa argumen = menu interaktif)
  gfs/                 met GFS untuk WPS (S1, Senyar)                  -> cd gfs && bash unduh.sh
  genbe_gfs/           GFS untuk forecast seri GEN_BE (S2)             -> bash unduh.sh
  genbe_fc/            hasil forecast seri GEN_BE (modul S2 terbaru)   -> bukan unduhan
  obs/upper/           little_r upper-air untuk OBSPROC (S2)           -> bash unduh.sh
  obs/surface/         little_r surface                                -> bash unduh.sh
  WACCM/               IC/BC CAMx & Chem (mozbc). ±1 thn terakhir TANPA form: bash unduh.sh lalu python3 gabung_waccm.py --bbox S N W E ; lebih lama: form (TUTORIAL_WACCM.txt)
  finn/                emisi kebakaran harian FINN (fire_emis WRF-Chem, ±Mei 2026 ke depan) -> bash unduh.sh ; baca README.txt
  dem/                 DEM FABDEM 30 m untuk pra-proses GIS WRF-Hydro  -> python3 unduh_dem.py geo_em.d03.nc  (atau --bbox S N W E ; --cek)
  OMI/                 kolom ozon OMI harian untuk O3MAP CAMx (modul manual)   -> bash unduh.sh --mulai YYYYMMDD --sampai YYYYMMDD (run_camx.sh otomatis juga bisa)
  megan/               data MEGAN (±28 GB; 4 file sudah dari kit)      -> bash unduh_megan.sh (melewati file yg sudah utuh)
  edgar_2022/          EDGAR v8.1 AP 2022 mentah (71 zip, 3 GB)        -> dipindah dari kit; dipakai CAMx (EDGAR_DIR) & converter chem
  EDGAR2022_MOZART/    emisi EDGAR siap anthro_emis (5,8 GB)           -> dibuat converter di tahap chem
File unduhan yang sudah lengkap dilewati; unduhan terputus dilanjutkan saat perintah diulang.
