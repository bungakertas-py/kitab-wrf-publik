Data vegetasi fire_emis (WRF-Chem) -- STATIS, cukup sekali untuk semua studi kasus.
Sumber : https://www.acom.ucar.edu/Data/fire/ -> "vegetation data files used in creating WRF-Chem gridded emissions"
         (formulir ACOM; diunduh 23 Des 2026 sebagai fire_emis_input.tar 128 MB, disimpan di sini per file).
Isi    : tempfor/tropfor/shrub/grass_from_img.nc.tgz (12-48 MB; masing-masing jadi .nc 3,7 GB -> total ±15 GB).
Pasang : otomatis oleh pasca_install.sh tahap 3b -> ~/DATA/finn (= fire_directory di fire.inp).
         Manual: for t in tempfor tropfor shrub grass; do tar xzf ${t}_from_img.nc.tgz -C ~/DATA/finn; done
Repo   : per file < 50 MB -> muat di GitHub biasa. JANGAN commit .nc hasil ekstrak (3,7 GB). Repo harus PRIVATE.
