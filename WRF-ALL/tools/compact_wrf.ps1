# compact_wrf.ps1 -- susutkan (vacuum-pack) ext4.vhdx Debian-WRF
# WAJIB dijalankan dengan hak Administrator (diskpart butuh elevasi).
# Pakai manual:  klik-kanan > Run with PowerShell (as admin)
#            atau di PowerShell admin:  powershell -ExecutionPolicy Bypass -File C:\WRFDA\compact_wrf.ps1
# Otomatis mingguan: lihat perintah schtasks di modul/catatan.

$vhd = "D:\WSL\Debian\ext4.vhdx"

Write-Host "[1/3] fstrim di Debian-WRF (lepas blok bebas)..."
wsl -d Debian-WRF -u root fstrim -v /

Write-Host "[2/3] wsl --shutdown (matikan WSL supaya vhdx terlepas)..."
wsl --shutdown
Start-Sleep -Seconds 8

if (-not (Test-Path $vhd)) { Write-Host "VHDX tidak ditemukan: $vhd"; exit 1 }
"Sebelum : {0:N1} GB" -f ((Get-Item $vhd).Length/1GB)

Write-Host "[3/3] compact via diskpart (vacuum-pack)..."
@"
select vdisk file="$vhd"
attach vdisk readonly
compact vdisk
detach vdisk
exit
"@ | diskpart | Out-Null

"Sesudah : {0:N1} GB" -f ((Get-Item $vhd).Length/1GB)
Write-Host "Selesai."
