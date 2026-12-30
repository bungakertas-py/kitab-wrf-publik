#!/usr/bin/env python3
# =====================================================================
# EDGAR v8.1 AP (2022) -> file emisi format anthro_emis (WRF-Chem MOZCART)
#
# BEDA dari edgar_to_camx.py: TIDAK regrid (anthro_emis yang regrid).
# Converter ini hanya: baca EDGAR 0.1 deg global -> konversi
# ton/bulan/sel -> FLUX kg m-2 s-1 -> speciasi ke species MOZART ->
# tulis SATU netCDF per species (global 0.1 deg, 12 langkah bulanan).
# Hasil = aset REUSABLE untuk domain/proyeksi/periode APA PUN.
#
# KONTRAK (dari get_units data_file_utils.f90 + mozcart.inp):
#   file   : <PREFIX><species><SUFFIX>            (satu per species)
#   var    : 'emis_tot'  dim [time,lat,lon]  units 'kg m-2 s-1'
#   koord  : lon,lat (1-D derajat, pusat sel), time (days since YYYY-01-01), date
#   anthro_emis: gas  -> x 3.6e12 / MW  = mol/km2/hr ; aero -> x 1e9 = ug/m2/s
#
# SPECIASI EDGAR9 -> MOZART (mass-based; anthro_emis /MW pakai src_names):
#   NOx(as NO2)-> NO  (x 30/46)   CO->CO   SO2->SO2   NH3->NH3
#   OC->OC(aero, x OM_OC)         BC->BC(aero)
#   NMVOC-> 14 VOC MOZART via profil massa per-arketipe-sektor (representatif)
#   (PM2.5/PM10 -> p25/p10 = refinement opsional, BELUM disertakan)
#
# Jalankan:  python3 /mnt/c/BuildWRF/WRF-Chem-upgrade/edgar_to_wrfchem.py
# Cepat-uji: EDG_MONTHS=11 python3 ... (hanya Nov -> kecil & cepat)
# =====================================================================
import os, calendar, datetime, zipfile
import numpy as np
import netCDF4 as nc

# ------------------------- konfigurasi (env) -------------------------
R       = 6371000.0
BASE    = os.environ.get("EDG_EDGAR_DIR", "/mnt/d/DATA EDGAR/v8.1_AP")
OUT     = os.environ.get("EDG_OUT",       "/home/ayas/DATA/EDGAR2022_MOZART")
YEAR    = int(os.environ.get("EDG_YEAR",  "2022"))
PRODUCT = os.environ.get("EDG_PRODUCT",   "FT2022")
OM_OC   = float(os.environ.get("EDG_OM_OC", "1.0"))   # OC diemisikan sbg C (GOCART); 1.0=langsung
PREFIX  = os.environ.get("EDG_PREFIX",    "EDGAR_2022_emi_")
SUFFIX  = os.environ.get("EDG_SUFFIX",    ".0.1x0.1.nc")
VARN    = "emis_tot"

# bulan: "1-12" (default) atau daftar "11" / "10,11,12"
_m = os.environ.get("EDG_MONTHS", "1-12")
if "-" in _m:
    _a, _b = _m.split("-"); MONTHS = list(range(int(_a), int(_b) + 1))
else:
    MONTHS = [int(x) for x in _m.split(",")]
MIDX = [m - 1 for m in MONTHS]            # indeks 0-based di var emissions(time=12)
NMON = len(MONTHS)

SECTORS = ["AGRICULTURE", "BUILDINGS", "FUEL_EXPLOITATION", "IND_COMBUSTION",
           "IND_PROCESSES", "POWER_INDUSTRY", "TRANSPORT", "WASTE"]

# ------------------------- speciasi NMVOC -------------------------
# 14 species VOC MOZART antropogenik.
VOC_SPECIES = ["BIGALK", "BIGENE", "C2H4", "C2H5OH", "C2H6", "C3H6", "C3H8",
               "CH2O", "CH3CHO", "CH3COCH3", "CH3OH", "MEK", "TOLUENE", "CH3COOH"]

# FRAKSI MASSA total NMVOC -> species MOZART (jumlah ~1,0). REPRESENTATIF &
# mudah diganti (kelak pakai EDGAR VOC_spec gridded eksak). MOZART melumpkan
# aromatik ke TOLUENE, alkana>=C4 ke BIGALK, alkena>=C4 ke BIGENE.
PROF_COMB = dict(C2H6=.05, C3H8=.02, BIGALK=.22, C2H4=.11, C3H6=.04, BIGENE=.04,
                 CH2O=.10, CH3CHO=.06, CH3COCH3=.02, MEK=.03, CH3OH=.05,
                 C2H5OH=.03, TOLUENE=.20, CH3COOH=.03)
