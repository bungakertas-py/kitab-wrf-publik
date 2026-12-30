#!/bin/bash
# Verify WACCM subset for MOZART2CAMx
f="/home/ayas/DATA/WACCM/waccm-20260704054749154547.nc"

echo "=== FILE ==="
ls -l "$f"

echo ""
echo "=== HARD-REQUIRED vars (mozart2camx.f aborts 7006 if P0/hyam/hybm missing) ==="
for v in P0 hyam hybm PS lat lon lev time date; do
  if ncdump -h "$f" | grep -qE "^[[:space:]]*(double|float|int)[[:space:]]+$v[[:space:]]*[\(;]"; then
    echo "  OK       $v"
  else
    echo "  MISSING  $v"
  fi
done

echo ""
echo "=== lat range (need to span Jakarta -6.2) ==="
ncdump -v lat "$f" | sed -n '/^ lat =/,/;/p'

echo ""
echo "=== lon range (need to span Jakarta 106.8, lon 0-360) ==="
ncdump -v lon "$f" | sed -n '/^ lon =/,/;/p'

echo ""
echo "=== date (time coverage, need 24-28 Nov 2025) ==="
ncdump -v date "$f" | sed -n '/^ date =/,/;/p'

echo ""
echo "=== key gas species present? ==="
for v in O3 CO NO NO2 HNO3 PAN CH2O ISOP SO2 NH3 CH4; do
  if ncdump -h "$f" | grep -qE "float[[:space:]]+$v\(time"; then
    echo "  OK       $v"
  else
    echo "  MISSING  $v"
  fi
done

echo ""
echo "=== key aerosol species present? ==="
for v in so4_a1 so4_a2 pom_a1 pom_a4 bc_a1 bc_a4 dst_a1 dst_a2 dst_a3 ncl_a1 ncl_a2; do
  if ncdump -h "$f" | grep -qE "float[[:space:]]+$v\(time"; then
    echo "  OK       $v"
  else
    echo "  MISSING  $v"
  fi
done
