#!/usr/bin/env python3
# Peta & GIF genangan WRF-Hydro (sfcheadsubrt di RTOUT, grid routing 250 m) + hujan WRF d02, layout cetak A4.
# Layout = gaya windrose WRPLOT (GEMS .../06_Windrose/GEMS_AERMET/Layout/layout_windrose.py): bingkai, baris judul,
# kolom kanan berisi kotak berlabel (LOKASI, LEGENDA, ...). Isi peta = gaya panel chem Kalimantan.
#   python plot_genangan.py <folder_hasil> <folder_keluaran> [produk] [frame]
#     <folder_hasil> : *.RTOUT_DOMAIN1, DOMAIN/Fulldom_hires.nc, wrfout_d02_* (hasil ekstrak tar.gz dari VM)
#     [produk]       : daftar koma dari maks,durasi,gif (bawaan: semua)
#     [frame]        : indeks jam GIF, mis. 40 atau 0,40 -> hanya PNG frame itu (cek tampilan), tanpa .gif
# Keluaran: genangan_maks_{d02,jakarta}.png, genangan_durasi_{d02,jakarta}.png (A4 300 dpi),
#           gif_{d02,jakarta}/hujan_genangan_{area}.gif (+ PNG per frame)
# Butuh: cartopy netCDF4 matplotlib shapely pillow (+ imageio-ffmpeg: GIF lebih kecil); font Arial; ./data_peta
import os, sys, glob, json
from datetime import date, datetime, timedelta
import numpy as np
import netCDF4 as nc
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patheffects as pe
import matplotlib.ticker as mticker
from matplotlib.colors import BoundaryNorm, LinearSegmentedColormap, ListedColormap, to_rgba
from matplotlib.collections import LineCollection
from matplotlib.patches import Rectangle
from matplotlib.font_manager import FontProperties
from matplotlib.textpath import TextToPath
from matplotlib import font_manager
from PIL import Image
import cartopy.crs as ccrs
import cartopy.io.img_tiles as cimgt
import shapely, shapely.geometry as sg

KIT = os.path.dirname(os.path.abspath(__file__))
_WIN = "C:/" if os.name == "nt" else "/mnt/c"
for _f in ("arial.ttf", "arialbd.ttf", "ariali.ttf"):
    font_manager.fontManager.addfont(os.path.join(_WIN, "Windows", "Fonts", _f))
plt.rcParams.update({"font.family": "Arial", "pdf.fonttype": 42})
INK = "#000000"

HASIL, OUT = sys.argv[1], sys.argv[2]
PRODUK = sys.argv[3].split(",") if len(sys.argv) > 3 else ["maks", "durasi", "gif"]
FRAME = [int(v) for v in sys.argv[4].split(",")] if len(sys.argv) > 4 else None
os.makedirs(OUT, exist_ok=True)
AMBANG = 10.0                                  # cm; batas minimum "tergenang" yang lazim di pemetaan banjir
WIB = 7
BULAN = ["", "Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli", "Agustus", "September", "Oktober",
         "November", "Desember"]

def satu_warna(warna):
    """Gradasi warna dari daftar titik warna (muda -> tua); dari satu hex = gaya chem (campur putih -> hitam)."""
    if isinstance(warna, str):
        c = np.array(to_rgba(warna)[:3])
        warna = [c + (1 - c) * 0.80, c, c * 0.45]
    return LinearSegmentedColormap.from_list("cmap", warna)

def skema(lev, warna, judul, label):
    """Skema warna satu variabel: level batas kelas, colormap, judul legenda, label tiap kelas."""
    cmap = warna if isinstance(warna, ListedColormap) else satu_warna(warna)
    # extend="max": nilai >= level terakhir dapat kelas (warna) sendiri, sesuai label "≥ ..." di legenda
    return dict(lev=lev, cmap=cmap, norm=BoundaryNorm(lev, cmap.N, extend="max"), judul=judul, label=label)

def rentang(lev, sat=""):
    return [f"{a} – {b}{sat}" for a, b in zip(lev[:-1], lev[1:])] + [f"≥ {lev[-1]}{sat}"]

# kedalaman: cyan muda -> navy (kelas 10 cm tetap kontras di abu); durasi: kuning -> merah tua
GENANGAN = skema([10, 20, 30, 50, 75, 100], ["#A8E6FF", "#2F80ED", "#0D47A1", "#071E46"],
                 "Kedalaman genangan (cm)", rentang([10, 20, 30, 50, 75, 100]))
DURASI = skema([1, 2, 4, 6, 9, 12], ["#FFF176", "#FFB300", "#F4511E", "#8E0000"],
               f"Durasi ≥ {AMBANG:g} cm (jam)", ["1", "2 – 3", "4 – 5", "6 – 8", "9 – 11", "≥ 12"])