PROF_TRAN = dict(C2H6=.05, C3H8=.03, BIGALK=.30, C2H4=.08, C3H6=.05, BIGENE=.04,
                 CH2O=.04, CH3CHO=.03, CH3COCH3=.02, MEK=.02, CH3OH=.02,
                 C2H5OH=.03, TOLUENE=.27, CH3COOH=.02)
PROF_SOLV = dict(C2H6=.06, C3H8=.05, BIGALK=.38, C2H4=.03, C3H6=.03, BIGENE=.03,
                 CH2O=.02, CH3CHO=.02, CH3COCH3=.06, MEK=.05, CH3OH=.06,
                 C2H5OH=.06, TOLUENE=.13, CH3COOH=.02)
GROUP = {"POWER_INDUSTRY": "COMB", "IND_COMBUSTION": "COMB", "BUILDINGS": "COMB",
         "WASTE": "COMB", "AGRICULTURE": "COMB", "TRANSPORT": "TRAN",
         "IND_PROCESSES": "SOLV", "FUEL_EXPLOITATION": "SOLV"}
PROFG = {"COMB": PROF_COMB, "TRAN": PROF_TRAN, "SOLV": PROF_SOLV}

# MW efektif (utk diagnostik Tg/thn saja; anthro_emis pakai MW dari src_names)
VOC_MW = dict(BIGALK=72., BIGENE=56., C2H4=28., C2H5OH=46., C2H6=30., C3H6=42.,
              C3H8=44., CH2O=30., CH3CHO=44., CH3COCH3=58., CH3OH=32., MEK=72.,
              TOLUENE=92., CH3COOH=60.)

# ------------------------- metadata grid EDGAR -------------------------
def edgar_meta():
    zp = f"{BASE}/NOx/bkl_TRANSPORT_emi_nc.zip"
    mem = f"v8.1_{PRODUCT}_AP_NOx_{YEAR}_bkl_TRANSPORT_emi.nc"
    ds = nc.Dataset("m", memory=zipfile.ZipFile(zp).read(mem))
    lon = np.asarray(ds["lon"][:], "f8"); lat = np.asarray(ds["lat"][:], "f8")
    tim = np.asarray(ds["time"][:], "f8")[MIDX]
    ds.close()
    return lon, lat, tim

ELON, ELAT, ETIME = edgar_meta()
NLON, NLAT = ELON.size, ELAT.size
# tanggal YYYYMMDD dari time (days since YYYY-01-01)
_base = datetime.date(YEAR, 1, 1)
DATES = np.array([int((_base + datetime.timedelta(days=float(t))).strftime("%Y%m%d"))
                  for t in ETIME], "i4")
# luas sel (m^2) per baris lintang; detik per bulan terpilih
_h = np.deg2rad(0.05)
AREA = (R ** 2) * np.deg2rad(0.1) * (np.sin(np.deg2rad(ELAT) + _h) -
                                     np.sin(np.deg2rad(ELAT) - _h))         # [NLAT]
SEC_MONTH = np.array([calendar.monthrange(YEAR, m)[1] * 86400.0 for m in MONTHS])  # [NMON]

# ------------------------- IO EDGAR + konversi -------------------------
def read_member(subst, sector):
    zp = f"{BASE}/{subst}/bkl_{sector}_emi_nc.zip"
    mem = f"v8.1_{PRODUCT}_AP_{subst}_{YEAR}_bkl_{sector}_emi.nc"
    with zipfile.ZipFile(zp) as z:
        data = z.read(mem)
    ds = nc.Dataset("m", memory=data)
    em = np.ma.filled(ds["emissions"][MIDX], 0.0).astype("f4")   # [NMON,NLAT,NLON] ton/bln/sel
    ds.close()
    return em

def to_flux(em):                               # ton/bulan/sel -> kg m-2 s-1
    fac = (1000.0 / SEC_MONTH)[:, None, None]   # kg/ton / (detik/bulan)
    return (em * fac) / AREA[None, :, None]

os.makedirs(OUT, exist_ok=True)

