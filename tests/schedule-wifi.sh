#!/bin/sh
# ======================================================================
#  VD BACKUP  ::  root backup & restore, no grant prompt
#  Full app/data backup & restore as root: KernelSU/APatch/Magisk WebUI.
#
#  Copyright (C) 2026  VD171
#  SPDX-License-Identifier: AGPL-3.0-or-later
#
#  Free software under the GNU AGPL v3 or later. NETWORK COPYLEFT: run a
#  modified version, even as a service, and you MUST offer its source.
#
#  Site           : https://vd171.ru
#  Site           : https://vd.priv8.ru
#  Site           : https://vd171.github.io/VD-Modules/
#  Source         : https://github.com/VD171/VD-Backup
#  GitHub         : @VD171 https://github.com/VD171
#  XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
#  XDA thread     : https://xdaforums.com/t/VD-Backup.4807267/
#  Telegram       : @VD_Priv8 https://t.me/VD_Priv8
#  Channel        : @Priv8_VD https://t.me/Priv8_VD
#  Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
#  E-mail         : vd.priv8@pm.me
# ======================================================================
. "$(dirname "$0")/worker-fixture.sh"
sed -i "s/0:0/$(id -u):$(id -g)/g" "$scripts/secrets.sh"
# Use the real probe and scheduler. No device, live routes or worker processes.
sed -i '/^verb=/i . "$MODDIR/scripts/schedule-fixture.sh"' "$scripts/helper.sh"
cat > "$scripts/schedule-fixture.sh" <<'SH'
ce_ready() { return 0; }
sched_too_hot() { return 1; }
pm() { [ "$*" = 'list users' ] && echo 'UserInfo{0:Owner:0}'; }
dumpsys() { [ "$1" = connectivity ] && printf '%s\n' "$CONNECTIVITY"; }
cmd() { [ "$*" = 'wifi status' ] && printf '%s\n' "$WIFI_STATUS"; }
ip() {
  case "$*" in
    'route get '*) echo "${V4_ROUTE:-}" ;;
    '-6 route get '*) echo "${V6_ROUTE:-}" ;;
    'route show default') echo "${MAIN_ROUTE:-}" ;;
    *) return 1 ;;
  esac
}
detach() { echo "$2" >> "$STATE/dispatched"; }
SH

