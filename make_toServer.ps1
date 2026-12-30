# =====================================================================
#  make_toServer.ps1  --  rakit folder C:\BuildWRF\toServer\ berisi:
#     toServer\camx\            (kit CAMx offline, duplikat)
#     toServer\chem-upgrade\    (kit WRF-Chem offline, duplikat)
#     toServer\camx.tgz         (= tar dari camx\)
#     toServer\chem-upgrade.tgz (= tar dari chem-upgrade\)
#
#  TIDAK menyentuh WRF-ALL / WRF-Chem-upgrade (hanya menyalin KELUAR).
#  Semua perlengkapan yg BISA di-offline-kan dibundel:
#     CAMx  : installer + 6 camx_tarballs + EDGAR-2022 + namelist (NO WRF src/geog)
#     Chem  : skrip + EDGAR-2022 + src WRF + repo tool NCAR (diunduh) + namelist
#  Yg TETAP online (tak bisa/tak praktis dibundel): apt; OMI(kecil,auto); MEGAN(~3GB).
#
#  Jalankan: powershell -ExecutionPolicy Bypass -File C:\BuildWRF\make_toServer.ps1
#  Opsi: -Only camx|chem   -SkipTar   (rakit folder saja, tar belakangan)
# =====================================================================
param(
  [ValidateSet("both","camx","chem")] [string]$Only = "both",
  [switch]$SkipTar
)
$ErrorActionPreference = "Stop"
$root   = "C:\BuildWRF"
$wrfall = Join-Path $root "WRF-ALL"
$chemd  = Join-Path $root "WRF-Chem-upgrade"
$nlsrc  = Join-Path $wrfall "namelist_templates\d01_9km_d02_3km"   # namelist.wps + .input Jakarta
$out    = Join-Path $root "toServer"
$tar    = "$env:SystemRoot\System32\tar.exe"; if (-not (Test-Path $tar)) { $tar = "tar" }

function RC($src,$dst) {   # robocopy mirror, abaikan exit 1-7 (sukses)
  robocopy $src $dst /E /NFL /NDL /NJH /NJS /NP | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy gagal ($src -> $dst) exit $LASTEXITCODE" }
  $global:LASTEXITCODE = 0
}
function CopyIf($f,$dstdir){ if (Test-Path $f) { Copy-Item $f $dstdir -Force } else { Write-Warning "lewati (tak ada): $f" } }

New-Item -ItemType Directory -Force $out | Out-Null
$free=[math]::Round((Get-PSDrive C).Free/1GB,1); Write-Host "== toServer: $out  (C: free $free GB) =="

# modul (PDF + sumber) di root toServer, bila ada
foreach ($m in @("Modul_CAMx_Chem.pdf","Modul_CAMx_Chem.tex")) {
  $mp = Join-Path $root $m; if (Test-Path $mp) { Copy-Item $mp $out -Force; Write-Host ">> modul: $m" }
}

# =================== CAMx ===================
if ($Only -in @("both","camx")) {
  $cx = Join-Path $out "camx"
  if (Test-Path $cx) { Remove-Item $cx -Recurse -Force }
  New-Item -ItemType Directory -Force $cx | Out-Null
  Write-Host "`n-- rakit toServer\camx --"
  # berkas tunggal
  foreach ($f in @("BuildWRF4.6.1Gacor.bash","build_camx_all.sh",
                   "README_TEMAN_CAMX.md","README.md")) { CopyIf (Join-Path $wrfall $f) $cx }
  # folder (installer -camx pakai camx_tarballs + namelist_templates; run pakai EDGAR)
  RC (Join-Path $wrfall "camx_tarballs")      (Join-Path $cx "camx_tarballs")
  RC (Join-Path $wrfall "data\edgar_2022")    (Join-Path $cx "data\edgar_2022")
  RC (Join-Path $wrfall "namelist_templates") (Join-Path $cx "namelist_templates")
  RC (Join-Path $wrfall "camx_run")           (Join-Path $cx "camx_run")
  if (Test-Path (Join-Path $wrfall "docs"))  { RC (Join-Path $wrfall "docs")  (Join-Path $cx "docs") }
  if (Test-Path (Join-Path $wrfall "tools")) { RC (Join-Path $wrfall "tools") (Join-Path $cx "tools") }
  # namelist Jakarta siap-pakai (CAMx: .wps + .input)
  $nj = Join-Path $cx "namelist_jakarta"; New-Item -ItemType Directory -Force $nj | Out-Null
  CopyIf (Join-Path $nlsrc "namelist.wps")   $nj
  CopyIf (Join-Path $nlsrc "namelist.input") $nj
  Write-Host ">> camx siap: $cx"
}