def write_species(sp, flux, aero):
    path = f"{OUT}/{PREFIX}{sp}{SUFFIX}"
    ds = nc.Dataset(path, "w", format="NETCDF3_64BIT_OFFSET")
    ds.createDimension("lon", NLON); ds.createDimension("lat", NLAT)
    ds.createDimension("time", NMON)
    v = ds.createVariable("lon", "f8", ("lon",)); v.units = "degrees_east";  v.long_name = "longitude"; v[:] = ELON
    v = ds.createVariable("lat", "f8", ("lat",)); v.units = "degrees_north"; v.long_name = "latitude";  v[:] = ELAT
    v = ds.createVariable("time", "f8", ("time",)); v.units = f"days since {YEAR}-01-01 00:00:00"; v[:] = ETIME
    v = ds.createVariable("date", "i4", ("time",)); v.long_name = "current date (YYYYMMDD)"; v[:] = DATES
    v = ds.createVariable("datesec", "i4", ("time",)); v.long_name = "seconds of day"; v[:] = 0
    ve = ds.createVariable(VARN, "f4", ("time", "lat", "lon"))
    ve.units = "kg m-2 s-1"
    ve.long_name = f"{sp} anthropogenic emission flux ({'aerosol' if aero else 'gas'})"
    ve[:] = flux.astype("f4")
    ds.Conventions = "CF-1.0"
    ds.title = f"EDGAR v8.1 {PRODUCT} {YEAR} -> WRF-Chem MOZCART, species {sp}"
    ds.source = "EDGAR v8.1 AP; edgar_to_wrfchem.py"
    ds.close()
    return path

def tot_Tg(flux, mw=None):     # jumlah global (Tg/thn kasar): flux*area*sec_year
    m = (flux * AREA[None, :, None]).sum(axis=(1, 2)) * SEC_MONTH   # kg/bulan total
    return m.sum() / NMON * 12.0 / 1e9                              # Tg/thn (rata2 bln x12)

# ------------------------- species LANGSUNG (baca 1x/substansi) -------------------------
print(f"=== EDGAR {YEAR} -> WRF-Chem MOZART | bulan {MONTHS} | OUT={OUT} ===")
def do_direct(subst, sp, factor, aero):
    acc = np.zeros((NMON, NLAT, NLON), "f4")
    n = 0
    for sector in SECTORS:
        try:
            acc += read_member(subst, sector); n += 1
        except (FileNotFoundError, KeyError, OSError):
            continue
    flux = to_flux(acc) * factor
    path = write_species(sp, flux, aero)
    unit = "Tg/thn"
    print(f"  [{sp:8s}] <- {subst:6s} ({n} sektor)  {tot_Tg(flux):8.3f} {unit}  -> {os.path.basename(path)}")
    del acc, flux

do_direct("NOx", "NO",  30.0 / 46.0, False)   # NOx as-NO2 -> massa NO (anthro /30 = mol NOx)
do_direct("CO",  "CO",  1.0, False)
do_direct("SO2", "SO2", 1.0, False)
do_direct("NH3", "NH3", 1.0, False)
do_direct("OC",  "OC",  OM_OC, True)          # aerosol
do_direct("BC",  "BC",  1.0, True)            # aerosol

# ------------------------- VOC (NMVOC -> 14 species) -------------------------
# baca NMVOC 1x/sektor, jumlahkan flux per GRUP arketipe (3 array -> hemat RAM)
print("  membaca NMVOC (8 sektor) ...")
grp = {"COMB": None, "TRAN": None, "SOLV": None}
for sector in SECTORS:
    try:
        f = to_flux(read_member("NMVOC", sector))     # kg m-2 s-1
    except (FileNotFoundError, KeyError, OSError):
        continue
    g = GROUP[sector]
    grp[g] = f if grp[g] is None else grp[g] + f
for g in grp:
    if grp[g] is None:
        grp[g] = np.zeros((NMON, NLAT, NLON), "f4")

voc_Tg = 0.0
for sp in VOC_SPECIES:
    flux = np.zeros((NMON, NLAT, NLON), "f4")
    for g in grp:
        frac = PROFG[g].get(sp, 0.0)
        if frac:
            flux += grp[g] * frac
    path = write_species(sp, flux, False)
    t = tot_Tg(flux); voc_Tg += t
    print(f"  [{sp:8s}] <- NMVOC            {t:8.3f} Tg/thn  -> {os.path.basename(path)}")
    del flux

print(f"\nSELESAI. {len(VOC_SPECIES)+6} file di {OUT}")
print(f"  Total NMVOC-speciated ~ {voc_Tg:.2f} Tg/thn (jumlah 14 VOC).")
print("  Cek: ncdump -h <OUT>/EDGAR_2022_emi_NO.0.1x0.1.nc | head -30")
print("  (Profil VOC representatif; temporal = bulanan flat. Refinement: EDGAR VOC_spec, p25/p10.)")
