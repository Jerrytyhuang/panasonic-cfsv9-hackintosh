# Create the offline macOS 15 OpenCore installer USB (Panasonic CF-SV9).
# Run in an *Administrator* PowerShell:
#     powershell -ExecutionPolicy Bypass -File C:\Users\pikachu\Hackintosh\make_usb.ps1
#
# Layout (GPT):
#   Partition 1  FAT32  2 GB   "OPENCORE"  -> EFI\ (OpenCore) + com.apple.recovery.boot\ (macOS 15 Recovery)
#   Partition 2  exFAT  rest   "MACOS15"   -> InstallAssistant pkg (full offline installer), offline-install.sh,
#                                             HeliPort, CircleScroll, docs, EFI backup
# Needs a USB drive of at least 32 GB. EVERYTHING ON THE SELECTED USB DRIVE IS ERASED.

#
# Non-interactive:  make_usb.ps1 -DiskNumber 1 -ExpectSerial <USB serial> -Yes [-Log path]
param([int]$DiskNumber = -1, [string]$ExpectSerial = '', [switch]$Yes, [string]$Log = '')
$ErrorActionPreference = 'Stop'
if ($Log) { Start-Transcript -Path $Log -Force | Out-Null }
$H = 'C:\Users\pikachu\Hackintosh'
$P1 = Join-Path $H 'USB\P1_OPENCORE'
$P2 = Join-Path $H 'USB\P2_MACOS15'
$Recovery = Join-Path $H 'work\recovery'
$Pkg = Get-ChildItem (Join-Path $H 'macos') -Filter 'InstallAssistant-*.pkg' | Select-Object -First 1

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { throw 'Run this script in an Administrator PowerShell.' }
foreach ($p in @($P1, $P2, (Join-Path $Recovery 'BaseSystem.dmg'), (Join-Path $Recovery 'BaseSystem.chunklist'))) {
    if (-not (Test-Path $p)) { throw "Missing: $p" }
}
if (-not $Pkg) { throw 'InstallAssistant-*.pkg not found in macos\' }

$cfg = Get-Content (Join-Path $P1 'EFI\OC\config.plist') -Raw
if ($cfg -match 'W00000000001') {
    Write-Warning 'config.plist still has the placeholder serial. Run gen_smbios.ps1 first (recommended) or continue anyway.'
    if ($Yes -or (Read-Host 'Continue anyway? (y/N)') -ne 'y') { if (-not $Yes) { exit 1 } }
}

# ---- choose USB disk (only USB-bus, non-system, non-boot disks are offered)
$disks = Get-Disk | Where-Object { $_.BusType -eq 'USB' -and -not $_.IsSystem -and -not $_.IsBoot }
if (-not $disks) { throw 'No USB disk found. Plug in the USB drive (32 GB or larger) and rerun.' }
$disks | Format-Table Number, FriendlyName, SerialNumber, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}, PartitionStyle -AutoSize
$num = if ($DiskNumber -ge 0) { $DiskNumber } else { Read-Host 'Disk Number of the USB drive to ERASE' }
$disk = $disks | Where-Object { $_.Number -eq [int]$num }
if (-not $disk) { throw "Disk $num is not one of the listed USB disks." }
if ($ExpectSerial -and $disk.SerialNumber.Trim() -ne $ExpectSerial) { throw "Disk $num serial '$($disk.SerialNumber)' != expected '$ExpectSerial' - refusing." }
$need = $Pkg.Length + 3GB
if ($disk.Size -lt $need) { throw ("USB too small: {0:N1} GB, need at least {1:N1} GB" -f ($disk.Size/1GB), ($need/1GB)) }
Write-Host ("`nSelected: Disk {0}  {1}  {2:N1} GB" -f $disk.Number, $disk.FriendlyName, ($disk.Size/1GB)) -ForegroundColor Yellow
if (-not $Yes) { if ((Read-Host 'Type ERASE to wipe this disk') -ne 'ERASE') { Write-Host 'Aborted.'; exit 1 } }

