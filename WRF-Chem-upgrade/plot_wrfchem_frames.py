#!/usr/bin/env python3
# =====================================================================
# Frame PNG + GIF animasi output WRF-Chem (gaya WRF-CAMx/plot_camx_frames.py:
# basemap hillshade (laut biru muda) atau satelit, pcolormesh level diskret, partikel angin, colorbar kanan).
#
#   Output: <OUT>/<var>/<var>_<t>.png  dan  <OUT>/<var>/<var>.gif  (satu folder per variabel)
#           <OUT>/panel_aerosol/ : 4 panel PM2.5, PM10, BC, OC dalam satu frame ('panel' di daftar var)
#   Frame sebelum MULAI (spin-up) tidak diplot. Polutan: level terbawah = baku mutu PP 22/2021.
#   Warna: gradasi satu warna (muda -> tua), beda tiap variabel.
#
# Butuh : pip install cartopy scipy netCDF4 matplotlib pillow   (+ imageio-ffmpeg: GIF lebih kecil, opsional)
#         (atau apt: python3-cartopy python3-scipy python3-netcdf4 python3-matplotlib python3-pil)
# Pakai : python3 plot_wrfchem_frames.py <wrfout.nc> <folder_output> [MULAI_UTC] [var1,var2,..|panel|panelzoom|panelzoomvektor] [jumlah_frame]
#   contoh: python3 plot_wrfchem_frames.py wrfout_kal_subset.nc plots 2026-09-19_00:00:00
# =====================================================================
import os
import sys
import numpy as np
import netCDF4 as nc
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import BoundaryNorm, LinearSegmentedColormap, to_rgba
from matplotlib.collections import LineCollection
import cartopy.crs as ccrs
import cartopy.io.img_tiles as cimgt
import cartopy.feature as cfeature
from scipy.interpolate import RegularGridInterpolator
from pyproj import Proj
from datetime import datetime, timedelta
from PIL import Image
from matplotlib import font_manager
from matplotlib.patches import Rectangle
from matplotlib.lines import Line2D
import matplotlib.patheffects as pe

_FD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "font")
if os.path.exists(os.path.join(_FD, "Geologica-Regular.ttf")):
    for _f in ("Geologica-Regular.ttf", "Geologica-Bold.ttf"):
        font_manager.fontManager.addfont(os.path.join(_FD, _f))
    # Geologica tak punya glyph subskrip -> PM2.5/PM10 lewat mathtext dgn font yg sama
    matplotlib.rcParams.update({"font.family": "Geologica", "mathtext.fontset": "custom",
                                "mathtext.rm": "Geologica", "mathtext.bf": "Geologica:bold"})
INK = "#000000"                       # garis bingkai, kotak judul/tanggal, legenda, teks (diminta user: hitam, bukan navy)

WRFOUT, OUT = sys.argv[1], sys.argv[2]
MULAI = sys.argv[3] if len(sys.argv) > 3 else "2026-09-19_00:00:00"   # spin-up kimia ±2 hari dibuang
PILIH = sys.argv[4].split(",") if len(sys.argv) > 4 else None
NFRAME = int(sys.argv[5]) if len(sys.argv) > 5 else None   # mis. 1 = hanya frame pertama (cek tampilan), tanpa GIF

WIB = 7                    # jam lokal = UTC + 7
ZOOM = 7                   # level tile utk domain ±3000 km
DELAY_MS = 600             # 0,6 dtk/frame (sama dgn GIF CAMx)
NPART, PSTEPS, PDT, PMAXAGE, PRESEED = 2000, 3, 3600.0, 45, 0.02
# basemap: url tile, warna laut (None = dari tile), warna partikel angin & garis batas, alpha warna, latar (utk warna legenda)
_ESRI = "https://server.arcgisonline.com/ArcGIS/rest/services/"
BASEMAPS = {
    "hillshade": dict(url=_ESRI + "Elevation/World_Hillshade/MapServer/tile/{z}/{y}/{x}", laut="#D6EAF8",
                      partikel="#333333", garis="#555555", alpha=0.66, latar="#ffffff"),
    "gelap":     dict(url=_ESRI + "Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}", laut=None,   # = Atmosight
                      partikel="#ffffff", garis="#ffffff", alpha=0.85, latar="#2b2b2b"),
    "satelit":   dict(url=_ESRI + "World_Imagery/MapServer/tile/{z}/{y}/{x}", laut=None,
                      partikel="#ffffff", garis="#ffffff", alpha=0.66, latar="#3a4a3a"),
}
BASEMAP = "hillshade"
np.random.seed(0)

