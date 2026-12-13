#!/bin/zsh
# Drive the F50's screen over adb when scrcpy is not at hand. The screen is 480x854.
# Each action runs in order; a screenshot is saved at the end.
# Usage: ui.sh [tap X Y] [swipe X1 Y1 X2 Y2] [key KEYCODE] [text STRING] [wait SECONDS] ... [-o out.png]
set -euo pipefail
out=${TMPDIR:-/tmp}/f50-screen.png
adb shell input keyevent KEYCODE_WAKEUP
while (( $# )); do
  case $1 in
    tap)   adb shell input tap $2 $3; shift 3 ;;
    swipe) adb shell input swipe $2 $3 $4 $5 300; shift 5 ;;
    key)   adb shell input keyevent $2; shift 2 ;;
    text)  adb shell input text "${2// /%s}"; shift 2 ;;
    wait)  sleep $2; shift 2 ;;
    -o)    out=$2; shift 2 ;;
    *)     print -u2 "unknown action: $1"; exit 2 ;;
  esac
  sleep 0.5
done
sleep 1
adb exec-out screencap -p > "$out"
print "$out"
