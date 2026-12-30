#!/usr/bin/env python3
# =====================================================================
# EDGAR -> CAMx : VALIDASI INTI (Tahap 2a)
# Satu sektor (NOx Power Industry, Nov 2022) -> grid CAMx d01.
# Tujuan: buktikan grid Lambert, regrid, konversi satuan, dan
# KONSERVASI MASSA benar SEBELUM diperluas ke semua sektor/substansi.
#
# Jalankan:  python3 /mnt/c/ModulCAMx/edgar_d01_core.py
# =====================================================================
import numpy as np
import netCDF4 as nc
from pyproj import CRS, Transformer

# ---------- 1) Grid CAMx d01 (dari atribut file met) ----------
XCENT, YCENT, TRUELAT = 106.845, -6.230, -6.998
XORIG, YORIG = -294488.84375, -292464.84375
XCELL, YCELL = 9000.0, 9000.0
NCOLS, NROWS = 65, 65
R = 6370000.0

camx_crs = CRS.from_proj4(
    f"+proj=lcc +lat_1={TRUELAT} +lat_2={TRUELAT} +lat_0={YCENT} "
    f"+lon_0={XCENT} +x_0=0 +y_0=0 +R={R} +units=m +no_defs")
to_ll = Transformer.from_crs(camx_crs, CRS.from_epsg(4326), always_xy=True)

xc = XORIG + (np.arange(NCOLS) + 0.5) * XCELL       # pusat sel x (m)
yc = YORIG + (np.arange(NROWS) + 0.5) * YCELL       # pusat sel y (m)
X, Y = np.meshgrid(xc, yc)                           # (NROWS,NCOLS)
LON, LAT = to_ll.transform(X, Y)                     # lon/lat pusat sel
CELL_AREA_KM2 = (XCELL / 1000.0) * (YCELL / 1000.0)  # 81 km^2

print("=== Grid CAMx d01 ===")
print(f"  dim: {NROWS} x {NCOLS}, sel {XCELL/1000:.0f} km, luas sel {CELL_AREA_KM2:.1f} km^2")
print(f"  lon pusat sel: {LON.min():.3f} .. {LON.max():.3f}")
print(f"  lat pusat sel: {LAT.min():.3f} .. {LAT.max():.3f}")
print(f"  cek: sel tengah (~Jakarta) lon {LON[NROWS//2,NCOLS//2]:.3f} lat {LAT[NROWS//2,NCOLS//2]:.3f}")

# ---------- 2) Baca EDGAR (1 sektor sample) ----------
F = "/mnt/d/DATA EDGAR/sample/v8.1_FT2022_AP_NOx_2022_bkl_POWER_INDUSTRY_emi.nc"
ds = nc.Dataset(F)
elat = np.asarray(ds["lat"][:], dtype=float)         # 1800 asc -89.95..89.95
elon = np.asarray(ds["lon"][:], dtype=float)         # 3600 asc -179.95..179.95
emis = ds["emissions"][:]                            # (12,1800,3600) Tonnes/bulan/sel
units = ds["emissions"].units
NOV = 10                                             # 0-based: Jan=0 ... Nov=10
em_nov = np.ma.filled(emis[NOV], 0.0).astype(float)  # (1800,3600)
ds.close()
print("\n=== EDGAR sample (NOx Power Industry) ===")
print(f"  satuan var: '{units}' ; grid 0.1 deg {emis.shape}")
print(f"  emisi global Nov (semua sel): {em_nov.sum():,.0f} ton/bulan")

# ---------- 3) Tonnes/bulan/sel -> fluks (ton/km^2/bulan) ----------
dlat = dlon = 0.1
Rk = R / 1000.0
half = np.deg2rad(dlat / 2)
latr = np.deg2rad(elat)
row_area_km2 = (Rk**2) * np.deg2rad(dlon) * (np.sin(latr + half) - np.sin(latr - half))  # (1800,)
flux = em_nov / row_area_km2[:, None]                # ton/km^2/bulan  (1800,3600)

# ---------- 4) Regrid bilinear -> pusat sel CAMx ----------
def bilinear(fld, gx, gy, lon, lat):
    fx = (lon - gx[0]) / (gx[1] - gx[0])
    fy = (lat - gy[0]) / (gy[1] - gy[0])
    ix = np.clip(np.floor(fx).astype(int), 0, len(gx) - 2)
    iy = np.clip(np.floor(fy).astype(int), 0, len(gy) - 2)
    dx = np.clip(fx - ix, 0, 1); dy = np.clip(fy - iy, 0, 1)
    return (fld[iy, ix]     * (1 - dx) * (1 - dy) +
            fld[iy, ix + 1] * dx       * (1 - dy) +
            fld[iy + 1, ix] * (1 - dx) * dy +
            fld[iy + 1, ix + 1] * dx   * dy)

flux_camx = bilinear(flux, elon, elat, LON, LAT)     # ton/km^2/bulan (65,65)
em_camx = flux_camx * CELL_AREA_KM2                  # ton/bulan/sel CAMx

# ---------- 5) CEK KONSERVASI MASSA ----------
# Massa EDGAR "sebenarnya" di dalam footprint domain: mapkan pusat sel EDGAR
# (dibatasi kotak sekitar Jakarta) ke koord CAMx, hitung yang jatuh di dalam grid.
to_xy = Transformer.from_crs(CRS.from_epsg(4326), camx_crs, always_xy=True)
box = (elon >= 100) & (elon <= 114)
boy = (elat >= -13) & (elat <= 1)
sub_lon = elon[box]; sub_lat = elat[boy]
SLON, SLAT = np.meshgrid(sub_lon, sub_lat)
SX, SY = to_xy.transform(SLON, SLAT)
inside = ((SX >= XORIG) & (SX <= XORIG + NCOLS * XCELL) &
          (SY >= YORIG) & (SY <= YORIG + NROWS * YCELL))
em_sub = em_nov[np.ix_(boy, box)]
edgar_in_domain = em_sub[inside].sum()

print("\n=== KONSERVASI MASSA (NOx Power, Nov) ===")
print(f"  EDGAR di dalam footprint domain : {edgar_in_domain:,.1f} ton/bulan")
print(f"  Hasil regrid ke grid CAMx       : {em_camx.sum():,.1f} ton/bulan")
if edgar_in_domain > 0:
    err = 100 * (em_camx.sum() - edgar_in_domain) / edgar_in_domain
    print(f"  selisih                         : {err:+.1f} %   (target: dalam beberapa %)")

# ---------- 6) Konversi satuan -> mol/jam (NOx as NO2) ----------
MW_NO2 = 46.0055
hours_nov = 30 * 24                                  # November = 30 hari = 720 jam
em_mol_hr = em_camx * 1e6 / hours_nov / MW_NO2       # ton->g (1e6), /jam, /MW
print("\n=== Konversi ke satuan emisi CAMx (gas: mol/jam) ===")
print(f"  asumsi: NOx sebagai NO2 (MW={MW_NO2}), Nov=720 jam")
print(f"  mol/jam per sel: min {em_mol_hr.min():.4g}  max {em_mol_hr.max():.4g}  mean {em_mol_hr.mean():.4g}")
print(f"  total domain NOx (sektor power): {em_camx.sum():,.1f} ton/bulan"
      f"  = {em_camx.sum()*12/1e3:,.2f} Gg/tahun (proyeksi kasar)")
print("\n(catatan: ini BARU 1 sektor. Total NOx = jumlah 8 sektor, dibandingkan Lestari 2022 di Tahap 2b.)")
