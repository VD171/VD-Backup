#!/system/bin/sh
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

# Parse only current agents, excluding requests, history and free-form names.
# Android can report VPN transports together or refer to them by network ID.
net_connectivity() {
  dumpsys connectivity 2>/dev/null |
    sed -nE '
      /^[[:space:]]*(Status for known UIDs:|Network Requests:)/q
      /^[[:space:]]*([Aa]ctive default network|NetworkAgentInfo|network\{|NetworkInfo|\[?type:)/p' |
    "$JQ" -nrR '
      [inputs | ascii_upcase | sub("\\bEXTRA:[^}]*"; "")] as $rows |
      (first($rows[] | capture("^\\s*ACTIVE DEFAULT NETWORK[^0-9]*?(?<id>[0-9]+|NONE)\\b").id) // "") as $id |
      [$rows[] | select(test("^\\s*ACTIVE DEFAULT NETWORK") | not)] as $agents |
      def network($id):
        first($agents[] | select(capture("\\bNETWORK\\{(?<id>[0-9]+)\\}").id == $id)) // "";
      def info:
        capture("\\bNI\\{(?<type>\\w+)(?:\\[[^]]*\\])?\\s+(?<state>\\w+)") //
        capture("\\bTYPE:\\s*(?<type>\\w+).*?\\bSTATE:\\s*(?<state>\\w+)") // {};
      def transports:
        (split("NC{") | last // "") |
        ((capture("\\bTRANSPORTS:\\s*(?<list>[A-Z_]+(?:\\s*[|,]\\s*[A-Z_]+)*)").list | [scan("[A-Z_]+")]) //
          [scan("\\bTRANSPORT_[A-Z_]+")]) | map(ltrimstr("TRANSPORT_"));
      def transport:
        info as $ni | transports
        | if $ni.state != null and $ni.state != "CONNECTED" then "none"
          elif index("WIFI") and index("CELLULAR") then "mixed"
          elif index("WIFI") then "wifi"
          elif index("CELLULAR") then "mobile"
          elif . == ["VPN"] then "vpn"
          elif length > 0 then "other"
          elif $ni.type == "WIFI" then "wifi"
          elif $ni.type == "MOBILE" then "mobile"
          elif $ni.type == "VPN" then "vpn"
          elif $ni.type != null then "other"
          else "unknown" end;
      # Ignore dedicated cellular networks (e.g. IMS) when inferring a
      # missing default. Policy routing takes priority over these hints.
      def connected($fallback):
        [$agents[] | select(info.state == "CONNECTED") | transport as $kind |
          select($kind != "vpn") |
          select($kind != "mobile" or (test("\\bCAPABILITIES:") | not) or test("\\bINTERNET\\b")) |
          $kind] | unique |
        if length == 0 then $fallback elif length == 1 then "connected-" + .[0]
        else "connected-mixed" end;
      def vpn_transport:
        (capture("UNDERLYING(NETWORKS:\\s*|\\{)\\[(?<ids>[0-9, ]*)\\]").ids // null) as $ids |
        if $ids == null then connected("vpn")
        else
          [$ids | scan("[0-9]+") | network(.) | transport] | unique |
          if length == 0 then "none" elif length > 1 then "mixed"
          elif .[0] == "unknown" then "unresolved-vpn" else .[0] end
        end;
      if $id == "NONE" then "none"
      elif $id == "" or (any($agents[]; test("\\bNETWORK\\{[0-9]+\\}")) | not) then connected("unknown")
      else
        network($id) as $active |
        ($active | transport) as $kind |
        if $kind == "vpn" then $active | vpn_transport else $kind end
      end'
}

# ip route get consults Android policy routing without sending a packet.
# The main table can be empty, and a tunnel alone says nothing about Wi-Fi.
net_route_dev() {
  exec_ns ip "$@" 2>/dev/null | sed -n 's/.* dev \([^ ]*\).*/\1/p' | head -1
}

net_transport() {
  _nt="$(net_connectivity)"
  case "$_nt" in wifi|mobile|mixed|none|other) echo "$_nt"; return ;; esac

  _dev="$(net_route_dev route get 1.1.1.1)"
  [ -n "$_dev" ] || _dev="$(net_route_dev -6 route get 2606:4700:4700::1111)"
  [ -n "$_dev" ] || _dev="$(net_route_dev route show default)"
  case "${_dev#v4-}" in
    wlan*) echo wifi; return ;;
    rmnet*|ccmni*|ccinet*|pdp*|wwan*) echo mobile; return ;;
    ""|tun*|wg*|ppp*) ;;
    *) echo other; return ;;
  esac

  # A secondary Wi-Fi association cannot resolve a conflicting network
  # list or an explicit VPN underlay that was absent from the dump.
  case "$_nt" in
    unresolved-vpn) echo vpn; return ;;
    connected-mobile|connected-other|connected-mixed) echo "${_nt#connected-}"; return ;;
  esac

  # Last resort for opaque tunnels and ROMs that omit connectivity
  # details. The radio being enabled does not mean the station is connected.
  _station="$(cmd wifi status 2>/dev/null | tr '[:upper:]' '[:lower:]' | sed -nE '
    s/^[[:space:]]*wi-?fi is connected( to .*)?$/wifi/p
    s/^[[:space:]]*wifiinfo:.*supplicant state: completed([, ].*)?$/wifi/p
    s/^[[:space:]]*wi-?fi is (disabled|not connected)$/none/p')"
  case "$_station" in
    *wifi*) echo wifi; return ;;
    *none*) echo unknown; return ;;
  esac
  case "$_nt" in connected-wifi) echo wifi ;; vpn) echo vpn ;; *) echo unknown ;; esac
}
