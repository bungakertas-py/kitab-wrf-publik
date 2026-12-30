#!/usr/bin/env python3
# =====================================================================
# EDGAR -> CAMx : Tahap 2b -- NOx SEMUA 8 SEKTOR -> grid CAMx d01
# Uji: (a) baca .nc _2022_ langsung dari dalam zip (in-memory, tak ekstrak),
#      (b) jumlah 8 sektor, (c) rincian per-sektor + konservasi massa.
#
# Jalankan:  python3 /mnt/c/ModulCAMx/edgar_d01_nox_allsectors.py
# =====================================================================
import zipfile
import numpy as np
import netCDF4 as nc
from pyproj import CRS, Transformer

# ---------- Grid CAMx d01 ----------
XCENT, YCENT, TRUELAT = 106.845, -6.230, -6.998
XORIG, YORIG = -294488.84375, -292464.84375
XCELL, YCELL = 9000.0, 9000.0
NCOLS, NROWS = 65, 65
R = 6370000.0
NOV = 10                      # 0-based: November
HOURS_NOV = 30 * 24           # 720

camx_crs = CRS.from_proj4(
    f"+proj=lcc +lat_1={TRUELAT} +lat_2={TRUELAT} +lat_0={YCENT} "
    f"+lon_0={XCENT} +x_0=0 +y_0=0 +R={R} +units=m +no_defs")
to_ll = Transformer.from_crs(camx_crs, CRS.from_epsg(4326), always_xy=True)
xc = XORIG + (np.arange(NCOLS) + 0.5) * XCELL
yc = YORIG + (np.arange(NROWS) + 0.5) * YCELL
X, Y = np.meshgrid(xc, yc)
LON, LAT = to_ll.transform(X, Y)
CELL_AREA_KM2 = (XCELL / 1000.0) * (YCELL / 1000.0)

# ---------- helper regrid ----------
Rk = R / 1000.0
def edgar_flux(em_nov, elat):
    half = np.deg2rad(0.1 / 2)
    latr = np.deg2rad(elat)
    row_area = (Rk**2) * np.deg2rad(0.1) * (np.sin(latr + half) - np.sin(latr - half))
    return em_nov / row_area[:, None]

def bilinear(fld, gx, gy, lon, lat):
    fx = (lon - gx[0]) / (gx[1] - gx[0]); fy = (lat - gy[0]) / (gy[1] - gy[0])
    ix = np.clip(np.floor(fx).astype(int), 0, len(gx) - 2)
    iy = np.clip(np.floor(fy).astype(int), 0, len(gy) - 2)
    dx = np.clip(fx - ix, 0, 1); dy = np.clip(fy - iy, 0, 1)
    return (fld[iy, ix]*(1-dx)*(1-dy) + fld[iy, ix+1]*dx*(1-dy) +
            fld[iy+1, ix]*(1-dx)*dy + fld[iy+1, ix+1]*dx*dy)

# ---------- baca satu sektor dari dalam zip (in-memory) ----------
BASE = "/mnt/d/DATA EDGAR/v8.1_AP"
def read_sector(subst, sector):
    zp = f"{BASE}/{subst}/bkl_{sector}_emi_nc.zip"
    member = f"v8.1_FT2022_AP_{subst}_2022_bkl_{sector}_emi.nc"
    with zipfile.ZipFile(zp) as z:
        data = z.read(member)
    ds = nc.Dataset("inmem.nc", memory=data)
    elat = np.asarray(ds["lat"][:], float)
    elon = np.asarray(ds["lon"][:], float)
    em_nov = np.ma.filled(ds["emissions"][NOV], 0.0).astype(float)
    ds.close()
    return elon, elat, em_nov

SECTORS = ["AGRICULTURE", "BUILDINGS", "FUEL_EXPLOITATION", "IND_COMBUSTION",
           "IND_PROCESSES", "POWER_INDUSTRY", "TRANSPORT", "WASTE"]
SUBST = "NOx"

print(f"=== {SUBST}: regrid 8 sektor -> CAMx d01 (Nov 2022) ===\n")
total_camx = np.zeros((NROWS, NCOLS))
per_sector = {}
elon = elat = None
for s in SECTORS:
    try:
        elon, elat, em = read_sector(SUBST, s)
    except (FileNotFoundError, KeyError) as e:
        print(f"  {s:20s}  (lewati: {type(e).__name__})")
        per_sector[s] = 0.0
        continue
    flux = edgar_flux(em, elat)
    em_camx = bilinear(flux, elon, elat, LON, LAT) * CELL_AREA_KM2  # ton/bulan/sel
    total_camx += em_camx
    per_sector[s] = em_camx.sum()
    print(f"  {s:20s}  {em_camx.sum():12,.1f} ton/bulan  (global sektor {em.sum():,.0f})")

dom = total_camx.sum()
print(f"\n  TOTAL NOx d01 (8 sektor) : {dom:,.1f} ton/bulan  = {dom*12/1e3:,.1f} Gg/tahun (proyeksi kasar)")
print("\n  Rincian % per sektor (harusnya TRANSPORT & POWER dominan):")
for s in sorted(per_sector, key=per_sector.get, reverse=True):
    if dom > 0 and per_sector[s] > 0:
        print(f"    {s:20s} {100*per_sector[s]/dom:5.1f} %")

# ---------- konservasi massa total ----------
to_xy = Transformer.from_crs(CRS.from_epsg(4326), camx_crs, always_xy=True)
box = (elon >= 100) & (elon <= 114); boy = (elat >= -13) & (elat <= 1)
SLON, SLAT = np.meshgrid(elon[box], elat[boy])
SX, SY = to_xy.transform(SLON, SLAT)
inside = ((SX >= XORIG) & (SX <= XORIG + NCOLS*XCELL) &
          (SY >= YORIG) & (SY <= YORIG + NROWS*YCELL))
edgar_dom = 0.0
for s in SECTORS:
    try:
        _, _, em = read_sector(SUBST, s)
    except (FileNotFoundError, KeyError):
        continue
    edgar_dom += em[np.ix_(boy, box)][inside].sum()
print(f"\n=== Konservasi massa (total 8 sektor) ===")
print(f"  EDGAR di footprint domain : {edgar_dom:,.1f} ton/bulan")
print(f"  Hasil regrid CAMx         : {dom:,.1f} ton/bulan")
if edgar_dom > 0:
    print(f"  selisih                   : {100*(dom-edgar_dom)/edgar_dom:+.1f} %")

# ---------- mol/jam ----------
MW_NO2 = 46.0055
mol_hr = total_camx * 1e6 / HOURS_NOV / MW_NO2
print(f"\n  NOx mol/jam per sel (as NO2): mean {mol_hr.mean():.4g}  max {mol_hr.max():.4g}")
print("\n(Lestari 2022 = inventori kota Jakarta; pembandingan apel-ke-apel dilakukan di d02"
      " atau subset kota pada tahap speciasi.)")
