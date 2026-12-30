#!/usr/bin/env bash
for u in \
  "https://www.acom.ucar.edu/wrf-chem/megan.data.tar.gz" \
  "https://www.acom.ucar.edu/wrf-chem/megan.data.tar" \
  "https://www.acom.ucar.edu/wrf-chem/megan_bio_emiss.tar" ; do
  echo "=== $u ==="
  curl -sIL --max-time 40 "$u" 2>&1 | grep -iE "^HTTP/|content-length|content-type|location" | head -8
  echo
done
