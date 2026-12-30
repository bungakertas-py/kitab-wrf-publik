VARIASI_NAMELIST -- domain SIMETRIS rasio 3 (gaya Kalimantan) dalam beberapa skala
Terpasang di ~/Build_WRF/Variasi_Namelist (oleh pasca_install.sh). Sumber: kit BuildWRF/Variasi_Namelist.

Aturan desain (sama untuk semua variasi):
  Mercator, pusat = ref_lat/ref_lon (truelat1 = ref_lat, stand_lon = ref_lon); d02 tepat di TENGAH d01,
  margin sama di 4 sisi; rasio 3; proporsi d01:d02 = Kalimantan (margin = 0,64 x lebar d02 dalam sel d01);
  time_step = 5 x dx d01 (km); dx d01 <= 4 km -> tanpa cumulus -> chem_conv_tr 0 (aturan cu_diag WRF-Chem).

Folder                 d01                d02                 cakupan d02            RAM WRF-Chem
1_pulau_kalimantan     9 km  357x373      3 km  469x517       seluruh Borneo + laut   ±105 GB
2_provinsi_kalteng     9 km  163x154      3 km  229x202       Kalimantan Tengah       ±20 GB
3_kota_palangkaraya    3 km   93x93       1 km  121x121       Palangka Raya ±120 km   ±6 GB
4_banjir_jakarta       3 km  104x104      1 km  136x136       Jabodetabek (DAS Ciliwung/Cisadane/Bekasi) -- WRF-Hydro, templat _dasar_hydro (Noah-MP, tanpa &chem)
     salinan langsung: namelist.wps.banjir_jakarta + namelist.input.banjir_jakarta (kasus banjir Jakarta 22-24 Jan 2026; run 21 Jan 00Z - 24 Jan 00Z)
Detail tiap variasi (sudut, nilai OBSPROC/WRFDA, kotak WACCM): CATATAN.txt di foldernya.

Pakai:  cp <variasi>/namelist.wps ~/Build_WRF/WPS-4.6.0/
        cp <variasi>/namelist.input ~/Build_WRF/WRF-4.6.1-CHEM/run/      (atau run ARW)
        lalu ganti TANGGAL saja (start/end, run_days); domain sudah konsisten di kedua file.
Buat variasi baru di mana pun (provinsi/kota lain):
        python3 buat_domain.py NAMA --bbox S N W E --tepi 0.5 --dx2 3          # dari kotak wilayah
        python3 buat_domain.py NAMA --pusat LAT LON --ukuran-d02 WE_KM SN_KM --dx2 1
_dasar/ = templat (namelist server saat ini); semua opsi selain domain/time_step/radt/cumulus ikut dari sini.
Batas provinsi Kalteng & pusat Palangka Raya = perkiraan; cek di WRF Domain Wizard sebelum dipakai.
