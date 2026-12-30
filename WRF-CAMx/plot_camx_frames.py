#!/usr/bin/env python3
# =====================================================================
# Frame CAMx d01 untuk animasi -- BANDINGKAN SEMUA BASEMAP.
#   Output: run/plots/<basemap>/<variabel>/<var>_<t>.png
#   - konsentrasi: contourf halus, cmap jet, level diskret
#   - angin: partikel bergerak (ala velocity.js)
#   - frame fit domain (di-crop tipis), judul WIB
#
# SAMPLE = beberapa frame (cepat, buat milih basemap).
#   -> setelah pilih, set BASEMAP_LIST=["pilihanmu"] & SAMPLE=None utk 72 frame.
#
# Butuh: sudo apt install -y python3-matplotlib python3-cartopy python3-scipy
# Jalankan: python3 /mnt/c/ModulCAMx/plot_camx_frames.py
# =====================================================================
import os
import numpy as np
import netCDF4 as nc
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import BoundaryNorm, to_rgba
from matplotlib.collections import LineCollection
import matplotlib.dates as mdates
import cartopy.crs as ccrs
import cartopy.io.img_tiles as cimgt
import shapely.geometry as sgeom
from scipy.interpolate import RegularGridInterpolator
from pyproj import CRS as PCRS, Transformer as PTF
from datetime import datetime, timedelta

RUN   = "/home/ayas/Build_WRF/WRF-CAMx/run"
AVRG  = f"{RUN}/outputs/CAMx.jakarta.nov2025.avrg.grd01.nc"
MET3D = f"{RUN}/met/camx.3d.d01.nc"
MET2D = f"{RUN}/met/camx.2d.d01.nc"
OUT   = f"{RUN}/plots"

# ----- PILIHAN -----
BASEMAP_LIST = ["satellite"]
SAMPLE = None            # None = semua 72 frame; atau daftar timestep utk cepat
# -------------------

FINE   = 300
ZOOM   = 8
CALPHA = 0.66
FPAD_F = 0.03            # crop frame
NPART, PSTEPS, PDT, PMAXAGE, PRESEED = 1600, 3, 700.0, 45, 0.02
np.random.seed(0)

BASEMAPS = {
    "satellite": ("https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}", "white"),
    "voyager":   ("https://a.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png", "#111111"),
    "positron":  ("https://a.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png", "#111111"),
    "gray":      ("https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}", "#222222"),
    "terrain":   ("https://server.arcgisonline.com/ArcGIS/rest/services/World_Terrain_Base/MapServer/tile/{z}/{y}/{x}", "#111111"),
    "dark":      ("https://a.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png", "white"),
    "osm":       ("https://a.tile.openstreetmap.org/{z}/{x}/{y}.png", "#111111"),
}

XCENT, YCENT, TL, R = 106.845, -6.230, -6.998, 6370000.0
XORIG, YORIG, DX, N = -294488.84375, -292464.84375, 9000.0, 65
_X0, _X1 = XORIG, XORIG + N * DX
_Y0, _Y1 = YORIG, YORIG + N * DX
FPX, FPY = FPAD_F * (_X1 - _X0), FPAD_F * (_Y1 - _Y0)

class _LCC(ccrs.Projection):
    def __init__(s):
        super().__init__(f"+proj=lcc +lat_1={TL} +lat_2={TL} +lat_0={YCENT} "
                         f"+lon_0={XCENT} +R={R} +units=m +no_defs")
        s.bounds = (_X0, _X1, _Y0, _Y1)
    @property
    def boundary(s):
        return sgeom.LinearRing([(_X0, _Y0), (_X0, _Y1), (_X1, _Y1), (_X1, _Y0), (_X0, _Y0)])
    @property
    def x_limits(s): return (_X0, _X1)
    @property
    def y_limits(s): return (_Y0, _Y1)
    @property
    def threshold(s): return 1000.0
PROJ = _LCC()

def make_tiles(url):
    class _T(cimgt.GoogleTiles):
        def _image_url(s, tile):
            x, y, z = tile
            return url.format(x=x, y=y, z=z)
    return _T()

xc = XORIG + (np.arange(N) + 0.5) * DX
yc = YORIG + (np.arange(N) + 0.5) * DX
fxe = np.linspace(xc.min(), xc.max(), FINE)
fye = np.linspace(yc.min(), yc.max(), FINE)
FX, FY = np.meshgrid(fxe, fye)
def interp_fine(field):
    rgi = RegularGridInterpolator((yc, xc), field, bounds_error=False, fill_value=np.nan)
    return rgi((FY, FX))

ds = nc.Dataset(AVRG)
dm = nc.Dataset(MET3D)
NT = ds.dimensions["TSTEP"].size
U, V = dm["uwind"], dm["vwind"]

def pm25(t):
    s = np.zeros((N, N))
    for v in ("PEC", "HOA", "FPRM", "PNO3", "PSO4", "PNH4"):
        s += np.asarray(ds[v][t, 0, :, :], float)
    return s
