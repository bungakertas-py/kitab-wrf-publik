#!/usr/bin/env python3
# =====================================================================
# EDGAR v8.1 AP (2022, November)  ->  CAMx gridded emissions (CB6r4_CF)
# Grid d01 (9 km, 65x65) DAN d02 (3 km, 44x44), master + nest.
#
# Pipeline (tervalidasi di Tahap 2): ton/bulan/sel -> fluks -> regrid
# bilinear ke sel CAMx -> x luas sel -> /jam -> speciasi -> mol/jam (gas)
# atau g/jam (aerosol) -> tulis NetCDF format emisi CAMx (IOAPI, FTYPE=1).
#
# CATATAN SPECIASI VOC: profil per-arketipe-sektor (pembakaran/transport/
# solven) berbasis kerangka Huang et al. 2017 (ACP) = metodologi EDGAR
# VOC-spec + penetapan CB6 standar. Nilai representatif, DITANDAI jelas
# dan mudah diganti bila kelak dipakai data gridded EDGAR VOC_spec eksak.
#
# Jalankan:  python3 /mnt/c/ModulCAMx/edgar_to_camx.py
# Output  :  run/emiss/emiss.d01.nc , run/emiss/emiss.d02.nc
# =====================================================================
import os
import calendar
import datetime
import zipfile
import numpy as np
import netCDF4 as nc
from pyproj import CRS, Transformer

# =====================================================================
# KONFIGURASI dari environment (di-set oleh run_camx.sh). Bila dijalankan
# manual tanpa env, memakai default kasus Jakarta d01+d02 Nov 2025.
# =====================================================================
R       = 6370000.0
BASE    = os.environ.get("EDG_EDGAR_DIR", "/mnt/d/DATA EDGAR/v8.1_AP")
OUTDIR  = os.environ.get("EDG_OUT",       "/home/ayas/Build_WRF/WRF-CAMx/run/emiss")
PRODUCT = os.environ.get("EDG_PRODUCT",   "FT2022")   # nama produk v8.1 AP (tetap)
YEAR    = int(os.environ.get("EDG_YEAR",  "2022"))    # tahun data (v8.1 AP <= 2022)
MONTH   = int(os.environ.get("EDG_MONTH", "11"))      # bulan episode (Nov=11)
MONIDX  = MONTH - 1                                    # indeks 0-based di var emissions
HOURS   = calendar.monthrange(YEAR, MONTH)[1] * 24    # jam dalam bulan itu
NDOM    = int(os.environ.get("EDG_NDOM",  "2"))
OM_OC_E = float(os.environ.get("EDG_OM_OC", "1.4"))
NOXNO_E = float(os.environ.get("EDG_NOX_NO", "0.9"))

# proyeksi: "lon0,lat0,tlat1,tlat2" (tlat1=tlat2 utk tangent)
_pj = os.environ.get("EDG_PROJ", "106.845,-6.230,-6.998,-6.998").split(",")
XCENT, YCENT, TRUELAT = float(_pj[0]), float(_pj[1]), float(_pj[2])

# SDATE (YYYYDDD) = hari pertama simulasi, dari EDG_START (YYYYMMDD)
_s = os.environ.get("EDG_START", "20251124")
_sd = datetime.date(int(_s[:4]), int(_s[4:6]), int(_s[6:8]))
SDATE = _sd.year * 1000 + _sd.timetuple().tm_yday

# grid CAMx dari env "SW_X,SW_Y,DX,NX,NY" (KM) -> XORIG/YORIG/XCELL (meter)
def _parse_grid(env):
    sx, sy, dx, ncx, nry = env.split(",")
    return dict(XORIG=float(sx) * 1000.0, YORIG=float(sy) * 1000.0,
                XCELL=float(dx) * 1000.0, NCOLS=int(ncx), NROWS=int(nry))

GRIDS = {"d01": _parse_grid(os.environ.get(
    "EDG_D01", "-294.48884375,-292.46484375,9.,65,65"))}
if NDOM >= 2:
    GRIDS["d02"] = _parse_grid(os.environ.get(
        "EDG_D02", "-63.4902578125,-61.43359375,3.,44,44"))

