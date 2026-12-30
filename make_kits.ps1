# =====================================================================
#  make_kits.ps1  --  rakit dua kit portabel untuk dikirim ke teman:
#     kit_camx.tar.gz   (folder WRF-ALL apa adanya; CAMx + EDGAR bundel)
#     kit_chem.tar.gz   (toolchain WRF-Chem + EDGAR + tarball WRF + namelist)
#
#  Hasil (self-contained, sudah termasuk SEMUA tarball sumber):
#     camx.tgz          (extract -> folder WRF-ALL/ ; CAMx tarballs + EDGAR bundel)
#     chem-upgrade.tgz  (extract -> folder chem-upgrade/ ; +src WRF +EDGAR +namelist)
#
#  Jalankan (PowerShell) dari mana saja:
#     powershell -ExecutionPolicy Bypass -File C:\BuildWRF\make_kits.ps1
#  Opsi: -OutDir <folder keluaran>   (default C:\BuildWRF\dist)
#        -Only camx|chem             (rakit salah satu saja)
#
#  CATATAN DISK: camx.tgz ~5.6 GB (di-tar DI TEMPAT, tak butuh salinan sementara),
#  chem-upgrade.tgz ~3 GB (di-STAGE dulu, butuh ruang sementara ~3 GB). Kalau C:
#  mepet, set -OutDir ke drive lain.
# =====================================================================
param(
  [string]$OutDir = "C:\BuildWRF\dist",
  [ValidateSet("both","camx","chem")] [string]$Only = "both"
)
$ErrorActionPreference = "Stop"
$root = "C:\BuildWRF"
$tar  = "$env:SystemRoot\System32\tar.exe"
if (-not (Test-Path $tar)) { $tar = "tar" }   # fallback PATH

function Show-FreeGB($path) {
  $drive = (Get-Item $path).PSDrive.Name
  $free = [math]::Round((Get-PSDrive $drive).Free/1GB,1)
  Write-Host ">> ruang bebas $drive`: = $free GB"
  return $free
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
Write-Host "== OutDir: $OutDir =="
$free = Show-FreeGB $OutDir
if ($free -lt 15) { Write-Warning "Ruang <15 GB. Pertimbangkan -OutDir ke drive lain (mis. D:)." }

# ---------- KIT CAMx: tar folder WRF-ALL apa adanya (tanpa salin) ----------
if ($Only -in @("both","camx")) {
  $camxSrc = Join-Path $root "WRF-ALL"
  if (-not (Test-Path $camxSrc)) { throw "Tak ada $camxSrc" }
  $camxOut = Join-Path $OutDir "camx.tgz"
  Write-Host "`n== Rakit camx.tgz (folder WRF-ALL) -> $camxOut =="
  # -C root  WRF-ALL  -> di dalam arsip top-folder = WRF-ALL (teman: tar xzf -> ~/WRF-ALL)
  & $tar -czf $camxOut -C $root "WRF-ALL"
  if ($LASTEXITCODE -ne 0) { throw "tar camx.tgz gagal (exit $LASTEXITCODE)" }
  Write-Host (">> SELESAI camx.tgz: {0:N2} GB" -f ((Get-Item $camxOut).Length/1GB))
}

# ---------- KIT Chem: STAGE (gabung sumber) lalu tar ----------
if ($Only -in @("both","chem")) {
  $stageParent = Join-Path $OutDir "stage_chem"
  $stage       = Join-Path $stageParent "chem-upgrade"  # top-folder arsip = chem-upgrade
  if (Test-Path $stageParent) { Remove-Item $stageParent -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $stage | Out-Null
  Write-Host "`n== Stage kit_chem -> $stage =="

  # 1. skrip + template + converter + README + PDF (buang sampah)
  $chemSrc = Join-Path $root "WRF-Chem-upgrade"
  robocopy $chemSrc $stage /E /XD "__pycache__" /XF "*.log" "*.pyc" /NFL /NDL /NJH /NJS /NP | Out-Null

  # 2. tarball WRF (utk build WRF-Chem) -> kit_chem/src_tarballs/
  $st = Join-Path $stage "src_tarballs"; New-Item -ItemType Directory -Force -Path $st | Out-Null
  Copy-Item (Join-Path $root "WRF-ALL\src_tarballs\WRFV4.6.1.tar.gz") $st -Force

  # 3. EDGAR-2022 bundel -> kit_chem/data/edgar_2022/  (paling besar, ~2.84 GB)
  $sd = Join-Path $stage "data\edgar_2022"; New-Item -ItemType Directory -Force -Path $sd | Out-Null
  Write-Host ">> menyalin EDGAR-2022 (~2.84 GB) ..."
  robocopy (Join-Path $root "WRF-ALL\data\edgar_2022") $sd /E /NFL /NDL /NJH /NJS /NP | Out-Null

  # 4. namelist templates (Jakarta d02-centered dll) -> kit_chem/namelist_templates/
  robocopy (Join-Path $root "WRF-ALL\namelist_templates") (Join-Path $stage "namelist_templates") /E /NFL /NDL /NJH /NJS /NP | Out-Null

  $chemOut = Join-Path $OutDir "chem-upgrade.tgz"
  Write-Host ">> tar chem-upgrade.tgz -> $chemOut ..."
  & $tar -czf $chemOut -C $stageParent "chem-upgrade"
  if ($LASTEXITCODE -ne 0) { throw "tar chem-upgrade.tgz gagal (exit $LASTEXITCODE)" }
  Remove-Item $stageParent -Recurse -Force
  Write-Host (">> SELESAI chem-upgrade.tgz: {0:N2} GB" -f ((Get-Item $chemOut).Length/1GB))
}

Write-Host "`n== SEMUA SELESAI. Kirim berkas .tar.gz di $OutDir ke teman =="
Get-ChildItem $OutDir -Filter *.tar.gz | Format-Table Name, @{N="GB";E={[math]::Round($_.Length/1GB,2)}}
