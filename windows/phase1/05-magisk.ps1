# Install the Magisk app, then guide the two on-device steps that give adb root.
# Usage: 05-magisk.ps1           install the app and open it (scrcpy window)
#        05-magisk.ps1 -Verify   check that adb shell gets root
param([switch]$Verify)
. "$PSScriptRoot\lib.ps1"

if (-not (Test-Adb)) { Die 'no adb device' }

if ($Verify) {
  $id = (& adb shell su -c id 2>&1 | Out-String); $id.Trim()
  if ($id -match 'uid=0') { Say 'adb has root. Next: 06-verify-trustos.ps1 -Reboots 2'; exit 0 }
  Die 'no root for adb shell (see docs/phase1-root.md, Magisk)'
}

$apk = Join-Path $MagiskDir "Magisk-v$MagiskVer.apk"
if (-not (Test-Path $apk)) { Die "missing $apk (run 00-setup.ps1)" }
& adb install -r $apk
& adb shell cmd locale set-app-locales com.topjohnwu.magisk --user 0 --locales en-US   # app in English
& adb shell svc power stayon usb                                                     # screen on while on USB
& adb shell input keyevent KEYCODE_WAKEUP
& adb shell monkey -p com.topjohnwu.magisk -c android.intent.category.LAUNCHER 1 | Out-Null
if (Get-Command scrcpy -ErrorAction SilentlyContinue) { Start-Process scrcpy -ArgumentList '--no-audio', '--window-title', 'F50' }

@"

In the scrcpy window:
  1. 'Requires additional setup' -> OK -> 'Direct install (Recommended)'.
     It repatches boot_a with Magisk $MagiskVer. Wait for 'All done!', then tap the reboot icon (top right).
  2. After the reboot, open Magisk -> Superuser tab -> + -> tick 'Shell (com.android.shell)'.
  3. Run: $PSCommandPath -Verify
"@