# ---- konversi (X,Y meter) -> (lon,lat) sesuai proyeksi ----
EDG_MAP_PROJ = os.environ.get("EDG_MAP_PROJ", "LAMBERT").upper()
EDG_MET      = os.environ.get("EDG_MET", "")   # file met d01 -> salin atribut proyeksi IOAPI

if EDG_MAP_PROJ.startswith("MERC"):
    _clain = np.cos(np.radians(TRUELAT)); _dlon = 1.0 / (6370.0 * _clain)
    _r0 = 0.0 if YCENT == 0 else np.log(np.tan(0.5 * np.radians(YCENT + 90.0))) / _dlon
    def to_lonlat(X, Y):            # replika mrcgeo.f90 (WRFCAMx); X,Y meter
        xkm = X / 1000.0; ykm = Y / 1000.0
        lat = np.degrees(2.0 * np.arctan(np.exp(_dlon * (_r0 + ykm)))) - 90.0
        lon = xkm * _dlon * (180.0 / np.pi) + XCENT
        return lon, lat
else:
    _CRS = CRS.from_proj4(
        f"+proj=lcc +lat_1={TRUELAT} +lat_2={TRUELAT} +lat_0={YCENT} "
        f"+lon_0={XCENT} +x_0=0 +y_0=0 +R={R} +units=m +no_defs")
    _TO = Transformer.from_crs(_CRS, CRS.from_epsg(4326), always_xy=True)
    def to_lonlat(X, Y):
        return _TO.transform(X, Y)

# atribut proyeksi IOAPI utk output: SALIN dari file met (cocok persis dg grid
# CAMx pd proyeksi apa pun). Fallback = Lambert.
def _proj_attrs():
    d = dict(CPROJ=2, GDTYP=2, P_ALP=TRUELAT, P_BET=TRUELAT, P_GAM=XCENT,
             XCENT=XCENT, YCENT=YCENT, IUTM=0, ISTAG=0, ITZON=0)
    if EDG_MET and os.path.exists(EDG_MET):
        m = nc.Dataset(EDG_MET)
        for k in list(d):
            if k in m.ncattrs():
                d[k] = getattr(m, k)
        m.close()
    return d
PROJATTR = _proj_attrs()

# ---------------- data EDGAR ----------------
SUBST = ["NOx", "CO", "SO2", "NH3", "NMVOC", "BC", "OC", "PM2.5", "PM10"]
SECTORS = ["AGRICULTURE", "BUILDINGS", "FUEL_EXPLOITATION", "IND_COMBUSTION",
           "IND_PROCESSES", "POWER_INDUSTRY", "TRANSPORT", "WASTE"]

# ---------------- tabel speciasi ----------------
MW = dict(NO2=46.0055, CO=28.01, SO2=64.06, NH3=17.03)
NOX_NO, NOX_NO2 = NOXNO_E, 1.0 - NOXNO_E   # split molar NOx -> NO/NO2 (dari env)
OM_OC = OM_OC_E                             # rasio OM/OC (dari env)

# CB6 VOC: berat molekul efektif (g/mol). PAR = ikatan parafin 1-karbon (~14).
VOC_MW = dict(PAR=14., OLE=27., IOLE=56., ETH=28., ETHA=30., PRPA=44.,
              TOL=92., XYL=106., BENZ=78., FORM=30., ALD2=44., ACET=58.,
              KET=72., MEOH=32., ETOH=46.)

# Profil arketipe: FRAKSI MASSA total NMVOC -> spesies CB6 (jumlah ~1,0).
# (representatif; kerangka Huang 2017 / penetapan CB6. Ganti di sini bila perlu.)
PROF_COMB = dict(PAR=.30, ETH=.10, OLE=.07, FORM=.10, ALD2=.06, TOL=.08,
                 XYL=.05, BENZ=.08, ETHA=.04, MEOH=.04, ETOH=.03, KET=.03, IOLE=.02)
PROF_TRAN = dict(PAR=.40, TOL=.12, XYL=.08, BENZ=.06, OLE=.08, ETH=.06,
                 IOLE=.03, FORM=.04, ALD2=.03, ETHA=.05, PRPA=.03, ACET=.02)
