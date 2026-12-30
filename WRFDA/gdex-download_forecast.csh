#!/usr/bin/env csh
#
# Unduh GFS 0.25 deg untuk FORECAST SERI GEN_BE (metode NMC) -- 3-jam-an
# ---------------------------------------------------------------------------
# Periode : 2025-11-17 s.d. 2025-11-23 (seminggu sebelum studi kasus Senyar)
# Init    : 00Z & 12Z tiap hari (14 init)
# Fcst hr : f000..f024 tiap 3 jam (9 berkas) -> interval_seconds=10800
# Sumber  : GDEX d084001 via osdf-director (mirror, tanpa login)
# Total   : 14 init x 9 berkas = 126 berkas (~60 GB)
#
# Cara pakai:
#   cd ~/DATA/gfs_forcast
#   csh gdex-download_forecast.csh
# ---------------------------------------------------------------------------

set opts = "-N -c"

# Set --no-check-certificate bila wget >= 1.10
set v = `wget -V | grep 'GNU Wget ' | cut -d ' ' -f 3`
set a = `echo $v | cut -d '.' -f 1`
set b = `echo $v | cut -d '.' -f 2`
if (100 * $a + $b > 109) then
  set cert_opt = "--no-check-certificate"
else
  set cert_opt = ""
endif

set filelist= ( \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111700.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111700.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111700.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111700.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111700.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111700.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111700.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111700.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111700.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111712.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111712.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111712.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111712.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111712.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111712.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111712.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111712.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251117/gfs.0p25.2025111712.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111800.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111800.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111800.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111800.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111800.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111800.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111800.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111800.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111800.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111812.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111812.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111812.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111812.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111812.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111812.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111812.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111812.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251118/gfs.0p25.2025111812.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111900.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111900.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111900.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111900.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111900.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111900.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111900.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111900.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111900.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111912.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111912.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111912.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111912.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111912.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111912.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111912.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111912.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251119/gfs.0p25.2025111912.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112000.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112000.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112000.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112000.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112000.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112000.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112000.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112000.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112000.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112012.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112012.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112012.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112012.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112012.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112012.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112012.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112012.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251120/gfs.0p25.2025112012.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112100.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112100.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112100.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112100.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112100.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112100.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112100.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112100.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112100.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112112.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112112.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112112.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112112.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112112.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112112.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112112.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112112.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251121/gfs.0p25.2025112112.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112200.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112200.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112200.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112200.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112200.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112200.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112200.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112200.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112200.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112212.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112212.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112212.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112212.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112212.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112212.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112212.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112212.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251122/gfs.0p25.2025112212.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112300.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112300.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112300.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112300.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112300.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112300.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112300.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112300.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112300.f024.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112312.f000.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112312.f003.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112312.f006.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112312.f009.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112312.f012.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112312.f015.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112312.f018.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112312.f021.grib2 \
  https://osdf-director.osg-htc.org/ncar/gdex/d084001/2025/20251123/gfs.0p25.2025112312.f024.grib2 \
)
while ($#filelist > 0)
  set syscmd = "wget $cert_opt $opts $filelist[1]"
  echo "$syscmd ..."
  $syscmd
  shift filelist
end
echo "============================================================"
echo "Selesai. Verifikasi jumlah berkas (harus 126):"
echo "  ls -1 ~/DATA/gfs_forcast/*.grib2 | wc -l"
echo "============================================================"
