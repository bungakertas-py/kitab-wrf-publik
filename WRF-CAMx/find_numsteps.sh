#!/usr/bin/env bash
D="$HOME/Build_WRF/WRF-CAMx/src/mozart2camx_v4.2"
echo "=== grep numsteps ==="
grep -rniw numsteps "$D" 2>/dev/null | grep -v '\.o:' | grep -v '\.bak'
echo
echo "=== grep set_tstep call / definition ==="
grep -rniE "set_tstep|ncf_set_tstep" "$D/src" 2>/dev/null | grep -v '\.o:'
