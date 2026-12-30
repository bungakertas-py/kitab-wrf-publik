* =====================================================================
*  plot_senyar.gs  --  wrfout (ARWpost ctl) -> frame PNG (gaya porto Tangsel)
*  Palet & dekorasi meniru contoh PM10; legenda HORIZONTAL di bawah plot;
*  waktu dikonversi ke WIB (UTC+7); judul: "Nama Variabel [Metode] Waktu WIB".
*  Pakai:
*    run plot_senyar.gs <file.ctl> <label> <outdir> [field] [tONE]
*  field: wspd | slp | tc | rain | rainr     (default wspd)
*  tONE : (opsional) render HANYA satu indeks waktu (utk uji). Kosong = semua.
*  <label> SATU kata. <outdir> harus sudah dibuat. Butuh cbar.gs (GASCRP).
* =====================================================================
function main(args)
ctl   = subwrd(args,1)
lab   = subwrd(args,2)
odir  = subwrd(args,3)
fld   = subwrd(args,4)
tone  = subwrd(args,5)
if (ctl='')
  say 'Pakai: run plot_senyar.gs <ctl> <label> <outdir> [wspd|slp|tc|rain|rainr] [tONE]'
  return
endif
if (odir=''); odir='.'; endif
if (fld='');  fld='wspd'; endif

* shapefile batas provinsi (symlink tanpa spasi -> folder DUKCAPIL)
shp='shp_prov/BATAS_PROVINSI_DESEMBER_2019_DUKCAPIL.shp'

'reinit'
'set display color white'
'open 'ctl

* ---- PALET hasil sampling colorbar contoh PM10 (rendah 16 -> tinggi 27) ----
'set rgb 16 160   0 200'
'set rgb 17 130   0 220'
'set rgb 18   0 160 255'
'set rgb 19   0 200 200'
'set rgb 20   0 210 140'
'set rgb 21   0 220   0'
'set rgb 22 160 230  50'
'set rgb 23 229 219  50'
'set rgb 24 228 169  46'
'set rgb 25 240 130  40'
'set rgb 26 250  60  60'
'set rgb 27 239   0 129'
'set rgb 30 105 105 105'

* ---- jumlah waktu (Tsize) robust ----
'q file'
tmax=0
i=1
while (i<=15)
  rec=sublin(result,i)
  w=1
  while (w<=20)
    if (subwrd(rec,w)='Tsize') ; tmax=subwrd(rec,w+2) ; endif
    w=w+1
  endwhile
  i=i+1
endwhile
if (tmax=0); tmax=1; endif

ta=1 ; tb=tmax
if (tone!='') ; ta=tone ; tb=tone ; endif
say 'Render t='ta'..'tb'  | metode='lab'  | field='fld'  | folder='odir

t=ta
while (t<=tb)
  'set t 't
  'q time'
  dt=subwrd(result,3)

* ---------- konversi waktu valid UTC -> WIB (UTC+7) ----------
  hh=substr(dt,1,2)
  dd=substr(dt,4,2)
  m3=substr(dt,6,3)
  yy=substr(dt,9,4)
  hw=hh+7
  dw=dd
  if (hw>=24) ; hw=hw-24 ; dw=dd+1 ; endif
  hh2=hw ; if (hw<10) ; hh2='0'hw ; endif
  dd2=dw ; if (dw<10) ; dd2='0'dw ; endif
  monid='?'
  if(m3='JAN');monid='Januari';endif
  if(m3='FEB');monid='Februari';endif
  if(m3='MAR');monid='Maret';endif
  if(m3='APR');monid='April';endif
  if(m3='MAY');monid='Mei';endif
  if(m3='JUN');monid='Juni';endif
  if(m3='JUL');monid='Juli';endif
  if(m3='AUG');monid='Agustus';endif
  if(m3='SEP');monid='September';endif
  if(m3='OCT');monid='Oktober';endif
  if(m3='NOV');monid='November';endif
  if(m3='DEC');monid='Desember';endif
  twib=dd2' 'monid' 'yy'  'hh2':00 WIB'

* ---------- tata letak: ruang utk legenda horizontal di bawah ----------
  'set grads off'
  'set parea 2.5 8.5 1.9 7.7'
  'set z 1'
  'set gxout shaded'

  if (fld='slp')
    'set clevs 990 993 996 999 1002 1005 1008 1010 1012 1014 1016'
    'set ccols 27 26 25 24 23 22 21 20 19 18 17 16'
    vname='Tekanan Muka Laut (hPa)'
    'd slp'
  else
   if (fld='tc')
    'set clevs 19 20 21 22 23 24 25 26 27 28 29'
    'set ccols 16 17 18 19 20 21 22 23 24 25 26 27'
    vname='Suhu Dekat Permukaan (C)'
    'd tc'
   else
    if (fld='rain')
      'set clevs 1 5 10 25 50 75 100 150 200 300 400'
      'set ccols 0 16 17 18 19 20 22 23 24 25 26 27'
      vname='Presipitasi Akumulatif (mm)'
      'd rainc+rainsh+rainnc'
    else
     if (fld='rainr')
       'set clevs 1 2 5 10 15 20 30 40 50 60 80'
       'set ccols 0 16 17 18 19 20 22 23 24 25 26 27'
       vname='Presipitasi 3-jam (mm)'
       if (t=1)
         'd rainc+rainsh+rainnc'
       else
         'd (rainc+rainsh+rainnc)-(rainc(t-1)+rainsh(t-1)+rainnc(t-1))'
       endif
     else
       'set clevs 2 4 6 9 12 15 18 21 24 27 30'
       'set ccols 16 17 18 19 20 21 22 23 24 25 26 27'
       vname='Kecepatan Angin 10 m (m/s)'
       'd mag(u10m,v10m)'
     endif
    endif
   endif
  endif

* ---------- legenda HORIZONTAL di bawah plot ----------
  'run cbar.gs 0.9 0 5.5 0.95'

* ---------- vektor angin 10 m (panjang auto, kerapatan dijarangkan) ----------
  'set gxout vector'
  'set arrlab off'
  'set arrscl 0.3 20'
  'set ccolor 1'
  'd skip(u10m,8,8);v10m'

* ---------- batas provinsi (shapefile DUKCAPIL, garis hitam) ----------
  'set shpopts -1'
  'set line 1 1 4'
  'draw shp 'shp

* ---------- judul: Nama Variabel [Metode] Waktu WIB ----------
  'set strsiz 0.13'
  'set string 30 c 5'
  'draw string 5.5 8.05 'vname' ['lab']  'twib

  'printim 'odir'/frame_'t'.png x1100 y850 white'
  'clear'
  t=t+1
endwhile
'quit'