# =================== Chem ===================
if ($Only -in @("both","chem")) {
  $ch = Join-Path $out "chem-upgrade"
  if (Test-Path $ch) { Remove-Item $ch -Recurse -Force }
  New-Item -ItemType Directory -Force $ch | Out-Null
  Write-Host "`n-- rakit toServer\chem-upgrade --"
  # semua skrip dev (buang sampah)
  robocopy $chemd $ch /E /XD "__pycache__" /XF "*.log" "*.pyc" /NFL /NDL /NJH /NJS /NP | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy chem gagal" }; $LASTEXITCODE = 0
  # src tarball WRF (utk build WRF-Chem)
  $st = Join-Path $ch "src_tarballs"; New-Item -ItemType Directory -Force $st | Out-Null
  CopyIf (Join-Path $wrfall "src_tarballs\WRFV4.6.1.tar.gz") $st
  # repo tool NCAR (offline) -> wrfchem_tools.tar.gz  (build_anthro_emis.sh prefer ini)
  $toolsUrl = "https://github.com/NCAR/WRF-Chem-Preprocessing-Tools/archive/refs/heads/main.tar.gz"
  $toolsDst = Join-Path $st "wrfchem_tools.tar.gz"
  try {
    Write-Host ">> unduh repo tool NCAR (offline bundle) ..."
    Invoke-WebRequest -Uri $toolsUrl -OutFile $toolsDst -UseBasicParsing
    Write-Host (">> repo tool: {0:N1} MB" -f ((Get-Item $toolsDst).Length/1MB))
  } catch {
    Write-Warning "gagal unduh repo tool ($($_.Exception.Message)). Teman akan unduh saat run (perlu internet)."
  }
  # EDGAR-2022 bundel
  Write-Host ">> salin EDGAR-2022 (~2.84 GB) ..."
  RC (Join-Path $wrfall "data\edgar_2022")    (Join-Path $ch "data\edgar_2022")
  RC (Join-Path $wrfall "namelist_templates") (Join-Path $ch "namelist_templates")
  # namelist Jakarta siap-pakai (Chem: .wps + .input + _chem.input)
  $nj = Join-Path $ch "namelist_jakarta"; New-Item -ItemType Directory -Force $nj | Out-Null
  CopyIf (Join-Path $nlsrc "namelist.wps")        $nj
  CopyIf (Join-Path $nlsrc "namelist.input")      $nj
  CopyIf (Join-Path $chemd "namelist_chem.input") $nj
  Write-Host ">> chem-upgrade siap: $ch"
}

# =================== TAR ===================
if (-not $SkipTar) {
  if ($Only -in @("both","camx")) {
    Write-Host "`n>> tar camx.tgz ..."
    & $tar -czf (Join-Path $out "camx.tgz") -C $out "camx"
    if ($LASTEXITCODE -ne 0) { throw "tar camx gagal" }
  }
  if ($Only -in @("both","chem")) {
    Write-Host ">> tar chem-upgrade.tgz ..."
    & $tar -czf (Join-Path $out "chem-upgrade.tgz") -C $out "chem-upgrade"
    if ($LASTEXITCODE -ne 0) { throw "tar chem gagal" }
  }
}

Write-Host "`n== SELESAI. Isi $out : =="
Get-ChildItem $out | ForEach-Object {
  if ($_.PSIsContainer) { "{0,-22} <folder>" -f $_.Name }
  else { "{0,-22} {1:N2} GB" -f $_.Name, ($_.Length/1GB) }
}
Write-Host "`nKirim camx.tgz + chem-upgrade.tgz ke teman."
