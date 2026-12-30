#!/bin/bash
# Ekstrak tiap body heredoc dari build script -> diff vs berkas dev (harus identik)
BS=/mnt/c/BuildWRF/BuildWRF4.6.1Gacor.bash
extract(){ awk "/<< '$1'\$/{f=1;next} /^$1\$/{f=0} f" "$BS"; }

for pair in "RUNCAMX_EOF:/mnt/c/ModulCAMx/run_camx.sh" \
            "EDGARPY_EOF:/mnt/c/ModulCAMx/edgar_to_camx.py" \
            "CASECONF_EOF:/mnt/c/ModulCAMx/case.conf"; do
  eof="${pair%%:*}"; dev="${pair##*:}"
  extract "$eof" > /tmp/ext.$$
  if diff -q /tmp/ext.$$ "$dev" >/dev/null; then
    echo "  [IDENTIK] $eof  ==  $(basename "$dev")  ($(wc -l < /tmp/ext.$$) baris)"
  else
    echo "  [BEDA!!!] $eof  vs  $(basename "$dev")"; diff /tmp/ext.$$ "$dev" | head
  fi
  rm -f /tmp/ext.$$
done