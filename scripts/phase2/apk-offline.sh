#!/bin/zsh
# Install an OpenWrt package on the F50 when the device has no working mobile data: the Mac downloads the
# feed's signed index and the package, pushes both over adb, and apk verifies the package against the index.
# Dependencies that are not installed yet are not fetched; name them too.
# Usage: apk-offline.sh PACKAGE... [--feed packages|base|luci|routing|telephony]
set -euo pipefail
source "${0:A:h}/lib.sh"

feed=packages; pkgs=()
while (( $# )); do
  case $1 in
    --feed) feed=$2; shift 2 ;;
    *) pkgs+=$1; shift ;;
  esac
done
(( ${#pkgs} )) || die "usage: ${0:t} PACKAGE... [--feed NAME]"
need_openwrt

U=https://downloads.openwrt.org/releases/$OWRT_RELEASE/packages/$OWRT_ARCH/$feed
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
say "index: $U/packages.adb"
curl -fsS -o "$W/packages.adb" "$U/packages.adb"
listing=$(curl -fsS "$U/")
for p in $pkgs; do
  f=$(print -r -- "$listing" | grep -oE "\"${p}-[0-9][^\"/]*\.apk\"" | tr -d '"' | sort -u | head -1)
  [[ -n $f ]] || die "$p not found in the $feed feed"
  say "package: $f"
  curl -fsS -o "$W/$f" "$U/$f"
done
devsh 'rm -rf /tmp/apk-offline && mkdir -p /tmp/apk-offline'
adb push "$W"/* /tmp/apk-offline/ >/dev/null
devsh "apk add --repositories-file /dev/null --repository /tmp/apk-offline/packages.adb ${pkgs[*]}"
devsh 'rm -rf /tmp/apk-offline'
say "installed: ${pkgs[*]}"