ds = nc.Dataset(WRFOUT)
# shortcut: hanya proyeksi Mercator (MAP_PROJ=3, domain kita); Lambert/polar perlu kelas proyeksi spt di CAMx
assert ds.MAP_PROJ == 3, f"MAP_PROJ={ds.MAP_PROJ}: script ini baru utk Mercator"
R = 6370000.0
TL, LON0 = float(ds.TRUELAT1), float(ds.STAND_LON)   # float32 dari file bikin cartopy gagal cari tile
pj = Proj(proj="merc", lat_ts=TL, lon_0=LON0, R=R)
PROJ = ccrs.Mercator(central_longitude=LON0, latitude_true_scale=TL,
                     globe=ccrs.Globe(semimajor_axis=R, semiminor_axis=R))
X, Y = pj(np.asarray(ds["XLONG"][0], float), np.asarray(ds["XLAT"][0], float))
xc, yc = X.mean(axis=0), Y.mean(axis=1)
assert np.abs(X - xc).max() < 100 and np.abs(Y - yc[:, None]).max() < 100, "grid Mercator tidak teratur"
DXH = (xc[1] - xc[0]) / 2
_X0, _X1, _Y0, _Y1 = xc[0] - DXH, xc[-1] + DXH, yc[0] - DXH, yc[-1] + DXH

TSTR = [b"".join(x).decode() for x in ds["Times"][:]]
UTC = [datetime.strptime(s, "%Y-%m-%d_%H:%M:%S") for s in TSTR]
IDX = [i for i, s in enumerate(TSTR) if s >= MULAI]
assert IDX and IDX[0] >= 1, "MULAI harus setelah frame pertama (hujan 3-jam butuh frame sebelumnya)"
IDX = IDX[:NFRAME]
TIMES = [UTC[i] + timedelta(hours=WIB) for i in IDX]

def lev0(v, t): return np.asarray(ds[v][t, 0], float)
def sfc(v, t):  return np.asarray(ds[v][t], float)
def rho(t):     return sfc("PSFC", t) / (287.04 * sfc("T2", t))      # kg/m3, udara kering (perkiraan)

def ugm3(v, t, mw): return lev0(v, t) * 1e3 * mw / 24.45   # ppmv -> µg/m3 pada 25 °C, 1 atm (kondisi PP 22/2021)

