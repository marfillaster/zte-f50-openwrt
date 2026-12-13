#!/bin/zsh
# Install the tools and download everything Phase 1 needs, so the F50 can be plugged in offline.
set -euo pipefail
SCRIPT_NAME=setup
source "${0:A:h}/lib.sh"
status working "installing tools"

say "Homebrew: libusb, scrcpy, adb"
brew list libusb >/dev/null 2>&1 || brew install libusb
brew list scrcpy >/dev/null 2>&1 || brew install scrcpy
command -v adb >/dev/null || brew install --cask android-platform-tools

say "Toolkit"
[[ -d $TOOLKIT ]] || git clone https://github.com/dikeckaan/zte-f50-toolkit "$TOOLKIT"
"$TOOLKIT/mac-f50/install-mac.sh"
# keep spd_dump's build and leftovers out of the toolkit clone's git status
for p in mac-f50/bin/spd_dump "mac-f50/partition_*.xml" mac-f50/pgpt.bin; do
  grep -qxF "$p" "$TOOLKIT/.git/info/exclude" 2>/dev/null || echo "$p" >> "$TOOLKIT/.git/info/exclude"
done

say "Release v1 (B09 ROM, patched trustos, Magisk boot) into $RELEASE"
status working "downloading toolkit release (1 GB)"
mkdir -p "$RELEASE"
[[ -f $RELEASE/$ZIP_NAME ]] || gh release download releasev1 -R dikeckaan/zte-f50-toolkit -p "$ZIP_NAME" -D "$RELEASE"
check_sha "$RELEASE/$ZIP_NAME" "$ZIP_SHA"
( cd "$RELEASE" && unzip -oq "$ZIP_NAME" 'bin/*' 'temp/*' 'zte-f50-b09/*' '*.bat' )
check_sha "$RELEASE/bin/f50b09_t.bin" "$TOS_PATCHED_SHA"
check_sha "$RELEASE/bin/magiskf50b09.img" "$MAGISK_BOOT_SHA"

say "Magisk app v$MAGISK_VERSION into $MAGISK_DIR"
mkdir -p "$MAGISK_DIR"
[[ -f $MAGISK_DIR/Magisk-v$MAGISK_VERSION.apk ]] || \
  gh release download "v$MAGISK_VERSION" -R topjohnwu/Magisk -p "Magisk-v$MAGISK_VERSION.apk" -D "$MAGISK_DIR"

adb version | head -1
scrcpy --version | head -1
say "Setup done."
status done "setup done"
