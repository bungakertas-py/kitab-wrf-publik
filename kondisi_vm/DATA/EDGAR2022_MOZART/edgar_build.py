#!/usr/bin/env python3
# EDGAR v8.1 AP (2022) -> dataset emisi siap-anthro_emis (format MOZCART).
# Satu kali jalan: gas + VOC + BC/OC + PM, 23 species, nama file = src_names anthro.
# (21 dasar + 2 turunan PM untuk MOZCART: PM25_OTHER, PM10_COARSE; lihat build_pm_derived)
# Output per species: var emis_tot(time,lat,lon) kg m-2 s-1, global 0.1 deg.
import os, sys, calendar, datetime, zipfile
try:
    import numpy as np
    import netCDF4 as nc
except ModuleNotFoundError as e:
    sys.exit(
        f"dependensi Python hilang: {e.name}\n"
        "pasang dulu (pilih satu):\n"
        "  sudo apt install -y python3-netcdf4 python3-numpy\n"
        "  python3 -m venv ~/.venv-edgar && ~/.venv-edgar/bin/pip install numpy netCDF4\n"
        "atau jalankan lewat ./build_edgar.sh (menyiapkan venv otomatis)."
    )

R       = 6371000.0
BASE    = os.environ.get("EDG_EDGAR_DIR", "/home/sak/CHEM_CAMX/chem-upgrade/data/edgar_2022")
OUT     = os.environ.get("EDG_OUT",       "/home/sak/EnviroCircle/4_Emisi/edgar2022_out")
YEAR    = int(os.environ.get("EDG_YEAR",  "2022"))
PRODUCT = os.environ.get("EDG_PRODUCT",   "FT2022")
PREFIX  = os.environ.get("EDG_PREFIX",    "EDGAR_2022_emi_")
SUFFIX  = os.environ.get("EDG_SUFFIX",    ".0.1x0.1.nc")
OM_OC   = float(os.environ.get("EDG_OM_OC", "1.0"))

_m = os.environ.get("EDG_MONTHS", "1-12")
MONTHS = (list(range(int(_m.split("-")[0]), int(_m.split("-")[1]) + 1))
          if "-" in _m else [int(x) for x in _m.split(",")])
MIDX = [m - 1 for m in MONTHS]
NMON = len(MONTHS)

SECTORS = ["AGRICULTURE", "BUILDINGS", "FUEL_EXPLOITATION", "IND_COMBUSTION",
           "IND_PROCESSES", "POWER_INDUSTRY", "TRANSPORT", "WASTE"]

# nama_output -> (substansi EDGAR, faktor massa, aerosol)
# NOx: massa as-NO2 -> massa NO (x30/46); anthro_emis bagi MW=30 dari src_names NOx(30).
DIRECT = [
    ("NOx",   "NOx",   30.0 / 46.0, False),
    ("CO",    "CO",    1.0,         False),
    ("SO2",   "SO2",   1.0,         False),
    ("NH3",   "NH3",   1.0,         False),
    ("OC",    "OC",    OM_OC,       True),
    ("BC",    "BC",    1.0,         True),
    ("PM2.5", "PM2.5", 1.0,         True),
    ("PM10",  "PM10",  1.0,         True),
]