# (fungsi, level, judul, satuan, warna dasar, catatan baku mutu)
# Polutan: level terbawah = baku mutu udara ambien PP 22/2021 Lampiran VII -> di bawahnya transparan,
#          jadi yang berwarna = melebihi baku mutu. Gas pakai baku mutu 1 jam (frame = sesaat), PM pakai 24 jam.
# BC/OC  : tidak ada baku mutu (PP 22/2021, NAAQS US EPA, maupun WHO 2021) -> level terbawah deskriptif.
VARS = {
    "pm25":  (lambda t: lev0("PM2_5_DRY", t), [55, 75, 100, 150, 250, 500, 1000, 2000, 3000],
              "Konsentrasi PM$_{2.5}$", "µg/m³", "#B71C1C", "Berwarna = di atas baku mutu PP 22/2021: 55 µg/m³ (24 jam)"),
    "pm10":  (lambda t: lev0("PM10", t), [75, 100, 150, 250, 500, 1000, 2000, 3000],
              "Konsentrasi PM$_{10}$", "µg/m³", "#E65100", "Berwarna = di atas baku mutu PP 22/2021: 75 µg/m³ (24 jam)"),
    "co":    (lambda t: ugm3("co", t, 28.01), [10000, 15000, 20000, 30000, 50000, 100000, 200000],
              "Konsentrasi CO", "µg/m³", "#4E342E", "Berwarna = di atas baku mutu PP 22/2021: 10.000 µg/m³ (1 jam)"),
    "o3":    (lambda t: ugm3("o3", t, 48.00), [150, 200, 300, 400, 500, 750, 1000, 1500, 2000],
              "Konsentrasi O$_3$", "µg/m³", "#4A148C", "Berwarna = di atas baku mutu PP 22/2021: 150 µg/m³ (1 jam)"),
    "no2":   (lambda t: ugm3("no2", t, 46.01), [200, 300, 500, 1000, 2000, 5000, 10000, 20000],
              "Konsentrasi NO$_2$", "µg/m³", "#827717", "Berwarna = di atas baku mutu PP 22/2021: 200 µg/m³ (1 jam)"),
    "so2":   (lambda t: ugm3("so2", t, 64.07), [150, 250, 500, 1000, 1500, 2000, 3000],
              "Konsentrasi SO$_2$", "µg/m³", "#C49000", "Berwarna = di atas baku mutu PP 22/2021: 150 µg/m³ (1 jam)"),
    "bc":    (lambda t: (lev0("BC1", t) + lev0("BC2", t)) * rho(t), [5, 10, 25, 50, 100, 200],
              "Black carbon (BC1+BC2)", "µg/m³", "#212121", "Tidak ada baku mutu (PP 22/2021, US EPA, WHO 2021)"),
    "oc":    (lambda t: (lev0("OC1", t) + lev0("OC2", t)) * rho(t), [25, 50, 100, 250, 500, 1000, 2000],
              "Organic carbon (OC1+OC2)", "µg/m³", "#1B5E20", "Tidak ada baku mutu (PP 22/2021, US EPA, WHO 2021)"),
    "t2":    (lambda t: sfc("T2", t) - 273.15, [16, 18, 20, 22, 24, 26, 28, 30, 32, 34, 36, 38],
              "Suhu 2 m", "°C", "#AD1457", ""),
    "q2":    (lambda t: sfc("Q2", t) * 1e3, [10, 12, 14, 15, 16, 17, 18, 19, 20, 22],
              "Kelembapan spesifik 2 m", "g/kg", "#006064", ""),
    "pblh":  (lambda t: sfc("PBLH", t), [50, 100, 200, 300, 500, 750, 1000, 1500, 2000, 2500],
              "Tinggi lapisan batas (PBL)", "m", "#37474F", ""),
    "hujan": (lambda t: sfc("RAINNC", t) + sfc("RAINC", t) - sfc("RAINNC", t - 1) - sfc("RAINC", t - 1),
              [0.5, 1, 2, 5, 10, 20, 30, 50, 75], "Hujan 3 jam terakhir", "mm", "#1565C0", ""),
    "ws10":  (lambda t: np.hypot(sfc("U10", t), sfc("V10", t)), [0.5, 1, 2, 3, 4, 5, 6, 8, 10, 12],
              "Kecepatan angin 10 m", "m/s", "#283593", ""),
}

def satu_warna(hexc):
    """Gradasi satu warna: muda (campur putih) -> warna dasar -> tua (campur hitam)."""
    c = np.array(to_rgba(hexc)[:3])
    return LinearSegmentedColormap.from_list(hexc, [c + (1 - c) * 0.80, c, c * 0.45])

def fmt(v): return f"{v:,.0f}".replace(",", ".") if v >= 1000 else f"{v:g}"

