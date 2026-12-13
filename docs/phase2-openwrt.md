# Phase 2: OpenWrt next to Android

Phase 2 installs [mu300-linux](https://github.com/dikeckaan/mu300-linux)'s `openwrt-luci` (OpenWrt 25.12
with the MU300 control panel) on an F50 that finished [Phase 1](phase1-root.md) (B09, Magisk, adb root).
Android stays on slot `_a`; OpenWrt boots from slot `_b`. The installer runs on the Mac the F50 is plugged
into.

## Result

| | |
|---|---|
| Release | mu300-linux v2026.12.08.1, `openwrt-luci`, kernel 5.4 (vendor) |
| Default boot | OpenWrt (`mu300-next-boot linux`), Android after 5 failed boots in a row; not locked |
| Storage | 32 GB unit (28.9 GiB eMMC): `userdata` shrunk to 11.5 GiB with Android's data kept, Linux region 11.5 GiB |
| LAN | the F50 at `.1` of a private /24 (mu300 default `192.168.77.1`); USB and Wi-Fi clients get `.2-.200` |
| Wi-Fi | access point, one band at a time (5 GHz or 2.4 GHz), WPA2-PSK; SSID and password copied from Android |
| Mobile data | the modem's 4G/5G, shared with LAN clients |
| Login | an `admin` user with SSH keys and passwordless sudo; root without SSH password login (optional, `add-admin.sh`) |
| adb | root shell into OpenWrt for the installing Mac's adb key |

## Before installing

```sh
git clone https://github.com/dikeckaan/mu300-linux ~/repos/mu300-linux
cd ~/repos/mu300-linux
tools/backup-device.sh ~/f50-backups/mu300-backup-$(date +%Y%m%d)   # NV, calibration, boot chain (needs adb root)
MU300_LANG=en MU300_GUI=0 ./install.sh --check                      # read-only
```

`--check` reports the free eMMC space behind the last partition. The 64 GB unit has about 32 GiB there. The
32 GB unit has none: `userdata` runs to the end of the disk. Then the choices are:

- an SD card (≥ 1 GB; formatted ext4 `mu300sd`; Android's partitions untouched);
- shrinking `userdata` and keeping Android's data (`keep`: Android's own kernel shrinks the mounted F2FS, the
  partition table is rewritten, Android restarts once);
- shrinking `userdata` with a factory reset of Android (`reset`).

Both shrink methods are marked experimental by the project. `keep` was used here. Android needs what it uses
plus 2 GiB.

## Install

```sh
MU300_LANG=en MU300_GUI=0 MU300_OPENWRT=luci ./install.sh
```

| Question | Answer used |
|---|---|
| Make room by shrinking userdata? | yes |
| keep or reset | keep |
| How many GiB for Linux? | 11.5 (an even split of `userdata`) |
| Shrink userdata now, keeping Android's data? | yes, then reboot: the installer waits for Android and resumes |
| Install the beta? | no |
| What should be installed? | 2 (OpenWrt; `MU300_OPENWRT=luci` selects `openwrt-luci`) |
| Boot Linux by default? | no (Android default, OpenWrt on demand); switched to OpenWrt after testing |
| Copy Android's hotspot name and password? | yes |
| Mali GPU userspace | no |
| VPN module | no |
| adb: only this computer's key? | yes |
| Kernel | 1 (5.4) |
| Password | 6+ characters, typed twice without echo; a mismatch ends the run, and a rerun resumes from the prepared region |
| Summary | `INSTALL` after checking it: writes only the Linux region, `boot_b` and 32 bytes of `misc` |

The shrink saves a transaction and backups (partition table, `misc`, boot chain) in
`~/mu300-backups/<date>-<id>/` on the Mac. A rerun of `install.sh` checks the device against it and continues.

After the install the device boots OpenWrt: `ssh root@192.168.77.1`, LuCI `http://192.168.77.1`.

## The Mac's internet

