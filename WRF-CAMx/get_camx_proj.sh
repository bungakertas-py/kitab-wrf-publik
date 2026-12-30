#!/bin/bash
for g in d01 d02; do
  f="/home/ayas/Build_WRF/WRF-CAMx/run/met/camx.3d.$g.nc"
  echo "================= $g : $f ================="
  ncdump -h "$f" | grep -iE ":(CPROJ|P_ALP|P_BET|P_GAM|XCENT|YCENT|XORIG|YORIG|XCELL|YCELL|NCOLS|NROWS|NLAYS|IUTM|ISTAG|NCOLS_BUF|NROWS_BUF|GDTYP|CAMx_NAME) "
  echo ""
done