# hujan per jam: palet radar (hijau -> kuning -> merah -> ungu), beda hue dari genangan biru
HUJAN = skema([1, 2, 5, 10, 20, 30, 50],
              ListedColormap(["#B9F6CA", "#4CAF50", "#1B5E20", "#FFEB3B", "#FF9800", "#E53935", "#8E24AA"]),
              "Hujan (mm/jam)", rentang([1, 2, 5, 10, 20, 30, 50]))

# peta dasar: hillshade Esri digelapkan (lapisan hitam 0,35 = abu klasik); cache dipakai bersama script chem
_ESRI = "https://server.arcgisonline.com/ArcGIS/rest/services/Elevation/World_Hillshade/MapServer/tile/{z}/{y}/{x}"
TILE = cimgt.GoogleTiles(url=_ESRI, cache=os.path.join(os.path.expanduser("~"), ".cache", "plot_wrfchem_tiles", "hillshade"))
GELAP, LAUT, GARIS, SUNGAI, KOTA_W = 0.35, "#C6D8F5", "#333333", "#1E88E5", "#FF073A"
PC = ccrs.PlateCarree()

# ---- data Hydro (grid routing 250 m) ----
fd = nc.Dataset(os.path.join(HASIL, "DOMAIN", "Fulldom_hires.nc"))
x, y = np.asarray(fd["x"][:], float), np.asarray(fd["y"][:], float)
crs = fd["crs"]
R = float(crs.earth_radius)
PROJ = ccrs.Mercator(central_longitude=float(crs.longitude_of_projection_origin),
                     latitude_true_scale=float(crs.standard_parallel),
                     globe=ccrs.Globe(semimajor_axis=R, semiminor_axis=R))
air = np.asarray(fd["landuse"][:]) == 17                    # laut, waduk, tambak (MODIS kelas 17)
sungai = np.asarray(fd["CHANNELGRID"][:]) == 0
orde = np.asarray(fd["STREAMORDER"][:])
LAT, LON = np.asarray(fd["LATITUDE"][:]), np.asarray(fd["LONGITUDE"][:])
fs = sorted(glob.glob(os.path.join(HASIL, "*.RTOUT_DOMAIN1")))
assert fs, "tidak ada *.RTOUT_DOMAIN1 di " + HASIL
H = np.stack([np.asarray(nc.Dataset(f)["sfcheadsubrt"][0], float) for f in fs]) / 10.0   # mm -> cm
H[:, air | sungai] = 0.0                                     # genangan hanya di daratan, bukan alur sungai
UTC = [datetime.strptime(os.path.basename(f)[:12], "%Y%m%d%H%M") for f in fs]
SEL_KM2 = abs((x[1] - x[0]) * (y[1] - y[0])) / 1e6           # sel di Mercator lat_ts -6,4 ~ luas asli sekitar Jakarta
JAM = len(fs) - 1

# ---- hujan per jam WRF d02 (grid Mercator yang sama, 1 km) ----
_w = nc.Dataset(glob.glob(os.path.join(HASIL, "wrfout_d02_*"))[0])
_wt = [datetime.strptime(b"".join(t).decode(), "%Y-%m-%d_%H:%M:%S") for t in _w["Times"][:]]
assert _wt == UTC, "jam wrfout_d02 tidak sama dengan jam RTOUT"
_acc = np.asarray(_w["RAINNC"][:], float) + np.asarray(_w["RAINC"][:], float)
RAIN = np.diff(_acc, axis=0, prepend=_acc[:1])               # mm/jam (frame 0 = 0)
WLAT, WLON = np.asarray(_w["XLAT"][0], float), np.asarray(_w["XLONG"][0], float)

# garis sungai: tiap sel sungai disambung ke sel hilirnya (FLOWDIRECTION, kode D8 ESRI; baris 0 = utara)
_OFF = {1: (0, 1), 2: (1, 1), 4: (1, 0), 8: (1, -1), 16: (0, -1), 32: (-1, -1), 64: (-1, 0), 128: (-1, 1)}
_fdir = np.asarray(fd["FLOWDIRECTION"][:])
SEG = []                                                     # (orde, ((x0, y0), (x1, y1)))
for j, i in zip(*np.nonzero(sungai & ~air)):                 # GIS juga membuat alur di atas laut -> dibuang
    dj, di = _OFF.get(int(_fdir[j, i]), (0, 0))
    jj, ii = j + dj, i + di
    if (dj or di) and 0 <= jj < len(y) and 0 <= ii < len(x) and sungai[jj, ii]:
        SEG.append((orde[j, i], ((x[i], y[j]), (x[ii], y[jj]))))

