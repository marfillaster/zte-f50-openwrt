# Phase 1: root the ZTE F50 from a Mac

Phase 1 takes a stock ZTE F50 (MU300) to B09 firmware with Magisk root and adb root, the
prerequisite for [mu300-linux](https://github.com/dikeckaan/mu300-linux) (Phase 2: OpenWrt next to
Android). It runs on Apple Silicon macOS with the Mac build of `spd_dump` from
[dikeckaan/zte-f50-toolkit](https://github.com/dikeckaan/zte-f50-toolkit) and that toolkit's release v1
(B09 ROM, patched TrustOS, Magisk-patched boot image).

Scripts are in `macos/phase1/`, run in order from the repository root. On Windows, the same steps are
`windows/phase1/*.ps1`: see [windows.md](windows.md). Every step that writes to the device asks for
a typed word first.

| Script | Writes to device | What it does |
|---|---|---|
| `00-setup.sh` | no | Homebrew `libusb`, `scrcpy`, `adb`; toolkit `spd_dump`; downloads and checks release v1 and the Magisk APK |
| `01-check.sh` | no | model, firmware, slot, lock state over adb; says which steps apply |
| `02-backup.sh` | no | download-mode backup: slot a + unslotted, then slot b (two replugs); checksums; NV sanity |
| `03-flash-b09.sh` | **yes, erases Android data** | B09 ROM to the active slot + userdata wipe; skipped on B09 |
| `04-root.sh` | yes | the unit's `miscdata` + `ztepersist` from the backup, patched `trustos`, Magisk `boot` |
| `05-magisk.sh` | via the app | Magisk app; on-device Direct install and Shell grant; `--verify` checks adb root |
| `06-verify-trustos.sh` | no (reboots) | trustos_a/_b against the patched image, `--reboots N` |
| `ui.sh` | no | tap/swipe/screenshot over adb, for driving the screen without scrcpy |

`lib.sh` holds the paths (override with `F50_TOOLKIT`, `F50_RELEASE`, `F50_MAGISK_DIR`,
`F50_MAGISK_VERSION`, `F50_BACKUPS`) and the expected checksums. Defaults: toolkit clone
`~/repos/zte-f50-toolkit`, release files `~/Downloads/f50-toolkit-v1`, backups `~/f50-backups`. The scripts
also report their state as an OSC 7501 escape (shown by the Rex terminal, ignored elsewhere).

## Before starting

- The device must be an F50 with `ro.product.device` MU300. `01-check.sh` stops on anything else
  (the MU3350S eSIM variant follows a different procedure).
- USB debugging: log in at `http://192.168.0.1/` (password on the label), open
  `http://192.168.0.1/index.html#usb_port` in a new tab, turn it on. A data wipe turns it off again.
- While the F50 runs Android it is a USB network adapter with its own default route. If the Mac loses
  internet, see [The Mac's internet](#the-macs-internet). Download mode has no network interface.

## The Mac's internet

The F50 hands the Mac an address and a default route over USB, in Android and in OpenWrt alike. macOS uses the
first service in its order that has a route. When the F50 is above Wi-Fi and has no working mobile data (no
SIM data plan, no signal, still booting), the Mac loses internet; Wi-Fi above the F50 fixes it. Android and
OpenWrt appear as two different services (named after the USB device: "F50" in Android, "MU300 Linux USB
Ethernet" in OpenWrt), so each gets its place.

System Settings → Network → `…` (below the list) → Set Service Order → drag Wi-Fi above the F50 entries.
From a terminal:

```sh
networksetup -listnetworkserviceorder          # names and current order
# list every service, in the order wanted (names as printed above)
sudo networksetup -ordernetworkservices "Wi-Fi" "F50" "MU300 Linux USB Ethernet" "Thunderbolt Bridge"
route -n get default | grep interface          # the Wi-Fi interface (en0) again
```

`-ordernetworkservices` takes every service `-listnetworkserviceorder` prints, not just the ones to move.
The F50's LAN stays reachable either way: its subnet route is on the USB interface. To use the F50 as the
Mac's uplink instead, put it first.

## Download mode

Every `spd_dump` step starts the same way. The F50 has no battery, so unplugging powers it off:

1. Unplug the F50.
2. Run the script; `spd_dump` prints `Waiting for boot_diag/cali_diag/dl_diag connection (300s)`.
3. Plug the F50 in. In download mode it enumerates as Unisoc `1782:4d00` ("Sprd Gadget Serial");
   in Android as ZTE `19d2:1353`.

On a cold start the first plug-in is often missed and the F50 boots Android, or `spd_dump` reports
`Error writing to serial port`. Unplug and plug in again while it is still waiting, or rerun. Two
`usb_recv failed : LIBUSB_ERROR_TIMEOUT` lines right after `EXEC FDL2` are normal. Do not unplug during a
write.

If direct mode never connects, the toolkit's test point is pad 13 shorted to ground while plugging in
(toolkit issue #1); that needs the FDL files loaded explicitly, as in `backup_shortcircuit.bat`.

## Steps

### 1. Setup and check

```sh
macos/phase1/00-setup.sh
macos/phase1/01-check.sh
```

### 2. Backup

```sh
macos/phase1/02-backup.sh
```

Output: `~/f50-backups/mac_<date>/` (mode 700) with `SHA256SUMS`, `partition_list.xml` and `slot_b/`. The lite
backup skips `userdata`, `cache` and `blackbox`. The NV partitions (`prodnv`, `nr_fixnv1/2_a`,
`nr_runtimenv1/2`, `nr_deltanv_a`) and per-device partitions (`miscdata`, `ztepersist`, `ztecfg`)
must show non-zero content; `calinv` was all zeros on the unit this was written on. The IMEI and radio calibration live in the
NV partitions and no firmware download replaces them. Keep a second copy outside any repo.

### 3. Downgrade to B09

```sh
macos/phase1/03-flash-b09.sh
```

Runs `spd_dump … path temp write_parts zte-f50-b09/ e userdata reset` from the release directory, the
command in the toolkit's `flash-rom_direct.bat`. The toolkit's `mac-f50/flash-b09-mac.sh` leaves out the
userdata erase; after a downgrade that risks a boot loop.

- `write_parts` writes only the active slot's `_a`/`_b` files plus the unslotted ones (`splloader`,
  `super`, `metadata`, `misc`, `miscdata`, `ztepersist`).
- `e userdata` does not erase the partition directly: it writes a `boot-recovery --wipe_data` message to
  `misc` and erases `persist`. The F50 then wipes data in recovery and boots B09. USB debugging is off
  afterwards.
- The ROM's `miscdata` and `ztepersist` come from another F50: after this step `ro.serialno` is that
  unit's. `04-root.sh` writes the unit's copies back.
- Firmware check without adb: the web UI's `wa_inner_version` (see `web_firmware` in `lib.sh`).

### 4. Root

```sh
macos/phase1/04-root.sh            # or: macos/phase1/04-root.sh backups/mac_<date>
```

One download-mode session writes `miscdata` and `ztepersist` from the backup (checked against its
`SHA256SUMS`), `trustos` ← `bin/f50b09_t.bin` and `boot` ← `bin/magiskf50b09.img`, all on the active
slot. Skip the toolkit's `unlock-bl.bat` (it replaces this trustos with `out_tos.bin`) and
`patch-modem.bat` (IMEI change). The bootloader keeps reporting locked; the patched trustos lets the
modified boot image run.

### 5. Magisk and adb root

```sh
macos/phase1/05-magisk.sh
# on the device: Direct install, reboot, Superuser → + → Shell
macos/phase1/05-magisk.sh --verify
```

- The pre-patched boot image carries Magisk 28.1. With it, `su` from adb never gets a grant prompt (the
  request screen stays on a spinner, then `Permission denied`), with either the 28.1 or the 31.1 app.
- The 31.1 app shows "Requires additional setup". OK → Direct install repatches `boot_a` with 31.1
  (log ends in `All done!`); reboot from the app.
- Magisk 31.1 has no "Superuser access" setting and no adb prompt. adb root comes from the Superuser tab:
  `+` → tick `Shell (com.android.shell)`. `adb shell su -c id` then returns uid 0.
- The script sets the Magisk app to English per app (`cmd locale set-app-locales`; Android stays in
  Chinese) and keeps the screen on while on USB (`svc power stayon usb`). A black scrcpy window means the
  display was asleep.
- Without scrcpy: `macos/phase1/ui.sh tap X Y wait 2` taps and saves a screenshot. In the 31.1 app the bottom
  bar is at y≈755: Modules 47, Superuser 143, Home 239, Logs 335, Settings 431; the Superuser `+` is at
  (425, 658).

### 6. Verify trustos

```sh
macos/phase1/06-verify-trustos.sh --reboots 2
```

Compares the first 5,178,856 bytes of `trustos_a` and `trustos_b` with `f50b09_t.bin`. Both slots held the
patched image and kept it across reboots on the unit this was written on. Toolkit issue #5 reports a Mac-flashed unit whose
trustos read back as stock after a second reboot, so run this before Phase 2.

## End state

- `F50_FLYMODEM_ZYV1.0.0B09`, slot `_a`, `ro.boot.flash.locked=1`, SELinux permissive.
- Magisk 31.1, adb root, the unit's serial.
- trustos_a and trustos_b patched.

[Phase 2](phase2-openwrt.md) starts in `~/repos/mu300-linux` with `tools/backup-device.sh` and
`./install.sh --check`; the installer copies the active slot's boot chain (including the patched trustos) to
the Linux slot.

## Recovery

- Bad boot image (boot loop after step 4 or the Direct install): unplug, then in download mode
  `cd ~/Downloads/f50-toolkit-v1/bin && ~/repos/zte-f50-toolkit/mac-f50/bin/spd_dump --wait 300 --kickto 2 path . w boot magiskf50b09.img reset`.
- Bad ROM state: rerun `03-flash-b09.sh --force`, then `04-root.sh`.
- Back to the original firmware: write the backup's images by name (`w <partition> <file>`, slot b from
  `slot_b/`). Never write another unit's NV partitions.
- Toolkit rule: never put a stock trustos back while other vbmeta-covered partitions are modified.

## Checksums

| File | SHA-256 |
|---|---|
| `f50-downgrade-unlock-modempatch.zip` (release v1) | `33cfc91eb96f67f49d5b722aaf06c7ccb5ead534f38f896191a72e22c18c1af7` |
| `bin/f50b09_t.bin` (root trustos) | `8a39785769e65888ecd854f6691305860fceee39a21bc4ecc337fe7cc2929e96` |
| `bin/magiskf50b09.img` (Magisk 28.1 boot) | `55a70e8950a4ace444ccf403f80f19d6fba638d24ed954ecc6da0faa80cf7ebc` |
| `bin/out_tos.bin` (unlock trustos, not used) | `3a6ad541ed139a86d02a001f1cccbd147a882a0a857347d7150b56f2da5a666d` |
| `Magisk-v28.1.apk` | `8bfd3346b3da5814f82eff6f1b1b5fedd0ad585f39a25709b23eb54aac45691d` |

## References

- Toolkit: https://github.com/dikeckaan/zte-f50-toolkit (issues #1 test point, #5 trustos revert,
  #6 B16→B09 on macOS)
- mu300-linux: https://github.com/dikeckaan/mu300-linux (issue #134: locked B13 rejects the Linux boot image)
- Walkthrough (Windows, CC BY-SA 4.0): https://github.com/gonav8/zte-f50-ufi-openwrt-guide