PROF_SOLV = dict(PAR=.45, TOL=.12, XYL=.10, ETOH=.08, MEOH=.06, ACET=.05,
                 KET=.05, BENZ=.03, OLE=.03, PRPA=.03)
SECTOR_PROFILE = {
    "POWER_INDUSTRY": PROF_COMB, "IND_COMBUSTION": PROF_COMB, "BUILDINGS": PROF_COMB,
    "WASTE": PROF_COMB, "AGRICULTURE": PROF_COMB,
    "TRANSPORT": PROF_TRAN,
    "IND_PROCESSES": PROF_SOLV, "FUEL_EXPLOITATION": PROF_SOLV,
}

# daftar 54 spesies emisi CAMx (urutan VAR-LIST dari file test case)
CAMX_SPECIES = ["ACET","ALD2","ALDX","BENZ","BNZA","CH4","CL2","CO","CPRM","ECH4",
    "ETH","ETHA","ETHY","ETOH","FORM","FPRM","HONO","IOLE","ISOP","ISP","IVOA",
    "KET","MEOH","NA","NH3","NO","NO2","NVOL","OLE","PAL","PAR","PCA","PCL","PEC",
    "PFE","PH2O","PK","PMG","PMN","PNH4","PNO3","POA","PRPA","PSI","PSO4","PTI",
    "SO2","SULF","TERP","TOL","TOLA","TRP","UNR","XYL"]
AERO = {"CPRM","FPRM","NA","PAL","PCA","PCL","PEC","PFE","PH2O","PK","PMG","PMN",
        "PNH4","PNO3","POA","PSI","PSO4","PTI"}   # satuan g hr-1; sisanya mol hr-1

Rk = R / 1000.0

# ---------------- baca 1 sektor (in-memory dari zip) ----------------
def read_sector(subst, sector):
    zp = f"{BASE}/{subst}/bkl_{sector}_emi_nc.zip"
    member = f"v8.1_{PRODUCT}_AP_{subst}_{YEAR}_bkl_{sector}_emi.nc"
    with zipfile.ZipFile(zp) as z:
        data = z.read(member)
    ds = nc.Dataset("inmem.nc", memory=data)
    elat = np.asarray(ds["lat"][:], float)
    elon = np.asarray(ds["lon"][:], float)
    em = np.ma.filled(ds["emissions"][MONIDX], 0.0).astype(float)   # ton/bulan/sel
    ds.close()
    return elon, elat, em

def edgar_flux(em, elat):
    half = np.deg2rad(0.05)
    latr = np.deg2rad(elat)
    row_area = (Rk**2) * np.deg2rad(0.1) * (np.sin(latr + half) - np.sin(latr - half))
    return em / row_area[:, None]         # ton/km^2/bulan

def bilinear(fld, gx, gy, lon, lat):
    fx = (lon - gx[0]) / (gx[1] - gx[0]); fy = (lat - gy[0]) / (gy[1] - gy[0])
    ix = np.clip(np.floor(fx).astype(int), 0, len(gx) - 2)
    iy = np.clip(np.floor(fy).astype(int), 0, len(gy) - 2)
    dx = np.clip(fx - ix, 0, 1); dy = np.clip(fy - iy, 0, 1)
    return (fld[iy, ix]*(1-dx)*(1-dy) + fld[iy, ix+1]*dx*(1-dy) +
            fld[iy+1, ix]*(1-dx)*dy + fld[iy+1, ix+1]*dx*dy)

# ---------------- setup grid ----------------
def grid_geo(g):
    p = GRIDS[g]
    xc = p["XORIG"] + (np.arange(p["NCOLS"]) + 0.5) * p["XCELL"]
    yc = p["YORIG"] + (np.arange(p["NROWS"]) + 0.5) * p["XCELL"]
    X, Y = np.meshgrid(xc, yc)
    LON, LAT = to_lonlat(X, Y)
    area = (p["XCELL"] / 1000.0) * (p["XCELL"] / 1000.0)
    return LON, LAT, area

# akumulator per grid
acc = {}
for g in GRIDS:
    LON, LAT, area = grid_geo(g)
    acc[g] = dict(LON=LON, LAT=LAT, area=area,
                  reg={s: np.zeros(LON.shape) for s in SUBST if s != "NMVOC"},
                  voc={sp: np.zeros(LON.shape) for sp in VOC_MW})   # mol/jam

