# Read-only: identify the F50 over adb (USB debugging on) and say which steps apply.
. "$PSScriptRoot\lib.ps1"

if (-not (Test-Adb)) { Die 'no adb device. Enable USB debugging at http://192.168.0.1/index.html#usb_port' }
$model = Get-Prop 'ro.product.model'; $device = Get-Prop 'ro.product.device'; $fw = Get-Prop 'ro.build.display.id'
"model:    $model"
"device:   $device"
"firmware: $fw"
"slot:     $(Get-Prop 'ro.boot.slot_suffix')"
"locked:   $(Get-Prop 'ro.boot.flash.locked')  verifiedboot: $(Get-Prop 'ro.boot.verifiedbootstate')"
if ($model -ne 'F50' -or $device -ne 'MU300') { Die 'not an F50/MU300; this procedure does not apply' }

$id = (& adb shell su -c id 2>$null | Out-String)
if ($id -match 'uid=0') { Say 'adb has root. Phase 1 is complete; run 06-verify-trustos.ps1.' }
elseif ($fw -like '*B09') { Say 'On B09: skip 03-flash-b09.ps1. Next: 02-backup.ps1 (if not done), then 04-root.ps1.' }
else { Say 'Not on B09: run 02-backup.ps1, then 03-flash-b09.ps1.' }
