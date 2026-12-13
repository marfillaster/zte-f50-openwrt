# Downgrade to stock B09: write the ROM to the active slot and erase userdata
# (the same spd_dump command as the toolkit's flash-rom_direct.bat). Erases Android's data.
# Usage: 03-flash-b09.ps1 [-Force]   (-Force flashes even when already on B09)
param([switch]$Force)
. "$PSScriptRoot\lib.ps1"

$rom = Join-Path $Release 'zte-f50-b09'
if (-not (Test-Path $rom)) { Die 'B09 ROM not extracted (run 00-setup.ps1)' }
$b = Get-LatestBackup
if (-not $b -or -not (Test-Path (Join-Path $b.FullName 'SHA256SUMS'))) { Die "no backup in $BackupRoot (run 02-backup.ps1 first)" }
Say "Latest backup: $($b.FullName)"

if (Test-Adb) {
  $fw = Get-Prop 'ro.build.display.id'
  Say "Current firmware: $fw"
  if ($fw -like '*B09' -and -not $Force) { Say 'Already on B09; nothing to do.'; exit 0 }
}

"This writes $((Get-ChildItem $rom -Filter *.bin).Count) B09 images (splloader, boot chain, boot, super, modem, and"
"another unit's miscdata/ztepersist; 04-root.ps1 restores this unit's) and erases userdata."
Confirm-Word 'FLASH' 'Flash B09 and erase Android data?'
$temp = Join-Path $Release 'temp'; New-Item -ItemType Directory -Force $temp | Out-Null
Invoke-Spd @('path', $temp, 'write_parts', ($rom + '\'), 'e', 'userdata', 'reset')

Say 'Flash done. Android runs a data wipe in recovery, then boots B09 (about 1-2 minutes).'
$out = $null
for ($i = 0; $i -lt 36; $i++) { $out = Get-WebFirmware; if ($out -match 'B09') { break }; Start-Sleep 5 }
"web UI: $out"
Say 'Next: log in at http://192.168.0.1/ (label password), enable USB debugging at'
Say 'http://192.168.0.1/index.html#usb_port, then run 04-root.ps1.'
