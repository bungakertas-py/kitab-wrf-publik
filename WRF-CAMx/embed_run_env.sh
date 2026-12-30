#!/bin/bash
# Sisipkan run_camx.sh + edgar_to_camx.py + case.conf (verbatim) sebagai emisi
# heredoc terkutip menggantikan penanda __EMIT_RUN_ENV_MARKER__ di build script.
set -e
BS=/mnt/c/BuildWRF/BuildWRF4.6.1Gacor.bash
RUN=/mnt/c/ModulCAMx/run_camx.sh
EDG=/mnt/c/ModulCAMx/edgar_to_camx.py
CONF=/mnt/c/ModulCAMx/case.conf
FRAG=/tmp/emit_frag.$$

q="'"   # satu tanda kutip tunggal

{
  echo '  echo "--- Menggelar lingkungan run otomatis di $CAMXROOT/ ---"'
  echo "  cat > \"\$CAMXROOT/run_camx.sh\" << ${q}RUNCAMX_EOF${q}"
  cat "$RUN"
  echo 'RUNCAMX_EOF'
  echo '  chmod +x "$CAMXROOT/run_camx.sh"'
  echo "  cat > \"\$CAMXROOT/edgar_to_camx.py\" << ${q}EDGARPY_EOF${q}"
  cat "$EDG"
  echo 'EDGARPY_EOF'
  echo '  if [ ! -f "$CAMXROOT/case.conf" ]; then'
  echo "  cat > \"\$CAMXROOT/case.conf\" << ${q}CASECONF_EOF${q}"
  cat "$CONF"
  echo 'CASECONF_EOF'
  echo '    echo "  case.conf template ditulis (edit untuk kasus Anda)."'
  echo '  else'
  echo '    echo "  case.conf sudah ada -- TIDAK ditimpa (edit Anda aman)."'
  echo '  fi'
  echo '  echo "  Lingkungan run siap: run_camx.sh + case.conf + edgar_to_camx.py"'
} > "$FRAG"

awk -v ff="$FRAG" '
  /# __EMIT_RUN_ENV_MARKER__/ { while ((getline l < ff) > 0) print l; next }
  { print }
' "$BS" > "$BS.new" && mv "$BS.new" "$BS"
rm -f "$FRAG"
echo "OK: emisi disisipkan. Baris build script sekarang: $(wc -l < "$BS")"
