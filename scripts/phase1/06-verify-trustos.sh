#!/bin/zsh
# Check that trustos_a/_b hold the patched image (first 5,178,856 bytes of f50b09_t.bin),
# optionally across reboots. Needs adb root.
# Usage: 06-verify-trustos.sh [--reboots N]
set -euo pipefail
SCRIPT_NAME=verify-trustos
source "${0:A:h}/lib.sh"

check() {
  local s h bad=0
  for s in a b; do
    h=$(adb shell su -c "head -c $TOS_PATCHED_LEN /dev/block/by-name/trustos_$s | sha256sum" | cut -d' ' -f1)
    if [[ $h == "$TOS_PATCHED_SHA" ]]; then print "  trustos_$s: patched"
    else print "  trustos_$s: NOT patched ($h)"; bad=1; fi
  done
  return $bad
}

adb_ok || die "no adb device"
adb shell su -c id 2>/dev/null | grep -q 'uid=0' || die "adb has no root (run 05-magisk.sh)"

n=0; [[ ${1:-} == --reboots ]] && n=${2:-2}
say "now (slot $(prop ro.boot.slot_suffix))"
check || warn "active slot trustos is not the patched image"
for (( i = 1; i <= n; i++ )); do
  status working "reboot $i of $n"
  adb reboot; sleep 25
  for j in {1..60}; do adb_ok && break; sleep 5; done
  wait_boot 300 || die "Android did not come back after reboot $i"
  sleep 15
  say "after reboot $i (slot $(prop ro.boot.slot_suffix))"
  check || warn "trustos changed after reboot $i"
done
status done "trustos checked"