# ---- jejak partikel angin: dihitung sekali, dipakai semua variabel (konsisten antar GIF) ----
px = np.random.uniform(_X0, _X1, NPART); py = np.random.uniform(_Y0, _Y1, NPART)
age = np.random.randint(0, PMAXAGE, NPART)
TRAILS = []
for t in IDX:
    ui = RegularGridInterpolator((yc, xc), sfc("U10", t), bounds_error=False, fill_value=0.0)
    vi = RegularGridInterpolator((yc, xc), sfc("V10", t), bounds_error=False, fill_value=0.0)
    sx, sy = [px.copy()], [py.copy()]
    for _ in range(PSTEPS):
        p = np.column_stack([py, px])
        px, py = px + ui(p) * PDT, py + vi(p) * PDT
        sx.append(px.copy()); sy.append(py.copy())
    TRAILS.append((sx, sy))
    age += 1
    out = (px < _X0) | (px > _X1) | (py < _Y0) | (py > _Y1) | (age > PMAXAGE) | (np.random.rand(NPART) < PRESEED)
    n = int(out.sum())
    px[out] = np.random.uniform(_X0, _X1, n); py[out] = np.random.uniform(_Y0, _Y1, n); age[out] = 0

# cache tile cartopy dikunci per NAMA KELAS, bukan url -> tiap basemap wajib folder cache sendiri
_TC = os.path.join(os.path.expanduser("~"), ".cache", "plot_wrfchem_tiles")
TILES = {k: cimgt.GoogleTiles(url=v["url"], cache=os.path.join(_TC, k)) for k, v in BASEMAPS.items()}
OCEAN = cfeature.NaturalEarthFeature("physical", "ocean", "50m")
PC = ccrs.PlateCarree()

# batas administrasi gaya Atmosight: negara garis tegas (kecuali Indonesia), provinsi Indonesia putus-putus
import json
import shapely
import shapely.geometry as sg
_DP = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data_peta")
_LON, _LAT = np.asarray(ds["XLONG"][0], float), np.asarray(ds["XLAT"][0], float)
_BOX = sg.box(_LON.min() - 1, _LAT.min() - 1, _LON.max() + 1, _LAT.max() + 1)
def _muat_batas(nama, buang=()):
    f = os.path.join(_DP, nama)
    if not os.path.exists(f):
        return []
    out = []
    for ft in json.load(open(f))["features"]:
        if ft["properties"].get("name") in buang:
            continue
        g = shapely.make_valid(sg.shape(ft["geometry"])).boundary.intersection(_BOX)   # data asli ada poligon tak valid
        if not g.is_empty:
            out.append(g)
    return out
NEGARA = _muat_batas("world_countries.geojson", buang=("Indonesia",))
PROVINSI = _muat_batas("idn_provinces.geojson")

# titik kota: (nama, lintang, bujur, posisi label: "a"/"b" = rata tengah di atas/bawah titik,
# "r" = di kanan atas titik; dipakai Padang saja, sebab label tengahnya keluar dari tepi barat domain).
# Ibu kota provinsi Indonesia di dalam domain (Medan & Banda Aceh di luar tepi barat) + kota besar Malaysia
# di Borneo, Kuala Lumpur, Singapura. Tanpa label negara (sengaja). a/b dipilih supaya kota berdekatan tak bertabrakan.
KOTA = [  # Sumatra
        ("Padang", -0.95, 100.35, "r"), ("Pekanbaru", 0.51, 101.45, "a"), ("Jambi", -1.61, 103.61, "a"),
        ("Bengkulu", -3.80, 102.27, "b"), ("Palembang", -2.99, 104.76, "b"), ("Pangkal Pinang", -2.13, 106.11, "b"),
        ("Bandar Lampung", -5.43, 105.26, "a"),
        # Jawa
        ("Serang", -6.12, 106.15, "b"), ("Jakarta", -6.18, 106.83, "a"), ("Bandung", -6.91, 107.61, "b"),
        ("Semarang", -6.97, 110.42, "a"), ("Yogyakarta", -7.80, 110.36, "b"), ("Surabaya", -7.25, 112.75, "b"),
        # Kalimantan
        ("Pontianak", -0.03, 109.33, "a"), ("Palangka Raya", -2.21, 113.92, "a"), ("Banjarmasin", -3.32, 114.59, "b"),
        ("Samarinda", -0.50, 117.15, "b"), ("Tanjung Selor", 2.84, 117.37, "a"),
        # Sulawesi
        ("Manado", 1.47, 124.84, "a"), ("Gorontalo", 0.54, 123.06, "a"), ("Palu", -0.90, 119.87, "a"),
        ("Mamuju", -2.68, 118.89, "a"), ("Makassar", -5.15, 119.43, "b"), ("Kendari", -3.99, 122.51, "a"),
        # Malaysia & Singapura
        ("Kuching", 1.55, 110.35, "a"), ("Sibu", 2.29, 111.83, "a"), ("Miri", 4.40, 113.99, "a"),
        ("Kota Kinabalu", 5.98, 116.07, "a"), ("Sandakan", 5.84, 118.12, "b"),
        ("Kuala Lumpur", 3.14, 101.69, "a"), ("Singapore", 1.35, 103.82, "a")]