The F50 in OpenWrt is a separate network service on the Mac ("MU300 Linux USB Ethernet") with its own default
route. Put it below Wi-Fi the same way as the Android one:
[Phase 1, The Mac's internet](phase1-root.md#the-macs-internet).

## Switching systems

| From | To | Command |
|---|---|---|
| OpenWrt | Android, this boot only | `sudo mu300-next-boot android && sudo reboot` |
| Android | OpenWrt | `adb shell su -c mu300-linux` |
| OpenWrt | change the default | `sudo mu300-next-boot linux` (or `android`); `status` shows it |
| any | Android, without a login | reset pin pressed 5 times |

`mu300-next-boot lock` keeps OpenWrt even after failed boots; not used here.

## Scripts (`macos/phase2/`, Windows: `windows/phase2/`)

They run on the Mac and reach OpenWrt through adb (a root shell for the installing Mac's key). After a switch
from Android, `adb devices` may stay empty until `adb kill-server`.

| Script | What it does |
|---|---|
| `add-admin.sh [-u NAME] [--no-root-password] KEY.pub...` | user with SSH keys (no password) and passwordless sudo; installs `sudo` first; `--no-root-password` sets dropbear `RootPasswordAuth=off` |
| `apk-offline.sh PACKAGE...` | installs a package when the device has no mobile data: the Mac downloads the feed's signed index and the package and pushes both |
| `set-lan.sh A.B.C.1` | changes the LAN address and checks that it answers with the F50's SSH host key from this Mac |

## Access

- OpenWrt has no `su` and no `useradd`. `add-admin.sh` writes `/etc/passwd`, `/etc/group` and `/etc/shadow`
  (password field `*`: no password login), `~/.ssh/authorized_keys` and `/etc/sudoers.d/<user>`.
- With `RootPasswordAuth=off` dropbear runs with `-g`; LuCI still logs in with the root password.
- A YubiKey (gpg-agent) login that fails with `agent refused operation` had no place to show its PIN prompt:
  `gpg-connect-agent updatestartuptty /bye` in that terminal first.
- The reset pin (held 10 s in Linux) restores `/etc/config` (including dropbear's settings and the LAN
  address) and empties the root password; `/home`, `/etc/sudoers.d` and installed packages stay.
  `sudo mu300-reset pin off` turns the pin off.
- From another computer that has no route to the F50's LAN, jump through the Mac it is plugged into:
  `ssh -J <mac> admin@<lan-ip>`, or forward ports (`ssh -L 8080:<lan-ip>:80 <mac>` for LuCI).

## LAN address

`macos/phase2/set-lan.sh 192.168.8.1`, or by hand:
`sudo uci set network.lan.ipaddr=<a.b.c>.1; sudo uci commit network; sudo /etc/init.d/network reload`
(what the panel's LAN setting does). An SSH session on the old address drops; adb stays.

Pick a subnet the Mac does not already route elsewhere. A host route on the Mac (to an ONT or modem admin page
behind the home router, for example) wins over the F50's USB subnet: SSH then reaches that other device and
reports a changed host key. Check with `route -n get <address>` (the interface must be the F50's USB
interface) and compare the host key with the device's own:
`adb shell dropbearkey -y -f /etc/dropbear/dropbear_ed25519_host_key`. Without a host route, the F50's
connected subnet wins on the Mac it is plugged into, even where the home network has the same address.

## Updates

- `sudo mu300-update check` / `sudo mu300-update apply`: the project's images, boot image and kernel.
  `sudo mu300-update rollback-boot` puts the previous boot image back.
- `sudo apk update && sudo apk upgrade` for OpenWrt packages, except `kernel` and `kmod-*`
  (`apk list --upgradable | grep -E '^(kernel|kmod-)'` must be empty). Never `sysupgrade`.
- Releases v2026.12.07.1 to v2026.12.08.3 shipped their files owned by uid 1001 (mu300-linux #558);
  `mu300-update` then refuses: `the release key … is not a file of root's own`. The project's fix, plus `/`
  itself:
  ```sh
  sudo sh -c 'find /etc /opt /usr /lib /bin /sbin /www /root \( -user 1001 -o -group 1001 \) -exec chown -h 0:0 {} +; chown -h 0:0 /'
  ```
  The build fix is in v2026.12.09.1; while it is a pre-release, name it: `sudo MU300_RELEASE=<tag> mu300-update apply`.
- A package file on its own is refused (`UNTRUSTED signature`): apk v3 verifies packages against the signed
  index. `apk-offline.sh` pushes both.

## Mobile data

- `sudo mobile-data status`: registration (`+COPS`, `+CEREG`), signal, contexts, the `sipa_eth0` address.
  In `+COPS: 0,2,"<mcc><mnc>",13` the 13 is E-UTRA-NR dual connectivity (5G NSA).
- `sudo ubus call mu300dash signal`: serving band, RSRP, RSRQ, SINR; `nr` is null while no 5G leg is attached.
- A prepaid SIM with regular load and no data promo (seen on Smart, Philippines) registers, gets an address and
  resolves DNS, but pings time out, plain HTTP returns an empty body and HTTPS ends in
  `SSL - The connection indicated an EOF`. A data promo fixes it; nothing on the device changes.
- SMS: the panel (Cellular → SMS) or `sudo sms list`; messages are kept in `/etc/mu300/sms-pool/msg/`.
  USSD: `sudo mu300-ussd '<code>'`.
- APN: empty uses the SIM's own context; `uci set network.wan.apn=…; uci commit network; ifup wan` sets one.

## Bands

The F50's modem (MU300, modem firmware W25.39.4) has a fixed LTE table, read by the mu300-linux maintainer
(`docs/FINDINGS.md` #223): **B1, B3, B5, B8, B34, B38, B39, B40, B41**. Its 5G NR bands are
**n1, n5, n8, n28, n41, n78** (spec sheets; the lock helper lists the same set). The U30 Air, the same chip
with another modem table, has 19 LTE bands including B7, B20 and B28.

| Philippine carrier | LTE in use | not on the F50 | 5G in use |
|---|---|---|---|
| Globe | B28, B8, B3, B1, B40, B41 | B28 | n78, n41, n28 |
| Smart | B28, B5, B3, B1 (+ TDD) | B28 | n78, n41, n28 |
| DITO | B1, B28, B41 | B28 | n78 |

Carrier bands are from CellMapper and carrier pages (2024–2026) and change over time.

By default every band is allowed: network mode auto (134), EN-DC on, no LTE, NR or cell lock
(`sudo /usr/libexec/unisoc-modem/lock get fresh`). The modem has no band preference, only locks (allowed sets);
`lock apply nr 78,41,28` restricts NR, and `lock reset` clears every lock and its saved replay.

## Checks

```sh
sudo mu300-next-boot status                         # default boot
sudo mu300-update check                             # installed vs newest release
sudo ping -c3 8.8.8.8; uclient-fetch -4 -O /dev/null https://www.google.com/
sudo iw dev                                         # type AP, channel
```