# batas kab/kota resolusi tinggi (geoBoundaries IDN ADM2, BPS 2020, dipotong ke d02): putus-putus; DKI = garis tegas
_B = json.load(open(os.path.join(KIT, "data_peta", "batas_kabkota_jabodetabek.geojson")))["features"]
KABKOTA = [shapely.make_valid(sg.shape(f["geometry"])).boundary for f in _B]
# buffer +/-: menutup celah antar-kota hasil simplify, supaya garis DKI hanya keliling luar
_dki = shapely.union_all([shapely.make_valid(sg.shape(f["geometry"])) for f in _B
                          if "Jakarta" in f["properties"]["name"]]).buffer(0.001).buffer(-0.001)
DKI = shapely.MultiLineString([g.exterior for g in getattr(_dki, "geoms", [_dki])])
# laut = kotak potongan dikurangi daratan BPS -> garis pantai mulus (bukan masker landuse 250 m yg kotak-kotak)
_waduk = [f for f in _B if f["properties"]["name"].startswith("Waduk")]
_darat = shapely.union_all([shapely.make_valid(sg.shape(f["geometry"])) for f in _B if f not in _waduk])
AIR = [sg.box(105.9, -7.3, 107.7, -5.6).difference(_darat)] + [shapely.make_valid(sg.shape(f["geometry"])) for f in _waduk]
# provinsi (sederhana) untuk peta inset LOKASI
PROV = [shapely.make_valid(sg.shape(f["geometry"])) for f in
        json.load(open(os.path.join(KIT, "..", "WRF-Chem-upgrade", "data_peta", "idn_provinces.geojson")))["features"]]

# titik kota: (nama, lintang, bujur, posisi label a=atas b=bawah l=kiri)
KOTA = {"d02": [("Jakarta", -6.18, 106.83, "a"), ("Tangerang", -6.18, 106.63, "b"), ("Bekasi", -6.24, 106.99, "a"),
                ("Depok", -6.40, 106.82, "b"), ("Bogor", -6.60, 106.80, "b"), ("Karawang", -6.31, 107.30, "a"),
                ("Cikarang", -6.29, 107.15, "b"), ("Sukabumi", -6.92, 106.93, "b"), ("Cianjur", -6.82, 107.14, "b")],
        "jakarta": [("Jakarta Pusat", -6.18, 106.83, "a"), ("Jakarta Utara", -6.13, 106.89, "a"),
                    ("Jakarta Barat", -6.17, 106.75, "b"), ("Jakarta Selatan", -6.28, 106.81, "b"),
                    ("Jakarta Timur", -6.24, 106.90, "b"), ("Tangerang", -6.18, 106.63, "b"),
                    ("Bekasi", -6.24, 106.99, "l"), ("Depok", -6.39, 106.82, "a")]}
_d = (x[1] - x[0]) / 2
LUAS = {"d02": (x[0] - _d, x[-1] + _d, y[-1] - _d, y[0] + _d)}   # batas tampilan dlm koordinat proyeksi
KOTAK_DKI = (106.66, 107.00, -6.39, -6.07)                   # bujur0, bujur1, lintang0, lintang1
_zx0, _zy0 = PROJ.transform_point(KOTAK_DKI[0], KOTAK_DKI[2], PC)
_zx1, _zy1 = PROJ.transform_point(KOTAK_DKI[1], KOTAK_DKI[3], PC)
LUAS["jakarta"] = (_zx0, _zx1, _zy0, _zy1)
ZOOM = {"d02": 10, "jakarta": 12}
GRID = {"d02": 0.2, "jakarta": 0.05}                         # jarak grid lintang/bujur (derajat)
SKALA_KM = {"d02": 20, "jakarta": 5}
NAMA = {"d02": "Jabodetabek dan Sekitarnya", "jakarta": "DKI Jakarta"}

def dalam(area, lat, lon):
    if area == "d02":
        return np.ones(lat.shape, bool)
    b = KOTAK_DKI
    return (lon >= b[0]) & (lon <= b[1]) & (lat >= b[2]) & (lat <= b[3])