PANEL = ["pm25", "pm10", "bc", "oc"]      # animasi 4 panel (folder <OUT>/panel_aerosol/)
PANEL_ON = PILIH is None or "panel" in PILIH
ZOOM_ON = PILIH is None or "panelzoom" in PILIH        # versi zoom, angin partikel: <OUT>/panel_aerosol_zoom/
ZOOMV_ON = PILIH is not None and "panelzoomvektor" in PILIH   # versi zoom, angin vektor gaya GrADS: ..._zoom_vektor/
# kotak zoom (bujur0, bujur1, lintang0, lintang1): Semenanjung Malaya, Sumatra selatan s.d. Palembang, seluruh Borneo
ZOOM_KOTAK = (99.8, 120.2, -4.9, 8.6)   # utara 8,6: label Kota Kinabalu tak tertutup kotak tanggal
TUNGGAL = [k for k in VARS if PILIH is None or k in PILIH]

def peta(fig, rect, crect, key, k, t, tfs=9, lw=0.8, bm=BASEMAP, admin=False, warna_kota=None,
         ext=None, zoom=ZOOM, fs_kota=7, angin="partikel"):
    """Satu peta + colorbar kanan utk variabel `key` di frame k (indeks waktu t)."""
    fn, lev, judul, unit, warna, catatan = VARS[key]
    cmap = satu_warna(warna); norm = BoundaryNorm(lev, cmap.N)
    ax = fig.add_axes(rect, projection=PROJ)
    ex = ext or (_X0, _X1, _Y0, _Y1)          # batas tampilan dlm koordinat proyeksi (default = domain penuh)
    ax.set_xlim(ex[0], ex[1]); ax.set_ylim(ex[2], ex[3])
    B = BASEMAPS[bm]
    ax.add_image(TILES[bm], zoom)
    if B["laut"]:
        ax.add_feature(OCEAN, facecolor=B["laut"], edgecolor="none", zorder=1)
    # pcolormesh, bukan contourf: contourf transparan memunculkan garis gelap di batas level
    field = np.clip(fn(t), None, lev[-1] - 1e-6)
    cf = ax.pcolormesh(xc, yc, np.ma.masked_less(field, lev[0]), cmap=cmap, norm=norm,
                       shading="nearest", alpha=B["alpha"], transform=PROJ, zorder=2)
    if angin == "vektor":
        # vektor angin 10 m gaya GrADS plot_senyar.gs: 'set arrscl 0.3 20' (0,3 inci = 20 m/s), skip(u,v,n)
        # jarak antar panah ~0,17 inci di peta (= skip 8 pada peta Senyar), dihitung dari skala tampilan
        lebar_in = rect[2] * fig.get_figwidth()
        n = max(1, round(0.17 * (ex[1] - ex[0]) / lebar_in / (xc[1] - xc[0])))
        ax.quiver(xc[::n], yc[::n], sfc("U10", t)[::n, ::n], sfc("V10", t)[::n, ::n], transform=PROJ, zorder=4,
                  color=B["partikel"], scale=20 / 0.3, scale_units="inches", width=0.0018, headwidth=4,
                  headlength=4.5, headaxislength=4, alpha=0.9)
    else:
        sx, sy = TRAILS[k]
        segs, cols = [], []
        for i in range(PSTEPS):
            segs.append(np.stack([np.column_stack([sx[i], sy[i]]), np.column_stack([sx[i + 1], sy[i + 1]])], axis=1))
            cols.append(np.tile([*to_rgba(B['partikel'])[:3], 0.20 + 0.55 * i / max(PSTEPS - 1, 1)], (NPART, 1)))
        ax.add_collection(LineCollection(np.concatenate(segs), colors=np.concatenate(cols),
                                         linewidths=lw, transform=PROJ, zorder=4))
    if admin and (NEGARA or PROVINSI):
        ax.add_geometries(NEGARA, crs=PC, facecolor="none", edgecolor=B["garis"], linewidth=0.6, alpha=0.85, zorder=3)
        ax.add_geometries(PROVINSI, crs=PC, facecolor="none", edgecolor=B["garis"], linewidth=0.5, alpha=0.85,
                          linestyle=(0, (3, 2)), zorder=3)
        gelap = B["garis"] == "#ffffff"
        tc, halo = ("white", "#111111") if gelap else (INK, "white")
        if warna_kota:                       # warna neon: titik & nama kota sewarna, halo gelap supaya menyala
            tc, halo = warna_kota, "#111111"
        xy = PC._as_mpl_transform(ax)
        for nama, la, lo, sisi in KOTA:
            kx, ky = pj(lo, la)
            if not (ex[0] < kx < ex[1] and ex[2] < ky < ex[3]):
                continue
            ax.plot(lo, la, "o", ms=3.6, mfc=tc, mec=halo, mew=0.6, transform=PC, zorder=6)
            off, ha, va = {"a": ((0, 3.5), "center", "bottom"), "b": ((0, -3.5), "center", "top"),
                           "r": ((4, 2), "left", "bottom")}[sisi]
            ax.annotate(nama, (lo, la), xycoords=xy, xytext=off, textcoords="offset points",
                        ha=ha, va=va, fontsize=fs_kota, color=tc, zorder=6,
                        path_effects=[pe.withStroke(linewidth=2, foreground=halo)])
    else:
        ax.coastlines(resolution="50m", color=B["garis"], lw=0.4, alpha=0.7, zorder=3)
    if crect is None:
        return ax
    cb = fig.colorbar(cf, cax=fig.add_axes(crect), orientation="vertical", ticks=lev, extend="neither")
    cb.ax.set_yticklabels([fmt(v) for v in lev]); cb.ax.tick_params(labelsize=tfs)
    fig.text(crect[0] + crect[2] / 2, crect[1] - 0.02, unit, ha="center", va="center", fontsize=tfs + 2)
    return judul, catatan