# NMVOC -> 13 VOC MOZART lewat profil massa per arketipe sektor. Jumlah tiap
# profil ~0.98: sisanya asam asetat, yang tidak dibawa mekanisme, jadi dibuang.
VOC_PROFILE = {
    "COMB": dict(C2H6=.05, C3H8=.02, BIGALK=.22, C2H4=.11, C3H6=.04, BIGENE=.04,
                 CH2O=.10, CH3CHO=.06, CH3COCH3=.02, MEK=.03, CH3OH=.05, C2H5OH=.03, TOLUENE=.20),
    "TRAN": dict(C2H6=.05, C3H8=.03, BIGALK=.30, C2H4=.08, C3H6=.05, BIGENE=.04,
                 CH2O=.04, CH3CHO=.03, CH3COCH3=.02, MEK=.02, CH3OH=.02, C2H5OH=.03, TOLUENE=.27),
    "SOLV": dict(C2H6=.06, C3H8=.05, BIGALK=.38, C2H4=.03, C3H6=.03, BIGENE=.03,
                 CH2O=.02, CH3CHO=.02, CH3COCH3=.06, MEK=.05, CH3OH=.06, C2H5OH=.06, TOLUENE=.13),
}
ARCHETYPE = {"POWER_INDUSTRY": "COMB", "IND_COMBUSTION": "COMB", "BUILDINGS": "COMB",
             "WASTE": "COMB", "AGRICULTURE": "COMB", "TRANSPORT": "TRAN",
             "IND_PROCESSES": "SOLV", "FUEL_EXPLOITATION": "SOLV"}
VOC_SPECIES = sorted({sp for prof in VOC_PROFILE.values() for sp in prof})


def grid_meta():
    zp = f"{BASE}/NOx/bkl_TRANSPORT_emi_nc.zip"
    mem = f"v8.1_{PRODUCT}_AP_NOx_{YEAR}_bkl_TRANSPORT_emi.nc"
    ds = nc.Dataset("m", memory=zipfile.ZipFile(zp).read(mem))
    lon = np.asarray(ds["lon"][:], "f8")
    lat = np.asarray(ds["lat"][:], "f8")
    tim = np.asarray(ds["time"][:], "f8")[MIDX]
    ds.close()
    return lon, lat, tim


ELON, ELAT, ETIME = grid_meta()
NLON, NLAT = ELON.size, ELAT.size
_base = datetime.date(YEAR, 1, 1)
DATES = np.array([int((_base + datetime.timedelta(days=float(t))).strftime("%Y%m%d"))
                  for t in ETIME], "i4")
_h = np.deg2rad(0.05)
AREA = (R ** 2) * np.deg2rad(0.1) * (np.sin(np.deg2rad(ELAT) + _h) - np.sin(np.deg2rad(ELAT) - _h))
SEC_MONTH = np.array([calendar.monthrange(YEAR, m)[1] * 86400.0 for m in MONTHS])


def read_member(subst, sector):
    zp = f"{BASE}/{subst}/bkl_{sector}_emi_nc.zip"
    mem = f"v8.1_{PRODUCT}_AP_{subst}_{YEAR}_bkl_{sector}_emi.nc"
    with zipfile.ZipFile(zp) as z:
        ds = nc.Dataset("m", memory=z.read(mem))
    em = np.ma.filled(ds["emissions"][MIDX], 0.0).astype("f4")
    ds.close()
    return em


def sum_sectors(subst):
    acc = np.zeros((NMON, NLAT, NLON), "f4")
    n = 0
    for sector in SECTORS:
        try:
            acc += read_member(subst, sector)
            n += 1
        except (FileNotFoundError, KeyError, OSError):
            continue
    return acc, n


def to_flux(em):                                   # ton/bulan/sel -> kg m-2 s-1
    return (em * (1000.0 / SEC_MONTH)[:, None, None]) / AREA[None, :, None]


def total_tg(flux):                                # diagnostik Tg/thn
    return (flux * AREA[None, :, None]).sum() * SEC_MONTH.mean() / NMON * 12.0 / 1e9


