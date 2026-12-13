# ZTE F50: root and OpenWrt dual boot from macOS (and Windows)

Notes and scripts for turning a ZTE F50 5G pocket router (MU300, Unisoc T760 / UMS9620) into an OpenWrt
router that keeps Android as a fallback, from a Mac (Apple Silicon). A Windows version of the scripts is
included and not yet tested on a device: [docs/windows.md](docs/windows.md).

- **[Phase 1: root](docs/phase1-root.md)**: back up, downgrade to firmware B09, patched TrustOS and Magisk,
  adb root. Uses the Mac build of `spd_dump` from
  [dikeckaan/zte-f50-toolkit](https://github.com/dikeckaan/zte-f50-toolkit).
- **[Phase 2: OpenWrt](docs/phase2-openwrt.md)**: [dikeckaan/mu300-linux](https://github.com/dikeckaan/mu300-linux)'s
  `openwrt-luci` next to Android, with the 32 GB unit's `userdata` split evenly between the two, then an
  admin user, the LAN address, updates, mobile data and band notes.

Tested on one F50 that came with `F50_FLYMODEM_ZYV1.0.0B13` (32 GB eMMC), on macOS 26 with a Smart (PH) SIM,
in December 2026. The Windows scripts parse under Windows PowerShell 5.1 and mirror the tested macOS steps and
the toolkit's own Windows `.bat` commands; they have not been run against a device.

## Read this first

- Flashing a phone-class device can leave it unusable. Every write step here is one that worked on one
  device; a different firmware, hardware revision or a power cut can still brick yours. Take the backups in
  Phase 1 before writing anything and keep them off the device and out of any repository: they contain the
  IMEI and radio calibration, which no firmware download replaces.
- The B09 ROM, the patched TrustOS and the Magisk-patched boot image are third-party binaries from the toolkit's
  release; the scripts check their SHA-256 but cannot vouch for what is inside.
- The toolkit also ships a modem patch for changing the IMEI. It is not used here; changing an IMEI is illegal
  in most countries.
- Nothing here is endorsed by ZTE, Unisoc, a carrier, or the upstream projects.

## Layout

```
docs/
  phase1-root.md       root: backup, B09, TrustOS + Magisk, adb root (macOS commands)
  phase2-openwrt.md    OpenWrt install, access, LAN, updates, mobile data, bands
  windows.md           the same from Windows (untested on a device)
macos/                 zsh scripts for macOS
  phase1/              00-setup ... 06-verify-trustos, ui.sh
  phase2/              add-admin, apk-offline, set-lan (talk to OpenWrt over adb)
windows/               PowerShell 5.1+ scripts for Windows 10/11
  phase1/              00-setup.ps1 ... 06-verify-trustos.ps1
  phase2/              add-admin.ps1, apk-offline.ps1, set-lan.ps1
```

Requirements, macOS: Apple Silicon (Intel builds `spd_dump` from source), Homebrew, `gh` (GitHub CLI, for
release downloads), a USB-C data cable. Windows: Windows 10/11, winget, administrator rights once for the SPD
drivers, a USB-C data cable.

## Credits

This repository is glue and notes around other people's work:

- **[dikeckaan](https://github.com/dikeckaan)**:
  [zte-f50-toolkit](https://github.com/dikeckaan/zte-f50-toolkit) (backup, B09 ROM, patched TrustOS,
  Magisk boot image, the macOS `spd_dump` flow) and [mu300-linux](https://github.com/dikeckaan/mu300-linux)
  (MIT/GPL-2.0: Linux and OpenWrt on the F50, the installer, the online `userdata` shrink method, the update
  and boot tooling, `docs/FINDINGS.md`).
- **[kanoqwq](https://github.com/kanoqwq)**: the MU300 control panel for OpenWrt, the online F2FS shrink
  implementation and resume flow used by the installer, the V50 port, and
  [UFI-TOOLS](https://github.com/kanoqwq/UFI-TOOLS).
- **[TomKing062/spreadtrum_flash](https://github.com/TomKing062/spreadtrum_flash)**, a fork of
  **[ilyakurdyukov/spreadtrum_flash](https://github.com/ilyakurdyukov/spreadtrum_flash)**: `spd_dump`, the
  Unisoc download-mode tool the toolkit builds on.
- **[topjohnwu/Magisk](https://github.com/topjohnwu/Magisk)** (GPL-3.0): root on Android.
- **[gonav8/zte-f50-ufi-openwrt-guide](https://github.com/gonav8/zte-f50-ufi-openwrt-guide)** (CC BY-SA 4.0):
  the Windows walkthrough of the same path.
- **[eamonxg/luci-theme-aurora](https://github.com/eamonxg/luci-theme-aurora)**: the panel's LuCI theme.
- **[OpenWrt](https://openwrt.org)** and **[CellMapper](https://www.cellmapper.net)** (Philippine band data).

No upstream binaries or source are included here: the scripts download them from their projects' releases and
check their checksums.

## License

The scripts and documents in this repository are MIT-licensed ([LICENSE](LICENSE)). The tools and images they
download keep their own licenses.
