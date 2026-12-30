#!/usr/bin/env python3
# Sanity-check hasil CAMx d01 (avrg, lapisan permukaan).
# Jalankan: python3 /mnt/c/ModulCAMx/check_camx_out.py
import numpy as np, netCDF4 as nc
from pyproj import CRS, Transformer

F = "/home/ayas/Build_WRF/WRF-CAMx/run/outputs/CAMx.jakarta.nov2025.avrg.grd01.nc"
ds = nc.Dataset(F)

# grid -> lon/lat pusat sel (untuk lokasi puncak)
XCENT, YCENT, TL, R = 106.845, -6.230, -6.998, 6370000.0
XORIG, YORIG, DX, N = -294488.84375, -292464.84375, 9000.0, 65
crs = CRS.from_proj4(f"+proj=lcc +lat_1={TL} +lat_2={TL} +lat_0={YCENT} +lon_0={XCENT} +R={R} +units=m +no_defs")
to_ll = Transformer.from_crs(crs, CRS.from_epsg(4326), always_xy=True)
xc = XORIG + (np.arange(N)+0.5)*DX; yc = YORIG + (np.arange(N)+0.5)*DX
X, Y = np.meshgrid(xc, yc); LON, LAT = to_ll.transform(X, Y)

print(f"{'spesies':6s} {'satuan':7s} {'min':>10s} {'mean':>10s} {'max':>10s}   lokasi-puncak(lon,lat)")
GAS_PPB = ["NO","NO2","O3","CO","SO2","HNO3","NH3"]   # ppmv -> tampil ppb
AERO   = ["PNO3","PSO4","PNH4","PEC","HOA","FPRM","CPRM"]  # ug/m3
for sp in GAS_PPB + AERO:
    if sp not in ds.variables:
        continue
    a = np.asarray(ds[sp][:, 0, :, :], float)     # (time,row,col) lapisan permukaan
    scale = 1000.0 if sp in GAS_PPB else 1.0       # ppmv->ppb
    unit  = "ppb" if sp in GAS_PPB else "ug/m3"
    a = a * scale
    amax = a.max()
    # lokasi puncak (waktu,row,col)
    it, jr, ic = np.unravel_index(np.argmax(a), a.shape)
    print(f"{sp:6s} {unit:7s} {a.min():10.3f} {a.mean():10.3f} {amax:10.3f}   "
          f"({LON[jr,ic]:.2f},{LAT[jr,ic]:.2f})")

# rata-rata domain O3 & NO2 harian permukaan (cek pola diurnal masuk akal)
o3 = np.asarray(ds["O3"][:,0,:,:],float)*1000
no2 = np.asarray(ds["NO2"][:,0,:,:],float)*1000
print(f"\nO3  permukaan: rata domain {o3.mean():.1f} ppb, puncak sel {o3.max():.1f} ppb")
print(f"NO2 permukaan: rata domain {no2.mean():.1f} ppb, puncak sel {no2.max():.1f} ppb")
print(f"jumlah NaN di O3: {np.isnan(o3).sum()}")
ds.close()
