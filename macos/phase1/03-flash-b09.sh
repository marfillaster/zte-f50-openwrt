#!/bin/zsh
# Downgrade to stock B09: write the ROM to the active slot and erase userdata
# (the same spd_dump command as the toolkit's flash-rom_direct.bat). Erases Android's data.
# Usage: 03-flash-b09.sh [--force]   (--force flashes even when already on B09)
set -euo pipefail
SCRIPT_NAME=flash-b09
source "${0:A:h}/lib.sh"

[[ -d $RELEASE/zte-f50-b09 ]] || die "B09 ROM not extracted (run 00-setup.sh)"
B=$(latest_backup)
[[ -n $B && -f $B/SHA256SUMS ]] || die "no backup in $BACKUP_ROOT (run 02-backup.sh first)"
say "Latest backup: $B"

if adb_ok; then
  fw=$(prop ro.build.display.id)
  say "Current firmware: $fw"
  [[ $fw == *B09 && ${1:-} != --force ]] && { say "Already on B09; nothing to do."; status done "already B09"; exit 0; }
fi

print "This writes $(ls "$RELEASE"/zte-f50-b09/*.bin | wc -l | tr -d ' ') B09 images (splloader, boot chain, boot, super,"
print "modem, and another unit's miscdata/ztepersist; 04-root.sh restores this unit's) and erases userdata."
confirm FLASH "Flash B09 and erase Android data?"

mkdir -p "$RELEASE/temp"
status working "flashing B09"
run_spd "$RELEASE" path temp write_parts zte-f50-b09/ e userdata reset

say "Flash done. Android runs a data wipe in recovery, then boots B09 (about 1-2 minutes)."
for i in {1..36}; do
  out=$(web_firmware 2>/dev/null || true)
  [[ $out == *B09* ]] && break
  sleep 5
done
print "web UI: ${out:-no answer yet}"
say "Next: log in at http://192.168.0.1/ (label password), enable USB debugging at"
say "http://192.168.0.1/index.html#usb_port, then run 04-root.sh."
status done "B09 flashed; enable USB debugging"
