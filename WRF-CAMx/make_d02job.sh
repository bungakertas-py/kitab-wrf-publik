#!/bin/bash
# Membuat run/met/wrfcamx_d02.job (koreksi: proyeksi 106.845, nested=F, grid muat di dalam WRF d02)
D=/home/ayas/Build_WRF/WRF-CAMx/run/met
mkdir -p "$D"

cat > "$D/wrfcamx_d02.job" << 'JOBEOF'
#!/bin/csh
cd /home/ayas/Build_WRF/WRF-CAMx/run/met

/home/ayas/Build_WRF/WRF-CAMx/src/wrfcamx_v5.2/src/wrfcamx << EOF
Run note           |Jakarta d02 3km 24-27 Nov 2025
CAMx nested grid   |F
Diagnostic fields  |T
Seaice adjustment  |F
KV Method          |YSU
Minimum Kv         |0.1
Projection         |LAMBERT
Subgrid Convection |DIAG
Subgrid Stratiform |T
Start/end date     |25112400 25112700
WRF output freq    |60
Grid time zone     |0
CAMx grid size     |44, 44, 16
CAMx Dx, Dy        |3. 3.
CAMx orig & params |-63.4902573, -61.4335938, 106.845, -6.230, -6.998, -6.998
Layer mapping      | 1,2,3,4,5,6,7,8,9,10,12,14,16,20,24,28
CAMx LU file       |./camx.lu.d02.nc
CAMx 3D file       |./camx.3d.d02.nc
CAMx 2D file       |./camx.2d.d02.nc
CAMx Kv file       |./camx.kv.d02.nc
Input snow age     |
Initial snow age   |0
Output snow age    |
WRF filename       |/home/ayas/Build_WRF/WRF-CAMx/met/wrfout_d02_jakarta
EOF
JOBEOF
echo "file dibuat: $D/wrfcamx_d02.job ($(wc -l < "$D/wrfcamx_d02.job") baris)"
