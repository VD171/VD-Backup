#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# A trailing slash must mean the same thing to list, copy and delete, even
# on remotes that preserve empty path components. Keep an absolute root.
repo_prefix() {
  while [ "$1" != / ] && [ "${1%/}" != "$1" ]; do set -- "${1%/}"; done
  printf '%s' "${1:+${1%/}/}vdbackup"
}

# Only user storage may hold local backups. Return one root per line, with
# the same trailing-slash handling as publication, including paths with spaces.
safe_local_dest() {  # <path>; 0 = allowed, 1 = refuse
  case "$1" in *..*|*[[:cntrl:]]*) return 1 ;; esac
  case "$1" in
    /data/media/*|/storage/*|/mnt/media_rw/*|/sdcard/*|/sdcard) return 0 ;;
    *) return 1 ;;
  esac
}
local_dest_roots() {
  for _ldf in "$STATE/dests"/*.json; do
    [ -f "$_ldf" ] || continue
    _ldp="$("$JQ" -er 'select((.type // "local")=="local") | .path // empty' "$_ldf" 2>/dev/null)" || continue
    safe_local_dest "$_ldp" || continue
    printf '%s\n' "$(repo_prefix "$_ldp")"
  done
}
# Map a backup root's user-facing FUSE path to the real mount that root can read directly: the
# /storage/<UUID> (SD/USB) FUSE view stats every entry slowly, while /mnt/media_rw/<UUID> and
# /data/media are the raw mounts. Reads (list/overview/index) use this; refs keep the ORIGINAL
# root string, so ref_root() validation and restore are unchanged. bdir is already /data/media.
direct_root() {   # <root>
  _dr="$1"
  while :; do case "$_dr" in *//*) _dr="${_dr%%//*}/${_dr#*//}" ;; *) break ;; esac; done
  case "$_dr" in
    /sdcard/*) _dr="/data/media/0/${_dr#/sdcard/}" ;;
    /storage/emulated/*) _dr="/data/media/${_dr#/storage/emulated/}" ;;
    /storage/*-*/*) _drt="${_dr#/storage/}"; [ -d "/mnt/media_rw/${_drt%%/*}" ] && _dr="/mnt/media_rw/$_drt" ;;
  esac
  printf '%s' "$_dr"
}

# Validate both timestamp-only legacy versions and newer versions with a nonce.
REPO_STAMP_RE='[0-9]{8}T[0-9]{6}Z(-[a-f0-9]{12})?'
repo_user() {
  case "$1" in ''|0?*|*[!0-9]*) return 1 ;; esac
  [ "$1" -le 21474 ] 2>/dev/null
}
repo_stamp() {
  case "$1" in *[!0-9a-fTZ-]*) return 1 ;; esac
  printf '%s\n' "$1" | grep -Eq "^$REPO_STAMP_RE\$"
}
repo_app_ref() {
  valid_pkg "${1%%/*}" || return 1
  case "$1" in */*_*) ;; *) return 1 ;; esac
  _ra_ver="${1#*/}"
  case "${_ra_ver##*_}" in ''|*[!0-9]*) return 1 ;; esac
  repo_stamp "${_ra_ver%_*}"
}
repo_telegram_name() {
  case "$1" in *__*.vdb.tar) ;; *) return 1 ;; esac
  _rt_name="${1%.vdb.tar}"
  repo_app_ref "${_rt_name%__*}/${_rt_name##*__}"
}
repo_scope() {
  _rs_sum="$(printf '%s/%s' "$1" "$2" | sha256sum)" || return 1
  _rs_sum="${_rs_sum%% *}"
  [ "${#_rs_sum}" = 64 ] && printf '%s' "$_rs_sum"
}

