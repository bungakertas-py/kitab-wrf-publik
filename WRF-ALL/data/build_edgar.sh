#!/usr/bin/env bash
# Bangun dataset EDGAR 2022 siap-anthro (21 species) ke staging, lalu publish manual.
# Menyediakan interpreter berisi numpy+netCDF4 (venv) bila sistem belum punya.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

has_deps() { "$1" -I -c 'import numpy, netCDF4' 2>/dev/null; }

PY=""
for c in "${EDG_PYTHON:-}" "$HOME/.venv-edgar/bin/python3" python3; do
    [ -n "$c" ] && command -v "$c" >/dev/null 2>&1 && has_deps "$c" && { PY="$c"; break; }
done
if [ -z "$PY" ]; then
    echo "numpy/netCDF4 belum ada, menyiapkan venv ..."
    VENV="${EDG_VENV:-$HOME/.venv-edgar}"
    python3 -m venv "$VENV" \
        || { echo "tak bisa buat venv. jalankan: sudo apt install -y python3-venv python3-netcdf4 python3-numpy"; exit 1; }
    "$VENV/bin/pip" install -q --upgrade pip || true
    "$VENV/bin/pip" install -q numpy netCDF4 \
        || { echo "pip gagal (butuh internet). alternatif: sudo apt install -y python3-netcdf4 python3-numpy"; exit 1; }
    PY="$VENV/bin/python3"
fi

RAW="${EDG_EDGAR_DIR:-}"
if [ -z "$RAW" ]; then
    for c in "$HOME/wrfchem/chem/EDGAR2022" /home/sak/CHEM_CAMX/chem-upgrade/data/edgar_2022; do
        [ -d "$c/NOx" ] && { RAW="$c"; break; }
    done
fi
[ -n "$RAW" ] && [ -d "$RAW/NOx" ] || { echo "data EDGAR mentah tak ketemu; set EDG_EDGAR_DIR=/path/ke/EDGAR2022"; exit 1; }

LIVE="${EDG_LIVE_OUT:-$(dirname "$RAW")/edgar2022_out}"
STAGE="${EDG_OUT:-${LIVE}.build}"
PREFIX="${EDG_PREFIX:-EDGAR_2022_emi_}"
SUFFIX="${EDG_SUFFIX:-.0.1x0.1.nc}"

export EDG_EDGAR_DIR="$RAW" EDG_OUT="$STAGE" EDG_PREFIX="$PREFIX" EDG_SUFFIX="$SUFFIX"
export EDG_YEAR="${EDG_YEAR:-2022}" EDG_MONTHS="${EDG_MONTHS:-1-12}"

echo "python : $PY"
echo "mentah : $RAW"
echo "staging: $STAGE"
rm -rf "$STAGE"; mkdir -p "$STAGE"
"$PY" -I "$HERE/edgar_build.py"

n=$(ls "$STAGE/${PREFIX}"*"${SUFFIX}" 2>/dev/null | wc -l)
[ "$n" -eq 21 ] || { echo "GAGAL: $n/21 file di staging"; exit 1; }
"$PY" -I -c "import netCDF4,sys; sys.exit(0 if 'emis_tot' in netCDF4.Dataset('$STAGE/${PREFIX}NOx${SUFFIX}').variables else 1)" \
    || { echo "GAGAL: NOx tak valid"; exit 1; }

echo "OK: 21 species valid di $STAGE"
echo "publish saat tak ada siklus berjalan:"
echo "  rsync -a --delete \"$STAGE/\" \"$LIVE/\""