# ---- partition
Write-Host 'Partitioning...'
if ($disk.PartitionStyle -ne 'RAW') { Clear-Disk -Number $disk.Number -RemoveData -RemoveOEM -Confirm:$false }
Initialize-Disk -Number $disk.Number -PartitionStyle GPT -ErrorAction SilentlyContinue
Get-Partition -DiskNumber $disk.Number -ErrorAction SilentlyContinue | Where-Object Type -eq 'Reserved' | Remove-Partition -Confirm:$false -ErrorAction SilentlyContinue
$p1 = New-Partition -DiskNumber $disk.Number -Size 2GB -AssignDriveLetter
Format-Volume -Partition $p1 -FileSystem FAT32 -NewFileSystemLabel 'OPENCORE' -Confirm:$false | Out-Null
$p2 = New-Partition -DiskNumber $disk.Number -UseMaximumSize -AssignDriveLetter
Format-Volume -Partition $p2 -FileSystem exFAT -NewFileSystemLabel 'MACOS15' -Confirm:$false | Out-Null
$d1 = (Get-Partition -DiskNumber $disk.Number -PartitionNumber $p1.PartitionNumber).DriveLetter + ':'
$d2 = (Get-Partition -DiskNumber $disk.Number -PartitionNumber $p2.PartitionNumber).DriveLetter + ':'
Write-Host "OPENCORE = $d1   MACOS15 = $d2"

# ---- copy partition 1
Write-Host 'Copying OpenCore EFI + Recovery...'
# Copy-Item (not robocopy): in the elevated run robocopy silently copied nothing to the fresh volumes
Copy-Item -Path (Join-Path $P1 'EFI') -Destination "$d1\" -Recurse -Force
New-Item -ItemType Directory -Force "$d1\com.apple.recovery.boot" | Out-Null
Copy-Item (Join-Path $Recovery 'BaseSystem.dmg'), (Join-Path $Recovery 'BaseSystem.chunklist') "$d1\com.apple.recovery.boot\"
Set-Content -Path "$d1\com.apple.recovery.boot\.contentDetails" -Value 'macOS Sequoia Recovery' -NoNewline -Encoding ascii

# ---- copy partition 2
Write-Host 'Copying offline installer package (15.7 GB, this takes a while)...'
Copy-Item -Path (Join-Path $P2 '*') -Destination "$d2\" -Recurse -Force
New-Item -ItemType Directory -Force "$d2\EFI-backup" | Out-Null
Copy-Item -Path (Join-Path $P1 'EFI') -Destination "$d2\EFI-backup\" -Recurse -Force
Copy-Item $Pkg.FullName "$d2\" -Verbose

# ---- verify
Write-Host 'Verifying package copy (SHA-256)...'
$h1 = (Get-FileHash $Pkg.FullName -Algorithm SHA256).Hash
$h2 = (Get-FileHash (Join-Path $d2 $Pkg.Name) -Algorithm SHA256).Hash
if ($h1 -ne $h2) { throw 'Package hash mismatch - USB copy is corrupt. Try another USB drive.' }
foreach ($f in 'EFI\BOOT\BOOTx64.efi','EFI\OC\OpenCore.efi','EFI\OC\config.plist','com.apple.recovery.boot\BaseSystem.dmg') {
    if (-not (Test-Path "$d1\$f")) { throw "Missing on USB: $f" }
}
# full per-file SHA-256 comparison of everything on the USB
python -I (Join-Path $H 'tools\verify_usb.py') $d1 $d2
if ($LASTEXITCODE -ne 0) { throw 'USB verification failed (see above).' }
Write-Host "`nDONE. USB is ready. Eject it safely, then boot the CF-SV9 from it (F2 at the Panasonic logo = BIOS setup; choose the USB under Exit > Boot Override)." -ForegroundColor Green
if ($Log) { Stop-Transcript | Out-Null }
