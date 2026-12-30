#!/bin/bash
f=/home/ayas/DATA/WACCM/waccm-20260704054749154547.nc
echo "=== WACCM time var ==="
ncdump -v time "$f" | sed -n '/^ time =/,/;/p'
echo ""
echo "=== WACCM date var ==="
ncdump -v date "$f" | sed -n '/^ date =/,/;/p'
echo ""
echo "=== WACCM datesec var ==="
ncdump -v datesec "$f" | sed -n '/^ datesec =/,/;/p'
echo ""
echo "=== time units ==="
ncdump -h "$f" | grep -A2 'time:units'
