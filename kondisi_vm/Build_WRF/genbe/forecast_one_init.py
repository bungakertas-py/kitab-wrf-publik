#!/usr/bin/env python3
# Run ONE 24-hour forecast for the GEN_BE series (NMC method).
# Change only the INIT line, then run this script again for the next init.

import shutil
import subprocess
from datetime import datetime, timedelta
from pathlib import Path

# ===== change ONLY this line, once per init =====
INIT = "2025111700"          # YYYYMMDDHH, from the table
# ================================================

NP   = 4                     # cores, as in Module 1
HOME = Path.home()
WPS  = HOME / "Build_WRF/WPS-4.6.0"
RUN  = HOME / "Build_WRF/WRF-4.6.1-ARW/run"
GFS  = HOME / "DATA/genbe_gfs"
FC   = HOME / "DATA/genbe_fc"

start = datetime.strptime(INIT, "%Y%m%d%H")
mid   = start + timedelta(hours=12)
end   = start + timedelta(hours=24)
print("init %s, valid through %s" % (INIT, end))


def sh(command, cwd):
	"""Run one shell command in a folder; stop the script if it fails."""
	print(">>", command)
	subprocess.run(command, cwd=str(cwd), shell=True, check=True)


def patch(path, values):
	"""Rewrite whole namelist lines: setting name to new value."""
	lines = []
	for line in path.read_text().splitlines():
		name = line.split("=")[0].strip()
		if name in values:
			lines.append(" %s = %s," % (name, values[name]))
		else:
			lines.append(line)
	path.write_text("\n".join(lines) + "\n")


# back up the Module 1 namelists, once
for original in [WPS / "namelist.wps", RUN / "namelist.input"]:
	backup = Path(str(original) + ".senyar")
	if not backup.exists():
		shutil.copy(str(original), str(backup))
		print("backed up", backup)

# WPS: this init only
patch(WPS / "namelist.wps", {
	"max_dom":    "1",
	"start_date": "'%s'" % start.strftime("%Y-%m-%d_%H:00:00"),
	"end_date":   "'%s'" % end.strftime("%Y-%m-%d_%H:00:00"),
})
sh("./link_grib.csh %s/gfs.0p25.%s.f" % (GFS, INIT), WPS)
sh("ln -sf ungrib/Variable_Tables/Vtable.GFS Vtable", WPS)
sh("./ungrib.exe", WPS)
sh("./metgrid.exe", WPS)

met = sorted(WPS.glob("met_em.d01.*"))
if not met:
	raise SystemExit("no met_em written: check the metgrid output")
smallest = min(f.stat().st_size for f in met)
if smallest < 5_000_000:
	raise SystemExit("met_em too small: check the metgrid output")
print("%d met_em files, smallest %.1f MB" % (len(met), smallest / 1e6))

# model: this init only
sh("ln -sf %s/met_em.d01.* ." % WPS, RUN)
patch(RUN / "namelist.input", {
	"max_dom":            "1",
	"run_days":           "0",
	"run_hours":          "24",
	"run_minutes":        "0",
	"run_seconds":        "0",
	"history_interval":   "720",
	"frames_per_outfile": "1",
	"start_year":  start.strftime("%Y"), "end_year":  end.strftime("%Y"),
	"start_month": start.strftime("%m"), "end_month": end.strftime("%m"),
	"start_day":   start.strftime("%d"), "end_day":   end.strftime("%d"),
	"start_hour":  start.strftime("%H"), "end_hour":  end.strftime("%H"),
})
sh("ulimit -s unlimited && mpirun -np %d ./real.exe" % NP, RUN)
log = (RUN / "rsl.error.0000").read_text()
if "SUCCESS COMPLETE REAL_EM INIT" not in log:
	raise SystemExit("real.exe did not finish: read rsl.error.0000")
sh("ulimit -s unlimited && mpirun -np %d ./wrf.exe" % NP, RUN)
log = (RUN / "rsl.error.0000").read_text()
if "SUCCESS COMPLETE WRF" not in log:
	raise SystemExit("wrf.exe did not finish: read rsl.error.0000")

# file the three frames under their init, then clean up
folder = FC / INIT
folder.mkdir(parents=True, exist_ok=True)
for valid in (start, mid, end):
	name = "wrfout_d01_" + valid.strftime("%Y-%m-%d_%H:00:00")
	shutil.move(str(RUN / name), str(folder / name))
	print("filed", name)
sh("rm -f met_em.d01.*", RUN)
sh("rm -f met_em.d01.* FILE:* PFILE:*", WPS)
print("init %s done. Change INIT and run again." % INIT)
