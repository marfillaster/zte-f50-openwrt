# Root on B09: write back this unit's miscdata (serial) and ztepersist from the backup, then the
# patched trustos and the Magisk-patched boot image to the active slot.
# Usage: 04-root.ps1 [-Backup DIR]   (default: newest backup)
param([string]$Backup)
. "$PSScriptRoot\lib.ps1"

if (-not $Backup) { $l = Get-LatestBackup; if ($l) { $Backup = $l.FullName } }
if (-not $Backup -or -not (Test-Path (Join-Path $Backup 'SHA256SUMS'))) { Die "no backup with SHA256SUMS at '$Backup'" }
foreach ($p in 'miscdata.bin', 'ztepersist.bin') {
  $want = Get-SumFromFile $Backup $p
  if (-not $want) { Die "$p not listed in $Backup\SHA256SUMS" }
  Test-Sha (Join-Path $Backup $p) $want
}
$tos = Join-Path $Release 'bin\f50b09_t.bin'; $boot = Join-Path $Release 'bin\magiskf50b09.img'
Test-Sha $tos $TosPatchedSha
Test-Sha $boot $MagiskBootSha

if (Test-Adb) {
  $fw = Get-Prop 'ro.build.display.id'
  if ($fw -notlike '*B09') { Die "firmware is $fw; the root images are for B09 (run 03-flash-b09.ps1)" }
} else { Warn 'adb not connected; cannot confirm the device runs B09' }

"Writes: miscdata + ztepersist (from $Backup), trustos (f50b09_t.bin), boot (magiskf50b09.img)."
Confirm-Word 'ROOT' 'Root the F50?'
Invoke-Spd @('path', (Join-Path $Release 'bin'),
  'w', 'miscdata', (Join-Path $Backup 'miscdata.bin'),
  'w', 'ztepersist', (Join-Path $Backup 'ztepersist.bin'),
  'w', 'trustos', $tos,
  'w', 'boot', $boot,
  'reset')

Say 'Waiting for Android'
for ($i = 0; $i -lt 60; $i++) { if (Test-Adb) { break }; Start-Sleep 5 }
if (-not (Wait-Boot 300)) { Die 'Android did not finish booting' }
"firmware: $(Get-Prop 'ro.build.display.id')  slot: $(Get-Prop 'ro.boot.slot_suffix')  serial: $(Get-Prop 'ro.serialno')"
$su = (& adb shell ls /debug_ramdisk/su 2>$null | Out-String)
if ($su -match 'su') { Say 'Magisk su present. Next: 05-magisk.ps1' } else { Die 'no /debug_ramdisk/su: the Magisk boot image did not take' }