def peta(fig, rect, area, X, Y, field, tr, sk, fs_lab=6, fs_kota=7):
    """Peta: hillshade abu, laut BPS, data (sk = skema warna), sungai, batas wilayah, kota, grid, panah U, skala."""
    ax = fig.add_axes(rect, projection=PROJ)
    ex = LUAS[area]
    ax.set_xlim(ex[0], ex[1]); ax.set_ylim(ex[2], ex[3])
    ax.add_image(TILE, ZOOM[area])
    ax.add_patch(Rectangle((0, 0), 1, 1, transform=ax.transAxes, fc="black", alpha=GELAP, ec="none", zorder=0.5))
    ax.add_geometries(AIR, crs=PC, facecolor=LAUT, edgecolor="none", zorder=1)
    ax.pcolormesh(X, Y, np.ma.masked_less(field, sk["lev"][0]), cmap=sk["cmap"], norm=sk["norm"], shading="nearest",
                  transform=tr, zorder=2)
    o_min = 3 if area == "d02" else 2
    sg_ = [(o, s) for o, s in SEG if o >= o_min]
    lw0 = (0.6 if area == "d02" else 0.9) * fs_kota / 7     # sungai biru tegas + halo putih, di atas batas wilayah
    ax.add_collection(LineCollection([s for _, s in sg_], colors=SUNGAI, transform=PROJ, zorder=4,
                                     linewidths=[lw0 + 0.35 * (o - o_min) for o, _ in sg_], capstyle="round",
                                     path_effects=[pe.Stroke(linewidth=lw0 + 1.6, foreground="white"), pe.Normal()]))
    ax.add_geometries(KABKOTA, crs=PC, facecolor="none", edgecolor=GARIS, linewidth=0.5, alpha=0.85,
                      linestyle=(0, (3, 2)), zorder=3)
    ax.add_geometries([DKI], crs=PC, facecolor="none", edgecolor=INK, linewidth=1.0, zorder=3)
    xy = PC._as_mpl_transform(ax)
    for nama, la, lo, sisi in KOTA[area]:
        kx, ky = PROJ.transform_point(lo, la, PC)
        if not (ex[0] < kx < ex[1] and ex[2] < ky < ex[3]):
            continue
        ax.plot(lo, la, "o", ms=3.6 * fs_kota / 7, mfc=KOTA_W, mec="#111111", mew=0.6, transform=PC, zorder=6)
        off, ha, va = {"a": ((0, 3.5), "center", "bottom"), "b": ((0, -3.5), "center", "top"),
                       "l": ((-4, 0), "right", "center")}[sisi]
        ax.annotate(nama, (lo, la), xycoords=xy, xytext=off, textcoords="offset points", ha=ha, va=va,
                    fontsize=fs_kota, color=KOTA_W, weight="bold", zorder=6,
                    path_effects=[pe.withStroke(linewidth=1.8, foreground="#111111")])
    # grid lintang/bujur, label gaya Indonesia (BT/LS, koma desimal)
    gl = ax.gridlines(crs=PC, draw_labels=True, linewidth=0.3, color="white", alpha=0.6, linestyle="--", zorder=5)
    gl.top_labels = gl.right_labels = False
    st = GRID[area]
    gl.xlocator = mticker.FixedLocator(np.arange(105.0, 108.0, st))
    gl.ylocator = mticker.FixedLocator(np.arange(-8.0, -5.0, st))
    nd = 1 if st >= 0.1 else 2
    gl.xformatter = mticker.FuncFormatter(lambda v, p: f"{v:.{nd}f}° BT".replace(".", ","))
    gl.yformatter = mticker.FuncFormatter(lambda v, p: f"{-v:.{nd}f}° LS".replace(".", ","))
    gl.xlabel_style = gl.ylabel_style = {"size": fs_lab}
    # panah utara (kanan atas)
    ax.annotate("U", xy=(0.955, 0.965), xytext=(0.955, 0.875), xycoords="axes fraction", ha="center", va="center",
                fontsize=fs_lab + 3, weight="bold", zorder=8, arrowprops=dict(facecolor=INK, edgecolor="white", width=2.5,
                headwidth=8, headlength=7, lw=0.6), path_effects=[pe.withStroke(linewidth=2, foreground="white")])
    # skala batang (kiri bawah); Mercator true scale di lat -6,4 -> 1 m proyeksi ~ 1 m di lapangan
    L = SKALA_KM[area] * 1000 / (ex[1] - ex[0])
    x0, y0, h = 0.04, 0.035, 0.012
    ax.add_patch(Rectangle((x0 - 0.015, y0 - 0.012), L + 0.07, 0.06, transform=ax.transAxes, fc="white", ec="none",
                           alpha=0.85, zorder=7))
    for k in range(2):
        ax.add_patch(Rectangle((x0 + k * L / 2, y0), L / 2, h, transform=ax.transAxes, fc=INK if k == 0 else "white",
                               ec=INK, lw=0.5, zorder=8))
    for k, v in enumerate((0, SKALA_KM[area] / 2, SKALA_KM[area])):
        ax.text(x0 + k * L / 2, y0 + h + 0.006, f"{v:g}".replace(".", ",") + (" km" if k == 2 else ""),
                transform=ax.transAxes, fontsize=fs_lab, ha="center", va="bottom", zorder=8)
    ax.spines["geo"].set_edgecolor(INK); ax.spines["geo"].set_linewidth(0.6)
    return ax

