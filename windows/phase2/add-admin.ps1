# Create a login user on OpenWrt with SSH keys and passwordless sudo, and optionally turn off root's SSH
# password login. Safe to run again: it adds missing keys and leaves an existing user in place.
# Usage: add-admin.ps1 [-User NAME] [-Uid N] [-NoRootPassword] KEY.pub...
param(
  [Parameter(Mandatory, ValueFromRemainingArguments)][string[]]$Keys,
  [string]$User = 'admin', [int]$Uid = 1000, [switch]$NoRootPassword
)
. "$PSScriptRoot\lib.ps1"

if ($User -notmatch '^[a-z][a-z0-9_-]*$') { Die "bad user name: $User" }
$lines = @()
foreach ($k in $Keys) {
  if (-not (Test-Path -LiteralPath $k)) { Die "no such file: $k" }
  $t = Get-Content -LiteralPath $k
  if ($t -match 'PRIVATE') { Die "$k is a private key" }
  foreach ($l in $t) { if ($l -match '^(ssh-|ecdsa-|sk-)') { $lines += $l.Trim() } }
}
if (-not $lines) { Die 'no SSH public keys in the given files' }
Assert-OpenWrt

if (-not (Get-Dev 'command -v sudo')) {
  Say 'sudo is not installed; installing'
  try { Invoke-Dev 'apk add sudo' } catch { & "$PSScriptRoot\apk-offline.ps1" sudo }
}

Push-Text (($lines -join "`n") + "`n") '/tmp/f50-keys'
$script = @'
U=__USER__; ID=__UID__; H=/home/$U
set -e
if ! grep -q "^$U:" /etc/passwd; then
  awk -F: -v id=$ID '$3 == id { exit 1 }' /etc/passwd || { echo "uid $ID is taken"; exit 1; }
  grep -q "^$U:" /etc/group || echo "$U:x:$ID:" >> /etc/group
  echo "$U:x:$ID:$ID:$U:$H:/bin/ash" >> /etc/passwd
  echo "$U:*:$(( $(date +%s) / 86400 )):0:99999:7:::" >> /etc/shadow
fi
ID=$(awk -F: -v u=$U '$1 == u { print $3 }' /etc/passwd)
mkdir -p $H/.ssh; touch $H/.ssh/authorized_keys
while IFS= read -r k; do
  [ -n "$k" ] || continue
  grep -qxF "$k" $H/.ssh/authorized_keys || echo "$k" >> $H/.ssh/authorized_keys
done < /tmp/f50-keys
rm -f /tmp/f50-keys
chown -R $ID:$ID $H; chmod 755 $H; chmod 700 $H/.ssh; chmod 600 $H/.ssh/authorized_keys
mkdir -p /etc/sudoers.d
echo "$U ALL=(ALL:ALL) NOPASSWD: ALL" > /etc/sudoers.d/$U; chmod 440 /etc/sudoers.d/$U
visudo -c >/dev/null
sudo -u $U sudo -n id -u | grep -qx 0
echo "$U: uid $ID, $(grep -c . $H/.ssh/authorized_keys) key(s), passwordless sudo"
'@
$script = $script.Replace('__USER__', $User).Replace('__UID__', "$Uid")
Push-Text $script '/tmp/f50-add-admin.sh'
Invoke-Dev 'sh /tmp/f50-add-admin.sh; rc=$?; rm -f /tmp/f50-add-admin.sh; exit $rc'

if ($NoRootPassword) {
  Invoke-Dev 'uci set dropbear.main.RootPasswordAuth=off; uci commit dropbear; /etc/init.d/dropbear restart'
  Say 'root SSH password login is off (LuCI still uses the root password)'
}
Say "test: ssh $User@$(Get-Dev 'uci get network.lan.ipaddr') ""id; sudo -n id"""