def legenda(fig, rect, key, fs=9.5, lw=1.0, bm=BASEMAP):
    """Legenda horizontal gaya Envirocircle: kotak satuan gelap di kiri, angka ambang di dalam tiap sel warna."""
    _, lev, _, unit, warna, _ = VARS[key]
    cmap = satu_warna(warna); norm = BoundaryNorm(lev, cmap.N)
    ax = fig.add_axes(rect); ax.set_xlim(0, 1); ax.set_ylim(0, 1); ax.axis("off")
    nb = len(lev) - 1; hw = 0.14; cw = (1 - hw) / nb
    ax.add_patch(Rectangle((0, 0), hw, 1, fc="white", ec="none"))
    ax.add_line(Line2D([hw, hw], [0, 1], color=INK, lw=lw))                 # pemisah kotak satuan
    ax.text(hw / 2, 0.5, unit, ha="center", va="center", color=INK, fontsize=fs, weight="bold")
    for i in range(nb):
        rgb = np.array(cmap(norm((lev[i] + lev[i + 1]) / 2))[:3])
        al = BASEMAPS[bm]["alpha"]                 # warna = tampilan di peta (transparan di atas latar basemap)
        rgb = al * rgb + (1 - al) * np.array(to_rgba(BASEMAPS[bm]["latar"])[:3])
        ax.add_patch(Rectangle((hw + i * cw, 0), cw, 1, fc=rgb, ec="none"))
        if i:
            ax.add_line(Line2D([hw + i * cw] * 2, [0, 1], color=INK, alpha=0.2, lw=0.8))
        gelap = 0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2] < 0.55
        ax.text(hw + (i + 0.5) * cw, 0.5, fmt(lev[i]), ha="center", va="center", fontsize=fs,
                color="white" if gelap else INK)
    ax.add_patch(Rectangle((0, 0), 1, 1, fc="none", ec=INK, lw=lw, clip_on=False))

