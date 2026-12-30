#!/usr/bin/env bash
M=/home/ayas/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/megan_bio_emiss
echo "===== (A) isi folder megan_bio_emiss ====="
ls -R "$M" 2>/dev/null | head -40
echo
echo "===== (B) skrip build (make_bio_emiss?) — FC/NETCDF/target ====="
for f in "$M"/make_bio_emiss "$M"/src/make_bio_emiss "$M"/Makefile "$M"/src/Makefile; do
  [ -f "$f" ] && { echo "--- $f ---"; grep -niE "FC|F90|NETCDF|EXEC|pgf90|gfortran|AR_LIBS|FFLAGS|-o " "$f" | head -20; }
done
echo
echo "===== (C) README: data input MEGAN yg diperlukan ====="
R=$(ls "$M"/README* /home/ayas/Build_WRF/WRF-Chem-Tools/WRF-Chem-Preprocessing-Tools-main/README_megan* 2>/dev/null | head -1)
echo "README: $R"
grep -niE "data|download|input|EF|LAI|PFT|isoprene|megan_dir|directory|nc$|\.nc|ftp|http|acom|url" "$R" 2>/dev/null | head -40