# ---------------- layout A4 (geometri dari layout_windrose.py, satuan pt, sumbu y ke bawah) ----------------
X0, X1, Y0, Y1 = 54, 738, 54, 558                    # bingkai luar
XK, XJ, YJ = 612, 432, 90                            # batas kolom kanan, pemisah baris judul, bawah baris judul
XKP = 675                                            # pemisah kotak berdampingan (baris 396-432)
LW = 0.375                                           # tebal garis cetakan WRPLOT
A4 = (841.89, 595.28)
DX, DY = (A4[0] - (X1 - X0)) / 2, (A4[1] - (Y1 - Y0 + 10)) / 2   # +10: catatan kaki di bawah bingkai
BATAS = [54, 187.2, 360, 396, 432, 477, 522, 558]    # batas baris kolom kanan
LEBAR_K = X1 - XK - 9.2

def teks(ax, x, atas, s, size, bold=False, **kw):
    """Posisi seperti span PDF: atas = tepi atas bbox, baseline = atas + ascender Arial (0.905)."""
    ax.text(x, atas + 0.905 * size, s, fontsize=size, fontweight="bold" if bold else "normal", va="baseline", **kw)

_t2p = TextToPath()
def bungkus(s, size, bold, maks):
    """Pecah kata per baris supaya lebar teks (pt) tidak melewati kotak."""
    fp = FontProperties(family="Arial", weight="bold" if bold else "normal", size=size)
    baris = [""]
    for kata in s.split():
        coba = f"{baris[-1]} {kata}".strip()
        if not baris[-1] or _t2p.get_text_width_height_descent(coba, fp, ismath=False)[0] <= maks:
            baris[-1] = coba
        else:
            baris.append(kata)
    return baris

def rect_pt(x0, y0, x1, y1):
    """Kotak pt halaman (y ke bawah) -> [kiri, bawah, lebar, tinggi] fraksi figur."""
    return [(x0 - (X0 - DX)) / A4[0], 1 - (y1 - (Y0 - DY)) / A4[1], (x1 - x0) / A4[0], (y1 - y0) / A4[1]]

def inset(fig, area):
    """LOKASI: Jawa bagian barat + kotak d02 (merah) dan kotak zoom Jakarta."""
    m = fig.add_axes(rect_pt(XK + 4.6, 66.0, X1 - 4.6, 187.2 - 4.6), projection=PC)
    m.set_extent((104.9, 109.1, -8.1, -4.9), crs=PC)
    m.set_facecolor(LAUT)
    m.add_geometries(PROV, crs=PC, facecolor="#ECECE8", edgecolor="#9A9A9A", linewidth=0.3)
    for a, warna, lw in (("d02", "#D32F2F", 1.0), ("jakarta", INK, 0.8)):
        if a == "jakarta" and area == "d02":
            continue
        e = LUAS[a]
        pts = PC.transform_points(PROJ, np.array([e[0], e[1], e[1], e[0], e[0]]), np.array([e[2], e[2], e[3], e[3], e[2]]))
        m.plot(pts[:, 0], pts[:, 1], color=warna, lw=lw, transform=PC, zorder=3)
    m.text(107.0, -5.3, "Laut Jawa", fontsize=5, style="italic", color="#5D6B79", ha="center", transform=PC)
    m.text(106.0, -7.75, "Samudra Hindia", fontsize=5, style="italic", color="#5D6B79", ha="center", transform=PC)
    m.text(108.3, -7.1, "Jawa Barat", fontsize=4.5, color="#5D6B79", ha="center", transform=PC)
    m.text(105.25, -5.3, "Lampung", fontsize=4.5, color="#5D6B79", ha="center", transform=PC)
    m.spines["geo"].set_linewidth(LW)

def kelas(ax, xl, yy, sk, fs=6.5, w=16, dy=10.5):
    """Daftar kotak warna + label kelas; kembalikan y di bawahnya."""
    teks(ax, xl, yy, sk["judul"], fs, True); yy += dy + 0.5
    for i, lab in enumerate(sk["label"]):
        v = (sk["lev"][i] + sk["lev"][i + 1]) / 2 if i < len(sk["lev"]) - 1 else sk["lev"][-1] * 1.01
        ax.add_patch(Rectangle((xl, yy), w, 8, fc=sk["cmap"](sk["norm"](v)),
                               ec=INK, lw=LW, zorder=3))
        teks(ax, xl + w + 5, yy + 0.5, lab, fs); yy += dy
    return yy

