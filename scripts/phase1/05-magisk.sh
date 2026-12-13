#!/bin/zsh
# Install the Magisk app, then guide the two on-device steps that give adb root.
# Usage: 05-magisk.sh           install the app and open it (scrcpy window)
#        05-magisk.sh --verify  check that adb shell gets root
set -euo pipefail
SCRIPT_NAME=magisk
source "${0:A:h}/lib.sh"

adb_ok || die "no adb device"

if [[ ${1:-} == --verify ]]; then
  if adb shell su -c id 2>&1 | tee /dev/stderr | grep -q 'uid=0'; then
    say "adb has root. Next: 06-verify-trustos.sh --reboots 2"
    status done "adb root ok"; exit 0
  fi
  die "no root for adb shell (see docs/PHASE_1_ROOT.md, Magisk)"
fi

APK=$MAGISK_DIR/Magisk-v$MAGISK_VERSION.apk
[[ -f $APK ]] || die "missing $APK (run 00-setup.sh)"
adb install -r "$APK"
adb shell cmd locale set-app-locales com.topjohnwu.magisk --user 0 --locales en-US   # app in English
adb shell svc power stayon usb                                                     # screen on while on USB
adb shell input keyevent KEYCODE_WAKEUP
adb shell monkey -p com.topjohnwu.magisk -c android.intent.category.LAUNCHER 1 >/dev/null
command -v scrcpy >/dev/null && (scrcpy --no-audio --window-title F50 >/dev/null 2>&1 &)

print -r -- "
In the scrcpy window (or with ./ui.sh):
  1. 'Requires additional setup' -> OK -> 'Direct install (Recommended)'.
     It repatches boot_a with Magisk $MAGISK_VERSION. Wait for 'All done!', then tap the reboot icon (top right).
  2. After the reboot, open Magisk -> Superuser tab -> + -> tick 'Shell (com.android.shell)'.
  3. Run: $0 --verify
"
status blocked "Direct install, reboot, then grant Shell in Magisk" question
