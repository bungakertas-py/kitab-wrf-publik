#!/usr/bin/env python3
# =============================================================================
# compute_camx_grid.py  --  turunkan parameter kisi CAMx (SW corner, ukuran)
# untuk d01 (induk) dan d02 (nest) LANGSUNG dari wrfout, SELARAS untuk nesting.
#
# Dipakai oleh run_camx.sh saat case.conf memilih grid = AUTO. Bisa juga dijalankan
# manual untuk mengisi case.conf:
#     python3 compute_camx_grid.py <wrfout_d01> [wrfout_d02] [margin]
#
# Prinsip:
#  - Proyeksi Lambert CAMx = atribut wrfout: lon_0=STAND_LON, lat_0=MOAD_CEN_LAT,
#    lat_1=TRUELAT1, lat_2=TRUELAT2, bola R=6.37e6 (sama dg WRFCAMx & edgar_to_camx).
#  - Origin WRF (sudut SW sel paling SW) = proyeksi titik-massa (0,0) dikurangi dx/2.
#  - CAMx d01 = disisipkan 'margin' sel dari tepi WRF: SW = origin + margin*dx,
#    ukuran = (titik massa WRF) - 2*margin.
#  - CAMx d02 di-SNAP ke batas sel d01 -> SW_d02 = SW_d01 + K*dx01 (K bulat) =>
#    SELALU selaras nest (menghindari misalign 31 m yang dulu menggagalkan d02).
#    Ukuran d02 dibuat kelipatan PARENT_GRID_RATIO dan muat di dalam footprint WRF d02.
# =============================================================================
import sys
import netCDF4
import pyproj

R_EARTH = 6370000.0

def die(msg):
    sys.stderr.write("compute_camx_grid: " + msg + "\n"); sys.exit(1)

if len(sys.argv) < 2:
    die("pakai: compute_camx_grid.py <wrfout_d01> [wrfout_d02] [margin]")

f_d01 = sys.argv[1]
f_d02 = sys.argv[2] if len(sys.argv) > 2 and not sys.argv[2].isdigit() else None
margin = int(sys.argv[3]) if len(sys.argv) > 3 else (int(sys.argv[2]) if (len(sys.argv) > 2 and sys.argv[2].isdigit()) else 2)

nc = netCDF4.Dataset(f_d01)
stand_lon = float(nc.STAND_LON)
moad_lat  = float(nc.MOAD_CEN_LAT)
tlat1     = float(nc.TRUELAT1)
tlat2     = float(nc.TRUELAT2)
dx01_m    = float(nc.DX)
nx_mass   = nc.dimensions['west_east'].size      # = e_we - 1 (titik massa)
ny_mass   = nc.dimensions['south_north'].size    # = e_sn - 1
lon_sw    = float(nc.variables['XLONG'][0, 0, 0])
lat_sw    = float(nc.variables['XLAT'][0, 0, 0])
nc.close()

proj = pyproj.Proj(proj='lcc', lat_1=tlat1, lat_2=tlat2,
                   lat_0=moad_lat, lon_0=stand_lon, R=R_EARTH)

dx01 = dx01_m / 1000.0                            # km
# titik massa SW -> meter -> km ; origin = center - dx/2
xsw_m, ysw_m = proj(lon_sw, lat_sw)
x0 = xsw_m / 1000.0 - dx01 / 2.0                  # origin WRF (km)
y0 = ysw_m / 1000.0 - dx01 / 2.0

# ---- CAMx d01 (sisip margin sel) ----
d01_sw_x = x0 + margin * dx01
d01_sw_y = y0 + margin * dx01
d01_nx   = nx_mass - 2 * margin
d01_ny   = ny_mass - 2 * margin

print("# ==== hasil compute_camx_grid.py (tempel ke case.conf) ====")
print("# proyeksi (dari wrfout d01):")
print("PROJ_LON0=%.6g"  % stand_lon)
print("PROJ_LAT0=%.6g"  % moad_lat)
print("PROJ_TLAT1=%.6g" % tlat1)
print("PROJ_TLAT2=%.6g" % tlat2)
print("# --- d01 --- (WRF origin x0,y0 = %.6f, %.6f km ; margin=%d sel)" % (x0, y0, margin))
print("D01_NX=%d" % d01_nx)
print("D01_NY=%d" % d01_ny)
print("D01_DX=%g." % dx01)
print("D01_SW_X=%.6f" % d01_sw_x)
print("D01_SW_Y=%.6f" % d01_sw_y)

# ---- CAMx d02 (nest, SNAP ke batas sel d01) ----
if f_d02:
    nc2 = netCDF4.Dataset(f_d02)
    ips = int(nc2.I_PARENT_START)
    jps = int(nc2.J_PARENT_START)
    ratio = int(nc2.PARENT_GRID_RATIO)
    nx2_mass = nc2.dimensions['west_east'].size
    ny2_mass = nc2.dimensions['south_north'].size
    nc2.close()

    dx02 = dx01 / ratio
    # origin WRF d02 (km) = origin d01 + (ips-1, jps-1) sel d01
    xn0 = x0 + (ips - 1) * dx01
    yn0 = y0 + (jps - 1) * dx01
    # footprint d02 dalam sel d01
    span_d01 = nx2_mass / ratio          # berapa sel d01 yang ditutupi lebar d02
    span_d01_y = ny2_mass / ratio
    # CAMx d02 mulai 'margin' sel d01 di dalam nest, di-snap ke grid d01:
    raw_sw_x = xn0 + margin * dx01
    raw_sw_y = yn0 + margin * dx01
    kx = round((raw_sw_x - d01_sw_x) / dx01)
    ky = round((raw_sw_y - d01_sw_y) / dx01)
    d02_sw_x = d01_sw_x + kx * dx01       # <- selaras: SW_d02 = SW_d01 + K*dx01
    d02_sw_y = d01_sw_y + ky * dx01
    # ukuran d02 (sel halus) = (footprint - 2*margin sel d01) * ratio, kelipatan ratio
    d02_nx = int((span_d01   - 2 * margin)) * ratio
    d02_ny = int((span_d01_y - 2 * margin)) * ratio

    print("# --- d02 --- (nest ips,jps=%d,%d ratio=%d ; K_x=%d K_y=%d sel d01)"
          % (ips, jps, ratio, kx, ky))
    print("D02_NX=%d" % d02_nx)
    print("D02_NY=%d" % d02_ny)
    print("D02_DX=%g." % dx02)
    print("D02_SW_X=%.6f" % d02_sw_x)
    print("D02_SW_Y=%.6f" % d02_sw_y)
    # cek keselarasan (harus 0)
    ox = (d02_sw_x - d01_sw_x) / dx01
    oy = (d02_sw_y - d01_sw_y) / dx01
    print("# cek nest: offset (sel d01) = %.4f , %.4f  (harus bilangan BULAT)" % (ox, oy))
    print("# cek ukuran: d02_nx%%ratio=%d d02_ny%%ratio=%d (harus 0)" % (d02_nx % ratio, d02_ny % ratio))