def simbol(ax, xl, yy, fs=6.5, dy=10.5):
    """Simbol garis/area: sungai, batas DKI, batas kab/kota, laut/waduk, kota."""
    for jenis, warna, lab in [("garis", SUNGAI, "Sungai (jaringan model 250 m)"), ("garis", INK, "Batas DKI Jakarta"),
                              ("putus", GARIS, "Batas kabupaten/kota"), ("kotak", LAUT, "Laut / waduk"),
                              ("titik", KOTA_W, "Kota")]:
        c = yy + 4
        if jenis == "garis":
            if warna == SUNGAI:
                ax.plot([xl, xl + 16], [c, c], color="white", lw=2.6, solid_capstyle="round", zorder=3)
            ax.plot([xl, xl + 16], [c, c], color=warna, lw=1.3 if warna == SUNGAI else 1.0, solid_capstyle="round", zorder=4)
        elif jenis == "putus":
            ax.plot([xl, xl + 16], [c, c], color=warna, lw=0.7, linestyle=(0, (3, 2)), zorder=4)
        elif jenis == "kotak":
            ax.add_patch(Rectangle((xl, yy), 16, 8, fc=warna, ec=INK, lw=LW, zorder=3))
        else:
            ax.plot(xl + 8, c, "o", ms=4, mfc=warna, mec="#111111", mew=0.6, zorder=4)
        teks(ax, xl + 22, yy + 0.5, lab, fs); yy += dy
    return yy

def tgl_id(t): return f"{t.day} {BULAN[t.month]} {t.year}"
PERIODE = f"{(UTC[0] + timedelta(hours=WIB)).day}–{tgl_id(UTC[-1] + timedelta(hours=WIB))}"   # tanggal WIB
SUMBER = "Meteorologi: NCEP GFS. DEM: FABDEM. Batas wilayah: geoBoundaries (BPS 2020). Peta dasar: Esri."

def halaman(judul1, judul2, variabel, kotak):
    """Bingkai + baris judul + kolom kanan. kotak = isi baris kanan: [(label, teks|list, ukuran, tebal), ...]
    dengan baris ke-4 berupa pasangan ((label kiri, isi), (label kanan, isi)). Kembalikan (fig, ax pt)."""
    fig = plt.figure(figsize=(A4[0] / 72, A4[1] / 72))
    ax = fig.add_axes([0, 0, 1, 1])
    ax.set_xlim(X0 - DX, X0 - DX + A4[0]); ax.set_ylim(Y0 - DY + A4[1], Y0 - DY)
    ax.axis("off")
    ax.add_patch(Rectangle((X0, Y0), X1 - X0, Y1 - Y0, fill=False, lw=LW, zorder=3))
    garis = [((X0, XK), (YJ, YJ)), ((XJ, XJ), (Y0, YJ)), ((XK, XK), (Y0, Y1)), ((XKP, XKP), (BATAS[3], BATAS[4]))]
    garis += [((XK, X1), (b, b)) for b in BATAS[1:-1]]
    for xx, yy in garis:
        ax.plot(xx, yy, color=INK, lw=LW, solid_capstyle="butt", zorder=3)
    teks(ax, 58.6, 56.4, "JUDUL PETA:", 6.01)
    teks(ax, 58.6, 66.2, judul1, 9.02, True)
    teks(ax, 58.6, 76.8, judul2, 9.02, True)
    teks(ax, XJ + 4.6, 56.4, "VARIABEL:", 6.01)
    for i, b in enumerate(variabel):
        teks(ax, XJ + 4.6, 65.0 + 9.3 * i, b, 8.06, True)
    teks(ax, XK + 4.6, BATAS[0] + 2.4, "LOKASI:", 6.01)
    teks(ax, XK + 4.6, BATAS[1] + 2.4, "LEGENDA:", 6.01)
    for n, isi in enumerate(kotak):
        atas = BATAS[n + 2]
        if n == 1:                                   # baris dua kotak berdampingan
            for xk, (lab, s) in zip((XK, XKP), isi):
                teks(ax, xk + 4.6, atas + 2.4, lab, 6.01)
                teks(ax, xk + 4.6, atas + 18.0, s, 8.06, True)
            continue
        lab, s, size, tebal = isi
        teks(ax, XK + 4.6, atas + 2.4, lab, 6.01)
        baris = s if isinstance(s, list) else bungkus(s, size, tebal, LEBAR_K)
        for i, b in enumerate(baris):
            teks(ax, XK + 4.6, atas + 11.0 + (size + 1.2) * i, b, size, tebal)
    teks(ax, X0, 560.4, "Simulasi uji WRF-Hydro, belum divalidasi dengan observasi", 6.01)
    return fig, ax