def simpan_gif(pngs, path):
    """GIF dgn SATU palet bersama (ffmpeg palettegen, tanpa dither): ~1/3 lebih kecil DAN lebih mirip PNG aslinya
    (diukur SSIM 0,9967 vs 0,9943 palet per frame Pillow). Tanpa imageio-ffmpeg -> jatuh ke cara Pillow."""
    if len(pngs) < 2:
        return
    try:
        import imageio_ffmpeg, subprocess, tempfile
        with tempfile.TemporaryDirectory() as td:
            for i, p in enumerate(pngs):
                os.symlink(os.path.abspath(p), os.path.join(td, f"{i:03d}.png"))
            subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-loglevel", "error", "-framerate", f"1000/{DELAY_MS}",
                            "-i", os.path.join(td, "%03d.png"), "-vf",
                            "split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];"
                            "[b][p]paletteuse=dither=none:diff_mode=rectangle", "-loop", "0", path], check=True)
        return
    except ImportError:
        pass
    imgs = [Image.open(p).convert("RGB") for p in pngs]
    imgs[0].save(path, save_all=True, append_images=imgs[1:], duration=DELAY_MS, loop=0, optimize=True)

KAKI = f"WRF-Chem 4.6.1 (MOZART-GOCART) + WRFDA 3DVAR | emisi: EDGAR + MEGAN + FINN | peta dasar © Esri"
for key in TUNGGAL:
    od = os.path.join(OUT, key); os.makedirs(od, exist_ok=True)
    pngs = []
    for k, t in enumerate(IDX):
        fig = plt.figure(figsize=(8.4, 8.2))
        # crect digeser kiri: label 6-7 digit (CO) muat
        judul, catatan = peta(fig, [0.045, 0.043, 0.85, 0.871], [0.89, 0.088, 0.024, 0.826], key, k, t)
        fig.text(0.5, 0.962, f"{judul} — {TIMES[k]:%d %b %Y  %H:%M} WIB", ha="center", fontsize=15, weight="bold")
        if catatan:
            fig.text(0.5, 0.934, catatan, ha="center", va="center", fontsize=9.5, color="0.25")
        fig.text(0.97, 0.008, KAKI, ha="right", fontsize=7, color="0.45")
        pngs.append(os.path.join(od, f"{key}_{t:02d}.png"))
        fig.savefig(pngs[-1], dpi=120); plt.close(fig)
    simpan_gif(pngs, os.path.join(od, f"{key}.gif"))
    print(f"  {key}: {len(pngs)} frame + {key}.gif", flush=True)

JUDUL_PANEL = {"pm25": r"Particulate Matter 2.5 µm (PM$_{\mathbf{2.5}}$)",
               "pm10": r"Particulate Matter 10 µm (PM$_{\mathbf{10}}$)",
               "bc": "Black Carbon", "oc": "Organic Carbon"}
BM_PANEL = {"pm25": "gelap", "pm10": "gelap", "bc": "hillshade", "oc": "gelap"}   # BC abu-abu tenggelam di latar gelap
NEON_HIJAU, NEON_MERAH = "#39FF14", "#FF073A"
KOTA_PANEL = {"pm25": NEON_HIJAU, "pm10": NEON_HIJAU, "bc": NEON_MERAH, "oc": NEON_MERAH}

