#!/usr/bin/env bash
D=/home/ayas/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/anthro_emiss/src
echo "===== (A) konstruksi nama file input di data_file_utils.f90 ====="
grep -niE 'src_file_prefix|src_file_suffix|cat_file|filespec *=|trim\( *cat|sub_cat|inpname|open_.*file|nf_open' "$D/data_file_utils.f90" | head -40
echo
echo "===== (B) bagaimana sub_categories dipakai (nama variabel netCDF dibaca) ====="
grep -niE 'sub_categor|cat_name|varid|nf_inq_varid|nf_get_var' "$D/data_file_utils.f90" | head -30
echo
echo "===== (C) README.anthro_emis: format & units ====="
grep -niE 'prefix|suffix|sub_categ|units|mol|km2|hr|per unit|area|per second|file name|filename|dimension|longitude|latitude' "$D/README.anthro_emis" | head -60
