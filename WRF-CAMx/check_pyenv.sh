#!/bin/bash
echo "=== python3 ==="
which python3 && python3 --version
echo ""
echo "=== modul yang dibutuhkan untuk konversi EDGAR ==="
for m in numpy netCDF4 pyproj xarray scipy; do
  python3 -c "import $m, sys; print('  OK      $m', $m.__version__)" 2>/dev/null \
    || echo "  MISSING $m"
done
echo ""
echo "=== pip / venv ==="
which pip3 2>/dev/null || echo "  pip3: belum ada"
python3 -c "import ensurepip; print('  ensurepip: ada')" 2>/dev/null || echo "  ensurepip: tidak ada"
python3 -c "import venv; print('  venv: ada')" 2>/dev/null || echo "  venv: tidak ada"
echo ""
echo "=== apt python packages (kalau prefer jalur apt) ==="
dpkg -l 2>/dev/null | grep -iE "python3-(numpy|netcdf4|pyproj|pip|scipy)" | awk '{print "  "$2, $3}'
