# Change OpenWrt's LAN address (the F50 at .1 of a private /24; DHCP keeps handing out .2-.200), then check
# that the address reaches the F50 from this PC and not something this PC routes elsewhere.
# Usage: set-lan.ps1 192.168.8.1
param([Parameter(Mandatory)][string]$Ip)
. "$PSScriptRoot\lib.ps1"

if ($Ip -notmatch '^(10\.\d+\.\d+|172\.(1[6-9]|2\d|3[01])\.\d+|192\.168\.\d+)\.1$') { Die 'usage: set-lan.ps1 A.B.C.1 (a private /24, the F50 at .1)' }
Assert-OpenWrt

# A host route on this PC for that address (to a device behind another router) would take the traffic.
$hr = Get-NetRoute -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.DestinationPrefix -eq "$Ip/32" -and $_.NextHop -ne '0.0.0.0' }
if ($hr) { Warn "this PC has a host route for $Ip via $($hr[0].NextHop) ($($hr[0].InterfaceAlias)): that device, not the F50, would answer" }

$old = Get-Dev 'uci get network.lan.ipaddr'
Say "LAN $old -> $Ip"
Invoke-Dev "uci set network.lan.ipaddr=$Ip; uci commit network; (sleep 2; /etc/init.d/network reload) >/dev/null 2>&1 &"

Start-Sleep 10
for ($i = 0; $i -lt 20; $i++) { if (Test-Connection -Quiet -Count 1 $Ip) { break }; Start-Sleep 3 }
$route = Find-NetRoute -RemoteIPAddress $Ip -ErrorAction SilentlyContinue | Select-Object -Last 1
"route: interface $($route.InterfaceAlias) next hop $($route.NextHop)"

# The F50's own ED25519 host key (from adb) against the key that answers on the LAN address
$dev = ((Get-Dev 'dropbearkey -y -f /etc/dropbear/dropbear_ed25519_host_key') -split "`n" | Where-Object { $_ -match '^ssh-ed25519 ' } | ForEach-Object { ($_ -split ' ')[1] }) | Select-Object -First 1
$net = $null
if (Get-Command ssh-keyscan -ErrorAction SilentlyContinue) {
  $net = (& ssh-keyscan -t ed25519 $Ip 2>$null | Where-Object { $_ -match 'ssh-ed25519' } | ForEach-Object { ($_ -split ' ')[2] }) | Select-Object -First 1
} else { Warn 'ssh-keyscan not found (Windows OpenSSH client); host key not compared' }
if ($net) {
  if ($dev -and $dev -eq $net) { Say "$Ip answers with the F50's SSH host key" }
  else {
    Warn "$Ip does not answer with the F50's host key: something else on this PC's routes has that address"
    Warn 'pick another subnet: set-lan.ps1 <A.B.C.1>   (adb still reaches the device)'
    exit 1
  }
}
