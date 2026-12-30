#!/bin/bash
D=/home/ayas/Build_WRF/WRF-CAMx/src/mozart2camx_v4.2/src

echo "############ mozart2camx.f projection block (L470-530) ############"
sed -n '470,530p' "$D/mozart2camx.f"
echo
echo "############ mozart2camx.f cell-center loop (L690-760) ############"
sed -n '690,760p' "$D/mozart2camx.f"
echo
echo "############ grep projection flags across src ############"
grep -rniE 'gdtyp|lmerc|lambrt|lpolar|llatlon|lutm|iproj *=|cproj|pspgeo|lambgeo' \
  "$D"/*.f "$D"/IO_NCF/*.f "$D"/IO_NCF/*.F90 "$D"/IO_NCF/*.inc 2>/dev/null \
  | grep -viE '\.o:' | head -100
