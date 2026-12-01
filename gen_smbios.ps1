# Generate a unique MacBookPro16,2 serial / MLB / UUID with OpenCore's official macserial
# and write them into the EFI config.plist. Run once, before make_usb.ps1:
#     powershell -ExecutionPolicy Bypass -File C:\Users\pikachu\Hackintosh\gen_smbios.ps1
$ErrorActionPreference = 'Stop'
$H = 'C:\Users\pikachu\Hackintosh'
$macserial = Join-Path $H 'work\OpenCore-1.0.8-RELEASE\Utilities\macserial\macserial.exe'
$config = Join-Path $H 'USB\P1_OPENCORE\EFI\OC\config.plist'
if (-not (Test-Path $macserial)) { throw "macserial.exe not found: $macserial" }

$line = & $macserial -m MacBookPro16,2 -g -n 1 | Where-Object { $_ -match '\|' } | Select-Object -First 1
if (-not $line) { throw 'macserial produced no output' }
$serial, $mlb = ($line -split '\|') | ForEach-Object { $_.Trim() }
$uuid = [guid]::NewGuid().ToString().ToUpper()
Write-Host "Serial: $serial"; Write-Host "MLB:    $mlb"; Write-Host "UUID:   $uuid"

$py = @"
import plistlib, sys
p = sys.argv[1]
c = plistlib.load(open(p, 'rb'))
g = c['PlatformInfo']['Generic']
g['SystemSerialNumber'], g['MLB'], g['SystemUUID'] = sys.argv[2], sys.argv[3], sys.argv[4]
plistlib.dump(c, open(p, 'wb'), sort_keys=True)
print('config.plist updated')
"@
python -I -c $py $config $serial $mlb $uuid
Write-Host ''
Write-Host 'Optional: check https://checkcoverage.apple.com - the serial should be "not valid" (= unused).'
Set-Content -Path (Join-Path $H 'smbios.txt') -Value "Serial: $serial`r`nMLB: $mlb`r`nUUID: $uuid" -Encoding utf8
