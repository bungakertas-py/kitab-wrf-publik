#!/usr/bin/env bash
D="$HOME/Build_WRF/WRF-CAMx/src/mozart2camx_v4.2/src"
grep -rniw "hours_to_run" "$D"/*.f "$D"/IO_NCF/*.f 2>/dev/null | grep -v '\.o:'
echo "=== also tstep (met) read ==="
grep -rniE "hours_to_run *=|tstep *=|nsteps_met|met.*step|numstep.*met" "$D"/*.f 2>/dev/null | grep -v '\.o:' | head -30