# ---------------- loop: baca 1x, regrid ke kedua grid ----------------
print("=== Membaca & regrid EDGAR (71 berkas, bisa beberapa menit) ===")
for subst in SUBST:
    for sector in SECTORS:
        try:
            elon, elat, em = read_sector(subst, sector)
        except (FileNotFoundError, KeyError):
            continue   # mis. OC x IND_PROCESSES tidak ada
        flux = edgar_flux(em, elat)
        for g in GRIDS:
            em_g = bilinear(flux, elon, elat, acc[g]["LON"], acc[g]["LAT"]) * acc[g]["area"]
            if subst == "NMVOC":
                g_hr = em_g * 1e6 / HOURS                 # g/jam total NMVOC
                for sp, frac in SECTOR_PROFILE[sector].items():
                    acc[g]["voc"][sp] += g_hr * frac / VOC_MW[sp]   # mol/jam
            else:
                acc[g]["reg"][subst] += em_g              # ton/bulan
    print(f"  selesai substansi {subst}")

# ---------------- rakit spesies CAMx + tulis NetCDF ----------------
def build_species(a):
    reg = a["reg"]
    out = {sp: np.zeros(a["LON"].shape) for sp in CAMX_SPECIES}
    # gas anorganik
    nox_mol = reg["NOx"] * 1e6 / HOURS / MW["NO2"]
    out["NO"]  = NOX_NO  * nox_mol
    out["NO2"] = NOX_NO2 * nox_mol
    out["CO"]  = reg["CO"]  * 1e6 / HOURS / MW["CO"]
    out["SO2"] = reg["SO2"] * 1e6 / HOURS / MW["SO2"]
    out["NH3"] = reg["NH3"] * 1e6 / HOURS / MW["NH3"]
    # VOC (sudah mol/jam)
    for sp, arr in a["voc"].items():
        out[sp] += arr
    # aerosol (g/jam)
    bc  = reg["BC"]    * 1e6 / HOURS
    oc  = reg["OC"]    * 1e6 / HOURS
    p25 = reg["PM2.5"] * 1e6 / HOURS
    p10 = reg["PM10"]  * 1e6 / HOURS
    out["PEC"]  = bc
    out["POA"]  = OM_OC * oc
    out["FPRM"] = np.maximum(0.0, p25 - OM_OC * oc - bc)   # sisa PM2.5 primer
    out["CPRM"] = np.maximum(0.0, p10 - p25)               # fraksi kasar
    return out

