#!/usr/bin/env python3
# gen_camx_in.py -- susun CAMx.in (berkas kendali CAMx) dari grid_values.txt.
# ALUR DUA TAHAP: set DIAG=".true." untuk CEK SETUP dulu; setelah lolos, ubah
# DIAG ke ".false." dan jalankan ulang skrip ini untuk simulasi penuh.
import os
CAMX_HOME = os.environ.get("CAMX_HOME", os.path.expanduser("~/CAMx"))
GRID = f"{CAMX_HOME}/run/grid_values.txt"

# ==================== KONFIGURASI (sesuaikan studi kasus) ====================
CASE      = "jakarta"
DIAG      = ".true."          # ".true." = cek setup dulu ; ".false." = run penuh
MECH      = "CB6r4_CF3_COMPLX"
TUV_MECH  = "CB6r4"
CHEMPARAM = f"{CAMX_HOME}/src/v7.32.specific.inputs/inputs/CAMx7.32.chemparam.{MECH}"
OUTPUT_SPECIES = "NO NO2 O3 CO SO2 HNO3 NH3 PNO3 PSO4 PNH4 PEC HOA FPRM CPRM"
OUTDIR    = "."
# ============================================================================

R = f"{CAMX_HOME}/run"
G = {}
for ln in open(GRID):
    ln = ln.strip()
    if ln and not ln.startswith("#") and ":" in ln:
        k, v = ln.split(":", 1); G[k.strip()] = v.strip()

N = 2 if "D02B_SW_X" in G else 1
S, E, EH, KV = G["START_YYYYMMDD"], G["END_YYYYMMDD"], G["END_HH"], G["KV_METHOD"]

# blok indeks nest + blok berkas grid-2 (hanya bila 2 domain)
NEST = GRID2 = ""
if N == 2:
    NEST = (f" Nest_Meshing_Factor(2) = {G['NEST_RATIO']},\n"
            f" Nest_Beg_I_Index(2)    = {G['Nest_Beg_I']},\n"
            f" Nest_End_I_Index(2)    = {G['Nest_End_I']},\n"
            f" Nest_Beg_J_Index(2)    = {G['Nest_Beg_J']},\n"
            f" Nest_End_J_Index(2)    = {G['Nest_End_J']},\n")
    GRID2 = (f" Surface_Grid(2) = '{R}/met/camx.lu.d02.nc',\n"
             f" Met3D_Grid(2)   = '{R}/met/camx.3d.d02.nc',\n"
             f" Met2D_Grid(2)   = '{R}/met/camx.2d.d02.nc',\n"
             f" Vdiff_Grid(2)   = '{R}/met/camx.kv.d02.nc.{KV}',\n"
             f" Emiss_Grid(2,1) = '{R}/emiss/emiss.d02.nc',\n")

SP = "".join(f" Output_Species_Names({i+1})  = '{sp}',\n"
             for i, sp in enumerate(OUTPUT_SPECIES.split()))

nml = f"""
 &CAMx_Control
 Run_Message      = 'CAMx v7.32 {CASE} {MECH}',
 Time_Zone        = {G['TIME_ZONE']},
 Restart          = .false.,
 Start_Date_Hour  = {S[0:4]},{S[4:6]},{S[6:8]},0000,
 End_Date_Hour    = {E[0:4]},{E[4:6]},{E[6:8]},{EH}00,
 Maximum_Timestep    = 15.,
 Met_Input_Frequency = {G['D01_FREQ']}.,
 Ems_Input_Frequency = 60.,
 Output_Frequency    = 60.,
 Map_Projection = '{G['MAP_PROJ']}',
 UTM_Zone       = 0,
 Longitude_Pole = {G['PROJ_LON0']},
 Latitude_Pole  = {G['PROJ_LAT0']},
 True_Latitude1 = {G['PROJ_TLAT1']},
 True_Latitude2 = {G['PROJ_TLAT2']},
 Number_of_Grids      = {N},
 Master_SW_XCoord     = {G['D01_SW_X']},
 Master_SW_YCoord     = {G['D01_SW_Y']},
 Master_Cell_XSize    = {G['D01_DX']},
 Master_Cell_YSize    = {G['D01_DX']},
 Master_Grid_Columns  = {G['D01_NX']},
 Master_Grid_Rows     = {G['D01_NY']},
 Number_of_Layers     = {G['NLAYERS']},
{NEST} Diagnostic_Error_Check = {DIAG},
 Flexi_Nest             = .false.,
 Advection_Solver       = 'PPM',
 Vadvection_Solver      = 'IMPLICIT',
 Chemistry_Solver       = 'EBI',
 PiG_Submodel           = 'None',
 Probing_Tool           = 'None',
 Chemistry              = .true.,
 Drydep_Model           = 'ZHANG03',
 Bidi_NH3_Drydep        = .false.,
 Wet_Deposition         = .true.,
 ACM2_Diffusion         = .false.,
 Surface_Model          = .false.,
 Inline_Ix_Emissions    = 'BYPASS',
 Super_Stepping         = .true.,
 Gridded_Emissions      = .true.,
 Point_Emissions        = .false.,
 Ignore_Emission_Dates  = .true.,
 Root_Output_Name         = '{R}/outputs/CAMx.{CASE}',
 Average_Output_3D        = .false.,
 NetCDF_Format_Output     = .true.,
 NetCDF_Use_Compression   = .false.,
{SP} Chemistry_Parameters = '{CHEMPARAM}',
 Photolysis_Rates     = '{R}/photo/tuv.{TUV_MECH}.{CASE}',
 Ozone_Column         = '{R}/o3col/o3map.{CASE}',
 Initial_Conditions   = '{R}/icbc/ic.d01.nc',
 Boundary_Conditions  = '{R}/icbc/bc.d01.nc',
 Top_Concentrations   = '{R}/icbc/tc.d01.nc',
 Master_Grid_Restart  = ' ',
 Nested_Grid_Restart  = ' ',
 PiG_Restart          = ' ',
 Surface_Grid(1) = '{R}/met/camx.lu.d01.nc',
 Met3D_Grid(1)   = '{R}/met/camx.3d.d01.nc',
 Met2D_Grid(1)   = '{R}/met/camx.2d.d01.nc',
 Vdiff_Grid(1)   = '{R}/met/camx.kv.d01.nc.{KV}',
 Emiss_Grid(1,1) = '{R}/emiss/emiss.d01.nc',
{GRID2} /
"""

open(f"{OUTDIR}/CAMx.in", "w").write(nml)
print(f"tulis {OUTDIR}/CAMx.in  (Diagnostic_Error_Check = {DIAG}, {N} domain)")
