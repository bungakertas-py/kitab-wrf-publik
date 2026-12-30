#!/usr/bin/env python3
# READ-ONLY: inspect OMI L3e ozone values inside the CAMx (senyar) domain window.
# Parses exactly like o3map.f: 3 header lines, then 720 latitudes, each latitude
# read with format (1x,25i3) -> 58 records/lat (last record 15 values), nlon=1440.
import sys

NLON, NLAT = 1440, 720
RECS_PER_LAT = 58  # ceil(1440/25)

# senyar window from O3MAP log:
ISTR, IEND = 1080, 1145   # lon ~90..106
JSTR, JEND = 344, 409     # lat ~-3.9..+11.8

def parse(fn):
    with open(fn) as f:
        lines = f.read().splitlines()
    data = lines[3:]  # skip 3 header lines
    grid = []
    p = 0
    for j in range(NLAT):
        vals = []
        for r in range(RECS_PER_LAT):
            ln = data[p]; p += 1
            body = ln[1:]  # drop 1 leading space (the '1x' in the format)
            for k in range(0, len(body), 3):
                if len(vals) >= NLON:
                    break
                fld = body[k:k+3]
                if not fld.strip().lstrip('-').isdigit():
                    break  # hit the trailing "  lat = ..." label
                vals.append(int(fld))
            if len(vals) >= NLON:
                break
        grid.append(vals[:NLON])
    return grid

def stats(fn):
    g = parse(fn)
    valid = 0; zero = 0; low = 0; high = 0; total = 0
    vmin = 9999; vmax = -9999; sumv = 0
    for j in range(JSTR-1, JEND):        # 0-based
        row = g[j]
        for i in range(ISTR-1, IEND):
            v = row[i]; total += 1
            if 250 <= v <= 600:
                valid += 1; sumv += v
                vmin = min(vmin, v); vmax = max(vmax, v)
            elif v == 0:
                zero += 1
            elif v < 250:
                low += 1
            else:
                high += 1
    print(f"{fn.split('/')[-1]}: total={total} valid(250-600)={valid} "
          f"zero={zero} low(1-249)={low} high(>600)={high}")
    if valid:
        print(f"    valid range {vmin}-{vmax} DU, mean {sumv/valid:.0f}")
    # also show the max value seen at all (even if <250) to judge how close
    allmax = max(max(g[j][ISTR-1:IEND]) for j in range(JSTR-1, JEND))
    allnonzero = [g[j][i] for j in range(JSTR-1,JEND) for i in range(ISTR-1,IEND) if g[j][i] > 0]
    if allnonzero:
        print(f"    non-zero cells={len(allnonzero)}, their range {min(allnonzero)}-{max(allnonzero)} DU")
    else:
        print(f"    ALL cells zero (no retrievals at all in window)")

for fn in sys.argv[1:]:
    stats(fn)
