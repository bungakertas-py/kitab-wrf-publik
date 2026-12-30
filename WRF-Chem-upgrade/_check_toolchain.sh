#!/usr/bin/env bash
echo "=== toolchain check (build WRF-Chem + KPP) ==="
for t in flex yacc bison byacc csh tcsh m4 gfortran gcc mpif90 mpicc perl make; do
  if command -v "$t" >/dev/null 2>&1; then
    printf "  %-8s OK   %s\n" "$t" "$(command -v "$t")"
  else
    printf "  %-8s MISSING\n" "$t"
  fi
done
echo "=== libfl (runtime lib flex; dibutuhkan KPP) ==="
if ls /usr/lib/x86_64-linux-gnu/libfl.* >/dev/null 2>&1; then
  ls -l /usr/lib/x86_64-linux-gnu/libfl.*
else
  echo "  libfl MISSING -> perlu paket 'flex'"
fi
echo "=== paket terpasang (flex/bison/byacc/tcsh/m4) ==="
dpkg -l 2>/dev/null | grep -E '^ii  (flex|bison|byacc|libfl-dev|tcsh|csh|m4) ' | awk '{print "  "$2" "$3}'
