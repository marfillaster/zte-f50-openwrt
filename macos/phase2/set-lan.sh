#!/bin/zsh
# Change OpenWrt's LAN address (the F50 at .1 of a private /24; DHCP keeps handing out .2-.200), then check
# that the address reaches the F50 from this Mac and not something this Mac routes elsewhere.
# Usage: set-lan.sh 192.168.8.1
set -euo pipefail
source "${0:A:h}/lib.sh"

ip=${1:-}
[[ $ip =~ '^(10\.[0-9]+\.[0-9]+|172\.(1[6-9]|2[0-9]|3[01])\.[0-9]+|192\.168\.[0-9]+)\.1$' ]] || \
  die "usage: ${0:t} A.B.C.1 (a private /24, the F50 at .1)"
need_openwrt

# A host route on this Mac for that address (to a device behind another router) would take the traffic.
r=$(netstat -rn -f inet | awk -v ip="$ip" '$1 == ip && $3 ~ /H/ && $2 !~ /^link|:/ { print $2 " (" $4 ")" }' | head -1)
[[ -n $r ]] && warn "this Mac has a host route for $ip via $r: that device, not the F50, would answer"

old=$(adb shell 'uci get network.lan.ipaddr' | tr -d '\r')
say "LAN $old -> $ip"
devsh "uci set network.lan.ipaddr=$ip; uci commit network; (sleep 2; /etc/init.d/network reload) >/dev/null 2>&1 &"

sleep 10
for i in {1..20}; do ping -c1 -t2 "$ip" >/dev/null 2>&1 && break; sleep 3; done
iface=$(route -n get "$ip" 2>/dev/null | awk '/interface:/{print $2}')
gw=$(route -n get "$ip" 2>/dev/null | awk '/gateway:/{print $2}')
dev=$(adb shell 'dropbearkey -y -f /etc/dropbear/dropbear_ed25519_host_key' | tr -d '\r' | awk '/^ssh-ed25519/{print $2}')
net=$(ssh-keyscan -t ed25519 "$ip" 2>/dev/null | awk '{print $3}')
print "route: interface ${iface:-?}${gw:+ via $gw}"
if [[ -n $dev && $dev == "$net" ]]; then
  say "$ip answers with the F50's SSH host key"
else
  warn "$ip does not answer with the F50's host key: something else on this Mac's routes has that address"
  warn "pick another subnet: ${0:t} <A.B.C.1>   (adb still reaches the device)"
  exit 1
fi
