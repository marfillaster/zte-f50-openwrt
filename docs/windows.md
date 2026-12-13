# Windows

The same two phases from a Windows 10/11 PC, with the PowerShell scripts in `windows/`. Phase 1 uses
the toolkit's own `spd_dump.exe` and SPD drivers from its release, and runs the same `spd_dump` commands as the
toolkit's `.bat` files; Phase 2 uses mu300-linux's `install.ps1`.

**Status:** the Windows scripts have not been run against a device. They parse under Windows PowerShell 5.1,
their error paths without a device were run, and they mirror the macOS scripts and the toolkit's `.bat` files,
which were. Read [Phase 1](phase1-root.md) and [Phase 2](phase2-openwrt.md) first: what each step does to
the device, the B09 `miscdata`/`ztepersist` swap, the Magisk steps and the recovery notes apply unchanged.

## Running the scripts

```powershell
cd <this repository>\scripts\windows\phase1
powershell -ExecutionPolicy Bypass -File .\00-setup.ps1
```

`-ExecutionPolicy Bypass` covers a downloaded script on a PC that blocks them; `Unblock-File` on the files
works too. Windows PowerShell 5.1 (built in) and PowerShell 7 both run them.

## Phase 1

| Script | Writes to device | What it does |
|---|---|---|
| `00-setup.ps1` | no | `adb` and `scrcpy` (winget: `Google.PlatformTools`, `Genymobile.scrcpy`); downloads and checks release v1 and the Magisk APK; offers to run the toolkit's driver installer |
| `01-check.ps1` | no | model, firmware, slot, lock state; which steps apply |
| `02-backup.ps1` | no | download-mode backup: slot a + unslotted (`r all_lite`), then slot b; `SHA256SUMS`; NV sanity |
| `03-flash-b09.ps1` | **yes, erases Android data** | `exec path temp write_parts zte-f50-b09\ e userdata reset`, as `flash-rom_direct.bat` |
| `04-root.ps1` | yes | the unit's `miscdata` + `ztepersist` from the backup, `trustos` ← `f50b09_t.bin`, `boot` ← `magiskf50b09.img` |
| `05-magisk.ps1` | via the app | Magisk app, then Direct install and the Shell grant on the device; `-Verify` checks adb root |
| `06-verify-trustos.ps1` | no (reboots) | trustos_a/_b against the patched image, `-Reboots N` |

Defaults: release files `%USERPROFILE%\Downloads\f50-toolkit-v1`, Magisk APK `%USERPROFILE%\Downloads\magisk`,
backups `%USERPROFILE%\f50-backups\win_<date>`. Override with `F50_RELEASE`, `F50_MAGISK_DIR`,
`F50_MAGISK_VERSION`, `F50_BACKUPS`.

- **Drivers.** Install the SPD/Unisoc drivers once before the first download-mode connection:
  `drivers\Win10\DriverSetup.exe` from the release (`00-setup.ps1` offers it; it needs administrator rights).
  Without them `spd_dump` waits and never connects. Device Manager shows the F50 in download mode as
  "SPRD U2S Diag" (VID `1782`, PID `4d00`).
- **Download mode** works as on the Mac: unplug, start the script, plug in when it waits. The toolkit notes
  that direct mode on Windows is flaky on a cold start; rerun and replug, or use the test point (pad 13 to
  ground, toolkit issue #1) with `backup_shortcircuit.bat`'s FDL loading.
- **Backup format.** `02-backup.ps1` uses `r all_lite` like the Mac (no userdata, cache, blackbox; slot b in
  a second pass). The toolkit's `backup_direct.bat` uses `r all`, which also dumps userdata (tens of GB).
- **scrcpy** for the Magisk steps: `scrcpy --no-audio`.

## Phase 2

```powershell
git clone https://github.com/dikeckaan/mu300-linux $env:USERPROFILE\mu300-linux
cd $env:USERPROFILE\mu300-linux
.\install.ps1 -Check
.\install.ps1          # or install.cmd from cmd.exe, without an execution-policy change
```

The installer asks the same questions as on the Mac (see [Phase 2](phase2-openwrt.md#install)). It installs
Python 3 and its `lz4` module itself when missing. `tools/backup-device.sh` is a shell script: run it from WSL
or Git Bash with `adb` on the PATH, or rely on the Phase 1 download-mode backup.

| Script (`windows/phase2/`) | What it does |
|---|---|
| `add-admin.ps1 [-User NAME] [-NoRootPassword] KEY.pub...` | user with SSH keys and passwordless sudo; installs `sudo` first |
| `apk-offline.ps1 PACKAGE...` | installs a package from the PC when the device has no mobile data (signed index + package over adb) |
| `set-lan.ps1 A.B.C.1` | changes the LAN address; checks the route and the F50's host key (`ssh-keyscan` from the Windows OpenSSH client) |

## The PC's internet

The F50 gives the PC a second network adapter with a default gateway (RNDIS in Android, NCM/RNDIS in
OpenWrt). Windows prefers the route with the lower metric; when the F50 wins and has no mobile data, the PC
loses internet. Give the F50 adapter a higher metric than Wi-Fi:

```powershell
Get-NetIPInterface -AddressFamily IPv4 | Sort-Object InterfaceMetric | Format-Table InterfaceAlias, InterfaceMetric, ConnectionState
Set-NetIPInterface -InterfaceAlias "<F50 adapter>" -InterfaceMetric 100     # administrator
```

Or Control Panel → Network Connections → the F50 adapter → Properties → IPv4 → Advanced → untick
"Automatic metric" and set 100. Android and OpenWrt appear as different adapters, so each needs it once.
The F50's LAN stays reachable either way.
