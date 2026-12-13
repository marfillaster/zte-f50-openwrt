#!/bin/zsh
# Root on B09: write back this unit's miscdata (serial) and ztepersist from the backup, then the
# patched trustos and the Magisk-patched boot image to the active slot.
# Usage: 04-root.sh [backup_dir]   (default: newest backup)
set -euo pipefail
SCRIPT_NAME=root
source "${0:A:h}/lib.sh"

B=${1:-$(latest_backup)}
[[ -f $B/SHA256SUMS ]] || die "no backup with SHA256SUMS at '$B'"
for p in miscdata ztepersist; do
  want=$(grep " $p.bin\$" "$B/SHA256SUMS" | cut -d' ' -f1)
  [[ -n $want ]] || die "$p.bin not listed in $B/SHA256SUMS"
  check_sha "$B/$p.bin" "$want"
done
check_sha "$RELEASE/bin/f50b09_t.bin" "$TOS_PATCHED_SHA"
check_sha "$RELEASE/bin/magiskf50b09.img" "$MAGISK_BOOT_SHA"

if adb_ok; then
  fw=$(prop ro.build.display.id)
  [[ $fw == *B09 ]] || die "firmware is $fw; the root images are for B09 (run 03-flash-b09.sh)"
else
  warn "adb not connected; cannot confirm the device runs B09"
fi

print "Writes: miscdata + ztepersist (from $B), trustos (f50b09_t.bin), boot (magiskf50b09.img)."
confirm ROOT "Root the F50?"
run_spd "$RELEASE/bin" path . \
  w miscdata "$B/miscdata.bin" \
  w ztepersist "$B/ztepersist.bin" \
  w trustos f50b09_t.bin \
  w boot magiskf50b09.img \
  reset

say "Waiting for Android"
for i in {1..60}; do adb_ok && break; sleep 5; done
wait_boot 300 || die "Android did not finish booting"
print "firmware: $(prop ro.build.display.id)  slot: $(prop ro.boot.slot_suffix)  serial: $(prop ro.serialno)"
adb shell ls /debug_ramdisk/su >/dev/null 2>&1 && say "Magisk su present. Next: 05-magisk.sh" \
  || die "no /debug_ramdisk/su: the Magisk boot image did not take"
status done "rooted; run 05-magisk.sh"