def o3(t): return np.asarray(ds["O3"][t, 0, :, :], float) * 1000.0
def no(t): return np.asarray(ds["NO"][t, 0, :, :], float) * 1000.0

VARS = {
    "pm25": dict(fn=pm25, levels=[10, 15, 25, 40, 60, 85, 115, 150],
                 label="PM$_{2.5}$ (µg m$^{-3}$)", unit="µg m$^{-3}$"),
    "no":   dict(fn=no,   levels=[5, 10, 20, 40, 70, 110, 160, 220, 300],
                 label="NO (ppb)", unit="ppb"),
    "o3":   dict(fn=o3,   levels=[10, 15, 20, 25, 30, 40, 50, 65, 85, 100],
                 label="O$_3$ (ppb)", unit="ppb"),
}
VARNAME = {"pm25": "PM2.5", "no": "NO", "o3": "O3"}
CMAP = plt.get_cmap("jet")
SAVE = set(range(NT)) if SAMPLE is None else set(SAMPLE)

def wib_of(t):
    tf = ds["TFLAG"][t, 0, :]
    yr = int(tf[0]) // 1000; ddd = int(tf[0]) % 1000; hh = int(tf[1]) // 10000
    return datetime(yr, 1, 1) + timedelta(days=ddd - 1, hours=hh + 7)

def reseed(mask, px, py, age):
    n = int(mask.sum())
    if n:
        px[mask] = np.random.uniform(_X0, _X1, n)
        py[mask] = np.random.uniform(_Y0, _Y1, n)
        age[mask] = 0

# ---- PBL rata-rata JAKARTA + waktu WIB untuk panel bawah ----
_lccp = PCRS.from_proj4(f"+proj=lcc +lat_1={TL} +lat_2={TL} +lat_0={YCENT} "
                        f"+lon_0={XCENT} +R={R} +units=m +no_defs")
_toll = PTF.from_crs(_lccp, PCRS.from_epsg(4326), always_xy=True)
_Xc, _Yc = np.meshgrid(xc, yc)
_LONc, _LATc = _toll.transform(_Xc, _Yc)
JAK = (_LONc >= 106.60) & (_LONc <= 107.00) & (_LATc >= -6.45) & (_LATc <= -6.05)
dm2 = nc.Dataset(MET2D)
PBL = np.array([np.asarray(dm2["pblysu"][t, 0], float)[JAK].mean() for t in range(NT)])
TIMES = [wib_of(t) for t in range(NT)]
PBL_YMAX = np.ceil(PBL.max() / 100.0) * 100.0
# posisi tengah tiap hari (utk label tanggal di bawah baris jam)
_days = sorted({dt.date() for dt in TIMES})
DAY_LABELS = []
for _d in _days:
    _tin = [dt for dt in TIMES if dt.date() == _d]
    DAY_LABELS.append((_tin[0] + (_tin[-1] - _tin[0]) / 2, _d.strftime("%d %b")))

def draw_pbl_panel(fig, t):
    axp = fig.add_axes([0.09, 0.105, 0.84, 0.15])
    axp.fill_between(TIMES, PBL, color="#4C78A8", alpha=0.20, zorder=1)
    axp.plot(TIMES, PBL, color="#2C4B6E", lw=1.5, zorder=2)
    axp.plot([TIMES[t], TIMES[t]], [0, PBL[t]], color="#E4572E", lw=1.4, zorder=3)  # mentok di dot
    axp.plot([TIMES[t]], [PBL[t]], "o", color="#E4572E", ms=6, mec="white", mew=0.8, zorder=5)
    axp.annotate(f"{PBL[t]:.0f} m", (TIMES[t], PBL[t]), textcoords="offset points",
                 xytext=(7, 4), fontsize=9.5, weight="bold", color="#E4572E",
                 bbox=dict(fc="white", ec="none", alpha=0.65, pad=1))
    axp.set_ylim(0, PBL_YMAX)
    axp.set_xlim(TIMES[0], TIMES[-1])
    axp.set_ylabel("PBL (m)", fontsize=9)
    axp.set_title("Tinggi lapisan batas — rata-rata Jakarta", fontsize=9.5, loc="left", pad=3)
    axp.grid(axis="both", ls=":", lw=0.5, color="0.8")
    axp.xaxis.set_major_locator(mdates.HourLocator(byhour=[0, 6, 12, 18]))
    axp.xaxis.set_major_formatter(mdates.DateFormatter("%H:%M"))    # baris atas: jam
    axp.tick_params(axis="both", labelsize=7.5)
    # baris bawah: tanggal di tengah rentang tiap hari
    for _cx, _lab in DAY_LABELS:
        axp.annotate(_lab, xy=(_cx, 0), xycoords=("data", "axes fraction"),
                     xytext=(0, -20), textcoords="offset points",
                     ha="center", va="top", fontsize=9, weight="bold")
    for s in ("top", "right"):
        axp.spines[s].set_visible(False)

