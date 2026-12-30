#!/bin/bash
f="/mnt/d/DATA EDGAR/sample/v8.1_FT2022_AP_NOx_2022_bkl_POWER_INDUSTRY_emi.nc"
echo "=== FILE ==="
ls -lh "$f"
echo ""
echo "=== HEADER ==="
ncdump -h "$f"
echo ""
echo "=== time / lat / lon values (ringkas) ==="
echo "--- time ---"; ncdump -v time "$f" 2>/dev/null | sed -n '/ time =/,/;/p' | head -5
echo "--- lat first/last ---"; ncdump -v lat "$f" 2>/dev/null | sed -n '/ lat =/,/;/p' | head -2
echo "--- lat tail ---"; ncdump -v lat "$f" 2>/dev/null | sed -n '/ lat =/,/;/p' | tail -2
echo "--- lon first ---"; ncdump -v lon "$f" 2>/dev/null | sed -n '/ lon =/,/;/p' | head -2
echo "--- lon tail ---"; ncdump -v lon "$f" 2>/dev/null | sed -n '/ lon =/,/;/p' | tail -2