def write_species(name, flux, aero):
    path = f"{OUT}/{PREFIX}{name}{SUFFIX}"
    if os.path.lexists(path):
        os.remove(path)
    ds = nc.Dataset(path, "w", format="NETCDF3_64BIT_OFFSET")
    ds.createDimension("lon", NLON)
    ds.createDimension("lat", NLAT)
    ds.createDimension("time", NMON)
    v = ds.createVariable("lon", "f8", ("lon",)); v.units = "degrees_east"; v.long_name = "longitude"; v[:] = ELON
    v = ds.createVariable("lat", "f8", ("lat",)); v.units = "degrees_north"; v.long_name = "latitude"; v[:] = ELAT
    v = ds.createVariable("time", "f8", ("time",)); v.units = f"days since {YEAR}-01-01 00:00:00"; v[:] = ETIME
    ds.createVariable("date", "i4", ("time",))[:] = DATES
    ds.createVariable("datesec", "i4", ("time",))[:] = 0
    ve = ds.createVariable("emis_tot", "f4", ("time", "lat", "lon"))
    ve.units = "kg m-2 s-1"
    ve.long_name = f"{name} anthropogenic emission flux ({'aerosol' if aero else 'gas'})"
    ve[:] = flux.astype("f4")
    ds.Conventions = "CF-1.0"
    ds.title = f"EDGAR v8.1 {PRODUCT} {YEAR} -> WRF-Chem, species {name}"
    ds.source = "EDGAR v8.1 AP; edgar_build.py"
    ds.close()
    return os.path.basename(path)


def build_direct():
    for name, subst, factor, aero in DIRECT:
        em, n = sum_sectors(subst)
        flux = to_flux(em) * factor
        fn = write_species(name, flux, aero)
        print(f"  {name:8s} <- {subst:6s} {n} sektor  {total_tg(flux):8.3f} Tg/thn  {fn}")
        del em, flux


def build_voc():
    groups = {g: np.zeros((NMON, NLAT, NLON), "f4") for g in VOC_PROFILE}
    for sector in SECTORS:
        try:
            f = to_flux(read_member("NMVOC", sector))
        except (FileNotFoundError, KeyError, OSError):
            continue
        groups[ARCHETYPE[sector]] += f
    for sp in VOC_SPECIES:
        flux = np.zeros((NMON, NLAT, NLON), "f4")
        for g, prof in VOC_PROFILE.items():
            frac = prof.get(sp, 0.0)
            if frac:
                flux += groups[g] * frac
        fn = write_species(sp, flux, False)
        print(f"  {sp:8s} <- NMVOC         {total_tg(flux):8.3f} Tg/thn  {fn}")
        del flux


def build_pm_derived():
    # MOZCART menjumlah E_PM_25->p25, E_PM_10->p10, E_BC->bc1, E_OC->oc1 TERPISAH
    # (WRF chem/module_emissions_anthropogenics.F), sedangkan PM2.5 EDGAR sudah memuat BC+OM
    # dan PM10 memuat PM2.5 -> tanpa ini terhitung ganda. anthro_emis tak bisa mengurangkan.
    # OM = 1.3 x OC (rasio OM/OC primer fosil/biofuel), sisa negatif dipotong 0.
    def rd(n):
        with nc.Dataset(f"{OUT}/{PREFIX}{n}{SUFFIX}") as d:
            return np.asarray(d["emis_tot"][:], "f4")
    pm25, bc, oc = rd("PM2.5"), rd("BC"), rd("OC") / OM_OC     # oc -> kembali ke massa karbon
    other = np.maximum(pm25 - bc - 1.3 * oc, 0.0); del bc, oc
    fn = write_species("PM25_OTHER", other, True)
    print(f"  {'PM25_OTHER':11s} <- PM2.5-BC-1.3*OC {total_tg(other):8.3f} Tg/thn  {fn}"); del other
    coarse = np.maximum(rd("PM10") - pm25, 0.0); del pm25
    fn = write_species("PM10_COARSE", coarse, True)
    print(f"  {'PM10_COARSE':11s} <- PM10-PM2.5      {total_tg(coarse):8.3f} Tg/thn  {fn}")


def main():
    os.makedirs(OUT, exist_ok=True)
    print(f"EDGAR {YEAR} -> {OUT} | bulan {MONTHS}")
    build_direct()
    build_voc()
    build_pm_derived()
    produced = len(DIRECT) + len(VOC_SPECIES) + 2
    print(f"selesai: {produced} species di {OUT}")


if __name__ == "__main__":
    main()
