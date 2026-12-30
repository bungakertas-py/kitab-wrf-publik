#!/usr/bin/env bash
CHEM=~/Build_WRF/WRF-4.6.1-CHEM
LOG=$CHEM/compile_chem.log
echo "===== 1. proses compile masih jalan? ====="
ps -eo pid,etime,pcpu,cmd 2>/dev/null | grep -iE 'compile|gfortran|mpif90|kpp|make' | grep -v grep | head -25
echo
echo "===== 2. log terakhir dimodifikasi (masih nulis?) ====="
if [ -f "$LOG" ]; then
  stat -c '  %y   (size %s B)' "$LOG"
  echo "  sekarang: $(date '+%Y-%m-%d %H:%M:%S %z')"
else
  echo "  compile_chem.log BELUM ada (mungkin masih di ./configure atau path lain)"
fi
echo
echo "===== 3. 25 baris terakhir compile_chem.log ====="
[ -f "$LOG" ] && tail -25 "$LOG"
echo
echo "===== 4. tanda error/selesai di log ====="
if [ -f "$LOG" ]; then
  echo -n "  jml 'Error'/'error:' : "; grep -ciE 'error:|catastrophic|cannot open|No such file' "$LOG"
  echo -n "  'Assembler messages' : "; grep -ci 'Assembler messages' "$LOG"
  grep -iE 'now generating|Executables successfully|--targets' "$LOG" | tail -3
fi
echo
echo "===== 5. exe sudah terbentuk? (main + preprocessor) ====="
ls -lh $CHEM/main/*.exe 2>/dev/null || echo "  belum ada main/*.exe"
echo -n "  jumlah .o ter-compile: "; find $CHEM -name '*.o' 2>/dev/null | wc -l
echo
echo "===== 6. tahap KPP (kalau ada log-nya) ====="
ls -lh $CHEM/chem/KPP/kpp/bin/kpp 2>/dev/null || echo "  kpp binary belum ada / lokasi beda"
