# Check that trustos_a/_b hold the patched image (first 5,178,856 bytes of f50b09_t.bin),
# optionally across reboots. Needs adb root.
# Usage: 06-verify-trustos.ps1 [-Reboots N]
param([int]$Reboots = 0)
. "$PSScriptRoot\lib.ps1"

function Check {
  $bad = $false
  foreach ($s in 'a', 'b') {
    $h = ((& adb shell su -c "head -c $TosPatchedLen /dev/block/by-name/trustos_$s | sha256sum" | Out-String).Trim() -split '\s+')[0]
    if ($h -eq $TosPatchedSha) { "  trustos_${s}: patched" } else { "  trustos_${s}: NOT patched ($h)"; $bad = $true }
  }
  -not $bad
}

if (-not (Test-Adb)) { Die 'no adb device' }
if ((& adb shell su -c id 2>$null | Out-String) -notmatch 'uid=0') { Die 'adb has no root (run 05-magisk.ps1)' }

Say "now (slot $(Get-Prop 'ro.boot.slot_suffix'))"
if (-not (Check)) { Warn 'active slot trustos is not the patched image' }
for ($i = 1; $i -le $Reboots; $i++) {
  & adb reboot; Start-Sleep 25
  for ($j = 0; $j -lt 60; $j++) { if (Test-Adb) { break }; Start-Sleep 5 }
  if (-not (Wait-Boot 300)) { Die "Android did not come back after reboot $i" }
  Start-Sleep 15
  Say "after reboot $i (slot $(Get-Prop 'ro.boot.slot_suffix'))"
  if (-not (Check)) { Warn "trustos changed after reboot $i" }
}
