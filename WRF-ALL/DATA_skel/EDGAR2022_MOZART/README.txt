Emisi EDGAR 2022 siap anthro_emis (global 0.1 deg, var emis_tot, kg m-2 s-1) untuk WRF-Chem MOZCART (chem_opt=112).
Isi folder ini dengan:   bash ~/DATA/EDGAR2022_MOZART/buat_edgar_mozcart.sh   (aman diulang)
Hasil: 23 file EDGAR_2022_emi_<sp>.0.1x0.1.nc
  NOx CO SO2 NH3 OC BC PM2.5 PM10 + 13 VOC MOZART  (21 dasar)
  PM25_OTHER  = PM2.5 - BC - 1.3*OC   -> E_PM_25 (p25)   } turunan agar BC/OC/PM2.5 tidak terhitung ganda
  PM10_COARSE = PM10 - PM2.5          -> E_PM_10 (p10)   } di MOZCART (module_emissions_anthropogenics.F)
Dipakai mozcart.inp (folder run WRF-Chem). Dibuat sekali, dipakai untuk domain/tahun mana pun
(anthro_emis yang meregrid; tahun lewat data_yrs_offset).
