# kondisi_vm — potret konfigurasi server

Sumber: `audit_wrf-ras_20261230_0457.tar.gz` (dibuat `audit_server.sh` di server; jam di nama file = jam server).
Disalin: 2026-12-30 11:59 WIB oleh `WRF-ALL/tools/salin_kondisi_vm.sh`, 137 file.

- Path di sini = path relatif `$HOME` server, mis. `Build_WRF/WRF-Hydro-5.3.0-offline/run/namelist.hrldas`
  = `~/Build_WRF/WRF-Hydro-5.3.0-offline/run/namelist.hrldas` di server.
- Isi APA ADANYA, termasuk cadangan (`.lama`, `.bawaan`), KECUALI baris yang mengandung TOKEN, SECRET,
  PASSW, API_KEY, ghp_, github_pat_ dibuang oleh audit (mis. baris contoh `.netrc` di `DATA/imerg/unduh_imerg.py`).
- Versi lengkap & terdokumentasi skrip/namelist ada di folder kit (`WRF-ALL/`, `Variasi_Namelist/`).
- Memulihkan satu file ke server: `scp kondisi_vm/<path> user@IP:~/<path>`.
- `LAPORAN_AUDIT.txt` = versi compiler/MPI/netCDF, paket apt, struktur folder, executable, isi DATA.
- Jangan disunting di sini; jalankan audit ulang lalu skrip ini lagi.