for bm in BASEMAP_LIST:
    if bm not in BASEMAPS:
        print(f"  ?? basemap '{bm}' tak dikenal, lewati"); continue
    url, scol = BASEMAPS[bm]
    try:
        tiles = make_tiles(url)
        sc_rgb = to_rgba(scol)[:3]
        print(f"=== basemap: {bm} ===")
        for key, c in VARS.items():
            od = f"{OUT}/{bm}/{key}"; os.makedirs(od, exist_ok=True)
            lev = c["levels"]; norm = BoundaryNorm(lev, CMAP.N)
            px = np.random.uniform(_X0, _X1, NPART)
            py = np.random.uniform(_Y0, _Y1, NPART)
            age = np.random.randint(0, PMAXAGE, NPART)
            for t in range(NT):
                # adveksi partikel (selalu, utk kontinuitas)
                ui = RegularGridInterpolator((yc, xc), np.asarray(U[t, 0], float),
                                             bounds_error=False, fill_value=0.0)
                vi = RegularGridInterpolator((yc, xc), np.asarray(V[t, 0], float),
                                             bounds_error=False, fill_value=0.0)
                sx = [px.copy()]; sy = [py.copy()]
                for _ in range(PSTEPS):
                    uu = ui(np.column_stack([py, px])); vv = vi(np.column_stack([py, px]))
                    px = px + uu * PDT; py = py + vv * PDT
                    sx.append(px.copy()); sy.append(py.copy())
                if t in SAVE:
                    cfine = np.clip(interp_fine(c["fn"](t)), None, lev[-1] - 1e-6)
                    fig = plt.figure(figsize=(8.4, 11.4))
                    # peta spasial: kotak dibuat persegi (aspek data) supaya
                    # tinggi peta = tinggi colorbar di kanannya
                    ax = fig.add_axes([0.045, 0.320, 0.85, 0.626], projection=PROJ)
                    ax.set_xlim(_X0 + FPX, _X1 - FPX); ax.set_ylim(_Y0 + FPY, _Y1 - FPY)
                    ax.add_image(tiles, ZOOM)
                    cf = ax.contourf(fxe, fye, cfine, levels=lev, cmap=CMAP, norm=norm,
                                     extend="neither", alpha=CALPHA, transform=PROJ, zorder=2)
                    segs, cols = [], []
                    for i in range(PSTEPS):
                        P0 = np.column_stack([sx[i], sy[i]]); P1 = np.column_stack([sx[i + 1], sy[i + 1]])
                        segs.append(np.stack([P0, P1], axis=1))
                        a = 0.20 + 0.55 * (i / max(PSTEPS - 1, 1))
                        cols.append(np.tile([*sc_rgb, a], (NPART, 1)))
                    ax.add_collection(LineCollection(np.concatenate(segs), colors=np.concatenate(cols),
                                                     linewidths=0.8, transform=PROJ, zorder=4))
                    # colorbar VERTIKAL di kanan peta (dipendekkan dari bawah);
                    # colorbar + teks satuan mengisi tinggi peta (0.320-0.946)
                    cax = fig.add_axes([0.905, 0.352, 0.024, 0.594])
                    cb = fig.colorbar(cf, cax=cax, orientation="vertical", ticks=lev, extend="neither")
                    cb.ax.tick_params(labelsize=10)
                    # satuan di BAWAH colorbar, di sisa ruang sampai dasar peta
                    fig.text(0.917, 0.335, c["unit"], ha="center", va="center", fontsize=11)
                    draw_pbl_panel(fig, t)
                    fig.text(0.5, 0.968, f"Konsentrasi {VARNAME[key]} — {wib_of(t):%d %b %Y  %H:%M} WIB",
                             ha="center", fontsize=15, weight="bold")
                    fig.text(0.97, 0.008, f"CAMx v7.32 | met: WRF | emisi: EDGAR | basemap: {bm}",
                             ha="right", fontsize=7, color="0.45")
                    fig.savefig(f"{od}/{key}_{t:02d}.png", dpi=120)
                    plt.close(fig)
                # lahir ulang partikel
                age += 1
                out = (px < _X0) | (px > _X1) | (py < _Y0) | (py > _Y1) | (age > PMAXAGE)
                out |= (np.random.rand(NPART) < PRESEED)
                reseed(out, px, py, age)
            print(f"  {bm}/{key}: {len(SAVE)} frame")
    except Exception as e:
        print(f"  !! basemap '{bm}' GAGAL: {type(e).__name__}: {e}")

print(f"\nSelesai. Bandingkan folder di {OUT}/<basemap>/ lalu pilih.")
print("Setelah pilih: set BASEMAP_LIST=['pilihanmu'] & SAMPLE=None, run lagi utk 72 frame,")
print("lalu: ffmpeg -framerate 8 -i <basemap>/o3/o3_%02d.png -c:v libx264 -pix_fmt yuv420p o3.mp4")
