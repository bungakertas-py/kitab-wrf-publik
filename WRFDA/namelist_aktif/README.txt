Config WRFDA AKTIF = kondisi server terakhir (kasus karhutla Kalimantan, analisis 2026-09-17_00, domain simetris d01 357x373).
Dipasang pasca_install.sh sebagai config aktif:
  namelist.input.wrfda_d01 -> ~/Build_WRF/WRFDA-4.6.1/var/run/namelist.input   (3DVAR d01, cv_options=3, be.dat=be.dat.cv3)
  parame.in                -> ~/Build_WRF/WRFDA-4.6.1/var/run/parame.in        (da_update_bc)
  namelist.obsproc         -> ~/Build_WRF/WRFDA-4.6.1/var/obsproc/namelist.obsproc
Versi Senyar (contoh modul S2) tetap ada di ../namelist_senyar dan ikut dipasang sebagai *.senyar.
cu_physics=16 di sini tidak berpengaruh pada 3DVAR CV3 (skema cumulus hanya dipakai model); boleh disamakan 3.
Kasus baru: ganti tanggal/jendela & domain sesuai tabel di PANDUAN_RUN.txt bagian 9 (atau CATATAN.txt Variasi_Namelist).
