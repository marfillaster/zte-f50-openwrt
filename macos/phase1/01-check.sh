#!/bin/zsh
# Read-only: identify the F50 over adb (USB debugging on) and say which steps apply.
set -euo pipefail
SCRIPT_NAME=check
source "${0:A:h}/lib.sh"

adb_ok || die "no adb device. Enable USB debugging at http://192.168.0.1/index.html#usb_port"
model=$(prop ro.product.model); device=$(prop ro.product.device); fw=$(prop ro.build.display.id)
print "model:    $model"
print "device:   $device"
print "firmware: $fw"
print "slot:     $(prop ro.boot.slot_suffix)"
print "locked:   $(prop ro.boot.flash.locked)  verifiedboot: $(prop ro.boot.verifiedbootstate)"
[[ $model == F50 && $device == MU300 ]] || die "not an F50/MU300; this procedure does not apply"

if adb shell su -c id 2>/dev/null | grep -q 'uid=0'; then
  say "adb has root. Phase 1 is complete; run 06-verify-trustos.sh."
elif [[ $fw == *B09 ]]; then
  say "On B09: skip 03-flash-b09.sh. Next: 02-backup.sh (if not done), then 04-root.sh."
else
  say "Not on B09: run 02-backup.sh, then 03-flash-b09.sh."
fi
status done "$fw"
