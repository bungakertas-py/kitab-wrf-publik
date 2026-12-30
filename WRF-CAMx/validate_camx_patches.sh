#!/bin/bash
# DRY-RUN: uji tiap sed patch pada isi pristine tarball (tanpa menulis ke box).
T=/home/ayas/Build_WRF/WRF-CAMx/tarballs
pass=0; fail=0
ok(){ echo "  [OK]   $1"; pass=$((pass+1)); }
no(){ echo "  [MISS] $1"; fail=$((fail+1)); }

echo "== (a) CAMx inti: cari path Makefile & pnt_update.f =="
tar -tzf "$T/CAMx_v7.32.src.250801.tgz" | grep -E 'src\.v7\.32/Makefile$|pnt_update\.f$'

echo "== (1) CAMx Makefile NCF_INST -> /usr =="
tar -xzOf "$T/CAMx_v7.32.src.250801.tgz" src.v7.32/Makefile 2>/dev/null \
 | sed 's|^NCF_INST = .*|NCF_INST = /usr|' | grep -q '^NCF_INST = /usr$' && ok "NCF_INST" || no "NCF_INST"

echo "== (2) CAMx Makefile -fallow setelah -ffixed-line-length-0 =="
tar -xzOf "$T/CAMx_v7.32.src.250801.tgz" src.v7.32/Makefile 2>/dev/null \
 | sed 's/-ffixed-line-length-0/& -fallow-argument-mismatch/' \
 | grep -q 'ffixed-line-length-0 -fallow-argument-mismatch' && ok "fallow(CAMx)" || no "fallow(CAMx)"

echo "== (3) CAMx pnt_update.f kurung abs() =="
tar -xzOf "$T/CAMx_v7.32.src.250801.tgz" src.v7.32/CAMx/pnt_update.f 2>/dev/null \
 | sed 's/abs(hstk(n) .LT./abs(hstk(n)) .LT./' | grep -q 'abs(hstk(n)) .LT.' && ok "pnt_update abs" || no "pnt_update abs"

echo "== WRFCAMx Makefile =="
M=$(tar -xzOf "$T/wrfcamx_v5.2.10Jan22.tgz" wrfcamx_v5.2/src/Makefile 2>/dev/null)
echo "$M" | sed 's|^FC = pgf90|#FC = pgf90|' | grep -q '^#FC = pgf90' && ok "wrfcamx off-pgf90" || no "wrfcamx off-pgf90"
echo "$M" | sed 's|^###FC = gfortran|FC = gfortran|' | grep -q '^FC = gfortran' && ok "wrfcamx on-gfortran" || no "wrfcamx on-gfortran"
echo "$M" | sed 's|^###FLGS = -O2 -fno-align-commons.*|FLGS = -O2 -fno-align-commons -frecord-marker=4 -ffixed-line-length-0 -fallow-argument-mismatch|' | grep -q '^FLGS = -O2 -fno-align-commons.*fallow' && ok "wrfcamx FLGS" || no "wrfcamx FLGS"
echo "$M" | sed 's|^LIBS  = -L/usr/local/netcdf/lib.*|LIBS  = -L/usr/lib/x86_64-linux-gnu|' | grep -q '^LIBS  = -L/usr/lib/x86_64-linux-gnu$' && ok "wrfcamx LIBS" || no "wrfcamx LIBS"
echo "$M" | sed 's|^INC   = -I/usr/local/netcdf/include.*|INC   = -I/usr/include|' | grep -q '^INC   = -I/usr/include$' && ok "wrfcamx INC" || no "wrfcamx INC"

echo "== O3MAP makefile =="
M=$(tar -xzOf "$T/o3map.31may20.tgz" ./src_v3.1/makefile 2>/dev/null)
echo "$M" | sed 's|^FC  = pgf90|#FC  = pgf90|' | grep -q '^#FC  = pgf90' && ok "o3map off-pgf90" || no "o3map off-pgf90"
echo "$M" | sed 's|^###FC = gfortran|FC = gfortran|' | grep -q '^FC = gfortran' && ok "o3map on-gfortran" || no "o3map on-gfortran"
echo "$M" | sed 's|^###FLGS =.*|FLGS = -O2 -ffixed-line-length-0 -fallow-argument-mismatch|' | grep -q '^FLGS = -O2 -ffixed-line-length-0 -fallow-argument-mismatch$' && ok "o3map FLGS" || no "o3map FLGS"

echo "== TUV Makefile =="
M=$(tar -xzOf "$T/tuv4.8.camx7.30.24jun24.tgz" tuv4.8.camx7.30/src/Makefile 2>/dev/null)
echo "$M" | sed 's|^FFLAGS = -O2 -Mextend -Kieee|#FFLAGS = -O2 -Mextend -Kieee|' | grep -q '^#FFLAGS = -O2 -Mextend -Kieee' && ok "tuv off-pgf FFLAGS" || no "tuv off-pgf FFLAGS"
echo "$M" | sed 's|^FC = pgf90|#FC = pgf90|' | grep -q '^#FC = pgf90' && ok "tuv off-pgf90" || no "tuv off-pgf90"
echo "$M" | sed 's|^#FFLAGS = -O2 -frecord-marker=4 -ffixed-line-length-0|FFLAGS = -O2 -frecord-marker=4 -ffixed-line-length-0 -fallow-argument-mismatch|' | grep -q '^FFLAGS = -O2 -frecord-marker=4 -ffixed-line-length-0 -fallow-argument-mismatch$' && ok "tuv on-gnu FFLAGS" || no "tuv on-gnu FFLAGS"
echo "$M" | sed 's|^#FC = gfortran|FC = gfortran|' | grep -q '^FC = gfortran' && ok "tuv on-gfortran" || no "tuv on-gfortran"

echo "== MOZART Makefile + ncf_set_tstep.f =="
M=$(tar -xzOf "$T/mozart2camx.26mar24.tgz" mozart2camx_v4.2/src/Makefile 2>/dev/null)
echo "$M" | sed 's|^NETCDF_DIR = /usr/local/netcdf$|NETCDF_DIR = /usr|' | grep -q '^NETCDF_DIR = /usr$' && ok "mozart NETCDF_DIR" || no "mozart NETCDF_DIR"
echo "$M" | sed 's|^F90 = pgf90|F90 = gfortran|' | grep -q '^F90 = gfortran' && ok "mozart F90" || no "mozart F90"
echo "$M" | sed '/^PROGRAM = mozart2camx/i F90_OPTS = -O2 -fconvert=big-endian -frecord-marker=4 -ffixed-line-length-0 -fallow-argument-mismatch -I$(MOD_DIR) -J$(MOD_DIR) $(INCLUDE) $(CHUNK)' | grep -q '^F90_OPTS = -O2 -fconvert=big-endian.*-J$(MOD_DIR)' && ok "mozart F90_OPTS insert" || no "mozart F90_OPTS insert"
S=$(tar -xzOf "$T/mozart2camx.26mar24.tgz" mozart2camx_v4.2/src/IO_NCF/ncf_set_tstep.f 2>/dev/null)
echo "$S" | grep -q 'ncf_tflag(1,this_tstep) = this_date' && ok "mozart target-line ADA" || no "mozart target-line ADA"
echo "$S" | sed '/ncf_tflag(1,this_tstep) = this_date/i\         date_now = this_date' | grep -q '^         date_now = this_date' && ok "mozart date_now insert" || no "mozart date_now insert"

echo ""
echo "==== HASIL: $pass OK, $fail MISS ===="