def render_panel(nama, ext=None, zoom=ZOOM, fs_kota=7, angin="partikel"):
    """Animasi 4 panel (PM2.5, PM10, BC, OC) -> <OUT>/<nama>/<nama>_NN.png + <nama>.gif."""
    x0, x1, y0, y1 = ext or (_X0, _X1, _Y0, _Y1)
    # tata letak dlm inci: tiap sel 2x2 = pad + peta + celah + legenda + pad; tinggi peta ikut aspek tampilan
    FW, MW = 12.0, 0.44                                  # lebar figur, lebar peta (fraksi)
    PAD, GAP, LEG, KAKI_IN = 0.16, 0.10, 0.36, 0.02
    MH_IN = MW * FW * (y1 - y0) / (x1 - x0)
    CELL = PAD + MH_IN + GAP + LEG + PAD
    FH = 2 * CELL + KAKI_IN
    fy = lambda inch: inch / FH
    od = os.path.join(OUT, nama); os.makedirs(od, exist_ok=True)
    pngs = []
    for k, t in enumerate(IDX):
        fig = plt.figure(figsize=(FW, FH))
        for n, key in enumerate(PANEL):
            cx = 0.5 * (n % 2); cy = fy(KAKI_IN + CELL * (1 - n // 2))
            mx = cx + (0.5 - MW) / 2
            ax = peta(fig, [mx, cy + fy(PAD + LEG + GAP), MW, fy(MH_IN)], None, key, k, t, lw=0.6,
                      bm=BM_PANEL[key], admin=True, warna_kota=KOTA_PANEL[key], ext=ext, zoom=zoom, fs_kota=fs_kota,
                      angin=angin)
            ax.spines["geo"].set_edgecolor(INK); ax.spines["geo"].set_linewidth(1.0)
            # kotak judul menempel di pojok kiri atas peta: geser teks sebesar pad kotak (pad 0,45 x 11,5 pt)
            ax.annotate(JUDUL_PANEL[key], xy=(0, 1), xycoords="axes fraction", xytext=(5.2, -5.2),
                        textcoords="offset points", ha="left", va="top", fontsize=11.5, weight="bold",
                        color=INK, zorder=10, bbox=dict(boxstyle="square,pad=0.45", fc="white", ec=INK, lw=1.0))
            # waktu berlaku, ISO 8601 (YYYY-MM-DD HH:MM UTC), menempel di pojok kanan atas peta
            ax.annotate(f"{UTC[t]:%Y-%m-%d %H:%M} UTC", xy=(1, 1), xycoords="axes fraction", xytext=(-5.2, -5.2),
                        textcoords="offset points", ha="right", va="top", fontsize=11.5, weight="bold",
                        color=INK, zorder=10, bbox=dict(boxstyle="square,pad=0.45", fc="white", ec=INK, lw=1.0))
            legenda(fig, [mx, cy + fy(PAD), MW, fy(LEG)], key, bm=BM_PANEL[key])
        # garis bingkai 2x2 antar panel
        b0, b1 = fy(KAKI_IN), 0.999
        for xs, ys in (([0.001, 0.999, 0.999, 0.001, 0.001], [b0, b0, b1, b1, b0]),
                       ([0.5, 0.5], [b0, b1]), ([0.001, 0.999], [fy(KAKI_IN + CELL)] * 2)):
            fig.add_artist(Line2D(xs, ys, color=INK, lw=1.2))
        pngs.append(os.path.join(od, f"{nama}_{t:02d}.png"))
        fig.savefig(pngs[-1], dpi=110); plt.close(fig)
    simpan_gif(pngs, os.path.join(od, f"{nama}.gif"))
    print(f"  {nama}: {len(pngs)} frame" + (f" + {nama}.gif" if len(pngs) > 1 else ""), flush=True)

if PANEL_ON:
    render_panel("panel_aerosol")
if ZOOM_ON:
    zx0, zy0 = pj(ZOOM_KOTAK[0], ZOOM_KOTAK[2]); zx1, zy1 = pj(ZOOM_KOTAK[1], ZOOM_KOTAK[3])
    render_panel("panel_aerosol_zoom", ext=(zx0, zx1, zy0, zy1), zoom=ZOOM + 1, fs_kota=8)
if ZOOMV_ON:
    zx0, zy0 = pj(ZOOM_KOTAK[0], ZOOM_KOTAK[2]); zx1, zy1 = pj(ZOOM_KOTAK[1], ZOOM_KOTAK[3])
    render_panel("panel_aerosol_zoom_vektor", ext=(zx0, zx1, zy0, zy1), zoom=ZOOM + 1, fs_kota=8, angin="vektor")

print(f"Selesai: {OUT}/<variabel>/")
