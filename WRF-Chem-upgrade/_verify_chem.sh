#!/usr/bin/env bash
CHEM=~/Build_WRF/WRF-4.6.1-CHEM
echo "===== configure.wrf: chem/kpp aktif? ====="
grep -iE 'WRF_CHEM|WRF_KPP|gfortran|dmpar' $CHEM/configure.wrf 2>/dev/null | head
echo
echo "===== chem/*.o ter-compile (harus banyak, >0) ====="
echo -n "  jumlah chem/*.o : "; find $CHEM/chem -name '*.o' 2>/dev/null | wc -l
echo
echo "===== modul kimia ter-link di wrf.exe (harus >0) ====="
echo -n "  emissions_driver : "; nm $CHEM/main/wrf.exe 2>/dev/null | grep -ic emissions_driver
echo -n "  mozcart/mozart   : "; nm $CHEM/main/wrf.exe 2>/dev/null | grep -ic 'mozcart\|mozart'
echo -n "  chem_driver      : "; nm $CHEM/main/wrf.exe 2>/dev/null | grep -ic chem_driver
echo -n "  kpp mechanism    : "; nm $CHEM/main/wrf.exe 2>/dev/null | grep -ic 'kpp\|wkppc'
echo
echo "===== bukti KPP dijalankan saat build (mekanisme ter-generate) ====="
ls -d $CHEM/chem/KPP 2>/dev/null && echo "  (folder KPP ada)"
find $CHEM/chem/KPP -maxdepth 3 -name '*.o' 2>/dev/null | grep -iE 'mozcart|racm' | head
echo
echo "===== ukuran wrf.exe vs (referensi) ARW ====="
ls -lh $CHEM/main/wrf.exe ~/Build_WRF/WRF-4.6.1-ARW/main/wrf.exe 2>/dev/null | awk '{print "  "$5"  "$9}'
