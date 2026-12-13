#!/bin/zsh
# Create a login user on OpenWrt with SSH keys and passwordless sudo, and optionally turn off root's SSH
# password login. Safe to run again: it adds missing keys and leaves an existing user in place.
# Usage: add-admin.sh [-u NAME] [--uid N] [--no-root-password] PUBKEY_FILE...
set -euo pipefail
source "${0:A:h}/lib.sh"

user=admin; uid=1000; noroot=0; keys=()
while (( $# )); do
  case $1 in
    -u) user=$2; shift 2 ;;
    --uid) uid=$2; shift 2 ;;
    --no-root-password) noroot=1; shift ;;
    -*) die "unknown option $1" ;;
    *) keys+=$1; shift ;;
  esac
done
(( ${#keys} )) || die "usage: ${0:t} [-u NAME] [--uid N] [--no-root-password] PUBKEY_FILE..."
[[ $user == [a-z][a-z0-9_-]* ]] || die "bad user name: $user"
for k in $keys; do
  [[ -f $k ]] || die "no such file: $k"
  ssh-keygen -lf "$k" >/dev/null 2>&1 || die "not an SSH public key: $k"
  grep -q PRIVATE "$k" && die "$k is a private key"
done
need_openwrt

if [[ -z $(adb shell 'command -v sudo' | tr -d '\r') ]]; then
  say "sudo is not installed; installing"
  devsh 'apk add sudo' || "${0:A:h}/apk-offline.sh" sudo
fi

cat $keys > "${TMPDIR:-/tmp}/f50-keys.$$"
adb push "${TMPDIR:-/tmp}/f50-keys.$$" /tmp/f50-keys >/dev/null
rm -f "${TMPDIR:-/tmp}/f50-keys.$$"

devsh "U=$user; ID=$uid; H=/home/\$U
set -e
if ! grep -q \"^\$U:\" /etc/passwd; then
  awk -F: -v id=\$ID '\$3 == id { exit 1 }' /etc/passwd || { echo \"uid \$ID is taken\"; exit 1; }
  grep -q \"^\$U:\" /etc/group || echo \"\$U:x:\$ID:\" >> /etc/group
  echo \"\$U:x:\$ID:\$ID:\$U:\$H:/bin/ash\" >> /etc/passwd
  echo \"\$U:*:\$(( \$(date +%s) / 86400 )):0:99999:7:::\" >> /etc/shadow
fi
ID=\$(awk -F: -v u=\$U '\$1 == u { print \$3 }' /etc/passwd)
mkdir -p \$H/.ssh; touch \$H/.ssh/authorized_keys
while IFS= read -r k; do
  [ -n \"\$k\" ] || continue
  grep -qxF \"\$k\" \$H/.ssh/authorized_keys || echo \"\$k\" >> \$H/.ssh/authorized_keys
done < /tmp/f50-keys
rm -f /tmp/f50-keys
chown -R \$ID:\$ID \$H; chmod 755 \$H; chmod 700 \$H/.ssh; chmod 600 \$H/.ssh/authorized_keys
mkdir -p /etc/sudoers.d
echo \"\$U ALL=(ALL:ALL) NOPASSWD: ALL\" > /etc/sudoers.d/\$U; chmod 440 /etc/sudoers.d/\$U
visudo -c >/dev/null
sudo -u \$U sudo -n id -u | grep -qx 0
echo \"\$U: uid \$ID, \$(grep -c . \$H/.ssh/authorized_keys) key(s), passwordless sudo\""

if (( noroot )); then
  devsh 'uci set dropbear.main.RootPasswordAuth=off; uci commit dropbear; /etc/init.d/dropbear restart'
  say "root SSH password login is off (LuCI still uses the root password)"
fi
lan=$(adb shell 'uci get network.lan.ipaddr' | tr -d '\r')
say "test: ssh $user@$lan 'id; sudo -n id'"