def write_camx(g, out):
    p = GRIDS[g]; nc_, nr_ = p["NCOLS"], p["NROWS"]
    path = f"{OUTDIR}/emiss.{g}.nc"
    ds = nc.Dataset(path, "w", format="NETCDF4_CLASSIC")
    ds.createDimension("TSTEP", None)
    ds.createDimension("DATE-TIME", 2)
    ds.createDimension("LAY", 1)
    ds.createDimension("VAR", len(CAMX_SPECIES))
    ds.createDimension("ROW", nr_)
    ds.createDimension("COL", nc_)
    NT = 24
    tflag = ds.createVariable("TFLAG", "i4", ("TSTEP", "VAR", "DATE-TIME"))
    tflag.units = "YYYYDDD,HHMMSS"; tflag.long_name = "Start time flag"
    tflag.var_desc = "Timestep start date and time"
    etflag = ds.createVariable("ETFLAG", "i4", ("TSTEP", "VAR", "DATE-TIME"))
    etflag.units = "YYYYDDD,HHMMSS"; etflag.long_name = "End time flag"
    etflag.var_desc = "Timestep end date and time"
    for t in range(NT):
        tflag[t, :, 0] = SDATE; tflag[t, :, 1] = t * 10000
        eh = (t + 1) % 24
        etflag[t, :, 0] = SDATE + (1 if t == 23 else 0); etflag[t, :, 1] = eh * 10000
    # spesies (24 jam identik = profil temporal datar)
    for sp in CAMX_SPECIES:
        v = ds.createVariable(sp, "f4", ("TSTEP", "LAY", "ROW", "COL"))
        v.long_name = f"{sp:<16}"; v.var_desc = f"{sp} emissions"
        v.units = "g hr-1" if sp in AERO else "mol hr-1"
        v.coordinates = "latitude longitude"
        field = out[sp].astype("f4")[None, None, :, :]
        v[:] = np.repeat(field, NT, axis=0)
    # global attributes (IOAPI/CAMx)
    ds.SDATE = SDATE; ds.STIME = 0; ds.TSTEP = 10000; ds.NSTEPS = NT
    ds.NCOLS = nc_; ds.NROWS = nr_; ds.NLAYS = 1; ds.NVARS = len(CAMX_SPECIES)
    ds.P_ALP = PROJATTR["P_ALP"]; ds.P_BET = PROJATTR["P_BET"]; ds.P_GAM = PROJATTR["P_GAM"]
    ds.XCENT = PROJATTR["XCENT"]; ds.YCENT = PROJATTR["YCENT"]
    ds.XORIG = p["XORIG"]; ds.YORIG = p["YORIG"]; ds.XCELL = p["XCELL"]; ds.YCELL = p["XCELL"]
    ds.CPROJ = PROJATTR["CPROJ"]; ds.GDTYP = PROJATTR["GDTYP"]; ds.IUTM = PROJATTR["IUTM"]; ds.ISTAG = PROJATTR["ISTAG"]; ds.ITZON = PROJATTR["ITZON"]
    ds.CAMx_NAME = "EMISSIONS"; ds.NOTE = "EMISSIONS"; ds.FILEDESC = "EDGAR v8.1 AP 2022 Nov -> CAMx"
    ds.FTYPE = 1; ds.NTHIK = 1; ds.VGTYP = 6; ds.VGTOP = np.float32(10000.0)
    ds.VGLVLS = np.array([0, 0], "f4")
    ds.GDNAM = f"{('CAMx_'+g):<16}"; ds.UPNAM = f"{'EDGAR2CAMx':<16}"
    ds.setncattr("VAR-LIST", "".join(f"{s:<16}" for s in CAMX_SPECIES))
    ds.close()
    return path

# ---------------- eksekusi + diagnostik ----------------
print("\n=== Rakit spesies & tulis NetCDF ===")
for g in GRIDS:
    out = build_species(acc[g])
    path = write_camx(g, out)
    # ringkas total domain (Gg/tahun kasar = ton/bulan x12/1000)
    NOx_gg = (out["NO"]*MW["NO2"] + out["NO2"]*MW["NO2"]).sum() * HOURS / 1e6 * 12 / 1e3
    CO_gg  = out["CO"].sum() * MW["CO"] * HOURS / 1e6 * 12 / 1e3
    SO2_gg = out["SO2"].sum() * MW["SO2"] * HOURS / 1e6 * 12 / 1e3
    NH3_gg = out["NH3"].sum() * MW["NH3"] * HOURS / 1e6 * 12 / 1e3
    voc_g  = sum(out[sp].sum() * VOC_MW[sp] for sp in VOC_MW)          # g/jam
    VOC_gg = voc_g * HOURS / 1e6 * 12 / 1e3
    pm25_gg = (out["PEC"] + out["POA"] + out["FPRM"]).sum() * HOURS / 1e6 * 12 / 1e3
    print(f"\n  [{g}] -> {path}")
    print(f"    Total domain (Gg/tahun, proyeksi kasar dari Nov):")
    print(f"      NOx(asNO2) {NOx_gg:8.1f} | CO {CO_gg:8.1f} | SO2 {SO2_gg:7.1f}"
          f" | NH3 {NH3_gg:6.1f} | NMVOC {VOC_gg:7.1f} | PM2.5(prim) {pm25_gg:6.1f}")
    print(f"    NO mol/jam max {out['NO'].max():.4g} | PEC g/jam max {out['PEC'].max():.4g}"
          f" | POA g/jam max {out['POA'].max():.4g}")

print("\nSELESAI. Cek: ncdump -h run/emiss/emiss.d01.nc | head")
print("(Profil temporal masih DATAR/24 jam identik; profil diurnal per-sektor = penyempurnaan berikutnya.)")
