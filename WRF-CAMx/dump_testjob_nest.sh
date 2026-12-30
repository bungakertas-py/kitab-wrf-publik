#!/bin/bash
# Read-only: tampilkan blok grid & nest dari job test-case (kunci namelist eksak)
J=$(ls /home/ayas/Build_WRF/WRF-CAMx/src/v7.32.specific.inputs/runfiles/CAMx_v7.32.36.12*.job 2>/dev/null | head -1)
echo "JOB: $J"
echo "=================================================="
grep -niE 'Number_of_Grids|Master_|Nest_|Meshing|_Grid\(|Grid_Columns|Grid_Rows|Number_of_Layers|SW_XCoord|SW_YCoord|Cell_XSize' "$J"
