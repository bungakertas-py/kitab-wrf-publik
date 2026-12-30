import sys, netCDF4 as nc, numpy as np
d = sys.argv[1] if len(sys.argv) > 1 else "/tmp/edgar_test"
for sp in ["NO", "CO", "OC", "BC", "TOLUENE", "BIGALK"]:
    ds = nc.Dataset(f"{d}/EDGAR_2022_emi_{sp}.0.1x0.1.nc")
    e = ds["emis_tot"][:]
    u = ds["emis_tot"].units
    dims = ds["emis_tot"].dimensions
    print(f"{sp:8s} units={u!r} dims={dims} shape={e.shape}")
    print(f"         min={e.min():.3e} max={e.max():.3e} mean={e.mean():.3e} "
          f"NaN={int(np.isnan(e).sum())} neg={int((e < 0).sum())}")
    print(f"         date={ds['date'][:]} time={ds['time'][:]}")
    ds.close()