def peta_statis(path, field, sk, area, judul, variabel, kotak_kanan):
    """Peta tunggal (maks/durasi) di area kiri layout."""
    fig, ax = halaman(f"{judul}, {NAMA[area]}", f"Simulasi WRF-Hydro, {PERIODE}", variabel, kotak_kanan)
    e = LUAS[area]; asp = (e[3] - e[2]) / (e[1] - e[0])
    mg = 24
    w = min(XK - X0 - 2 * mg, (Y1 - YJ - 2 * mg) / asp); h = w * asp
    mx0 = X0 + (XK - X0 - w) / 2 + 6; my0 = YJ + (Y1 - YJ - h) / 2 - 4
    peta(fig, rect_pt(mx0, my0, mx0 + w, my0 + h), area, x, y, field, PROJ, sk)
    inset(fig, area)
    simbol(ax, XK + 4.6, kelas(ax, XK + 4.6, 199.0, sk) + 5)
    fig.savefig(path, dpi=300); plt.close(fig)

def kotak_umum(lab4, isi4, lab_akhir, isi_akhir):
    model = ("MODEL:", "WRF 4.6.1 + WRF-Hydro 5.3 (coupled), grid routing 250 m", 7.0, True)
    return [lab4, isi4, model, ("SUMBER DATA:", SUMBER, 6.5, False), (lab_akhir, isi_akhir, 9.02, True)]

if "maks" in PRODUK or "durasi" in PRODUK:
    MAKS = H.max(axis=0)
    DUR = (H >= AMBANG).sum(axis=0).astype(float)            # jumlah jam (snapshot per jam) dengan kedalaman >= ambang
    hari_ini = tgl_id(date.today())
    for area in ("d02", "jakarta"):
        di = dalam(area, LAT, LON)
        luas = f"± {np.sum((MAKS >= AMBANG) & di) * SEL_KM2:.0f} km²"
        if "maks" in PRODUK:
            p = os.path.join(OUT, f"genangan_maks_{area}.png")
            k = kotak_umum(("PERIODE DATA:", f"{PERIODE} ({JAM} jam)", 8.06, True),
                           (("LUAS TERGENANG:", luas), ("TERDALAM:", f"{MAKS[di].max():.0f} cm")),
                           "TANGGAL PEMBUATAN:", hari_ini)
            peta_statis(p, MAKS, GENANGAN, area, "Genangan Maksimum Akibat Hujan",
                        ["Kedalaman air permukaan", f"maksimum {JAM} jam (≥ {AMBANG:g} cm)"], k)
            print(p, flush=True)
        if "durasi" in PRODUK:
            p = os.path.join(OUT, f"genangan_durasi_{area}.png")
            k = kotak_umum(("PERIODE DATA:", f"{PERIODE} ({JAM} jam)", 8.06, True),
                           (("LUAS TERGENANG:", luas), ("TERLAMA:", f"{DUR[di].max():.0f} jam")),
                           "TANGGAL PEMBUATAN:", hari_ini)
            peta_statis(p, DUR, DURASI, area, "Durasi Genangan Akibat Hujan",
                        ["Jumlah jam dengan kedalaman", f"air permukaan ≥ {AMBANG:g} cm"], k)
            print(p, flush=True)

# ---------------- GIF: hujan | genangan + grafik waktu ----------------
DELAY_MS = 600                                       # 0,6 dtk/frame (sama dgn GIF chem)

def simpan_gif(pngs, path):
    """GIF dgn SATU palet bersama (ffmpeg palettegen, tanpa dither), salinan script chem; tanpa ffmpeg -> Pillow."""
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

def grafik_waktu(fig, rect, hujan, luas, k):
    """Batang = hujan rata-rata area (mm/jam), garis = luas tergenang (km²), penanda = jam frame ini."""
    t = np.arange(len(hujan))
    a = fig.add_axes(rect)
    a.bar(t, hujan, width=0.8, color="#4CAF50", zorder=2)
    a.set_xlim(-0.5, len(hujan) - 0.5); a.set_ylim(0, max(hujan.max() * 1.15, 0.5))
    a.set_ylabel("Hujan rata-rata\n(mm/jam)", fontsize=6, color="#2E7D32")
    a.tick_params(axis="y", labelsize=5.5, colors="#2E7D32"); a.tick_params(axis="x", labelsize=6)
    b = a.twinx()
    b.plot(t, luas, color="#0D47A1", lw=1.2, zorder=3)
    b.plot(k, luas[k], "o", ms=4, mfc="#0D47A1", mec="white", mew=0.8, zorder=4)
    b.set_ylim(0, max(luas.max() * 1.15, 1))
    b.set_ylabel(f"Luas tergenang\n≥ {AMBANG:g} cm (km²)", fontsize=6, color="#0D47A1")
    b.tick_params(axis="y", labelsize=5.5, colors="#0D47A1")
    a.axvline(k, color=KOTA_W, lw=1.0, zorder=5)
    wib = [u + timedelta(hours=WIB) for u in UTC]
    mayor = [i for i, w in enumerate(wib) if w.hour == 0]
    a.set_xticks(mayor); a.set_xticklabels([f"{wib[i].day} {BULAN[wib[i].month][:3]}" for i in mayor])
    a.set_xticks([i for i, w in enumerate(wib) if w.hour % 6 == 0], minor=True)
    a.grid(axis="x", which="both", color="0.85", lw=0.4, zorder=0)
    for s in list(a.spines.values()) + list(b.spines.values()):
        s.set_linewidth(LW)