# Return an exact physical leaf. Never recursively remove the caller's string.
repo_resolve() { # ref, active user
  repo_user "$2" || return 1
  case "$1" in *//*|*/|*/./*|*/../*|*[[:cntrl:]]*) return 1 ;; esac
  _rr_internal="$(bdir "$2")"
  case "$1" in
    "$_rr_internal"/*) _rr_root="$_rr_internal" ;;
    *)
      _rr_root="$(ref_root "$1")" || return 1
      case "$_rr_root" in
        /data/media/"$2"/vdbackup|/storage/emulated/"$2"/vdbackup|/storage/*-*/vdbackup|/data/media/"$2"/*/vdbackup|/storage/emulated/"$2"/*/vdbackup|/mnt/media_rw/*/vdbackup|/storage/*-*/*/vdbackup) ;;
        /sdcard/vdbackup|/sdcard/*/vdbackup) [ "$2" = 0 ] || return 1 ;;
        *) return 1 ;;
      esac ;;
  esac
  _rr_rel="${1#"$_rr_root"/}"
  _rr_raw="$(direct_root "$_rr_root")"
  REPO_LEAF="$_rr_raw/$_rr_rel"
  canonical_existing "$REPO_LEAF" && [ -d "$REPO_LEAF" ] || return 1
  _rr_kind=""; _rr_pkg="${_rr_rel%%/*}"; _rr_ver="${_rr_rel#*/}"
  case "$_rr_pkg" in
    .mirror)
      [ "$_rr_root" = "$_rr_internal" ] && [ "${_rr_ver%/*}" = vdbackup ] &&
        valid_pkg "${_rr_ver##*/}" && regular_input "$REPO_LEAF/meta.json" &&
        "$JQ" -es --arg p "${_rr_ver##*/}" 'length==1 and .[0].package.name==$p' "$REPO_LEAF/meta.json" >/dev/null ;;
    .paths)
      case "$_rr_ver" in *[!a-zA-Z0-9._-]*|_*|'') return 1 ;; esac
      _rr_kind=path
      [ "$_rr_root" = "$_rr_internal" ] && [ "${_rr_ver%_*}" != "$_rr_ver" ] && repo_stamp "${_rr_ver##*_}" ;;
    .special) _rr_kind=special; repo_stamp "$_rr_ver" ;;
    .keystore|.adb)
      _rr_kind="${_rr_pkg#.}"
      [ "$_rr_root" = "$_rr_internal" ] && repo_stamp "$_rr_ver" ;;
    *) repo_app_ref "$_rr_rel" ;;
  esac || return 1
  [ "$_rr_pkg" = .mirror ] && return 0
  regular_input "$REPO_LEAF/manifest.json" || return 1
  _rr_enc=false
  if regular_input "$REPO_LEAF/manifest.full.age"; then _rr_enc=true; fi
  _rr_scope="$(repo_scope "$2" "$_rr_pkg")" || return 1
  "$JQ" -es --arg p "$_rr_pkg" --arg u "$2" --arg v "${_rr_ver##*_}" --arg k "$_rr_kind" \
    --arg s "$_rr_scope" --argjson encrypted "$_rr_enc" --arg root "$_rr_root" --arg internal "$_rr_internal" '
    length==1 and (.[0] | .format_version==1 and (.kind//"")==$k and (.encrypted//false)==$encrypted and
      (if $k!="" then
         (if $encrypted and .scope!=null then .scope==$s
          elif (.user_id // .user)==null then $root==$internal
          else ((.user_id // .user)|tostring)==$u end)
       else (.mode=="full" or .mode=="differential") and
         (if $encrypted then .scope==$s or (.scope==null and $root==$internal)
          else .package.name==$p and (.user_id|tostring)==$u and (.package.versionCode|tostring)==$v end) end))' \
    "$REPO_LEAF/manifest.json" >/dev/null 2>&1
}

repo_remove() (
  repo_resolve "$1" "$2" || exit 1
  _rr_parent="${REPO_LEAF%/*}"; _rr_leaf="${REPO_LEAF##*/}"
  cd -P "$_rr_parent" && [ "$(pwd -P)" = "$_rr_parent" ] &&
    [ -d "./$_rr_leaf" ] && [ ! -L "./$_rr_leaf" ] && rm -rf "./$_rr_leaf"
)

# Resolve a selected local destination once, with the same aliases for
# special/config writers and their corresponding list and restore paths.
local_store() ( # destination id, default root
  case "$1" in ''|local) printf '%s' "$2"; exit ;; esac
  dest_id_ok "$1" && regular_input "$STATE/dests/$1.json" || exit 1
  folder="$("$JQ" -er 'select((.type // "local")=="local") | (.path // "") | strings' "$STATE/dests/$1.json")" || exit 1
  case "$folder" in ''|"$2") printf '%s' "$2" ;; *)
    safe_local_dest "$folder" && direct_root "$(repo_prefix "$folder")" || exit 1 ;;
  esac
)
