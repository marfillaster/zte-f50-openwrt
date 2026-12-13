# Shared helpers for the Phase 2 scripts. Sourced, not run.
# They talk to OpenWrt on the F50 through adb (mu300-linux gives the installing Mac's adb key a root shell).

say()  { print -P "%B==>%b $*"; }
warn() { print -P "%F{yellow}warning:%f $*" >&2; }
die()  { print -P "%F{red}error:%f $*" >&2; exit 1; }

# Run a shell command on the device as root over adb; fails when the remote command fails (or adb does).
devsh() {
  adb shell "( $1 ); echo __rc=\$?" | tr -d '\r' |
    awk '/^__rc=/ { rc = substr($0, 6); next } { print } END { if (rc == "") exit 1; exit rc }'
}

need_openwrt() {
  adb get-state >/dev/null 2>&1 || die "no adb device (after switching from Android, try: adb kill-server)"
  adb shell 'grep -q OpenWrt /etc/openwrt_release 2>/dev/null' || die "the adb device is not running OpenWrt"
  [[ $(adb shell id -u | tr -d '\r') == 0 ]] || die "adb shell is not root on the device"
}

OWRT_RELEASE=${F50_OWRT_RELEASE:-25.12.6}
OWRT_ARCH=${F50_OWRT_ARCH:-aarch64_generic}