def frame_gif(path, area, k, hujan, luas, dpi=130):
    w_ = (UTC[k] + timedelta(hours=WIB))
    kotak = [("WAKTU:", f"{tgl_id(w_)}, {w_:%H:%M} WIB", 8.06, True),
             (("HUJAN RATA-RATA:", f"{hujan[k]:.1f} mm/jam".replace(".", ",")),
              ("LUAS TERGENANG:", f"± {luas[k]:.0f} km²")),
             ("MODEL:", "WRF 4.6.1 + WRF-Hydro 5.3 (coupled), grid routing 250 m", 7.0, True),
             ("SUMBER DATA:", SUMBER, 6.5, False),
             ("PERIODE DATA:", f"{PERIODE} ({JAM} jam)", 8.06, True)]
    fig, ax = halaman(f"Hujan dan Genangan per Jam, {NAMA[area]}", f"Simulasi WRF-Hydro, {PERIODE}",
                      ["Hujan per jam (WRF, grid 1 km)", f"Kedalaman genangan ≥ {AMBANG:g} cm (250 m)"], kotak)
    # dua peta berdampingan di area kiri; di bawahnya grafik waktu
    e = LUAS[area]; asp = (e[3] - e[2]) / (e[1] - e[0])
    gx, gap = 30, 34                                 # tepi kiri (label lintang), celah antar peta
    w = (XK - X0 - gx - gap - 10) / 2; h = w * asp
    my0 = YJ + 20
    for n, (judul, X, Y, fld, tr, sk) in enumerate(
            [("Hujan per jam", WLON, WLAT, RAIN[k], PC, HUJAN),
             ("Kedalaman genangan", x, y, H[k], PROJ, GENANGAN)]):
        mx0 = X0 + gx + n * (w + gap)
        teks(ax, mx0, my0 - 11, judul, 7.5, True)
        peta(fig, rect_pt(mx0, my0, mx0 + w, my0 + h), area, X, Y, fld, tr, sk, fs_lab=5, fs_kota=5.5)
    gy0 = my0 + h + 30
    grafik_waktu(fig, rect_pt(X0 + gx + 6, gy0, XK - 34, Y1 - 22), hujan, luas, k)
    inset(fig, area)
    # legenda dua kolom: hujan | genangan, lalu simbol
    xl = XK + 4.6
    y1 = kelas(ax, xl, 199.0, HUJAN, fs=5.5, w=11, dy=9.0)
    y2 = kelas(ax, xl + 62, 199.0, dict(GENANGAN, judul="Genangan (cm)"), fs=5.5, w=11, dy=9.0)
    simbol(ax, xl, max(y1, y2) + 3, fs=5.5, dy=9.0)
    fig.savefig(path, dpi=dpi); plt.close(fig)

if "gif" in PRODUK:
    for area in ("d02", "jakarta"):
        od = os.path.join(OUT, f"gif_{area}"); os.makedirs(od, exist_ok=True)
        dw, dh = dalam(area, WLAT, WLON), dalam(area, LAT, LON)
        hujan = np.array([RAIN[k][dw].mean() for k in range(len(fs))])
        luas = np.array([np.sum((H[k] >= AMBANG) & dh) * SEL_KM2 for k in range(len(fs))])
        pngs = []
        for k in (FRAME if FRAME is not None else range(len(fs))):
            pngs.append(os.path.join(od, f"frame_{k:02d}.png"))
            frame_gif(pngs[-1], area, k, hujan, luas)
        if FRAME is None:
            simpan_gif(pngs, os.path.join(od, f"hujan_genangan_{area}.gif"))
        print(f"{od}: {len(pngs)} frame" + ("" if FRAME else f" + hujan_genangan_{area}.gif"), flush=True)
