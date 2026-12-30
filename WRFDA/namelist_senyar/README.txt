Run Siklon Senyar (WRF-ARW 4.6.1 / WPS 4.6.0 / WRFDA 4.6.1), diekstrak dari modul S1 (recap.tex) & S2 (S2-WRFDA.tex), Des 2026.
Dipasang otomatis oleh WRF-ALL/pasca_install.sh (bagian WRFDA Senyar):
  namelist.wps               -> ~/Build_WRF/WPS-4.6.0/namelist.wps.senyar    (namelist.wps aktif = WRF-Chem)
  namelist.input             -> ~/Build_WRF/WRF-4.6.1-ARW/run/namelist.input (model, Modul 1)
  namelist.obsproc           -> ~/Build_WRF/WRFDA-4.6.1/var/obsproc/namelist.obsproc  (S2 5.2, analisis 2025-11-24 00Z)
  namelist.input.wrfda_d01   -> ~/Build_WRF/WRFDA-4.6.1/var/run/namelist.input       (S2 5.4, 3DVAR d01, cv_options=3)
  parame.in                  -> ~/Build_WRF/WRFDA-4.6.1/var/run/parame.in            (S2 5.4, da_update_bc)
  forecast_one_init.py       -> ~/Build_WRF/genbe/forecast_one_init.py               (S2 5.5.4, Track B)
Potongan edit (dipakai saat run, tidak dipasang): domains_d02.snippet (3DVAR d02),
  genbe_share.snippet + genbe_time_control.snippet (forecast GEN_BE init 2025111700).
Domain: Mercator d01 9 km 201x201 + d02 3 km 202x202 (i/j 67), 24-27 Nov 2025, GFS siklus 2025112300 f024-f096.
Output run Senyar lama (be.dat cv7, wrfout) hilang bersama disk D:; data diunduh ulang lewat skrip ~/DATA.