# Test the actual shared parser independently of job timing.
(
  JQ=jq
  . "$scripts/network.sh"
  . "$scripts/schedule-fixture.sh"
  exec_ns() { "$@"; }
  probe() {
    CONNECTIVITY="$2" WIFI_STATUS="${3:-}" V4_ROUTE="${4:-}" V6_ROUTE="${5:-}" MAIN_ROUTE="${6:-}"
    got=$(net_transport)
    [ "$got" = "$1" ] || { echo "Expected $1, got $got for $2 / $WIFI_STATUS / $V4_ROUTE" >&2; exit 1; }
  }
  active='Active default network: 101
Current Networks:
  NetworkAgentInfo{network{101} handle{123} '
  station='Wifi is enabled
Wifi is connected to "Fixture"'
  tunnel='1.1.1.1 dev tun0 table tun0'
  # AOSP dumps the device default and all agents, including idle cellular
  # connections and the VPN. A transport can also appear in free-form text.
  wifi='NetworkAgentInfo{network{101}  handle{123}  ni{WIFI CONNECTED extra: "Transports: CELLULAR"}  lp{{InterfaceName: wlan0}}  nc{[ Transports: WIFI Capabilities: INTERNET&VALIDATED UnderlyingNetworks: Null]}}'
  cell='NetworkAgentInfo{network{100}  handle{456}  ni{MOBILE[NR] CONNECTED}  nc{[ Transports: CELLULAR Capabilities: INTERNET&VALIDATED ]}}'
  probe wifi "Active default network: 101
Current Networks:
  $cell
  $wifi
  NetworkAgentInfo{network{102} ni{VPN CONNECTED} nc{[ Transports: WIFI|VPN UnderlyingNetworks: [101]]}}" '' "$tunnel"
  probe mobile "Active default network: 100
  $wifi
  $cell" "$station" "$tunnel"
  probe wifi "Active default network: network{101}
  $wifi
  $cell" '' "$tunnel"
  probe wifi 'Active default network: 101
  NetworkAgentInfo{ ni{[type: WIFI[], state: CONNECTED/CONNECTED, extra: Fixture]} network{101} }'
  probe wifi "${active}ni{WIFI CONNECTED extra: Fixture}}"
  probe wifi "${active}nc{[ Transports: WIFI Capabilities: INTERNET ]}}"
  probe wifi "${active}nc{[ Transports: WIFI|VPN ]}}"
  probe wifi "${active}nc{[ Transports: VPN | WIFI ]}}"
  probe wifi "${active}TRANSPORT_WIFI}"
  probe wifi "${active}ni{VPN CONNECTED} underlying{[ 110 ]} nc{[ Transports: VPN ]}}
  network{110} TRANSPORT_WIFI"
  probe mixed "${active}ni{VPN CONNECTED} nc{[ Transports: VPN UnderlyingNetworks: [110,111] ]}}
  network{110} TRANSPORT_WIFI
  network{111} TRANSPORT_CELLULAR" "$station"
  probe wifi "${active}TRANSPORT_VPN}
  network{100} ni{WIFI CONNECTED}" '' "$tunnel"
  probe wifi "${active}ni{VPN CONNECTED}}" "$station" "$tunnel"
  probe mobile "${active}ni{VPN CONNECTED}}
  $cell" "$station" "$tunnel"
  probe mixed "Active default network: 102
  NetworkAgentInfo{network{102} ni{VPN CONNECTED}}
  $wifi
  $cell" "$station" "$tunnel"
  probe wifi "Active default network: 102
  NetworkAgentInfo{network{102} ni{VPN CONNECTED} nc{[ Transports: VPN ]}}
  $wifi
  NetworkAgentInfo{network{100} ni{MOBILE_IMS[LTE] CONNECTED} nc{[ Transports: CELLULAR Capabilities: IMS&TRUSTED&VALIDATED ]}}" "$station" "$tunnel"
  probe vpn "${active}ni{VPN CONNECTED} underlying{[999]}}" "$station" "$tunnel"
  probe none "${active}ni{VPN CONNECTED} nc{[ Transports: VPN UnderlyingNetworks: [] ]}}" "$station" "$tunnel"
  probe mobile "${active}ni{MOBILE[LTE] CONNECTED} nc{[ Transports: CELLULAR ]}}
  network{1010} TRANSPORT_WIFI" "$station"
  probe mobile "${active}nc{[ Transports: CELLULAR|VPN ]}}" "$station" "$tunnel"
  probe mixed "${active}nc{[ Transports: CELLULAR|WIFI|VPN ]}}" "$station"
  probe other "${active}nc{[ Transports: ETHERNET ]}}" "$station"
  probe other "${active}ni{VPN CONNECTED} nc{[ Transports: ETHERNET|VPN ]}}" "$station"
  probe other "${active}nc{[ Transports: WIFI_AWARE ]}}"
  probe none "${active}ni{WIFI DISCONNECTED} nc{[ Transports: WIFI ]}}"
  probe none 'Active default network: none' "$station" '1.1.1.1 dev wlan0'
  probe wifi '[type: WIFI[], state: CONNECTED/CONNECTED]'
  probe wifi 'Active default network: 101
  [type: WIFI[], state: CONNECTED/CONNECTED]'
  probe mobile 'Active default network: 101
  NetworkInfo: type: MOBILE[LTE], state: CONNECTED/CONNECTED' "$station"
  probe unknown 'Active default network: 101
  network{1010} ni{WIFI CONNECTED}'
  probe mobile '[type: WIFI[], state: CONNECTED/CONNECTED]' "$station" '1.1.1.1 dev rmnet_data0'
  probe unknown '[type: WIFI[], state: CONNECTED/CONNECTED]' 'Wifi is not connected'
  probe unknown 'Network Requests:
    NetworkAgentInfo{network{123} ni{WIFI CONNECTED}}'
  probe unknown '' 'Wifi is enabled' "$tunnel"
  probe unknown '' 'Wifi is not connected
WifiInfo: SSID: Fixture, Supplicant state: DISCONNECTED, RSSI: -127' "$tunnel"
  probe wifi '' 'WifiInfo: SSID: Fixture, Supplicant state: COMPLETED, RSSI: -57'
  probe wifi '' '' '1.1.1.1 dev v4-wlan0 table wlan0'
  probe wifi '' '' '' '2606:4700:4700::1111 dev wlan1'
  probe wifi '' '' '' '' 'default via 192.0.2.1 dev wlan0'
  probe mobile '' "$station" '1.1.1.1 dev v4-rmnet_data0' '' 'default dev wlan0'
)

job="$state/jobs/nightly.json"
helper schedule-set '{"id":"nightly","package":"com.example.app","cron":"hourly","require_wifi":true,"last_run":42}' |
  jq -e '.ok and .job.require_wifi' >/dev/null
export CONNECTIVITY WIFI_STATUS
skips=0
tick() {
  result=$(helper scheduler-tick '{}')
  printf '%s' "$result" | jq -e ".ok and .checked==1 and ($1)" >/dev/null ||
    { echo "Unexpected tick for $CONNECTIVITY: $result" >&2; exit 1; }
}
gated() {
  CONNECTIVITY="$1"
  tick '.ran==[]'
  test ! -e "$state/dispatched"
  jq -e '.last_run==42' "$job" >/dev/null
  skips=$((skips + 1))
  jq -es --argjson n "$skips" --arg expected "$2" '[.[]|select(.id=="nightly")] |
    length==$n and last.transport==$expected and all(.[]; .op=="scheduler-gated" and .reason=="wifi")' "$logs/audit.jsonl" >/dev/null
}

WIFI_STATUS='Wifi is disabled'
gated '' unknown
WIFI_STATUS='Wifi is enabled
Wifi is not connected'
gated 'Active default network: none' none
cell='NetworkAgentInfo{network{100} ni{MOBILE CONNECTED} nc{[ Transports: CELLULAR Capabilities: INTERNET&VALIDATED ]}}'
wifi='NetworkAgentInfo{network{101} ni{WIFI CONNECTED} nc{[ Transports: WIFI Capabilities: INTERNET&VALIDATED ]}}'
gated "Active default network: 100
$cell" mobile
gated "Active default network: 102
NetworkAgentInfo{network{102} ni{VPN CONNECTED} nc{[ Transports: VPN UnderlyingNetworks: [100] ]}}
$cell
$wifi" mobile
gated 'NetworkInfo: type: WIFI[], state: DISCONNECTED/DISCONNECTED' unknown

# A connected station cannot override the VPN selecting cellular.
WIFI_STATUS='Wifi is connected to "PrivateFixture"'
gated "Active default network: 102
NetworkAgentInfo{network{102} ni{VPN CONNECTED} nc{[ Transports: CELLULAR|VPN ]}}
$cell
$wifi" mobile
if grep -q 'PrivateFixture' "$logs/audit.jsonl"; then exit 1; fi

# The VPN changes its underlying network. Only connectivity identifies Wi-Fi.
WIFI_STATUS=''
CONNECTIVITY="Active default network: 102
NetworkAgentInfo{network{102} ni{VPN CONNECTED} nc{[ Transports: VPN UnderlyingNetworks: [101] ]}}
$cell
$wifi"
tick '(.ran|length)==1 and .ran[0].id=="nightly"'
jq -e '.last_run>42' "$job" >/dev/null
tick '.ran==[]'
test "$(cat "$state/dispatched")" = backup-batch
jq -es '[.[] | select(.op=="scheduler-run" and .id=="nightly")] | length==1' "$logs/audit.jsonl" >/dev/null
echo 'Wi-Fi gate retries and dispatch over Wi-Fi-backed VPN passed'
