# Shared settings and helpers for the Phase 1 scripts. Sourced, not run.
# Paths can be overridden with the F50_* environment variables.

TOOLKIT=${F50_TOOLKIT:-$HOME/repos/zte-f50-toolkit}
RELEASE=${F50_RELEASE:-$HOME/Downloads/f50-toolkit-v1}
MAGISK_DIR=${F50_MAGISK_DIR:-$HOME/Downloads/magisk}
MAGISK_VERSION=${F50_MAGISK_VERSION:-31.1}
SPD=$TOOLKIT/mac-f50/bin/spd_dump
BACKUP_ROOT=${F50_BACKUPS:-$HOME/f50-backups}

# Release v1 of dikeckaan/zte-f50-toolkit
ZIP_NAME=f50-downgrade-unlock-modempatch.zip
ZIP_SHA=33cfc91eb96f67f49d5b722aaf06c7ccb5ead534f38f896191a72e22c18c1af7
TOS_PATCHED_SHA=8a39785769e65888ecd854f6691305860fceee39a21bc4ecc337fe7cc2929e96   # bin/f50b09_t.bin
TOS_PATCHED_LEN=5178856
MAGISK_BOOT_SHA=55a70e8950a4ace444ccf403f80f19d6fba638d24ed954ecc6da0faa80cf7ebc   # bin/magiskf50b09.img

# Terminal status report (OSC 7501, read by the Rex terminal; other terminals ignore it).
# Silent when there is no terminal.
_b64() { printf %s "$1" | base64 | tr -d '\n'; }
status() { # state msg [kind]
  local extra=""
  [[ -n ${3:-} ]] && extra=":kind=$3"
  { printf '\033]7501;state=%s:app=f50-phase1:title=%s:msg=%s%s\033\\' \
      "$1" "$(_b64 "F50 ${SCRIPT_NAME:-phase1}")" "$(_b64 "$2")" "$extra" > /dev/tty; } 2>/dev/null || true
}

say()  { print -P "%B==>%b $*"; }
warn() { print -P "%F{yellow}warning:%f $*" >&2; }
die()  { print -P "%F{red}error:%f $*" >&2; status error "$*"; exit 1; }

# Ask for a typed word before a destructive step.
confirm() { # word prompt
  local reply
  status blocked "$2" question
  print -n "$2 Type $1 to continue: "
  read -r reply
  [[ $reply == "$1" ]] || die "cancelled"
  status working "running"
}

sha256() { shasum -a 256 "$1" | cut -d' ' -f1; }

check_sha() { # file expected
  [[ -f $1 ]] || die "missing $1 (run 00-setup.sh)"
  [[ $(sha256 "$1") == "$2" ]] || die "checksum mismatch: $1"
}

need_spd() { [[ -x $SPD ]] || die "spd_dump not installed (run 00-setup.sh)"; }

# Run spd_dump in download mode. The F50 has no battery: unplugging powers it off.
run_spd() { # cwd args...
  local dir=$1; shift
  need_spd
  say "Unplug the F50. When spd_dump prints 'Waiting for ... connection', plug it in."
  say "'Error writing to serial port' on a cold start is normal: rerun and replug."
  status blocked "unplug the F50, then plug it in" question
  ( cd "$dir" && "$SPD" --wait 300 --verbose 1 --kickto 2 "$@" ) || die "spd_dump failed"
  status working "spd_dump finished"
}

adb_ok() { adb get-state >/dev/null 2>&1; }
prop() { adb shell getprop "$1" 2>/dev/null | tr -d '\r'; }

wait_boot() { # seconds
  local t=${1:-300} i=0
  status working "waiting for Android to boot"
  while (( i < t )); do
    [[ $(prop sys.boot_completed) == 1 ]] && return 0
    sleep 5; (( i += 5 ))
  done
  return 1
}

latest_backup() { ls -dt "$BACKUP_ROOT"/mac_* 2>/dev/null | head -1; }

# The F50 web UI answers this without a login.
web_firmware() {
  curl -s -m5 -H "Referer: http://192.168.0.1/index.html" \
    "http://192.168.0.1/goform/goform_get_cmd_process?isTest=false&cmd=wa_inner_version,usb_port_switch&multi_data=1"
}
