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
#
#  Command dispatcher called by the WebUI as:
#     ksu.exec("sh $MODDIR/scripts/helper.sh <verb> <base64-json-args>")
#  Prints a single JSON object on stdout. Long operations (backup/restore)
#  are detached (setsid) so closing the WebUI never interrupts them.

d="${0%/*}"; [ "$d" = "$0" ] && d="."; MODDIR="$(cd "$d/.." 2>/dev/null && pwd || echo "${d%/*}")"
. "$MODDIR/scripts/common.sh"   # shared backend SSOT: STATE/BIN/PATH/JQ, jstr/ok/err/jget/cfg/valid_pkg, pm/dumpsys/cmd/fw/exec_ns, sysmount + staging + ABX + audit_line
. "$MODDIR/scripts/login.sh"    # the KeyStore: whose lock a copy belongs to, the folders of its backend
SQLITE="$BIN/sqlite3"
RCL="$BIN/rclone"; [ -x "$RCL" ] || RCL="$STATE/bin/rclone"   # lite: the copy fetched on demand
# rclone is needed and absent: say whether this build can fetch it, so the UI can offer the download
need_rclone() { [ -x "$RCL" ] && return 0
  if [ -f "$MODDIR/etc/cloud_addons.json" ]; then err ERR_CLOUD_FETCHABLE "rclone is not downloaded yet"; else err ERR_NO_CLOUD "rclone is not in this build"; fi; return 1; }

# A remote list/reachability probe must never hang the manager's single-threaded exec queue (a slow
# or unreachable remote would otherwise freeze the app list, icons and navigation). Bound every such
# call with a wall-clock timeout AND run it in init's mount namespace, matching the write path so a
# local/bind-mounted/FUSE repo is listed in the same view it was written in. The WebUI also races
# each call client-side. `timeout` is toybox on Android; fall back to a plain ns-exec without it.
net_ns() {   # <seconds> <cmd...>
  _nsecs="$1"; shift
  if command -v timeout >/dev/null 2>&1; then exec_ns timeout "$_nsecs" "$@"; else exec_ns "$@"; fi
}
# Why a destination did not answer: prints the code the page explains, and logs the tool's first line with the
# addresses taken out, since they may carry a login.
dest_fail() {   # <exit status> <file with the tool's stderr> <destination id>
  _dfe="$(sed -n '/[^[:space:]]/{s#[A-Za-z][A-Za-z0-9+.-]*:/*[^ "]*[/@][^ "]*#<address>#g;p;q;}' "$2" 2>/dev/null | cut -c1-240)"
  case "$1:$(tr 'A-Z' 'a-z' < "$2" 2>/dev/null | head -c 8192)" in
    *'connection refused'*|*'no such host'*|*'network is unreachable'*|*'no route to host'*) _dfc=ERR_DEST_UNREACH ;;
    124:*|137:*|143:*|*'rate limit'*|*ratelimit*|*'timed out'*|*'deadline exceeded'*|*'i/o timeout'*) _dfc=ERR_DEST_TIMEOUT ;;
    12:*|*' 401'*|*unauthorized*|*'wrong password'*) _dfc=ERR_DEST_AUTH ;;
    *' 403'*|*forbidden*|*'permission denied'*|*'access denied'*) _dfc=ERR_DEST_DENIED ;;
    *'dial tcp'*) _dfc=ERR_DEST_UNREACH ;;
    10:*|*' 404'*|*'directory not found'*|*'repository does not exist'*) _dfc=ERR_DEST_PATH ;;
    *) _dfc=ERR_DEST_AUTH ;;
  esac
  audit_line "$(printf '"op":"%s","opid":"%s","detail":"%s"' "$verb" "$(jstr "$3")" "$(jstr "$_dfc (rc $1) $_dfe")")"
  err "$_dfc" "the destination did not answer as expected"
}
# default probe budget (seconds); the WebUI may pass a shorter .timeout on the auto-open path
arg_timeout() { _at="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.timeout // empty' 2>/dev/null)"; case "$_at" in ''|*[!0-9]*|0) _at=30 ;; esac; printf '%s' "$_at"; }
bdir() { case "$1" in ''|*[!0-9]*) set -- 0 ;; esac; printf '/data/media/%s/VDBackup' "$1"; }  # /sdcard/VDBackup per Android user (credential-encrypted)
# A backup sent to a local destination lives at that destination, not duplicated in the internal
# store (destination-authoritative): the user picks a local dest to keep the backup OFF
# internal storage, so keeping an internal copy would defeat that and waste the space. list/restore/
# delete therefore look in every backup root. local_dest_roots echoes each configured local
# destination root ($path/vdbackup); backup_roots prepends the internal store for a user. Dest paths
# are validated storage locations (safe_local_dest in worker.sh), no spaces.
local_dest_roots() {
  _ldj="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
  for _ldf in "$STATE/dests"/*.json; do
    [ -f "$_ldf" ] || continue
    [ "$("$_ldj" -r '.type // "local"' "$_ldf" 2>/dev/null)" = local ] || continue
    _ldp="$("$_ldj" -r '.path // empty' "$_ldf" 2>/dev/null)"
    case "$_ldp" in ''|null|*..*) continue ;; esac
    printf '%s/vdbackup\n' "$_ldp"
  done
}
backup_roots() { printf '%s\n' "$(bdir "$1")"; local_dest_roots; }   # <user>; one backup root per line
mirror_roots() {   # <user>; "<destination id><tab><root>" for each place that can hold Mirrors
  printf 'local\t%s\n' "$(bdir "$1")/.mirror/vdbackup"
  for _mrf in "$STATE/dests"/*.json; do
    [ -f "$_mrf" ] || continue
    "$BIN/jq" -r --arg u "$1" 'select((.type // "local") == "local" and ((.path // "") | (length > 0 and (contains("..") | not))))
      | "\(.id)\t\(.path)/vdbackup\(if $u == "0" then "" else "/.user" + $u end)"' "$_mrf" 2>/dev/null
  done; }
mirror_parts() { for _mpc in data data_de external obb media apk; do [ -d "$1/$_mpc" ] && printf '%s ' "$_mpc"; done; }   # <folder>; what a Mirror there holds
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
# Echo the backup root a ref sits under, the internal store or a configured local destination -
# or nothing if the ref is under no known root. `..` is refused first, so a ref can never traverse
# out of its root. Used to scope delete and to validate backup-info. Space-safe (read -r).
ref_root() {   # <ref>
  case "$1" in
    *..*) return 1 ;;
    /data/media/*/VDBackup/*) printf '%s' "$1" | sed -E 's#(/data/media/[0-9]+/VDBackup)/.*#\1#'; return 0 ;;
  esac
  while IFS= read -r _rr; do
    [ -n "$_rr" ] || continue
    case "$1" in "$_rr"/*) printf '%s' "$_rr"; return 0 ;; esac
  done <<EOF
$(local_dest_roots)
EOF
}
# Secrets (remote credentials, the age keypair, the rclone config) live on CREDENTIAL-
# ENCRYPTED storage, locked until the user's first unlock (BFU), NOT in /data/adb which is
# device-encrypted and readable before first unlock. Scheduled backups never need them
# earlier: app data (/data/data, /data/app) is itself CE-locked before first unlock, so a
# pre-unlock backup could read nothing anyway. secrets_init MOVES any legacy secrets out of
# the DE tree permanently (historical installs kept them in /data/adb). See docs/SECURITY.md.
SECRETS=/data/misc_ce/0/vdbackup
ce_ready() { [ "$(getprop sys.user.0.ce_available)" = true ]; }
secrets_init 2>/dev/null
export RCLONE_CONFIG="$SECRETS/rclone.conf"
[ -f "$MODDIR/etc/curl-ca.sh" ] && . "$MODDIR/etc/curl-ca.sh"

# Listing fields for a backup dir. A plaintext backup exposes them in manifest.json; an
# encrypted one keeps the real manifest sealed in manifest.full.age (passphrase) and the few
# listing fields in a device-key stub, so the WebUI lists fast WITHOUT the passphrase while an
# attacker holding only the files sees neither. If the device key cannot open the stub (a backup
# moved here from another device), fall back to a "locked" shape: the package from the path (the one
# residual), no label/icon, it still restores with the passphrase. Echoes one compact JSON object:
# {package,label,icon,versionName,versionCode,created_at,mode,types,encrypted,locked}.
backup_listing() {
  _bl_ref="$1"; _bl_m="$_bl_ref/manifest.json"
  if [ -f "$_bl_ref/manifest.full.age" ]; then
    _bl_s="$("$BIN/age" -d -i "$SECRETS/keys/age.key" "$_bl_ref/stub.dev.age" 2>/dev/null)"
    if [ -n "$_bl_s" ]; then
      printf '%s' "$_bl_s" | "$JQ" -c '{package:.package.name, label:(.package.label // .package.name),
        icon:(.package.icon // ""), versionName:(.package.versionName // ""), versionCode:(.package.versionCode // 0),
        created_at:.created_at, mode:.mode, types:(.types // []), keystore_secrets:(.keystore_secrets // false), keystore_backend:(.keystore_backend // null), encrypted:true, locked:false}' 2>/dev/null
    else
      _bl_pkg="$(basename "$(dirname "$_bl_ref")")"
      "$JQ" -c -n --arg pkg "$_bl_pkg" --slurpfile mm "$_bl_m" \
        '{package:$pkg, label:$pkg, icon:"", versionName:"", versionCode:0,
          created_at:($mm[0].created_at // null), mode:($mm[0].mode // "full"), types:[], keystore_secrets:false, keystore_backend:null, encrypted:true, locked:true}' 2>/dev/null
    fi
  else
    "$JQ" -c '{package:.package.name, label:(.package.label // .package.name),
      icon:(.package.icon // ""), versionName:.package.versionName, versionCode:.package.versionCode,
      created_at:.created_at, mode:.mode, types:[.items[].type], keystore_secrets:(.summary.keystore_secrets // false), keystore_backend:(.summary.keystore_backend // null), encrypted:false, locked:false}' "$_bl_m" 2>/dev/null
  fi
}

# Reveal: decrypt the full manifest of an encrypted backup with the passphrase, so the info
# panel can show the sealed details (permissions/items/device) on demand WITHOUT restoring. age reads
# the passphrase from a controlling terminal, so it runs under a pty (`script`), like worker.sh.
# Decrypts to a FILE (not a command substitution, which strips the trailing newline and breaks the
# sha check against the recorded one); echoes the temp path, empty on wrong passphrase/failure.
export SHELL=/system/bin/sh   # script(1) runs its command through $SHELL; its built-in fallback path does not exist on most devices
SCRIPTB="$(command -v "$BIN/script" 2>/dev/null || command -v script || echo script)"
dec_mani_pw() {   # <passphrase> <age-file> ; decrypts to a temp file, echoes its path (empty on failure)
  _dpw="$STATE/staging/reveal.$$"; mkdir -p "$STATE/staging" 2>/dev/null
  printf '%s\n' "$1" | AGE_BIN="$BIN/age" AGE_IN="$2" AGE_OUT="$_dpw" "$SCRIPTB" -qec 'exec "$AGE_BIN" -d -o "$AGE_OUT" "$AGE_IN"' /dev/null >/dev/null 2>&1
  [ -s "$_dpw" ] && printf '%s' "$_dpw" || { rm -f "$_dpw"; return 1; }
}
# Listing metadata for a special/path/adb backup dir (like backup_listing, but generic, these
# have no app label/icon). Plaintext -> the manifest; encrypted -> the device-key stub (fast, no
# passphrase); moved here from another device -> the thin marker + locked:true (fields stay hidden).
read_meta() {
  _rm="$1"
  if [ -f "$_rm/manifest.full.age" ]; then
    _rs="$("$BIN/age" -d -i "$SECRETS/keys/age.key" "$_rm/stub.dev.age" 2>/dev/null)"
    if [ -n "$_rs" ]; then printf '%s' "$_rs" | "$JQ" -c '. + {encrypted:true, locked:false}' 2>/dev/null
    else "$JQ" -c '{created_at, kind, mode} + {encrypted:true, locked:true}' "$_rm/manifest.json" 2>/dev/null; fi
  else
    "$JQ" -c '. + {encrypted:false, locked:false}' "$_rm/manifest.json" 2>/dev/null
  fi
}

mkdir -p "$LOGS"

# jstr/ok/err/new_opid come from common.sh (shared backend SSOT)
# KeyStore/KeyMint backend signature (mirror of worker.sh): names + versions of the keystore-spoofing
# backends present, which wrap app KeyStore keys. Switching it invalidates keys minted under the old
# one. Used by the keystore-info verb and the backup listing so the UI can show what secrets depend on.
keystore_backend() {
  _kb=""
  [ -d /data/adb/modules/teesim ] && [ ! -f /data/adb/modules/teesim/disable ] \
    && _kb="teesim:$(sed -n 's/^versionCode=//p' /data/adb/modules/teesim/module.prop 2>/dev/null)"
  { [ -d /data/adb/tricky_store ] || [ -d /data/adb/modules/tricky_store ]; } && _kb="${_kb:+$_kb+}trickystore"
  { [ -e /data/misc/keystore/omk/config.toml ] || [ -d /data/adb/modules/omk ]; } && _kb="${_kb:+$_kb+}omk"
  [ -n "$_kb" ] || _kb=stock
  printf '%s' "$_kb"
}
# restic REST repo: http(s)://[user:pass@]host/path, rest: prefix optional. The login moves to
# RESTIC_REST_USERNAME/PASSWORD (restic >= 0.17): special chars work as typed, never in argv.
restic_repo() {   # <repo> ; sets RREPO, exports/unsets the REST credentials
  RREPO="$(printf '%s' "$1" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
  unset RESTIC_REST_USERNAME RESTIC_REST_PASSWORD
  case "$RREPO" in http://*|https://*) RREPO="rest:$RREPO" ;; esac
  case "$RREPO" in rest:http://*@*|rest:https://*@*) : ;; *) return 0 ;; esac
  _rr="${RREPO#rest:}"; _rs="${_rr%%://*}"; _rr="${_rr#*://}"
  _ru="${_rr%@*}"; _rr="${_rr##*@}"   # last @: the password may contain @ or /
  RREPO="rest:$_rs://$_rr"
  case "$_ru" in *:*) _rp="${_ru#*:}"; _ru="${_ru%%:*}" ;; *) _rp="" ;; esac
  RESTIC_REST_USERNAME="$(pct_dec "$_ru")"; RESTIC_REST_PASSWORD="$(pct_dec "$_rp")"
  export RESTIC_REST_USERNAME RESTIC_REST_PASSWORD
}
pct_dec() {   # <s> ; decodes %HH escapes, the rest is kept as typed
  _pi="$1"; _po=""
  while :; do
    case "$_pi" in *%[0-9A-Fa-f][0-9A-Fa-f]*) : ;; *) break ;; esac
    _pp="${_pi%%%[0-9A-Fa-f][0-9A-Fa-f]*}"; _pi="${_pi#"$_pp"%}"
    _ph="${_pi%"${_pi#??}"}"; _pi="${_pi#??}"
    _po="$_po$_pp$(printf '%b' "\\0$(printf '%03o' "$((0x$_ph))")")"
  done
  printf '%s' "$_po$_pi"
}

# --- detach a long operation (survives WebUI close) ---------------------
# Every script here is started through "sh": an update from the feed may leave it without the execute permission.
detach() {               # detach <opid> <worker-verb> <b64args>
  opid="$1"; wverb="$2"; wargs="$3"
  # never spawn on an empty or garbage opid: it would write progress-.json and orphan a
  # worker the UI can never track. opids come from new_opid() (op-<epoch>-<pid>).
  case "$opid" in ''|*[!A-Za-z0-9._-]*) return 1 ;; esac
  # seed a concrete progress state so the UI shows "starting" instantly instead of
  # an empty file (the worker overwrites it with the first real phase right away).
  printf '{"opid":"%s","percent":0,"phase":"starting","item":"","done":false}\n' "$opid" > "$LOGS/progress-$opid.json"
  : > "$STATE/apply.busy"   # VDLU apply-busy, set before the worker exists: defers the updater's file swap while this op runs; worker cleanup() drops it
  setsid nohup sh "$MODDIR/scripts/worker.sh" "$wverb" "$opid" "$wargs" \
      >"$LOGS/$opid.out" 2>&1 </dev/null &
  # The worker records its own pid and birth: $! is the pid of setsid, and some toybox versions (0.8.3, Android 11)
  # always fork there and leave a dead one behind. Wait for the record, so a cancel right after the start finds the operation.
  _dw=0
  while [ ! -s "$LOGS/$opid.pid" ] && [ "$_dw" -lt 25 ]; do
    grep -q '"done": *true' "$LOGS/progress-$opid.json" 2>/dev/null && break
    sleep 0.2; _dw=$((_dw + 1))
  done
  return 0
}

# apk paths of an app installed for ANY user: without --user, pm answers for user 0 only
pkg_paths() {
  for _ppu in 0 $(pm list users 2>/dev/null | sed -n 's/.*UserInfo{\([0-9][0-9]*\):.*/\1/p'); do
    _ppo="$(pm path --user "$_ppu" "$1" 2>/dev/null | sed -n 's/^package://p')"
    [ -n "$_ppo" ] && { printf '%s\n' "$_ppo"; return 0; }
  done
  return 1
}

# The privileged permissions an app asks for, read from every APK of it: a split can ask for more than the base. Fails
# when one cannot be read, because a short list stops the device from booting where the list is enforced.
privapp_perms() {   # <package> <output file> ; APK paths on stdin
  : > "$2.a"; _prn=0; _prok=1
  while IFS= read -r _pra; do
    [ -n "$_pra" ] || continue
    if apk_manifest "$_pra" > "$2.m" </dev/null; then sed -n 's/^perm //p' "$2.m" >> "$2.a"; _prn=$((_prn+1)); else _prok=0; fi
  done
  sort -u "$2.a" > "$2"; rm -f "$2.a" "$2.m"
  [ "$_prok" = 1 ] && [ "$_prn" -gt 0 ] || { rm -f "$2"; return 1; }
}

# call the Drive companion synchronously (list/delete/check are quick): drive_hcmd <op> [-e k v...]
# -> prints the companion's result JSON, or a failure JSON on timeout/missing companion. The companion
# runs as its own app uid and writes the result into its own sandbox, which root reads back.
drive_hcmd() {
  _dop="$1"; shift
  _dcp="ru.vd171.vdbackup"
  pm path "$_dcp" >/dev/null 2>&1 || { printf '{"ok":false,"code":"ERR_COMPANION"}\n'; return 1; }
  companion_sync pm
  _ddrv="/data/data/$_dcp/files"; _dau="$(stat -c %u "/data/data/$_dcp" 2>/dev/null)"
  mkdir -p "$_ddrv" 2>/dev/null
  case "$_dau" in ''|*[!0-9]*) : ;; *) chown "$_dau:$_dau" "$_ddrv" 2>/dev/null ;; esac
  restorecon "$_ddrv" 2>/dev/null
  _dres="$_ddrv/h.$$.$_dop"; rm -f "$_dres" "$_dres.done"
  env -u LD_LIBRARY_PATH -u LD_PRELOAD /system/bin/am start-foreground-service \
    -n "$_dcp/.DriveCommandService" -e op "$_dop" "$@" -e result "$_dres" >/dev/null 2>&1
  _di=0; while [ ! -f "$_dres.done" ] && [ "$_di" -lt 120 ]; do sleep 1; _di=$((_di+1)); done
  if [ -f "$_dres.done" ]; then cat "$_dres"; rm -f "$_dres" "$_dres.done"
  else rm -f "$_dres" "$_dres.done"; printf '{"ok":false,"code":"ERR_DRIVE_TIMEOUT"}\n'; fi
}

# Keep the state dir from growing without bound: drop long-finished per-op files, cap the
# audit trail, and evict stale icons. Safe to call anytime (boot, periodically); never
# touches config/jobs/dests/creds/keys or the backups themselves.
log_prune() {
  find "$LOGS" -maxdepth 1 -type f \( -name 'progress-*.json' -o -name '*.out' -o -name '*.pid' -o -name '*.start' \) \
       -mtime +7 -exec rm -f {} + 2>/dev/null
  if [ -f "$LOGS/audit.jsonl" ]; then
    _al="$(wc -l < "$LOGS/audit.jsonl" 2>/dev/null)"; case "$_al" in ''|*[!0-9]*) _al=0 ;; esac
    [ "$_al" -gt 5000 ] && { tail -n 5000 "$LOGS/audit.jsonl" > "$LOGS/audit.jsonl.tmp" 2>/dev/null \
        && mv "$LOGS/audit.jsonl.tmp" "$LOGS/audit.jsonl"; }
  fi
  find "$STATE/iconcache" -maxdepth 1 -type f -name '*.png' -mtime +30 -exec rm -f {} + 2>/dev/null
  rm -f "$STATE/staging/authorize.pgid" 2>/dev/null
}

# --- scheduling helpers -------------------------------------------------
# Schedule format stored as jobs/<id>.json: a "cron" keyword giving the base
# period plus an optional "at" wall-clock time "HH:MM".
#   hourly           every hour (interval only)
#   daily            every 24h, or once/day at "at" when set
#   weekly           every 7d,  or once/week at "at" when set
#   "HH:MM" as cron  shorthand for daily at that time
# Without "at": DUE when now-last_run >= period. With "at": the latest HH:MM that has already come (today's, or
# yesterday's while today's is still ahead) is DUE once, when nothing ran since. So a time near midnight, or one missed
# with the phone asleep, still gets its run. "since" is when the job was saved: an hour already gone by then waits for
# the next day. OCC_BACK=1 = the occurrence is yesterday's.
strip0() { _v="$1"; while [ -n "$_v" ] && [ "${_v#0}" != "$_v" ]; do _v="${_v#0}"; done; [ -n "$_v" ] || _v=0; printf '%s' "$_v"; }

is_due() {
  _cron="$1"; _at="$2"; _last="$3"; _now="$4"; _since="${5:-0}"; OCC_BACK=0
  [ "$_last" -le "$_now" ] || _last=0   # it ran while the clock was ahead: that date must not hold the job back
  case "$_cron" in [0-9][0-9]:[0-9][0-9]) _at="$_cron"; _cron=daily ;; esac
  case "$_cron" in
    hourly) [ $(( _now - _last )) -ge 3600 ]; return $? ;;
    weekly) _period=604800 ;;
    *)      _period=86400 ;;
  esac
  if [ -n "$_at" ] && [ "$_at" != null ]; then
    _h="$(strip0 "${_at%%:*}")"; _m="$(strip0 "${_at#*:}")"
    _secs=$(( $(strip0 "$(date +%H)") * 3600 + $(strip0 "$(date +%M)") * 60 + $(strip0 "$(date +%S)") ))
    _sched=$(( _now - _secs + _h * 3600 + _m * 60 ))
    [ "$_now" -ge "$_sched" ] || { _sched=$(( _sched - 86400 )); OCC_BACK=1; }
    [ "$_last" -lt "$_sched" ] && [ "$_since" -le "$_sched" ] || return 1
    # weekly: half a day of slack, so a run that started late does not push the next one to the day after
    [ "$_period" = 86400 ] || [ $(( _sched - _last )) -ge $(( _period - 43200 )) ]
    return $?
  fi
  [ $(( _now - _last )) -ge "$_period" ]
}

# Retention: keep the newest <keep> backups under backups/<pkg>, delete the
# rest. Backup dir names are UTC timestamps, so reverse lexical sort is
# newest-first. Only ever removes paths under the backups dir (delete-backup
# guard). Echoes one "pkg/dir" line per pruned backup.
prune_pkg() {                                    # <user> <pkg> <keep>
  _bk="$(bdir "$1")"; shift
  case "$1" in ''|*..*|*/*) return 0 ;; esac    # never let a crafted package name escape the backups dir
  _d="$_bk/$1"; [ -d "$_d" ] || return 0
  _keep="$2"; case "$_keep" in ''|*[!0-9]*) _keep=5 ;; esac
  [ "$_keep" -ge 1 ] || return 0   # keep<1 prunes NOTHING: never wipe every backup (a 0 must not delete the one just made)
  _n=0
  # a Full that a surviving Differential depends on must never be pruned, or the differential becomes
  # unrestorable. Collect the base dirs referenced by differential backups and treat them as pinned.
  _bases=" "
  for _sub in $(ls -1 "$_d" 2>/dev/null); do
    _bm="$_d/$_sub/manifest.json"; [ -f "$_bm" ] || continue
    _bref="$("$JQ" -r 'select(.mode=="differential") | .base // empty' "$_bm" 2>/dev/null)"
    [ -n "$_bref" ] && _bases="$_bases$_bref "
  done
  # only finished backups count and get pruned: a dir without manifest.json is a backup still
  # being written (or one that failed), and must neither push a good one out nor be deleted.
  for _sub in $(ls -1 "$_d" 2>/dev/null | sort -r); do
    [ -s "$_d/$_sub/manifest.json" ] || continue
    # a pinned backup is exempt from retention: it never counts toward <keep> nor is deleted, so a
    # user can keep a known-good backup forever while newer ones still rotate (a `.pinned` marker
    # file in the backup dir, set via pin-set; it travels with the backup on export/import).
    [ -f "$_d/$_sub/.pinned" ] && continue
    case "$_bases" in *" $_sub "*) continue ;; esac   # a Full still referenced by a differential is pinned-by-dependency
    _n=$(( _n + 1 ))
    [ "$_n" -gt "$_keep" ] || continue
    case "$_d/$_sub" in
      "$_bk/"*) rm -rf "$_d/$_sub" && printf '%s/%s\n' "$1" "$_sub" ;;
    esac
  done
}

# Auto-backup observer: when enabled in config, each scheduler tick compares the
# installed user apps (package + versionCode) against the last-seen snapshot and
# backs up any app that is new or whose versionCode changed. The first run only
# seeds the snapshot (never mass-backs-up an existing device). Honors the blocklist.
# Framework-free degradation: without the dex helper only new installs are seen
# (no versionCode), so updates are missed but installs still trigger.
# An answer that failed writes nothing: taken as "no apps", it would make the next good one look like every app was new.
# write the current non-system user apps as {pkg:versionCode} JSON to <outfile> (dex gives the
# real versionCode; the pm fallback gives 0). Shared by the auto-backup scan and its seed.
autobackup_snapshot() {   # <jq> <user> <outfile>
  if [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
    LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" /system/bin \
      ru.vd171.vdbackup.Helper list-apps "$2" 2>/dev/null \
      | "$1" -c 'select(.ok == true and ((.apps // []) | length) > 0) | [.apps[]? | select(.system|not) | {(.package): (.versionCode // 0)}] | add // {}' > "$3" 2>/dev/null
  else
    [ -n "$(pm list packages --user "$2" 2>/dev/null | head -1)" ] && pm list packages -3 --user "$2" 2>/dev/null | sed 's/^package://' \
      | "$1" -R -s 'split("\n")|map(select(length>0))|map({(.):0})|add // {}' > "$3" 2>/dev/null
  fi
}
# seed the auto-backup baseline from the apps installed right now, if not already seeded. The
# scan only seeds on its first tick (up to one INTERVAL after the toggle), so an app installed in
# that window was baked into the baseline and never backed up; config-set calls this the moment
# auto-backup is enabled so the baseline is the state at enable-time and later installs are caught.
seed_autobackup() {   # <jq> <user>
  _sseen="$STATE/autobackup_seen.json"; [ -f "$_sseen" ] && return 0
  _scur="$STATE/staging/abseed.$$.json"; mkdir -p "$STATE/staging"
  autobackup_snapshot "$1" "${2:-0}" "$_scur"
  [ -s "$_scur" ] && { cp "$_scur" "$_sseen"; chmod 600 "$_sseen"; }; rm -f "$_scur"
}
auto_backup_scan() {                              # <jq> <now>; echoes the detached opid
  _jq="$1"; _now="$2"
  [ -f "$STATE/config.json" ] || return 0
  _on="$("$_jq" -r '.auto_backup // false' "$STATE/config.json" 2>/dev/null)"
  [ "$_on" = true ] || return 0
  _mode="$("$_jq" -r '.auto_backup_mode // .default_mode // "full"' "$STATE/config.json")"
  _dest="$("$_jq" -r '.auto_backup_dest // .default_dest // "local"' "$STATE/config.json")"
  _keep="$("$_jq" -r '.auto_backup_keep // 5' "$STATE/config.json")"; case "$_keep" in ''|*[!0-9]*) _keep=5 ;; esac
  _u="$("$_jq" -r '.user // 0' "$STATE/config.json")"; case "$_u" in ''|*[!0-9]*) _u=0 ;; esac
  _seen="$STATE/autobackup_seen.json"
  _cur="$STATE/staging/autobackup_cur.$$.json"; mkdir -p "$STATE/staging"
  autobackup_snapshot "$_jq" "$_u" "$_cur"
  [ -s "$_cur" ] || { rm -f "$_cur"; return 0; }
  if [ ! -f "$_seen" ]; then cp "$_cur" "$_seen"; chmod 600 "$_seen"; rm -f "$_cur"; return 0; fi   # seed only
  # packages whose vc is new or changed vs the snapshot, minus the blocklist
  # what a restore of ours installed is not a new version: skipped once, and one still running waits for the next look
  for _aof in "$STATE/auto_own"/*; do
    [ -f "$_aof" ] || continue; _aop="${_aof##*/}"; [ "${_aop%%.*}" = "$_u" ] || continue; _aop="${_aop#*.}"; _aov="$(cat "$_aof")"
    if [ $(( _now - $(stat -c %Y "$_aof") )) -gt 86400 ]; then rm -f "$_aof"; continue; fi
    _aoc="$("$_jq" -r --arg p "$_aop" '.[$p] // empty' "$_cur")"
    if [ -z "$_aov" ]; then
      "$_jq" -c --arg p "$_aop" --slurpfile s "$_seen" 'if ($s[0] // {})[$p] == null then del(.[$p]) else .[$p] = $s[0][$p] end' "$_cur" > "$_cur.n" && mv -f "$_cur.n" "$_cur"
    elif [ -n "$_aoc" ] && { [ "$_aoc" = "$_aov" ] || [ "$_aoc" = 0 ]; }; then
      "$_jq" -c --arg p "$_aop" --slurpfile c "$_cur" '.[$p] = $c[0][$p]' "$_seen" > "$_seen.n" && mv -f "$_seen.n" "$_seen" && rm -f "$_aof"
    fi
  done
  _changed="$("$_jq" -r --slurpfile seen "$_seen" '
      ($seen[0] // {}) as $s | to_entries
      | map(select(($s[.key] // null) != .value)) | .[].key' "$_cur" 2>/dev/null)"
  # one backup-batch op for all of them (one worker, apps in sequence, as backup-batch was built
  # for); the worker prunes each app to <keep> after its backup succeeds.
  _opid="$(new_opid)-auto"; _pkgs=""
  for _pkg in $_changed; do
    valid_pkg "$_pkg" || continue
    "$_jq" -e --arg p "$_pkg" '((.blocklist // []) | index($p)) != null' "$STATE/config.json" >/dev/null 2>&1 && continue
    _pkgs="$_pkgs$_pkg
"
    printf '{"ts":"%s","op":"auto-backup","opid":"%s","package":"%s"}\n' \
      "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$_opid")" "$(jstr "$_pkg")" >> "$LOGS/audit.jsonl"
  done
  if [ -n "$_pkgs" ]; then
    _j="$(printf '%s' "$_pkgs" | "$_jq" -R -s -c --argjson u "$_u" --arg m "$_mode" --arg d "$_dest" --argjson k "$_keep" \
        '{packages:(split("\n")|map(select(length>0))),user:$u,mode:$m,dest:$d,items:["apk","data","data_de","obb","external","media"],auto:true,keep:$k}')"
    detach "$_opid" backup-batch "$(printf '%s' "$_j" | base64 | tr -d '\n')"
    printf '%s\n' "$_opid"
  fi
  cp "$_cur" "$_seen"; chmod 600 "$_seen"; rm -f "$_cur"
}

# resolve a schedule job's target packages: explicit list (.packages), single (.package),
# or every user-3 app (.all), always minus the blocklist. Echoes one package per line.
job_targets() {                                   # <jq> <jobfile> [user]
  _jq="$1"; _jf="$2"; _ju="$3"
  [ -n "$_ju" ] || _ju="$("$_jq" -r '.user // 0' "$_jf" 2>/dev/null)"; case "$_ju" in ''|*[!0-9]*) _ju=0 ;; esac
  if [ "$("$_jq" -r '.all // false' "$_jf" 2>/dev/null)" = true ]; then
    pm list packages -3 --user "$_ju" 2>/dev/null | sed 's/^package://'
  else
    "$_jq" -r '([(.package // empty)] + (.packages // [])) | .[] | select(. != "")' "$_jf" 2>/dev/null
  fi | while IFS= read -r _p; do
    case "$_p" in ''|*..*|*/*|*' '*) continue ;; esac
    "$_jq" -e --arg p "$_p" '((.blocklist // []) | index($p)) != null' "$STATE/config.json" >/dev/null 2>&1 && continue
    printf '%s\n' "$_p"
  done
}

# Resolve a scheduled job's target users. ".users":"all" expands to every present user id at run
# time, so a work profile added after the job was saved is still covered; an array of ids uses
# exactly those; a job with neither falls back to the legacy single .user (default 0). The tick
# runs one backup per resolved user, so a job can cover the owner and a work profile together.
job_users() {                                     # <jq> <jobfile>
  _jq="$1"; _jf="$2"
  _present="$(pm list users 2>/dev/null | sed -n 's/.*UserInfo{\([0-9][0-9]*\):.*/\1/p')"
  _um="$("$_jq" -r 'if (.users=="all") then "all" elif ((.users|type)=="array") then "list" else "legacy" end' "$_jf" 2>/dev/null)"
  case "$_um" in
    all)  _raw="$_present" ;;
    list) _raw="$("$_jq" -r '.users[]? | select((type=="number") or ((type=="string") and test("^[0-9]+$"))) | tostring' "$_jf" 2>/dev/null)" ;;
    *)    _raw="$("$_jq" -r '(.user // 0) | tostring' "$_jf" 2>/dev/null)" ;;
  esac
  # keep only users that exist right now, so a wrong or not-yet-created id (e.g. a work profile added
  # later) never launches a doomed backup; when none exist the tick just retries on a later heartbeat.
  for _u in $_raw; do printf '%s\n' "$_present" | grep -qxF "$_u" && printf '%s\n' "$_u"; done
}
android_users() { pm list users 2>/dev/null | sed -n 's/.*UserInfo{\([0-9][0-9]*\):.*/\1/p'; }
# A local destination keeps the backups of every Android user together. These are the ones under <root> that belong to
# another user of this device, one folder per line.
foreign_backups() {   # <user> <root, as direct_root gives it>
  _fbu="$(android_users | grep -vx "$1" | tr '\n' '|')"; _fbu="${_fbu%"|"}"; [ -n "$_fbu" ] || return 0
  find "$2" -mindepth 3 -maxdepth 3 -name manifest.json -exec grep -lE "\"user_id\": *($_fbu)([^0-9]|\$)" {} + 2>/dev/null | sed 's#/manifest\.json$##'
}
# A schedule for a Mirror while encryption is on: every run is refused, unless it was saved as one that goes unencrypted.
mirror_enc_blocked() {   # <config> ; the job on stdin, true or false on stdout
  "$BIN/jq" -r --slurpfile c "$1" '($c[0] // {}) as $c
    | def on(k): (if (.[k] | type) == "boolean" then .[k] else $c[k] end) == true;
    (.action // "backup") == "backup" and .mode == "mirror" and (on("encrypt_data") or on("encrypt_apk"))' 2>/dev/null; }
# newest backup ref (dir holding manifest.json) for a package, for restore jobs. Restoring writes to the user the backup
# was made from, so only that user's own count. One that does not say whose it is counts in the user's own folder, or
# when the device has a single user.
latest_ref() {                                    # <user> <pkg>; the newest one, wherever it is kept
  _lb=""; _lr=""; _lone=0; [ "$(android_users)" = "$1" ] && _lone=1
  for _lroot in $(backup_roots "$1"); do
    for _c in $(ls -1 "$(direct_root "$_lroot")/$2" 2>/dev/null | sort -r); do
      [ -f "$(direct_root "$_lroot")/$2/$_c/manifest.json" ] || continue
      _low="$("$BIN/jq" -r '.user_id // empty' "$(direct_root "$_lroot")/$2/$_c/manifest.json" 2>/dev/null)"
      case "$_low" in "$1") : ;; '') [ "$_lroot" = "$(bdir "$1")" ] || [ "$_lone" = 1 ] || continue ;; *) continue ;; esac
      if [ -z "$_lb" ] || [ "$(printf '%s\n%s\n' "$_lb" "$_c" | sort | tail -1)" != "$_lb" ]; then _lb="$_c"; _lr="$_lroot/$2/$_c"; fi
      break
    done
  done
  [ -n "$_lr" ] && printf '%s\n' "$_lr"; return 0
}

# --- scheduler gate probes (used by scheduler-tick; scheduler-launched ops only) ----
sched_is_wifi() { [ "$(dumpsys connectivity 2>/dev/null | net_kind)" = wifi ]; }
# charging now? dumpsys battery: any power source, or status charging(2)/full(5).
sched_charging() {
  _sb="$(dumpsys battery 2>/dev/null)"
  case "$_sb" in
    *"AC powered: true"*|*"USB powered: true"*|*"Wireless powered: true"*|*"Dock powered: true"*) return 0 ;;
  esac
  case "$(printf '%s' "$_sb" | sed -n 's/.*status: \([0-9][0-9]*\).*/\1/p' | head -1)" in 2|5) return 0 ;; esac
  return 1
}
# battery level 0-100; an unknown reading returns 100 so it never blocks.
sched_batt_level() {
  _sl="$(dumpsys battery 2>/dev/null | sed -n 's/.*level: \([0-9][0-9]*\).*/\1/p' | head -1)"
  case "$_sl" in ''|*[!0-9]*) printf '100' ;; *) printf '%s' "$_sl" ;; esac
}
# any thermal zone at/above its own critical/hot trip (or an 85C fallback)? Robust
# across ROMs: unreadable/non-numeric zones are no constraint.
sched_too_hot() {
  for _tz in /sys/class/thermal/thermal_zone*/temp; do
    [ -r "$_tz" ] || continue
    _tzv="$(cat "$_tz" 2>/dev/null)"; case "$_tzv" in ''|*[!0-9]*) continue ;; esac
    # Ignore bogus sensors: a connector/USB NTC idles at a ~125C sentinel (not real heat), and
    # nothing below 60C is an overheat however low its own trip sits.
    { [ "$_tzv" -ge 120000 ] || [ "$_tzv" -lt 60000 ]; } && continue
    _tzc=85000; _tzd="${_tz%/temp}"
    for _tp in "$_tzd"/trip_point_*_type; do
      [ -r "$_tp" ] || continue
      case "$(cat "$_tp" 2>/dev/null)" in
        critical|hot)
          _tpv="$(cat "${_tp%_type}_temp" 2>/dev/null)"
          case "$_tpv" in ''|*[!0-9]*) ;; *) _tzc="$_tpv"; break ;; esac ;;
      esac
    done
    [ "$_tzv" -ge "$_tzc" ] && return 0
  done
  return 1
}

# The shared fleet mount module (SMMOD/SMLOCK) and its helpers - _sysmount_seed/_meta/
# _collision/_prune_if_empty and the cross-tool lock _sysmount_lock/_unlock - come from
# common.sh (shared backend SSOT). _sysmount_collision now echoes "<by> <sub>" + rc 0 on a hit.

# One entry of a JSON list. An empty one (a file that could not be read) is left out: printing its comma would
# make the whole list unreadable, and every backup in it would vanish from the screen.
row() { [ -n "$1" ] || return 0; case "$1" in *"
"*) return 0 ;; esac; [ "$first" = 1 ] || printf ','; first=0; printf '%s' "$1"; }

# A passphrase is stored whole or not at all: an empty file would count as set and break every encrypted backup.
pass_put() {   # <file under creds> <passphrase>
  _ppf="$SECRETS/creds/${1:?}"; ( umask 077; printf '%s' "$2" > "$_ppf.new" ) 2>/dev/null
  if [ "$(cat "$_ppf.new" 2>/dev/null)" = "$2" ] && chmod 600 "$_ppf.new" && mv -f "$_ppf.new" "$_ppf"; then return 0; fi
  rm -f "$_ppf.new"; err ERR_CONFIG_WRITE "could not store the passphrase"; return 1; }

verb="$1"; ARGS_B64="$2"
JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"   # global default; some verbs still redefine it locally

case "$verb" in

  ping)
    # crypto_ok: passphrase encryption needs the bundled `age` AND a pty helper (`script`).
    # A stale/partial install missing `script` cannot encrypt or decrypt; surface that at
    # load so the UI can warn before the user tries, instead of a late generic failure.
    _cok=false
    { [ -x "$BIN/age" ] || command -v age >/dev/null 2>&1; } \
      && { [ -x "$BIN/script" ] || command -v script >/dev/null 2>&1; } && _cok=true
    # the schedules stopped (the process was killed): opening the WebUI starts them again. It starts nothing twice.
    _lp="$(cat "$LOGS/scheduler.loop.pid" 2>/dev/null)"
    if [ ! -e "$MODDIR/disable" ] && { [ -z "$_lp" ] || ! kill -0 "$_lp" 2>/dev/null; }; then
      (setsid sh "$MODDIR/service.sh" --live </dev/null >/dev/null 2>&1 &); fi
    ok "\"version\":\"$(sed -n 's/^version=//p' "$MODDIR/module.prop")\",\"abi\":\"$abi\",\"crypto_ok\":$_cok" ;;

  log-prune)
    log_prune; ok '"pruned":true' ;;

  sanitize)
    # Re-assert backup-folder visibility across every Android user. A raw root copy
    # (or a backup made before v1.03.2) can leave 0700 dirs that a file manager cannot
    # open under /sdcard/VDBackup; restore the media owner/context and grant the group
    # access. Metadata-only chmod, so it is cheap even over many backups. Called on
    # install, on boot, and once per WebUI load.
    _n=0
    for _bd in /data/media/*/VDBackup; do
      [ -d "$_bd" ] || continue
      # KeyStore rollback copies from earlier versions hold key material in the clear: move them to a root-only folder
      for _kr in "$_bd"/.keystore_rollback/*.tar.zst; do
        [ -f "$_kr" ] || continue
        _krd="$STATE/keystore_safeguards/.rollback"; mkdir -p "$_krd"; chmod 700 "$STATE/keystore_safeguards" "$_krd"
        cp "$_kr" "$_krd/" && cmp -s "$_kr" "$_krd/${_kr##*/}" && chmod 600 "$_krd/${_kr##*/}" && rm -f "$_kr"
      done
      _u="${_bd#/data/media/}"; _u="${_u%/VDBackup}"
      _mo="$(stat -c '%u:%g' "/data/media/$_u" 2>/dev/null)"
      # A Mirror is the app's files as they are: their owners and modes belong to the app and a restore puts them
      # back, so below .mirror only the folders leading to each app are touched.
      for _se in "$_bd" "$_bd"/* "$_bd"/.[!.]* "$_bd"/.mirror/* "$_bd"/.mirror/vdbackup/*; do
        { [ -e "$_se" ] || [ -L "$_se" ]; } || continue
        _sr=-R; case "$_se" in "$_bd"|"$_bd"/.mirror|"$_bd"/.mirror/vdbackup|"$_bd"/.mirror/vdbackup/*) _sr="" ;; esac
        # a Mirror sent to a folder in here (its mark is meta.json): walk around each app's copy, never into it
        if [ -n "$_sr" ] && [ -d "$_se" ] && [ -n "$(find "$_se" -maxdepth 6 -name meta.json 2>/dev/null | head -n 1)" ]; then
          find "$_se" -type d -exec sh -c '[ -f "$1/meta.json" ]' _ {} \; -prune -o ! -type l -print 2>/dev/null | while IFS= read -r _sf; do
            case "$_mo" in *[0-9]:*[0-9]) chown "$_mo" "$_sf" 2>/dev/null ;; esac
            restorecon "$_sf" 2>/dev/null; chmod ug+rwX "$_sf" 2>/dev/null
          done
          continue
        fi
        case "$_mo" in *[0-9]:*[0-9]) chown $_sr "$_mo" "$_se" 2>/dev/null ;; esac
        restorecon $_sr "$_se" 2>/dev/null
        chmod $_sr ug+rwX "$_se" 2>/dev/null
      done
      # drop a .nomedia so the backups stay out of the MediaStore media collections
      # (galleries, media pickers). It does not hide the folder from a generic files
      # query; the user hides the folder itself with SUSFS.
      [ -e "$_bd/.nomedia" ] || : > "$_bd/.nomedia" 2>/dev/null
      _n=$(( _n + 1 ))
    done
    ok "\"sanitized\":$_n" ;;

  boot-sweep)
    # Reap backup leftovers from an UNCATCHABLE kill (watchdog kill -9 / LMK / OOM),
    # which no in-process EXIT trap can clean. BOOT-ONLY (called from service.sh), so it never
    # races a detached backup in progress, unlike sanitize, which also runs on WebUI load. Drops
    # the remote-only build staging wholesale, then reaps partial op dirs: a completed backup
    # always has manifest.json, and the op-dir name is VDBackup's own <TS>_<VC> (never a user dir).
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _sd="$("$JQ" -r '.staging_dir // empty' "$STATE/config.json" 2>/dev/null)"; case "$_sd" in /*) : ;; *) _sd=/data/local/tmp ;; esac; case "$_sd" in *..*) _sd=/data/local/tmp ;; esac
    for _m in "$STAGEREG"/*; do [ -e "$_m" ] || continue; rm -rf "/data/local/tmp/.${_m##*/}" "$_sd/.${_m##*/}" "$_m" 2>/dev/null; done
    rm -rf /data/local/tmp/.sx7.* "$_sd/.sx7.stage" 2>/dev/null   # migration: drop any leftover fixed-name staging
    # find and not a glob: names starting with a dot count too
    find "$STATE/staging" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null   # orphan restore/decrypt transients from an uncatchable kill: no decrypted data lingers in DE storage
    # KeyStore vault: reap orphan decrypted staging (a restore superseded or killed before the boot swap).
    # Keep the one ksvault.pending still references so post-fs-data can apply it.
    _kspend="$(cat "$STATE/ksvault.pending" 2>/dev/null)"; _kskeep="${_kspend%/data/misc/keystore}"
    for _ksd in /data/misc/.vdks_staged.*; do [ -d "$_ksd" ] || continue; [ -n "$_kspend" ] && [ "$_ksd" = "$_kskeep" ] && continue; rm -rf "$_ksd" 2>/dev/null; done
    rm -f /data/system/.xe.* /data/system/users/*/.xe.* 2>/dev/null   # orphan xml_edit swap temps left by a -9 between the copy and the atomic rename
    # A lock taken before this boot has no living owner, and its pid may already name something else. One taken
    # since then belongs to another tool that is starting too: leave it alone.
    _bt="$(sed -n 's/^btime //p' /proc/stat)"
    for _lk in "$SMLOCK" /data/adb/.vdpkgxml.lock "$VFDIR.lock"; do
      _lt="$(stat -c %Y "$_lk" 2>/dev/null)" || continue
      [ "$_lt" -lt "${_bt:-0}" ] && rm -f "$_lk/pid" && rmdir "$_lk" 2>/dev/null
    done
    # no operation outlives a reboot: its pid and birth records would only name some other process
    for _pf in "$LOGS"/*.pid "$LOGS"/*.start; do
      [ -f "$_pf" ] || continue
      case "$_pf" in */scheduler.loop.pid) continue ;; esac
      _lt="$(stat -c %Y "$_pf" 2>/dev/null)" || continue
      [ "$_lt" -lt "${_bt:-0}" ] && rm -f "$_pf"
    done
    rm -f "$STATE/apply.busy" 2>/dev/null   # VDLU apply-busy: a -9'd op can leave this; clear at boot so the boot update is not wrongly deferred
    # A kill during an install or restore skips verifier_release and would leave Play Protect off for good. The
    # state is shared with the other tools that install apps: whoever is last puts the original back. A snapshot
    # left by an older version, kept per module, is moved there first.
    if [ -f "$STATE/verifier.snap" ]; then
      [ -s "$VFDIR/snap" ] || { mkdir -p "$VFDIR/holders"; chmod 700 "$VFDIR"; _vf_snap "$(sed -n 1p "$STATE/verifier.snap")" "$(sed -n 2p "$STATE/verifier.snap")"; }
      rm -f "$STATE/verifier.snap"
    fi
    rm -rf "$STATE/verifier.holders" 2>/dev/null
    verifier_release
    _r=0
    for _d in /data/media/*/VDBackup/*/[0-9]*Z_[0-9]*; do
      [ -d "$_d" ] || continue
      [ -f "$_d/manifest.json" ] && continue
      rm -rf "$_d" 2>/dev/null && _r=$(( _r + 1 ))
    done
    { ls -d /data/media/*/VDBackup/.special/[0-9]*Z* /data/media/*/VDBackup/.paths/*_[0-9]*Z /data/media/*/VDBackup/.adb/[0-9]*Z* /data/media/*/VDBackup/.keystore/[0-9]*Z* 2>/dev/null
      local_dest_roots | while IFS= read -r _lr; do _lr="$(direct_root "$_lr")"; ls -d "$_lr"/*/.part.* "$_lr"/*/[0-9]*Z_[0-9]* 2>/dev/null; done; } > "$STATE/staging/partial"
    while IFS= read -r _d; do
      [ -d "$_d" ] && [ ! -f "$_d/manifest.json" ] || continue
      rm -rf "${_d:?}" 2>/dev/null && _r=$(( _r + 1 ))
    done < "$STATE/staging/partial"; rm -f "$STATE/staging/partial"
    ok "\"reaped\":$_r" ;;

  update-check)
    # fetch the published update manifest (module.prop updateJson) and compare its
    # versionCode with the installed one. Runs outside the webview (no CSP), on explicit
    # user action only. The actual update is done by the root manager. Fetch prefers the
    # bundled curl; if curl is absent (e.g. a build without it) it falls back to the
    # bundled rclone's on-the-fly http backend (no remote config needed), so the check
    # works on any device with network, not only where curl is shipped.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    # network timeout (seconds). The auto-check on load passes a short one so a slow or
    # unreachable connection never holds the manager's serial exec queue (which would freeze
    # the app list, icons and navigation); a manual check omits it and gets the longer 20s.
    _ut="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.timeout // empty' 2>/dev/null)"; case "$_ut" in ''|*[!0-9]*|0) _ut=20 ;; esac
    cur_ver="$(sed -n 's/^version=//p' "$MODDIR/module.prop")"
    cur_code="$(sed -n 's/^versionCode=//p' "$MODDIR/module.prop")"; case "$cur_code" in ''|*[!0-9]*) cur_code=0 ;; esac
    url="$(sed -n 's/^updateJson=//p' "$MODDIR/module.prop")"
    [ -n "$url" ] || { err ERR_UPDATE_CHECK "no updateJson url"; exit 0; }
    j=""
    if [ -x "$BIN/curl" ] || [ -x "$STATE/bin/curl" ] || command -v curl >/dev/null 2>&1; then
      _curl="$(command -v "$BIN/curl" 2>/dev/null || command -v "$STATE/bin/curl" 2>/dev/null || echo curl)"
      j="$("$_curl" -fsSL --max-time "$_ut" "$url" 2>/dev/null)"
    fi
    if [ -z "$j" ]; then
      _rcl="$(command -v "$BIN/rclone" 2>/dev/null || command -v "$STATE/bin/rclone" 2>/dev/null || echo rclone)"
      j="$("$_rcl" cat ":http:${url##*/}" --http-url "${url%/*}" --timeout "${_ut}s" 2>/dev/null)"
    fi
    [ -n "$j" ] || { err ERR_UPDATE_CHECK "could not fetch the update manifest"; exit 0; }
    lv="$(printf '%s' "$j" | "$JQ" -r '.version // empty' 2>/dev/null)"
    lc="$(printf '%s' "$j" | "$JQ" -r '.versionCode // 0' 2>/dev/null)"; case "$lc" in ''|*[!0-9]*) lc=0 ;; esac
    { [ -n "$lv" ] && [ "$lc" -gt 0 ]; } || { err ERR_UPDATE_CHECK "invalid update manifest"; exit 0; }
    zu="$(printf '%s' "$j" | "$JQ" -r '.zipUrl // empty' 2>/dev/null)"
    cl="$(printf '%s' "$j" | "$JQ" -r '.changelog // empty' 2>/dev/null)"
    nt="$(printf '%s' "$j" | "$JQ" -r '.notes // empty' 2>/dev/null)"
    upd=false; [ "$lc" -gt "$cur_code" ] && upd=true
    "$JQ" -nc --arg cv "$cur_ver" --argjson cc "$cur_code" --arg lv "$lv" --argjson lc "$lc" \
      --argjson ua "$upd" --arg zu "$zu" --arg cl "$cl" --arg nt "$nt" \
      '{ok:true, current_version:$cv, current_code:$cc, latest_version:$lv, latest_code:$lc,
        update_available:$ua, zipUrl:$zu, changelog:$cl, notes:$nt}' ;;

  config-get)
    # an empty file holds nothing: it reads as "no settings", or the WebUI could neither show nor save any
    # A file that is not a settings object (cut short by a full disk) can be neither shown nor merged into: it is
    # put aside and the answer is "no settings", which is what the engine was already running with.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    if [ -s "$STATE/config.json" ] && "$JQ" -n 1 >/dev/null 2>&1 && ! "$JQ" -e 'type == "object"' "$STATE/config.json" >/dev/null 2>&1; then
      mv -f "$STATE/config.json" "$STATE/config.json.bad" 2>/dev/null && chmod 600 "$STATE/config.json.bad" 2>/dev/null
      printf '{"ts":"%s","op":"config-get","detail":"unreadable settings put aside as config.json.bad"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$LOGS/audit.jsonl" 2>/dev/null
    fi
    if [ -s "$STATE/config.json" ]; then cat "$STATE/config.json"; else echo '{}'; fi ;;

  config-set)
    # MERGE the incoming config onto the stored one (never a blind overwrite): the WebUI may
    # omit keys it does not manage (new defaults, format_version), and a full overwrite once
    # reduced config.json to a {"blocklist":[]} stub. Always stamp format_version so a future
    # schema migration has an anchor. jq `*` deep-merges and arrays replace; the
    # per-app maps are sent whole by the UI, so they replace too: a deep merge could never drop an entry.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    [ -s "$STATE/config.json" ] || printf '{}\n' > "$STATE/config.json"   # slurpfile needs a file
    _cfgnew="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    _cfgmerged="$(printf '%s' "$_cfgnew" | "$JQ" -c --slurpfile cur "$STATE/config.json" \
       '. as $new | (($cur[0] // {}) * $new)
        | reduce ("app_items","app_tags","app_note") as $k (.; if ($new|has($k)) then .[$k]=$new[$k] else . end)
        | .format_version = (.format_version // $cur[0].format_version // 1)' 2>/dev/null)"
    if [ -n "$_cfgmerged" ]; then
      # written aside and renamed: a write cut short must never leave half a config behind
      printf '%s\n' "$_cfgmerged" > "$STATE/config.json.tmp" && chmod 600 "$STATE/config.json.tmp" \
        && mv -f "$STATE/config.json.tmp" "$STATE/config.json" \
        && { if [ "$("$JQ" -r '.auto_backup // false' "$STATE/config.json")" = true ]; then seed_autobackup "$JQ" "$("$JQ" -r '.user // 0' "$STATE/config.json")"; else rm -f "$STATE/autobackup_seen.json"; fi; ok '"saved":true'; } \
        || err ERR_CONFIG_WRITE "could not write config"
    else
      err ERR_CONFIG_WRITE "config merge failed (invalid JSON?)"
    fi ;;

  keygen)
    # device age keypair for unattended (recipient) encryption; private key stays local
    KG="$(command -v "$BIN/age-keygen" 2>/dev/null || echo age-keygen)"
    mkdir -p "$SECRETS/keys"; chmod 700 "$SECRETS/keys"
    grep -q '^AGE-SECRET-KEY-' "$SECRETS/keys/age.key" 2>/dev/null || rm -f "$SECRETS/keys/age.key"   # left empty by a full disk: not a key
    if [ -f "$SECRETS/keys/age.key" ]; then
      ok "\"exists\":true,\"public\":\"$(sed -n 's/^# public key: //p' "$SECRETS/keys/age.key" | head -1)\""
    else
      "$KG" -o "$SECRETS/keys/age.key" 2>/dev/null \
        && sed -n 's/^# public key: //p' "$SECRETS/keys/age.key" | head -1 > "$SECRETS/keys/age.pub" \
        && chmod 600 "$SECRETS/keys/age.key" "$SECRETS/keys/age.pub" \
        && ok "\"created\":true,\"public\":\"$(cat "$SECRETS/keys/age.pub")\"" \
        || err ERR_KEYGEN "age-keygen failed (is the age binary bundled?)"
    fi ;;

  list-users)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _ul="$(pm list users 2>/dev/null)"
    case "$_ul" in *UserInfo\{*) : ;; *) err ERR_GENERIC "user list unavailable"; exit 0 ;; esac   # an empty list would read as "no other users"
    printf '{"ok":true,"users":['
    first=1
    printf '%s\n' "$_ul" | sed -n 's/.*UserInfo{\([0-9][0-9]*\):\([^:]*\):.*/\1\t\2/p' | while IFS="$(printf '\t')" read -r uid uname; do
      [ "$first" = 1 ] || printf ','; first=0
      printf '{"id":%s,"name":"%s"}' "$uid" "$(jstr "$uname")"
    done
    printf ']}\n' ;;

  list-apps)
    u="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | \
         "$(command -v "$BIN/jq" 2>/dev/null || echo jq)" -r '.user // 0' 2>/dev/null)"
    case "$u" in ''|*[!0-9]*) u=0 ;; esac
    # delegates to the dex framework helper when available, else pm fallback
    if [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
      # Cache keyed on installed packages + versionCodes + locale: labelOf re-parses each app's
      # resources.arsc, so a cold list-apps is slow (~7 s with many apps). Serve the cache until a
      # package, versionCode or locale changes (then it misses and rebuilds). Fallbacks untouched.
      _fp="$(pm list packages -f --show-versioncode --user "$u" 2>/dev/null; getprop persist.sys.locale; getprop ro.product.locale)"
      _cf="$STATE/applist.u$u.json"; _ff="$STATE/applist.u$u.fp"
      if [ -s "$_cf" ] && [ "$(cat "$_ff" 2>/dev/null)" = "$_fp" ]; then cat "$_cf"; exit 0; fi
      _out="$(LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" /system/bin \
        ru.vd171.vdbackup.Helper list-apps "$u" 2>/dev/null)"
      case "$_out" in '{"ok":true'*) _lok=1 ;; *) _lok=0 ;; esac   # a failed answer is neither shown nor kept
      if [ "$_lok" = 1 ]; then
        printf '%s\n' "$_out" > "$_cf.tmp" && mv "$_cf.tmp" "$_cf" && printf '%s' "$_fp" > "$_ff"
        printf '%s\n' "$_out"; exit 0
      fi
    fi
    # shell fallback: package name + apk path
    printf '{"ok":true,"source":"shell","apps":['
    first=1
    pm list packages -f --user "$u" 2>/dev/null | sed 's/^package://' | while IFS= read -r line; do
      path="${line%=*}"; pkg="${line##*=}"
      [ "$first" = 1 ] || printf ','; first=0
      printf '{"package":"%s","base":"%s"}' "$(jstr "$pkg")" "$(jstr "$path")"
    done
    printf ']}\n' ;;

  installed-packages)
    # Package names present for ANY Android user, in one quick call: no labels, so no per-app parsing. A list that
    # cannot be read fails the whole answer, because the caller uses it to tell which apps are gone.
    _us="$(pm list users 2>/dev/null | sed -n 's/.*UserInfo{\([0-9][0-9]*\):.*/\1/p')"; _all=""
    [ -n "$_us" ] || { err ERR_GENERIC "user list unavailable"; exit 0; }
    for _iu in $_us; do
      _pl="$(pm list packages --user "$_iu" 2>/dev/null | sed -n 's/^package://p')"
      [ -n "$_pl" ] || { err ERR_GENERIC "package list unavailable for user $_iu"; exit 0; }
      _all="$_all$_pl
"
    done
    printf '%s' "$_all" | "$JQ" -R -s -c '{ok:true,packages:(split("\n") | map(select(length > 0)) | unique)}' ;;

  icon)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    pkg="$(printf '%s' "$j" | "$JQ" -r '.package // empty' 2>/dev/null)"
    u="$(printf '%s' "$j" | "$JQ" -r '.user // 0' 2>/dev/null)"; case "$u" in ''|*[!0-9]*) u=0 ;; esac
    vc="$(printf '%s' "$j" | "$JQ" -r '.vc // 0' 2>/dev/null)"; case "$vc" in ''|*[!0-9]*) vc=0 ;; esac
    valid_pkg "$pkg" || { err ERR_ICON "invalid package"; exit 0; }
    mkdir -p "$STATE/iconcache" 2>/dev/null
    # cache key includes versionCode so the icon refreshes when the app updates;
    # drop any stale entry cached under an older versionCode for this package.
    png="$STATE/iconcache/$pkg-$vc.png"
    if [ ! -s "$png" ]; then
      for old in "$STATE/iconcache/$pkg-"*.png; do
        [ -e "$old" ] && [ "$old" != "$png" ] && rm -f "$old"
      done
    fi
    if [ ! -s "$png" ] && [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
      LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" /system/bin \
        ru.vd171.vdbackup.Helper icon "$pkg" "$png" "$u" >/dev/null 2>&1
    fi
    if [ -s "$png" ]; then ok "\"package\":\"$(jstr "$pkg")\",\"icon\":\"$(base64 < "$png" | tr -d '\n')\""
    else err ERR_ICON "no icon"; fi ;;

  icons)
    # batch icons: render every missing one in ONE app_process, then return a
    # {package:base64} map. Amortizes the JVM startup that made per-icon loads slow.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    u="$(printf '%s' "$j" | "$JQ" -r '.user // 0' 2>/dev/null)"; case "$u" in ''|*[!0-9]*) u=0 ;; esac
    mkdir -p "$STATE/iconcache" "$STATE/staging" 2>/dev/null
    TAB="$(printf '\t')"
    lst="$STATE/staging/icons.$$.lst"; : > "$lst"
    printf '%s' "$j" | "$JQ" -r '.items[]? | "\(.package // "")\t\(.vc // 0)"' 2>/dev/null | while IFS="$TAB" read -r pkg vc; do
      valid_pkg "$pkg" || continue
      case "$vc" in ''|*[!0-9]*) vc=0 ;; esac
      png="$STATE/iconcache/$pkg-$vc.png"
      if [ ! -s "$png" ]; then
        for old in "$STATE/iconcache/$pkg-"*.png; do [ -e "$old" ] && [ "$old" != "$png" ] && rm -f "$old"; done
        printf '%s\t%s\n' "$pkg" "$png" >> "$lst"
      fi
    done
    if [ -s "$lst" ] && [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
      LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" /system/bin \
        ru.vd171.vdbackup.Helper icons "$u" "$lst" >/dev/null 2>&1
    fi
    rm -f "$lst"
    printf '{"ok":true,"icons":{'
    first=1
    printf '%s' "$j" | "$JQ" -r '.items[]? | "\(.package // "")\t\(.vc // 0)"' 2>/dev/null | while IFS="$TAB" read -r pkg vc; do
      valid_pkg "$pkg" || continue
      case "$vc" in ''|*[!0-9]*) vc=0 ;; esac
      png="$STATE/iconcache/$pkg-$vc.png"; [ -s "$png" ] || continue
      [ "$first" = 1 ] || printf ','; first=0
      printf '"%s":"%s"' "$(jstr "$pkg")" "$(base64 < "$png" | tr -d '\n')"
    done
    printf '}}\n' ;;

  backup|backup-batch|restore|restore-batch|import|special-backup|special-restore|special-import|cloud-fetch|path-backup|path-restore|adb-backup|adb-restore|keystore-backup|keystore-restore|keystore-safeguard-restore|config-export|config-import|telegram-pull|rclone-pull|gdrive-pull|snapshot-delete|install-source|integrity-sweep)
    opid="$(new_opid)"
    detach "$opid" "$verb" "$ARGS_B64"
    ok "\"opid\":\"$opid\"" ;;

  sweep-result)
    # the last integrity sweep's tally (checked/ok/failed), written by the detached worker
    _sr="$STATE/sweep_result.json"
    if "$JQ" -e 'type == "object"' "$_sr" >/dev/null 2>&1; then ok "\"result\":$(cat "$_sr")"; else ok '"result":null'; fi ;;

  import-result)
    # the last cross-device special-import tally (per-category imported/locked/unsupported)
    _ir="$STATE/import_result.json"
    if "$JQ" -e 'type == "object"' "$_ir" >/dev/null 2>&1; then ok "\"result\":$(cat "$_ir")"; else ok '"result":null'; fi ;;

  keystore-info)
    # the active KeyStore/KeyMint backend, so the UI can show what KeyStore-backed secrets depend on
    # and guide the user to preserve it (switching it logs out every app with such secrets).
    ok "\"backend\":\"$(jstr "$(keystore_backend)")\""  ;;

  telegram-list)
    # list backups stored in the Telegram channel (the authoritative offsite index). Pass the
    # engine's list-remote JSON through; the WebUI parses the self-describing <pkg>__<ts>_<vc>.vdb.tar names.
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    _o="$(MTPROTO_STORE_TIMEOUT_SEC=60 MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" list-remote 2>/dev/null)"
    [ -n "$_o" ] && printf '%s\n' "$_o" || err ERR_TG_LIST "could not list the Telegram channel" ;;

  rclone-list)
    # list Full backups stored remote-only on an rclone destination: walk <remote>:<pfx>/<pkg>/<ts_vc>/
    # and emit one entry per manifest.json. The WebUI merges these (tagged by dest id), like telegram.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    id="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.dest // empty' 2>/dev/null)"
    f="$STATE/dests/$id.json"
    { [ -n "$id" ] && [ -f "$f" ] && [ "$("$JQ" -r '.type // empty' "$f")" = rclone ]; } || { err ERR_DEST_NONE "no such rclone destination"; exit 0; }
    rem="$("$JQ" -r '.remote // empty' "$f")"; dp="$("$JQ" -r '.path // empty' "$f")"; pfx="${dp:+$dp/}vdbackup"
    _rc="$(command -v "$BIN/rclone" 2>/dev/null || command -v "$STATE/bin/rclone" 2>/dev/null || echo rclone)"
    _lt="$(arg_timeout)"
    _de="$STATE/staging/dest.$$"; mkdir -p "$STATE/staging"
    _mf="$(net_ns "$_lt" "$_rc" --config "$SECRETS/rclone.conf" --contimeout 10s --timeout "${_lt}s" --retries 1 lsf -R --files-only --include manifest.json --include meta.json "$rem:$pfx/" 2>"$_de")"; _ec=$?
    # rclone exits 3 for "directory not found": nothing was backed up there yet, so the list is empty.
    # Anything else (timeout, auth, server error) is a real failure and must not read as "no backups".
    # rclone retries by itself inside the time limit: Google Drive often answers "rate limit, try again".
    case "$_ec" in 0) : ;; 3) _mf="" ;; *) dest_fail "$_ec" "$_de" "$id"; rm -f "$_de"; exit 0 ;; esac; rm -f "$_de"
    printf '{"ok":true,"dest":"%s","backups":[' "$(jstr "$id")"
    printf '%s\n' "$_mf" | { _first=1; while IFS= read -r _p; do
      # a Mirror: <pkg>/meta.json for the owner, .user<id>/<pkg>/meta.json for the others
      case "$_p" in */meta.json)
        _rref="${_p%/meta.json}"; _mu=0; _pkg="$_rref"
        case "$_rref" in .user*/*) _mu="${_rref%%/*}"; _mu="${_mu#.user}"; _pkg="${_rref#*/}" ;; esac
        case "$_mu:$_pkg" in *[!0-9]*:*|*/*|:*) continue ;; esac
        [ "$_first" = 1 ] || printf ','; _first=0
        printf '{"dest":"%s","rref":"%s","package":"%s","user":%s,"mode":"mirror","tsvc":""}' "$(jstr "$id")" "$(jstr "$_rref")" "$(jstr "$_pkg")" "$_mu"
        continue ;; esac
      case "$_p" in */*/manifest.json) : ;; *) continue ;; esac
      _rref="${_p%/manifest.json}"; _pkg="${_rref%%/*}"; _tsvc="${_rref#*/}"
      # a folder or /data/adb backup: one level deeper, and no package
      case "$_rref" in .paths/*/*|.adb/*/*)
        _kn="${_tsvc%/*}"; _tsvc="${_tsvc##*/}"; case "$_kn" in */*) continue ;; esac
        [ "$_first" = 1 ] || printf ','; _first=0
        printf '{"dest":"%s","rref":"%s","kind":"%s","package":"","name":"%s","tsvc":"%s"}' "$(jstr "$id")" "$(jstr "$_rref")" \
          "$(case "$_pkg" in .adb) echo adb ;; *) echo path ;; esac)" "$(jstr "$_kn")" "$(jstr "${_tsvc%%_*}")"
        continue ;; .*) continue ;; esac
      case "$_tsvc" in */*) continue ;; esac
      [ "$_first" = 1 ] || printf ','; _first=0
      printf '{"dest":"%s","rref":"%s","package":"%s","tsvc":"%s"}' "$(jstr "$id")" "$(jstr "$_rref")" "$(jstr "$_pkg")" "$(jstr "$_tsvc")"
    done; }
    printf ']}\n' ;;

  snapshot-list)
    # list restic snapshots this tool created on a restic destination: one entry per snapshot, the
    # package read from its per-package tag. The WebUI merges these (tagged by dest id), like rclone-list.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    id="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.dest // empty' 2>/dev/null)"
    f="$STATE/dests/$id.json"
    { [ -n "$id" ] && [ -f "$f" ] && [ "$("$JQ" -r '.type // empty' "$f")" = restic ]; } || { err ERR_DEST_NONE "no such restic destination"; exit 0; }
    restic_repo "$("$JQ" -r '.repo // empty' "$f")"; _rb="$BIN/restic"; [ -x "$_rb" ] || _rb="$STATE/bin/restic"   # lite: fetched copy
    mkdir -p "$STATE/cache"; _lt="$(arg_timeout)"
    # a read needs no lock: a repository locked by another client, or read-only, still lists
    _de="$STATE/staging/dest.$$"; mkdir -p "$STATE/staging"
    net_ns "$_lt" env XDG_CACHE_HOME="$STATE/cache" RESTIC_PASSWORD_FILE="$SECRETS/creds/$id.pass" "$_rb" -r "$RREPO" snapshots --no-lock --tag vdbackup --json >"$_de.json" 2>"$_de"; _ec=$?
    if [ "$_ec" != 0 ]; then dest_fail "$_ec" "$_de" "$id"
    else _sl="$("$JQ" -c --arg d "$id" '{ok:true,dest:$d,backups:[.[]|{dest:$d,snapshot:.short_id,sid:.id,size:(.summary.total_bytes_processed//null),user:([.paths[]?|capture("^/data/user(_de)?/(?<u>[0-9]+)/").u]|first//null),package:((.tags-["vdbackup"])[0]//"?"),tsvc:((.time|sub("T";" ")|sub("\\..*";""))//""),host:(.hostname//"")}]}' "$_de.json" 2>/dev/null)"
      if [ -n "$_sl" ]; then printf '%s\n' "$_sl"; else err ERR_DEST_PARSE "unreadable snapshot list"; fi
    fi; rm -f "$_de" "$_de.json" ;;

  gdrive-list)
    # list Full backups stored on a Google Drive destination (via the companion, which walks the
    # vdbackup/<pkg>/<ts_vc>/ Drive folders). Same entry shape as rclone-list plus a Drive `folder` id
    # that gdrive-pull/-delete use. The WebUI merges these with the rclone ones.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    id="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.dest // empty' 2>/dev/null)"
    f="$STATE/dests/$id.json"
    { [ -n "$id" ] && [ -f "$f" ] && [ "$("$JQ" -r '.type // empty' "$f")" = gdrive ]; } || { err ERR_DEST_NONE "no such gdrive destination"; exit 0; }
    dp="$("$JQ" -r '.path // empty' "$f")"; pfx="${dp:+$dp/}vdbackup"
    _o="$(drive_hcmd backups -e name "$pfx")"; _ox='[]'
    # folder and /data/adb backups sit one level deeper: asked for apart, and only when there are any
    for _k in .paths .adb; do
      printf '%s' "$_o" | "$JQ" -e --arg k "$_k" 'any(.data.backups[]?; .package == $k)' >/dev/null 2>&1 || continue
      _ok="$(drive_hcmd backups -e name "$pfx/$_k" | "$JQ" -c --arg k "$_k" '[.data.backups[]? | {rref:($k+"/"+.package+"/"+.tsvc),kind:(if $k == ".adb" then "adb" else "path" end),package:"",name:.package,tsvc:(.tsvc | sub("_.*";"")),folder:.folder}]' 2>/dev/null)"
      [ -z "$_ok" ] || _ox="$(printf '%s%s' "$_ox" "$_ok" | "$JQ" -sc 'add')"
    done
    printf '%s' "$_o" | "$JQ" --arg d "$id" --argjson x "$_ox" '
      if .ok==true then {ok:true,dest:$d,backups:([.data.backups[]? | select(.package | startswith(".") | not) | {dest:$d,rref:(.package+"/"+.tsvc),package:.package,tsvc:.tsvc,folder:.folder}] + ($x | map({dest:$d} + .)))}
      else {ok:false,code:(.code//"ERR_DRIVE"),message:"could not list the Drive backups"} end' 2>/dev/null \
      || err ERR_DRIVE "could not list the Drive backups" ;;

  # ---- Telegram login flow (the session lands in CE $SECRETS/telegram) ----
  # Each passes the engine's JSON straight through so the WebUI can read user/channel/code.
  telegram-check)
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" check-auth 2>/dev/null)"
    [ -n "$_o" ] && printf '%s\n' "$_o" || err ERR_TG_BIN "telegram binary missing" ;;

  telegram-send-code)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    _ph="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.phone // empty' 2>/dev/null)"
    [ -n "$_ph" ] || { err ERR_INVALID_PHONE "no phone"; exit 0; }
    _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" send-code --phone "$_ph" 2>/dev/null)"
    [ -n "$_o" ] && printf '%s\n' "$_o" || err ERR_SEND_CODE "send-code failed" ;;

  telegram-sign-in)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    _ph="$(printf '%s' "$_a" | "$JQ" -r '.phone // empty' 2>/dev/null)"
    _cd="$(printf '%s' "$_a" | "$JQ" -r '.code // empty' 2>/dev/null)"
    _pw="$(printf '%s' "$_a" | "$JQ" -r '.password // empty' 2>/dev/null)"
    { [ -n "$_ph" ] && [ -n "$_cd" ]; } || { err ERR_INVALID_ARGS "phone and code required"; exit 0; }
    # --password (2FA) is on argv: acceptable here (root-local; only root reads /proc/pid/cmdline).
    if [ -n "$_pw" ]; then
      _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" sign-in --phone "$_ph" --code "$_cd" --password "$_pw" 2>/dev/null)"
    else
      _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" sign-in --phone "$_ph" --code "$_cd" 2>/dev/null)"
    fi
    [ -n "$_o" ] && printf '%s\n' "$_o" || err ERR_SIGN_IN "sign-in failed" ;;

  telegram-logout)
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" logout 2>/dev/null
    ok "\"loggedout\":true" ;;

  telegram-delete)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    _mid="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.message_id // empty' 2>/dev/null)"
    case "$_mid" in ''|*[!0-9,]*) err ERR_INVALID_REF "invalid message_id"; exit 0 ;; esac   # digits (+ comma for batch); it feeds --ref
    _o="$(MTPROTO_STORE_TIMEOUT_SEC=60 MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" delete --ref "$_mid" 2>/dev/null)"
    [ -n "$_o" ] && printf '%s\n' "$_o" || err ERR_TG_DELETE "delete failed" ;;

  rclone-delete)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    id="$(printf '%s' "$_a" | "$JQ" -r '.dest // empty' 2>/dev/null)"
    rref="$(printf '%s' "$_a" | "$JQ" -r '.rref // empty' 2>/dev/null)"
    f="$STATE/dests/$id.json"
    { [ -n "$id" ] && [ -f "$f" ] && [ "$("$JQ" -r '.type // empty' "$f")" = rclone ]; } || { err ERR_DEST_NONE "no such rclone destination"; exit 0; }
    case "$rref" in ''|/*|*..*) err ERR_INVALID_REF "invalid rref"; exit 0 ;; esac
    if [ "$(printf '%s' "$_a" | "$JQ" -r '.mode // empty' 2>/dev/null)" = mirror ]; then
      # only the Mirror's own parts: the folder may hold other backups of the app
      case "$rref" in .user[0-9]*/*) _mpk="${rref#*/}" ;; *) _mpk="$rref" ;; esac
      valid_pkg "$_mpk" || { err ERR_INVALID_REF "invalid rref"; exit 0; }
      rem="$("$JQ" -r '.remote // empty' "$f")"; dp="$("$JQ" -r '.path // empty' "$f")"; pfx="${dp:+$dp/}vdbackup"
      _rc="$(command -v "$BIN/rclone" 2>/dev/null || command -v "$STATE/bin/rclone" 2>/dev/null || echo rclone)"
      net_ns 120 "$_rc" --config "$SECRETS/rclone.conf" --contimeout 10s delete --rmdirs "$rem:$pfx/$rref" --include '/meta.json' --include '/{data,data_de,external,obb,media,apk,.tree}/**' >/dev/null 2>&1; _ec=$?
      case "$_ec" in
        0) printf '{"ts":"%s","op":"rclone-delete","dest":"%s","rref":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" "$(jstr "$rref")" >> "$LOGS/audit.jsonl"
           ok "\"deleted\":\"$(jstr "$rref")\"" ;;
        124|137|143) err ERR_DEST_TIMEOUT "rclone remote took too long" ;;
        *) err ERR_DELETE "could not delete the remote backup" ;; esac
      exit 0
    fi
    case "$rref" in */*) : ;; *) err ERR_INVALID_REF "invalid rref"; exit 0 ;; esac   # must be <pkg>/<ts_vc>
    # exactly two components, or three for a folder or /data/adb backup: never a whole-package or root purge
    case "$rref" in .paths/*/*|.adb/*/*) _rrt="${rref#*/}" ;; .*) _rrt=x/x/x ;; *) _rrt="$rref" ;; esac
    case "${_rrt#*/}" in ''|*/*) err ERR_INVALID_REF "invalid rref"; exit 0 ;; esac
    rem="$("$JQ" -r '.remote // empty' "$f")"; dp="$("$JQ" -r '.path // empty' "$f")"; pfx="${dp:+$dp/}vdbackup"
    _rc="$(command -v "$BIN/rclone" 2>/dev/null || command -v "$STATE/bin/rclone" 2>/dev/null || echo rclone)"
    net_ns 120 "$_rc" --config "$SECRETS/rclone.conf" --contimeout 10s purge "$rem:$pfx/$rref" >/dev/null 2>&1; _ec=$?
    case "$_ec" in 124|137|143) err ERR_DEST_TIMEOUT "rclone remote took too long"; exit 0 ;; esac
    if [ "$_ec" = 0 ]; then
      printf '{"ts":"%s","op":"rclone-delete","dest":"%s","rref":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" "$(jstr "$rref")" >> "$LOGS/audit.jsonl"
      ok "\"deleted\":\"$(jstr "$rref")\""
    else err ERR_DELETE "could not delete the remote backup"; fi ;;

  gdrive-delete)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    id="$(printf '%s' "$_a" | "$JQ" -r '.dest // empty' 2>/dev/null)"
    fld="$(printf '%s' "$_a" | "$JQ" -r '.folder // empty' 2>/dev/null)"
    f="$STATE/dests/$id.json"
    { [ -n "$id" ] && [ -f "$f" ] && [ "$("$JQ" -r '.type // empty' "$f")" = gdrive ]; } || { err ERR_DEST_NONE "no such gdrive destination"; exit 0; }
    case "$fld" in ''|*[!A-Za-z0-9_-]*) err ERR_INVALID_REF "invalid folder id"; exit 0 ;; esac
    _o="$(drive_hcmd delete -e id "$fld")"
    if printf '%s' "$_o" | "$JQ" -e '.ok==true' >/dev/null 2>&1; then
      printf '{"ts":"%s","op":"gdrive-delete","dest":"%s","folder":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" "$(jstr "$fld")" >> "$LOGS/audit.jsonl"
      ok "\"deleted\":\"$(jstr "$fld")\""
    else err ERR_DELETE "could not delete the Drive backup"; fi ;;

  config-exports)
    # list the encrypted config bundles available to import (newest first). Optional .dest: a
    # configured local-dir destination (SD) lists its own .export; otherwise internal.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _did="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.dest // empty' 2>/dev/null)"; _xd="/data/media/0/VDBackup/.export"
    [ -n "$_did" ] && [ -f "$STATE/dests/$_did.json" ] && [ "$("$JQ" -r '.type // "local"' "$STATE/dests/$_did.json" 2>/dev/null)" = local ] && { _xp="$("$JQ" -r '.path // empty' "$STATE/dests/$_did.json" 2>/dev/null)"; [ -n "$_xp" ] && [ "$_xp" != "/data/media/0/VDBackup" ] && _xd="$_xp/vdbackup/.export"; }
    printf '{"ok":true,"exports":['
    first=1
    for f in $(ls -t "$_xd"/vdbackup-config-*.tar.zst.age 2>/dev/null); do
      [ -f "$f" ] || continue
      sz="$(stat -c %s "$f" 2>/dev/null || echo 0)"
      [ "$first" = 1 ] || printf ','; first=0
      printf '{"ref":"%s","name":"%s","size":%s}' "$(jstr "$f")" "$(jstr "$(basename "$f")")" "$sz"
    done
    printf ']}\n' ;;

  wipe-credentials)
    # rclone remotes and the Telegram login are credentials too
    # remove stored remote credentials and the device encryption key. Destinations and
    # jobs stay, but they will need their passwords re-entered; backups are untouched.
    rm -f "$SECRETS/creds"/* "$SECRETS/keys"/* "$SECRETS/rclone.conf" 2>/dev/null; rm -rf "$SECRETS/telegram" 2>/dev/null
    ok '"wiped":true' ;;

  reset-data)
    # Scoped self-reset to start fresh. DESTRUCTIVE, the WebUI gates it behind an explicit
    # confirm. Only ever touches this module's own state ($STATE), its credentials ($SECRETS) and
    # the backup roots (each guarded to a */VDBackup or */vdbackup path), never anything else and
    # never a cloud remote. ARGS: {config:bool, backups:bool}; either/both.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _j="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    _rc="$(printf '%s' "$_j" | "$JQ" -r '.config // false' 2>/dev/null)"
    _rb="$(printf '%s' "$_j" | "$JQ" -r '.backups // false' 2>/dev/null)"
    _did=""
    if [ "$_rb" = true ]; then
      # collect every backup root FIRST (local_dest_roots reads $STATE/dests, which a config reset
      # below would remove), then delete each, guarded so only a VDBackup/vdbackup dir is ever hit.
      { for _u in $(ls -d /data/media/[0-9]* 2>/dev/null | sed 's|.*/||'); do bdir "$_u"; done; local_dest_roots; } \
        | while IFS= read -r _r; do
            [ -n "$_r" ] || continue
            case "$_r" in */VDBackup|*/vdbackup) [ -d "$_r" ] && rm -rf "$_r" 2>/dev/null ;; esac
          done
      _did="backups"
    fi
    if [ "$_rc" = true ]; then
      printf '{}\n' > "$STATE/config.json" 2>/dev/null; chmod 600 "$STATE/config.json" 2>/dev/null
      rm -rf "$STATE/dests" "$STATE/jobs" "$STATE/iconcache" "$STATE/staging" 2>/dev/null
      rm -f "$SECRETS/creds"/* "$SECRETS/keys"/* "$SECRETS/rclone.conf" 2>/dev/null; rm -rf "$SECRETS/telegram" 2>/dev/null
      _did="${_did:+$_did,}config"
    fi
    printf '{"ts":"%s","op":"reset-data","scope":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$_did" >> "$LOGS/audit.jsonl" 2>/dev/null
    ok "\"reset\":\"$_did\"" ;;

  cloud-status)
    # what cloud binaries are available (embedded in bin/ or fetched into $STATE/bin),
    # and whether this (lite) build can fetch them on demand + the download size.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    has_r=false; { [ -x "$BIN/rclone" ] || [ -x "$STATE/bin/rclone" ]; } && has_r=true
    has_s=false; { [ -x "$BIN/restic" ] || [ -x "$STATE/bin/restic" ]; } && has_s=true
    fetchable=false; size=0
    if [ -f "$MODDIR/etc/cloud_addons.json" ]; then
      url="$("$JQ" -r --arg a "$BINABI" '.[$a].url // empty' "$MODDIR/etc/cloud_addons.json" 2>/dev/null)"
      [ -n "$url" ] && fetchable=true
      size="$("$JQ" -r --arg a "$BINABI" '.[$a].size // 0' "$MODDIR/etc/cloud_addons.json" 2>/dev/null)"
      case "$size" in ''|*[!0-9]*) size=0 ;; esac
    fi
    "$JQ" -nc --argjson r "$has_r" --argjson s "$has_s" --argjson f "$fetchable" --argjson sz "$size" \
      '{ok:true,rclone:$r,restic:$s,fetchable:$f,size:$sz}' ;;

  special-categories)
    # available special-backup categories + whether each has data on this device.
    # dns/system_settings are settings-based (not path-based); system_settings is
    # opt-in (it overwrites device settings on restore, gated by .system_settings).
    u="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | \
         "$(command -v "$BIN/jq" 2>/dev/null || echo jq)" -r '.user // 0' 2>/dev/null)"
    case "$u" in ''|*[!0-9]*) u=0 ;; esac
    avail() { for p in "$@"; do [ -e "$p" ] && { echo true; return; }; done; echo false; }
    m="$(avail "/data/user/$u/com.android.providers.telephony" "/data/user_de/$u/com.android.providers.telephony")"
    rcs="$(avail "/data/user/$u/com.google.android.apps.messaging" "/data/user_de/$u/com.google.android.apps.messaging")"
    c="$(avail "/data/user/$u/com.android.providers.contacts" "/data/user_de/$u/com.android.providers.contacts")"
    w="$(avail /data/misc/wifi /data/misc/apexdata/com.android.wifi)"
    b="$(avail /data/misc/bluedroid /data/misc/bluetooth "/data/user/$u/com.android.bluetooth")"
    cal="$(avail "/data/user/$u/com.android.providers.calendar" "/data/user_de/$u/com.android.providers.calendar")"
    wp="$(avail "/data/system/users/$u/wallpaper" "/data/system/users/$u/wallpaper_lock" "/data/system/users/$u/wallpaper_info.xml")"
    dnsmode="$(env -u LD_LIBRARY_PATH /system/bin/settings get global private_dns_mode 2>/dev/null)"
    dns=false; case "$dnsmode" in ''|null) ;; *) dns=true ;; esac
    printf '{"ok":true,"categories":[{"id":"messages","available":%s},{"id":"rcs","available":%s},{"id":"contacts","available":%s},{"id":"wifi","available":%s},{"id":"bluetooth","available":%s},{"id":"calendar","available":%s},{"id":"wallpaper","available":%s},{"id":"dns","available":%s},{"id":"system_settings","available":true,"opt_in":true}]}\n' "$m" "$rcs" "$c" "$w" "$b" "$cal" "$wp" "$dns" ;;

  special-list)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    u="$(printf '%s' "$_a" | "$JQ" -r '.user // 0' 2>/dev/null)"
    case "$u" in ''|*[!0-9]*) u=0 ;; esac
    # Optional .dest: a configured local-dir destination (SD) lists its own .special; otherwise internal.
    _did="$(printf '%s' "$_a" | "$JQ" -r '.dest // empty' 2>/dev/null)"; _dp=""
    [ -n "$_did" ] && [ -f "$STATE/dests/$_did.json" ] && [ "$("$JQ" -r '.type // "local"' "$STATE/dests/$_did.json" 2>/dev/null)" = local ] && _dp="$("$JQ" -r '.path // empty' "$STATE/dests/$_did.json" 2>/dev/null)"
    if [ -n "$_dp" ] && [ "$_dp" != "$(bdir "$u")" ]; then _bk="$_dp/vdbackup/.special"; else _bk="$(bdir "$u")/.special"; fi
    printf '{"ok":true,"backups":['
    first=1
    for m in "$_bk"/*/manifest.json; do
      [ -f "$m" ] || continue
      ref="$(dirname "$m")"
      row "$(printf '%s' "$(read_meta "$ref")" | "$JQ" -c --arg ref "$ref" '{ref:$ref, created_at:.created_at, categories:(.categories // null), encrypted:.encrypted, locked:.locked}' 2>/dev/null)"
    done
    printf ']}\n' ;;

  adb-list)
    # Lazy one-level listing of the /data/adb tree for the filesystem-backup picker. Returns each
    # child's name/type/size/has_children. Confined to /data/adb; file size is exact, dir size is
    # deferred (0) and fetched on demand (adb-du) so the listing stays snappy on large subtrees.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    p="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.path // "/data/adb"' 2>/dev/null)"
    case "$p" in /data/adb|/data/adb/*) : ;; *) err ERR_BAD_PATH "outside /data/adb"; exit 0 ;; esac
    case "$p" in *..*) err ERR_BAD_PATH "traversal"; exit 0 ;; esac
    [ -d "$p" ] || { err ERR_NO_PATH "not a directory"; exit 0; }
    printf '{"ok":true,"path":"%s","entries":[' "$(jstr "$p")"
    first=1
    for e in "$p"/* "$p"/.*; do
      { [ -e "$e" ] || [ -L "$e" ]; } || continue
      nm="${e##*/}"; case "$nm" in .|..) continue ;; esac
      if [ -L "$e" ]; then ty=link; sz=0; hc=false
      elif [ -d "$e" ]; then
        ty=dir; sz=0; hc=false
        for _c in "$e"/* "$e"/.*; do case "${_c##*/}" in .|..) ;; *) { [ -e "$_c" ] || [ -L "$_c" ]; } && { hc=true; break; } ;; esac; done
      else ty=file; sz="$(stat -c %s "$e" 2>/dev/null || echo 0)"; case "$sz" in ''|*[!0-9]*) sz=0 ;; esac; hc=false
      fi
      [ "$first" = 1 ] || printf ','; first=0
      printf '{"name":"%s","type":"%s","size":%s,"has_children":%s}' "$(jstr "$nm")" "$ty" "$sz" "$hc"
    done
    printf ']}\n' ;;

  adb-du)
    # On-demand recursive size of one /data/adb subtree (bytes), for the picker to annotate a dir.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    p="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.path // empty' 2>/dev/null)"
    case "$p" in /data/adb|/data/adb/*) : ;; *) err ERR_BAD_PATH "outside /data/adb"; exit 0 ;; esac
    case "$p" in *..*) err ERR_BAD_PATH "traversal"; exit 0 ;; esac
    [ -e "$p" ] || { err ERR_NO_PATH "no path"; exit 0; }
    sz="$(du -sk "$p" 2>/dev/null | cut -f1)"; case "$sz" in ''|*[!0-9]*) sz=0 ;; esac   # toybox du: -k (KiB), no -B
    ok "\"path\":\"$(jstr "$p")\",\"size\":$("$JQ" -n "${sz:-0} * 1024")" ;;

  adb-backups)
    # list the /data/adb filesystem backups (local .adb store, like path-list)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _bk="$(bdir 0)/.adb"
    printf '{"ok":true,"backups":['
    first=1
    for m in "$_bk"/*/manifest.json; do
      [ -f "$m" ] || continue
      _r="$(dirname "$m")"
      row "$(printf '%s' "$(read_meta "$_r")" | "$JQ" -c --arg ref "$_r" '{ref:$ref, created_at:.created_at, mode:.mode, paths:(.paths // null), encryption:(.encryption // (if .encrypted then "age" else "none" end)), encrypted:.encrypted, locked:.locked}' 2>/dev/null)"
    done
    printf ']}\n' ;;

  keystore-backups)
    # list the KeyStore vault backups (local .keystore store) with the backend each was made under
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _bk="$(bdir 0)/.keystore"
    printf '{"ok":true,"backend":"%s","backups":[' "$(jstr "$(keystore_backend)")"
    first=1
    for m in "$_bk"/*/manifest.json; do
      [ -f "$m" ] || continue
      _r="$(dirname "$m")"
      row "$("$JQ" -c --arg ref "$_r" '{ref:$ref, created_at:.created_at, keystore_backend:(.keystore_backend // null), sha256:(.sha256 // null)}' "$m" 2>/dev/null)"
    done
    printf ']}\n' ;;

  keystore-app-check)
    # quick read-only UI pre-check: does this app keep KeyStore-backed secrets? (shared_prefs marker
    # or a keystore2 key for its uid) so the backup modal can warn before the backup, not only after.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _d="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    _p="$(printf '%s' "$_d" | "$JQ" -r '.package // empty' 2>/dev/null)"
    _u="$(printf '%s' "$_d" | "$JQ" -r '.user // 0' 2>/dev/null)"; case "$_u" in ''|*[!0-9]*) _u=0 ;; esac
    valid_pkg "$_p" || { ok '"keystore":false'; exit 0; }
    _dd="/data/user/$_u/$_p"; _ks=false
    if [ -d "$_dd/shared_prefs" ] && { ls "$_dd/shared_prefs/"FlutterSecure*.xml >/dev/null 2>&1 \
         || grep -lqE 'androidx_security_crypto_encrypted_[a-z_]*keyset__' "$_dd/shared_prefs/"*.xml 2>/dev/null; }; then _ks=true; fi
    if [ "$_ks" = false ]; then
      _uid="$(stat -c %u "$_dd" 2>/dev/null)"; _SQ="$BIN/sqlite3"
      if [ -n "$_uid" ] && [ "$_uid" -ge 10000 ] 2>/dev/null && [ -x "$_SQ" ] && [ -f /data/misc/keystore/persistent.sqlite ]; then
        _n="$("$_SQ" "file:/data/misc/keystore/persistent.sqlite?immutable=1" "SELECT count(*) FROM keyentry WHERE domain=0 AND namespace=$_uid;" 2>/dev/null)"
        case "$_n" in ''|0) : ;; *) _ks=true ;; esac
      fi
    fi
    ok "\"keystore\":$_ks" ;;

  keystore-safeguard)
    # proactive, LOCAL, root-only, keep-last-N snapshot of the keystore (+ backend crypto) while it is
    # known-good, so a mistake made OUTSIDE VDBackup (a backend switch, a bad config) is undoable. Same
    # doctrine as the ssaid/packages.xml .bak copies: plaintext under $STATE (0700), deduped by sha so
    # repeated boots in the same state keep only one entry (history survives), keep the last N.
    [ "$(cfg .keystore_safeguard)" = false ] && { ok '"skipped":"disabled"'; exit 0; }
    _TAR="$BIN/tar"; _ZSTD="$BIN/zstd"
    { [ -x "$_TAR" ] && [ -x "$_ZSTD" ]; } || { ok '"skipped":"no-bins"'; exit 0; }
    _TH="$("$_TAR" --help 2>&1)"; if echo "$_TH" | grep -q -- '--xattrs'; then _TC="--acls --xattrs --selinux -p"; elif echo "$_TH" | grep -q -- '--selinux'; then _TC="--selinux"; else _TC="-p"; fi
    _sgd="$STATE/keystore_safeguards"; mkdir -p "$_sgd"; chmod 700 "$_sgd" 2>/dev/null
    _keep="$(cfg .keystore_safeguard_keep)"; case "$_keep" in ''|null|*[!0-9]*) _keep=3 ;; esac; [ "$_keep" -ge 1 ] 2>/dev/null || _keep=3
    _kssha="$(sha256sum /data/misc/keystore/persistent.sqlite 2>/dev/null | cut -d' ' -f1)"
    _newest="$(ls -t "$_sgd"/*.sha 2>/dev/null | head -1)"
    { [ -n "$_newest" ] && [ -n "$_kssha" ] && [ "$_kssha" = "$(cat "$_newest" 2>/dev/null)" ]; } && { ok '"skipped":"unchanged"'; exit 0; }
    _sgl="$STAGING/ksg.$$"; : > "$_sgl"
    for _p in data/misc/keystore data/adb/teesim data/adb/tricky_store data/system/packages.list; do ns_test -e "/$_p" && printf '%s\n' "$_p" >> "$_sgl"; done
    [ -s "$_sgl" ] || { rm -f "$_sgl"; ok '"skipped":"empty"'; exit 0; }
    _ts="$(date -u +%Y%m%dT%H%M%SZ)"
    # a failed tar still leaves a tiny valid zstd frame: its exit code decides, not the size
    { exec_ns "$_TAR" $_TC -C / -c -T "$_sgl" 2>/dev/null || { [ $? -gt 1 ] && : > "$_sgl.bad"; }; } | "$_ZSTD" -q -T0 -c > "$_sgd/$_ts.tar.zst" 2>/dev/null || : > "$_sgl.bad"
    "$_ZSTD" -tq "$_sgd/$_ts.tar.zst" >/dev/null 2>&1 || : > "$_sgl.bad"   # cut short on a full disk
    [ -f "$_sgl.bad" ] && rm -f "$_sgd/$_ts.tar.zst"
    rm -f "$_sgl" "$_sgl.bad"
    [ -s "$_sgd/$_ts.tar.zst" ] || { rm -f "$_sgd/$_ts.tar.zst"; err ERR_BACKUP_TAR "safeguard snapshot failed"; exit 0; }
    [ -n "$_kssha" ] && printf '%s' "$_kssha" > "$_sgd/$_ts.sha"; keystore_backend > "$_sgd/$_ts.backend"
    chmod 600 "$_sgd/$_ts".* 2>/dev/null
    _n=0; for f in $(ls -t "$_sgd"/*.tar.zst 2>/dev/null); do _n=$((_n+1)); [ "$_n" -le "$_keep" ] && continue; b="${f%.tar.zst}"; rm -f "$f" "$b.sha" "$b.backend"; done
    ok "\"saved\":\"$_ts\",\"backend\":\"$(jstr "$(keystore_backend)")\"" ;;

  keystore-safeguards)
    # list the proactive safeguards (newest first) for the UI
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _sgd="$STATE/keystore_safeguards"
    printf '{"ok":true,"backend":"%s","safeguards":[' "$(jstr "$(keystore_backend)")"
    first=1
    for f in $(ls -t "$_sgd"/*.tar.zst 2>/dev/null); do
      [ -f "$f" ] || continue; [ "$first" = 1 ] || printf ','; first=0
      b="${f%.tar.zst}"
      printf '{"ref":"%s","ts":"%s","backend":"%s","size":%s}' "$f" "$(basename "$b")" "$(jstr "$(cat "$b.backend" 2>/dev/null)")" "$(stat -c %s "$f" 2>/dev/null || echo 0)"
    done
    printf ']}\n' ;;

  ssaid-apply)
    # boot step (post-fs-data): put back the device IDs restored since the last boot, before Android reads the list. Only the
    # bundled converter: the one of Android runs on Java, which is not up yet.
    audit() { audit_line "$(printf '"op":"ssaid-apply","opid":"boot","detail":"%s"' "$(jstr "$1")")"; }
    xml_locked() { xml_edit "$@"; }
    abx_to_xml() { "$BIN/abx2xml" "$1" "$2" 2>/dev/null && [ -s "$2" ]; }
    xml_to_abx() { "$BIN/xml2abx" "$1" "$2" 2>/dev/null && [ -s "$2" ]; }
    for _sf in "$STATE/ssaid.pending"/*; do
      [ -f "$_sf" ] || continue
      _sp="${_sf##*/}"; _su="${_sp%%.*}"; _sp="${_sp#*.}"; _sv="$(cat "$_sf")"; rm -f "$_sf"   # one try: a boot is never held twice
      _sa="$(grep -F "$_sp " /data/system/packages.list 2>/dev/null | while read -r _s1 _s2 _s3; do [ "$_s1" = "$_sp" ] && echo "$_s2"; done | head -1)"
      case "$_su$_sa" in ''|*[!0-9]*) continue ;; esac; case "$_sv" in ''|*[!0-9a-fA-F]*) continue ;; esac
      [ -n "$_sa" ] || { audit "ssaid dropped, no longer installed: $_sp"; continue; }
      ssaid_restore "$_sp" "$_su" "$_sv" "$(( _su * 100000 + _sa % 100000 ))"
    done
    exit 0 ;;

  keystore-vault-apply)
    # boot step (post-fs-data): apply a staged KeyStore vault swap BEFORE keystore2 opens the db.
    # Atomic same-fs mv; the previous keystore is moved aside (kept until the next vault restore) as an extra rollback.
    _pend="$STATE/ksvault.pending"
    [ -f "$_pend" ] || exit 0
    _new="$(cat "$_pend" 2>/dev/null)"; rm -f "$_pend"
    { [ -n "$_new" ] && [ -d "$_new" ]; } || { audit_line "$(printf '"op":"keystore-vault-apply","opid":"boot","detail":"%s"' "staged dir missing")"; [ -n "$_new" ] && rm -rf "${_new%/data/misc/keystore}" 2>/dev/null; exit 0; }
    # integrity gate again at boot: never swap in a db that does not open
    if [ -f "$_new/persistent.sqlite" ] && [ -x "$SQLITE" ]; then
      [ "$("$SQLITE" "file:$_new/persistent.sqlite?immutable=1" 'PRAGMA integrity_check;' 2>/dev/null | head -1)" = ok ] \
        || { audit_line "$(printf '"op":"keystore-vault-apply","opid":"boot","detail":"%s"' "staged db failed integrity_check, not swapping")"; rm -rf "${_new%/data/misc/keystore}" 2>/dev/null; exit 0; }
    fi
    # asked again now: the screen lock may have changed since, and its key is in there
    ks_same_lock "$_new" || { audit_line "$(printf '"op":"keystore-vault-apply","opid":"boot","detail":"%s"' "the screen lock changed, not swapping")"; rm -rf "${_new%/data/misc/keystore}" 2>/dev/null; exit 0; }
    rm -rf /data/misc/.vdks_prev.* 2>/dev/null   # clear a previous boot's aside before making a new one
    _ks=/data/misc/keystore; _aside="/data/misc/.vdks_prev.$(date -u +%s)"
    if mv "$_ks" "$_aside" 2>/dev/null; then
      if mv "$_new" "$_ks" 2>/dev/null; then
        audit_line "$(printf '"op":"keystore-vault-apply","opid":"boot","detail":"%s"' "swapped in staged keystore (previous kept at $_aside)")"
        ks_backend_put "${_new%/data/misc/keystore}"
      else
        mv "$_aside" "$_ks" 2>/dev/null; audit_line "$(printf '"op":"keystore-vault-apply","opid":"boot","detail":"%s"' "swap FAILED, restored previous keystore")"
      fi
    else
      audit_line "$(printf '"op":"keystore-vault-apply","opid":"boot","detail":"%s"' "could not move current keystore aside, not swapping")"
    fi
    rm -rf "${_new%/data/misc/keystore}" 2>/dev/null   # cleanup staging parent
    exit 0 ;;

  adb-index)
    # the stored verbose file listing of one /data/adb backup, for the restore tree picker
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    ref="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.ref // empty' 2>/dev/null)"
    case "$ref" in /data/media/*/VDBackup/.adb/*) : ;; *) err ERR_BAD_REF "bad ref"; exit 0 ;; esac
    case "$ref" in *..*) err ERR_BAD_REF "traversal"; exit 0 ;; esac
    _bipw="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.password // empty' 2>/dev/null)"
    # An encrypted /data/adb backup seals its file index too; the tree picker needs the passphrase.
    if [ -f "$ref/index.txt.gz.age" ]; then
      [ -n "$_bipw" ] || { err ERR_CRYPTO_PASS "passphrase required"; exit 0; }
      _ix="$(dec_mani_pw "$_bipw" "$ref/index.txt.gz.age")" || { err ERR_CRYPTO_PASS "wrong passphrase"; exit 0; }
      gzip -dc "$_ix" 2>/dev/null | "$JQ" -R -s -c '{ok:true,lines:(split("\n")|map(select(length>0)))}'; rm -f "$_ix"
    elif [ -f "$ref/index.txt.gz" ]; then
      gzip -dc "$ref/index.txt.gz" 2>/dev/null | "$JQ" -R -s -c '{ok:true,lines:(split("\n")|map(select(length>0)))}'
    else err ERR_NO_BACKUP "no index"; exit 0; fi ;;

  progress)
    opid="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    case "$opid" in ''|*[!A-Za-z0-9._-]*) err ERR_BAD_OPID "invalid opid"; exit 0 ;; esac   # same charset guard as detach(): opid feeds a path
    f="$LOGS/progress-$opid.json"
    # A worker killed outright (SIGKILL, low memory) cannot write a result: with its pid gone and still no
    # result on a second look, report it as dead instead of repeating the last percent forever.
    if [ -s "$f" ] && ! grep -q '"done": *true' "$f" 2>/dev/null; then
      # a slow device may take long to start the worker: no pid yet is not a death while the operation is this young
      _pgy=0
      if [ ! -e "$LOGS/$opid.pid" ] && grep -q '"phase":"starting"' "$f" 2>/dev/null; then
        _pgm="$(stat -c %Y "$f" 2>/dev/null)"; case "$_pgm" in ''|*[!0-9]*) : ;; *) [ $(( $(date +%s) - _pgm )) -lt 60 ] && _pgy=1 ;; esac
      fi
      if [ "$_pgy" = 0 ] && ! op_alive "$opid" && ! grep -q '"done": *true' "$f" 2>/dev/null; then
        printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":false,"code":"ERR_WORKER_DIED"}\n' "$(jstr "$opid")"; exit 0
      fi
    fi
    if [ -s "$f" ]; then cat "$f"; else ok "\"opid\":\"$(jstr "$opid")\",\"percent\":0,\"phase\":\"starting\""; fi ;;

  cancel)
    opid="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    case "$opid" in ''|*[!A-Za-z0-9._-]*) err ERR_BAD_OPID "invalid opid"; exit 0 ;; esac   # opid feeds a path
    pid=""; op_alive "$opid" && pid="$(cat "$LOGS/$opid.pid" 2>/dev/null)"   # never signal a pid that is no longer this operation
    case "$pid" in ''|*[!0-9]*) pid="" ;; esac   # a non-numeric pid would make kill -"$pid" target a signal/arbitrary group
    if [ -n "$pid" ]; then kill -TERM -"$pid" 2>/dev/null || kill "$pid" 2>/dev/null; fi
    ok "\"cancelled\":\"$(jstr "$opid")\"" ;;

  list-ops)
    # active operations, so the UI can reattach after being reopened
    printf '{"ok":true,"ops":['
    first=1
    for p in "$LOGS"/*.pid; do
      [ -e "$p" ] || continue
      id="$(basename "$p" .pid)"
      case "$id" in scheduler.loop) continue ;; esac   # the heartbeat is not an operation
      op_alive "$id" || continue   # a killed worker leaves its pid file: the UI must not reattach to it
      [ "$first" = 1 ] || printf ','; first=0
      _lpj="$(cat "$LOGS/progress-$id.json" 2>/dev/null)"; case "$_lpj" in '{'*'}') : ;; *) _lpj='{}' ;; esac
      printf '{"opid":"%s","progress":%s}' "$(jstr "$id")" "$_lpj"
    done
    printf ']}\n' ;;

  import-scan)
    # list importable backups from another app (read-only). from=neo|databackup
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    from="$(printf '%s' "$a" | "$JQ" -r '.from // "neo"')"
    path="$(printf '%s' "$a" | "$JQ" -r '.path // empty')"
    case "$from" in
      neo)
        [ -n "$path" ] || path=/storage/emulated/0/NeoBackup
        printf '{"ok":true,"from":"neo","backups":['
        first=1
        for prop in "$path"/*/*.properties; do
          [ -f "$prop" ] || continue
          dir="${prop%.properties}"
          # encryption is the per-file .enc suffix, not metadata cipherType/iv
          enc=false; ls "$dir"/*.enc >/dev/null 2>&1 && enc=true
          row "$("$JQ" -c --arg dir "$dir" --argjson enc "$enc" \
            '{source:"neo", ref:$dir, package:.packageName, label:.packageLabel,
              versionName:.versionName, versionCode:.versionCode,
              encrypted:$enc, compression:.compressionType,
              hasApk:(.hasApk // (.sourceDir!=null)), hasData:(.hasAppData // false), date:.backupDate}' "$prop" 2>/dev/null)"
        done
        printf ']}\n' ;;
      databackup)
        [ -n "$path" ] || path=/storage/emulated/0/DataBackup
        printf '{"ok":true,"from":"databackup","backups":['
        first=1
        for cfg in "$path"/apps/*/*/package_restore_config.json; do
          [ -f "$cfg" ] || continue
          dir="${cfg%/package_restore_config.json}"; pkg="$(basename "$(dirname "$dir")")"
          cmp=zstd; for _x in "$dir"/*.tar.lz4; do [ -f "$_x" ] && cmp=lz4; done; for _x in "$dir"/*.tar; do [ -f "$_x" ] && cmp=none; done
          _dbr="$("$JQ" -c --arg dir "$dir" --arg pkg "$pkg" --arg cmp "$cmp" \
            '{source:"databackup", ref:$dir, package:($pkg),
              versionName:(.versionName // .packageInfo.versionName // null),
              versionCode:(.versionCode // .packageInfo.versionCode // null),
              encrypted:false, compression:$cmp}' "$cfg" 2>/dev/null)"
          [ -n "$_dbr" ] || _dbr="$(printf '{"source":"databackup","ref":"%s","package":"%s","encrypted":false}' "$(jstr "$dir")" "$(jstr "$pkg")")"
          row "$_dbr"
        done
        printf ']}\n' ;;
      *) err ERR_IMPORT_FROM "unknown import source: $from" ;;
    esac ;;

  backup-index)
    # Fast {pkg: newest versionCode} map for the Apps tab badge/filter, WITHOUT the full
    # list-backups (which the Apps tab used only for this and which costs ~43 s on an SD card).
    # Directory names only: one find per root (via direct_root), one jq, no per-backup fork. A
    # mirror has no versionCode in its dir name, so it maps to 0; the UI treats 0 as "backed up"
    # (a mirror is a live sync, not "updated"), never as a stale version.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _u="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.user // 0' 2>/dev/null)"
    case "$_u" in ''|*[!0-9]*) _u=0 ;; esac
    {
      while IFS= read -r _bk; do
        [ -n "$_bk" ] || continue
        _dr="$(direct_root "$_bk")"; [ -d "$_dr" ] || continue
        _fgn=""; [ "$_bk" = "$(bdir "$_u")" ] || _fgn="$(foreign_backups "$_u" "$_dr")"
        find "$_dr" -mindepth 2 -maxdepth 2 -type d ! -path "$_dr/.*/*" ! -name '.*' 2>/dev/null \
          | if [ -n "$_fgn" ]; then grep -vxF -e "$_fgn"; else cat; fi
        find "$_dr/.mirror/vdbackup" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sed 's#$#/_0#'
      done <<EOF
$(backup_roots "$_u")
EOF
    } | "$JQ" -R -s -c '{ok:true,index:(split("\n")|map(select(length>1)|split("/")
        |{p:.[-2],v:((.[-1]|split("_")|last|tonumber?)//0)}|select(.p|startswith(".")|not))
        |reduce .[] as $x ({}; .[$x.p]=([.[$x.p]//0,$x.v]|max)))}' ;;

  list-backups)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    pkg="$(printf '%s' "$_a" | "$JQ" -r '.package // empty' 2>/dev/null)"
    case "$pkg" in '') : ;; *) valid_pkg "$pkg" || { err ERR_BAD_PKG "invalid package"; exit 0; } ;; esac   # the UI may fetch a single app's backups
    _u="$(printf '%s' "$_a" | "$JQ" -r '.user // 0' 2>/dev/null)"
    printf '{"ok":true,"backups":['
    first=1
    while IFS= read -r _bk; do
    [ -n "$_bk" ] || continue
    _dr="$(direct_root "$_bk")"   # read manifests from the raw mount (fast); ref stays the original root
    _fgn=""; [ "$_bk" = "$(bdir "${_u:-0}")" ] || _fgn="
$(foreign_backups "${_u:-0}" "$_dr")
"
    for m in "$_dr"/${pkg:-*}/*/manifest.json; do
      [ -f "$m" ] || continue
      _rdir="$(dirname "$m")"; ref="$_bk/${_rdir#"$_dr"/}"
      case "$_fgn" in *"
$_rdir
"*) continue ;; esac   # shown when that user is the chosen one
      # the APK is stored as base*.apk.zst (recorded under package.apk.files), not as a
      # manifest items[] entry, so surface it as a selectable "apk" item when present -
      # otherwise the restore dialog can never offer it and an uninstalled app is never
      # reinstalled. Detect by disk so imported (Neo/DataBackup) backups count too.
      _hasapk=false; ls "$_rdir"/base*.apk.zst* >/dev/null 2>&1 && _hasapk=true
      # user-set name + tags live in a sidecar note.json in the backup dir, so they travel with
      # the backup on export/import and never touch the immutable manifest. Default when absent.
      _nt="$("$JQ" -c '{note:(.note//""),tags:((.tags//[])|map(select(type=="string")))}' "$_rdir/note.json" 2>/dev/null)"; case "$_nt" in '') _nt='{"note":"","tags":[]}' ;; esac
      _pin=false; [ -f "$_rdir/.pinned" ] && _pin=true   # pinned backups are exempt from retention (#pin)
      # Pull the listing fields from the plaintext manifest OR, for an encrypted backup, from
      # the device-key stub (fast, no passphrase); locked:true marks one whose stub this device
      # cannot open (moved from elsewhere), still restorable with the passphrase.
      row "$(printf '%s' "$(backup_listing "$_rdir")" | "$JQ" -c --arg ref "$ref" --argjson hasapk "$_hasapk" --argjson nt "$_nt" --argjson pin "$_pin" \
        '{ref:$ref, package:.package, label:.label, versionName:.versionName,
          versionCode:.versionCode, created_at:.created_at, mode:.mode,
          note:$nt.note, tags:$nt.tags, pinned:$pin, encrypted:.encrypted, locked:.locked,
          keystore_secrets:(.keystore_secrets // false), keystore_backend:(.keystore_backend // null),
          items:((if $hasapk then ["apk"] else [] end) + .types)}' 2>/dev/null)"
    done
    done <<EOF
$(backup_roots "$_u")
EOF
    # Mirror backups: a Mirror keeps ONE live copy per app under
    # <backups_dir>/.mirror/vdbackup/<pkg>/{component,meta.json}, no <TS_VC> level and no
    # manifest.json, so the loop above (keyed on manifest.json) never lists them. Surface each as
    # a single mode:"mirror" entry. Restore resolves a mirror by dest+package (do_restore_mirror),
    # not by ref, so dest is the default local store. A mirror's meta.json is framework state,
    # not a manifest, so there is no versionCode/label, the UI falls back to the package name;
    # created_at is the dir mtime (ms, so the frontend's shortDate parses it like a full backup).
    # On a configured folder the owner's Mirrors sit beside the other backups, the other users' under .user<id>.
    while IFS="$(printf '\t')" read -r _mdest _mroot; do
    for _md in "$(direct_root "$_mroot")"/${pkg:-*}/.; do
      _mp="${_md%/.}"; [ -d "$_mp" ] || continue; _mref="$_mroot/${_mp##*/}"
      _mpkg="${_mp##*/}"; case "$_mpkg" in ''|'*') continue ;; esac
      _mit=""; for _c in data data_de external obb media apk; do [ -d "$_mp/$_c" ] && _mit="$_mit\"$_c\","; done
      [ -n "$_mit" ] || continue   # a dir with no restorable component is not a backup
      _mts="$(stat -c %Y "$_mp" 2>/dev/null || echo 0)"; case "$_mts" in ''|*[!0-9]*) _mts=0 ;; esac
      _mnt="$("$JQ" -c '{note:(.note//""),tags:((.tags//[])|map(select(type=="string")))}' "$_mp/note.json" 2>/dev/null)"; case "$_mnt" in '') _mnt='{"note":"","tags":[]}' ;; esac
      _mlb="$("$JQ" -r '.package.label // empty' "$_mp/meta.json" 2>/dev/null)"; [ -n "$_mlb" ] || _mlb="$_mpkg"
      [ "$first" = 1 ] || printf ','; first=0
      printf '{"ref":"%s","package":"%s","label":"%s","mode":"mirror","dest":"%s","versionName":"","versionCode":0,"created_at":%s000,"note":%s,"tags":%s,"items":[%s]}' \
        "$(jstr "$_mref")" "$(jstr "$_mpkg")" "$(jstr "$_mlb")" "$(jstr "$_mdest")" "$_mts" \
        "$(printf '%s' "$_mnt" | "$JQ" -c '.note')" "$(printf '%s' "$_mnt" | "$JQ" -c '.tags')" "${_mit%,}"
    done
    done <<EOF
$(mirror_roots "$_u")
EOF
    printf ']}\n' ;;

  note-set)
    # set or clear a backup's user name + tags (sidecar note.json in the backup dir, so it
    # travels with the backup on export/import). ref must be inside a VDBackup store; no traversal.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    ref="$(printf '%s' "$_a" | "$JQ" -r '.ref // empty' 2>/dev/null)"
    [ -n "$(ref_root "$ref")" ] || { err ERR_BAD_REF "bad ref"; exit 0; }   # internal store or a configured local destination, no traversal
    [ -d "$ref" ] || { err ERR_NO_BACKUP "no backup"; exit 0; }
    _nt="$(printf '%s' "$_a" | "$JQ" -c '{note:((.note//"")|tostring|.[0:200]),tags:((.tags//[])|map(select(type=="string")|.[0:40])|map(select(length>0))|unique|.[0:32])}' 2>/dev/null)"
    case "$_nt" in '') _nt='{"note":"","tags":[]}' ;; esac
    if [ "$(printf '%s' "$_nt" | "$JQ" -r '(.note=="" and (.tags|length)==0)' 2>/dev/null)" = true ]; then
      rm -f "$ref/note.json"
    else
      { printf '%s\n' "$_nt" > "$ref/.note.tmp" && mv -f "$ref/.note.tmp" "$ref/note.json"; } 2>/dev/null || { rm -f "${ref:?}/.note.tmp"; err ERR_CONFIG_WRITE "could not write the note"; exit 0; }
    fi
    printf '{"ok":true}\n' ;;

  pin-set)
    # pin/unpin a backup so retention (prune_pkg) never deletes it. A `.pinned` marker file in the
    # backup dir: its presence = pinned. It lives in the backup dir, so it travels on export/import.
    # Same ref guards as note-set (must be under a VDBackup store, no traversal).
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    ref="$(printf '%s' "$_a" | "$JQ" -r '.ref // empty' 2>/dev/null)"
    [ -n "$(ref_root "$ref")" ] || { err ERR_BAD_REF "bad ref"; exit 0; }   # internal store or a configured local destination, no traversal
    [ -d "$ref" ] || { err ERR_NO_BACKUP "no backup"; exit 0; }
    _pin="$(printf '%s' "$_a" | "$JQ" -r '.pinned // false' 2>/dev/null)"
    if [ "$_pin" = true ]; then touch "$ref/.pinned" 2>/dev/null; else rm -f "$ref/.pinned"; _pin=false; fi
    [ "$([ -f "$ref/.pinned" ] && echo true || echo false)" = "$_pin" ] || { err ERR_CONFIG_WRITE "could not change the pin"; exit 0; }
    printf '{"ok":true,"pinned":%s}\n' "$_pin" ;;

  pass-set-global)
    # Store or clear the global default passphrase (root-only, CE, 0600). Write-only, the value
    # is never returned; the UI only learns whether one is set.
    _pw="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.password // ""' 2>/dev/null)"
    secrets_init 2>/dev/null; mkdir -p "$SECRETS/creds" 2>/dev/null
    if [ -z "$_pw" ]; then rm -f "$SECRETS/creds/pass.global"
    else pass_put pass.global "$_pw" || exit 0; fi
    ok "\"set\":$([ -f "$SECRETS/creds/pass.global" ] && echo true || echo false)" ;;
  pass-set-app)
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    _pk="$(printf '%s' "$_a" | "$JQ" -r '.package // ""' 2>/dev/null)"
    case "$_pk" in ''|*/*|*' '*|*..*) err ERR_NO_PACKAGE "bad package"; exit 0 ;; esac
    _pw="$(printf '%s' "$_a" | "$JQ" -r '.password // ""' 2>/dev/null)"
    secrets_init 2>/dev/null; mkdir -p "$SECRETS/creds" 2>/dev/null
    if [ -z "$_pw" ]; then rm -f "$SECRETS/creds/pass.app.$_pk"
    else pass_put "pass.app.$_pk" "$_pw" || exit 0; fi
    ok "\"set\":$([ -f "$SECRETS/creds/pass.app.$_pk" ] && echo true || echo false)" ;;
  pass-status)
    _pk="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.package // ""' 2>/dev/null)"
    _ap=false; case "$_pk" in ''|*/*|*' '*|*..*) : ;; *) [ -f "$SECRETS/creds/pass.app.$_pk" ] && _ap=true ;; esac
    ok "\"global\":$([ -f "$SECRETS/creds/pass.global" ] && echo true || echo false),\"app\":$_ap" ;;

  path-list)
    # standalone folder/file backups (kind:"path") live under .paths/ in the backups
    # dir and are not app backups, so list-backups skips them. Same manifest shape.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    _bk="$(bdir "$(printf '%s' "$_a" | "$JQ" -r '.user // 0' 2>/dev/null)")"
    printf '{"ok":true,"backups":['
    first=1
    for m in "$_bk"/.paths/*/manifest.json; do
      [ -f "$m" ] || continue
      [ "$("$JQ" -r '.kind // empty' "$m" 2>/dev/null)" = path ] || continue
      _r="$(dirname "$m")"
      row "$(printf '%s' "$(read_meta "$_r")" | "$JQ" -c --arg ref "$_r" \
        '{ref:$ref, source:(.source // ""), created_at:(.created_at // ""),
          encryption:(.encryption // (if .encrypted then "age" else "none" end)), compression:(.compression // ""),
          encrypted:.encrypted, locked:.locked}' 2>/dev/null)"
    done
    printf ']}\n' ;;

  overview)
    # aggregate stats for the home/overview UI: app-backup counts, standalone path
    # backups, scheduled jobs, total backups size and the filesystem free/total.
    # Read-only; returns immediately. du is cheap on this tree.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    u="$(printf '%s' "$_a" | "$JQ" -r '.user // 0' 2>/dev/null)"; case "$u" in ''|*[!0-9]*) u=0 ;; esac
    bk="$(bdir "$u")"
    # Count across EVERY backup root (internal store + each configured local destination), exactly
    # like list-backups: a backup sent to a local dest lives there, not in the internal store, so
    # counting only bdir reported 0 for a user whose backups sit on an SD/USB local dest.
    # apps is de-duplicated by package (an app backed up to two roots is one app, N instances).
    apps=0; insts=0; paths=0; size=0
    _ovapps="$STATE/staging/overview.$$.apps"; mkdir -p "$STATE/staging"; : > "$_ovapps"
    for _r in $(backup_roots "$u"); do          # roots are validated, newline-separated, no spaces
      [ -d "$_r" ] || continue
      _dr="$(direct_root "$_r")"                 # count/du over the raw mount (fast on an SD/USB FUSE root)
      for d in "$_dr"/*/; do
        [ -d "$d" ] || continue
        case "$d" in "$_dr"/.paths/) continue ;; esac
        _c=0; for s in "$d"[0-9]*Z_*/; do [ -d "$s" ] && _c=$(( _c + 1 )); done
        [ -n "$(mirror_parts "${d%/}")" ] && _c=$(( _c + 1 ))   # a Mirror kept in this folder
        [ "$_c" -gt 0 ] || continue
        insts=$(( insts + _c )); _b="${d%/}"; printf '%s\n' "${_b##*/}" >> "$_ovapps"
      done
      for d in "$_dr"/.paths/*/; do [ -d "$d" ] && paths=$(( paths + 1 )); done
      # Mirror backups: one live copy per app under .mirror/vdbackup/<pkg>, listed like list-backups
      for d in "$_dr"/.mirror/vdbackup/*/; do
        [ -d "$d" ] || continue
        _c=0; for s in data data_de external obb media apk; do [ -d "$d$s" ] && _c=1; done
        [ "$_c" = 1 ] || continue
        insts=$(( insts + 1 )); _b="${d%/}"; printf '%s\n' "${_b##*/}" >> "$_ovapps"
      done
      _sk="$(du -sk "$_dr" 2>/dev/null | cut -f1)"; case "$_sk" in ''|*[!0-9]*) _sk=0 ;; esac
      size="$("$JQ" -n "${size:-0} + ${_sk:-0} * 1024")"   # toybox du: -k (KiB), never -B
    done
    apps="$(sort -u "$_ovapps" 2>/dev/null | grep -c .)"; case "$apps" in ''|*[!0-9]*) apps=0 ;; esac
    rm -f "$_ovapps"
    jobs=0; for f in "$STATE/jobs"/*.json; do [ -f "$f" ] && jobs=$(( jobs + 1 )); done
    _dfp="$bk"; [ -d "$_dfp" ] || _dfp="/data/media/$u"; [ -d "$_dfp" ] || _dfp=/data
    free=0; total=0
    set -- $(df -kP "$_dfp" 2>/dev/null | tail -1)
    case "${2:-}" in *[0-9]*) total="$("$JQ" -n "${2:-0} * 1024")" ;; esac
    case "${4:-}" in *[0-9]*) free="$("$JQ" -n "${4:-0} * 1024")" ;; esac
    "$JQ" -nc --argjson apps "$apps" --argjson instances "$insts" --argjson paths "$paths" \
      --argjson jobs "$jobs" --argjson size "$size" --argjson free "$free" --argjson total "$total" \
      '{ok:true, apps:$apps, instances:$instances, path_backups:$paths, jobs:$jobs,
        backups_size:$size, free:$free, total:$total}' ;;

  backup-info)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _bi="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    ref="$(printf '%s' "$_bi" | "$JQ" -r '.ref // empty' 2>/dev/null)"
    _bipw="$(printf '%s' "$_bi" | "$JQ" -r '.password // empty' 2>/dev/null)"
    [ -n "$(ref_root "$ref")" ] || { err ERR_BAD_REF "invalid ref"; exit 0; }
    m="$ref/manifest.json"; [ -f "$m" ] || { err ERR_NO_BACKUP "manifest not found"; exit 0; }
    size="$(du -sk "$ref" 2>/dev/null | cut -f1)"; case "$size" in ''|*[!0-9]*) size=0 ;; esac; size="$("$JQ" -n "${size:-0} * 1024")"
    # jq filter for a plaintext manifest -> the full info shape. Reused for an unencrypted backup and
    # for an encrypted one once the caller supplies the passphrase and we decrypt manifest.full.age.
    _bi_full='{ok:true, ref:(.ref // $ref), created_at:.created_at, mode:.mode, user_id:(.user_id // 0),
        size:$size, package:(.package|del(.icon)), device:.device,
        items:[.items[]|{type, archive, sha256, size}],
        permissions:{runtime:((.permissions.runtime|length)//0),
                     granted:([.permissions.runtime[]?|select(.granted)]|length),
                     appops:((.permissions.appops|length)//0),
                     ssaid:((.permissions.ssaid|length)>0)}, keystore_secrets:(.summary.keystore_secrets // false), keystore_backend:(.summary.keystore_backend // null), encrypted:$enc, locked:false, unlocked:true}'
    # An encrypted backup keeps its device/items/permissions sealed in manifest.full.age. Without
    # the passphrase the panel shows only the stub-level fields and marks it encrypted (locked); WITH
    # the passphrase (the "show details" button) we decrypt the full manifest and reveal everything,
    # on demand, without restoring anything.
    if [ -f "$ref/manifest.full.age" ]; then
      if [ -n "$_bipw" ]; then
        _fm="$(dec_mani_pw "$_bipw" "$ref/manifest.full.age")" || { err ERR_CRYPTO_PASS "wrong passphrase"; exit 0; }
        if [ -f "$ref/manifest.full.age.sha256" ] && [ "$(sha256sum "$_fm" | cut -d' ' -f1)" != "$(cat "$ref/manifest.full.age.sha256")" ]; then
          rm -f "$_fm"; err ERR_MANIFEST_SHA "integrity check failed"; exit 0; fi
        "$JQ" -c --argjson size "${size:-0}" --arg ref "$ref" --argjson enc true "$_bi_full" "$_fm" 2>/dev/null
        rm -f "$_fm"
      else
        printf '%s' "$(backup_listing "$ref")" | "$JQ" -c --argjson size "${size:-0}" --arg ref "$ref" \
          '{ok:true, ref:$ref, created_at:.created_at, mode:.mode, user_id:0, size:$size,
            package:{name:.package, label:.label, versionName:.versionName, versionCode:.versionCode},
            device:null, items:null, permissions:null, keystore_secrets:(.keystore_secrets // false), keystore_backend:(.keystore_backend // null), encrypted:true, locked:.locked, unlocked:false}' 2>/dev/null
      fi
    else
      _bio="$("$JQ" -c --argjson size "${size:-0}" --arg ref "$ref" --argjson enc false "$_bi_full" "$m" 2>/dev/null)"
      if [ -n "$_bio" ]; then printf '%s\n' "$_bio"; else err ERR_MANIFEST_SHA "damaged manifest"; fi
    fi ;;

  backup-icon)
    # the app icon (base64 PNG) stored in the backup manifest, so the Backups list
    # shows it even when the app is no longer installed. No live app/APK needed.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    ref="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.ref // empty' 2>/dev/null)"
    [ -n "$(ref_root "$ref")" ] || { err ERR_BAD_REF "invalid ref"; exit 0; }
    m="$ref/manifest.json"; [ -f "$m" ] || { err ERR_NO_BACKUP "manifest not found"; exit 0; }
    if [ -f "$ref/manifest.full.age" ]; then ic="$(backup_listing "$ref" | "$JQ" -r '.icon // empty' 2>/dev/null)"
    else ic="$("$JQ" -r '.package.icon // empty' "$m" 2>/dev/null)"; fi
    if [ -n "$ic" ]; then ok "\"icon\":\"$ic\""; else err ERR_ICON "no icon in manifest"; fi ;;

  backup-icons)
    # batched backup-icon: {refs:[...]} -> {ok:true,icons:{<ref>:<b64 or "">}}, "" = the backup
    # has no icon. Invalid refs and refs without a manifest are left out of the map.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.refs[]? | strings' 2>/dev/null \
      | while IFS= read -r ref; do
          [ -n "$(ref_root "$ref")" ] || continue
          if [ ! -f "$ref/manifest.json" ]; then   # a Mirror: the icon is in its meta.json
            [ -f "$ref/meta.json" ] && "$JQ" -c --arg r "$ref" '{($r): (.package.icon // "")}' "$ref/meta.json" 2>/dev/null
            continue
          fi
          if [ -f "$ref/manifest.full.age" ]; then
            "$JQ" -c -n --arg r "$ref" --arg ic "$(backup_listing "$ref" | "$JQ" -r '.icon // ""' 2>/dev/null)" '{($r): $ic}'
          else
            "$JQ" -c --arg r "$ref" '{($r): (.package.icon // "")}' "$ref/manifest.json" 2>/dev/null
          fi
        done | "$JQ" -s -c '{ok:true, icons:(add // {})}' ;;

  delete-backup)
    ref="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | \
           "$(command -v "$BIN/jq" 2>/dev/null || echo jq)" -r '.ref // empty' 2>/dev/null)"
    # A backup lives under the internal store OR a configured local destination.
    # Resolve which root this ref sits under, so the delete and the empty-parent cleanup are
    # scoped to a known backups dir, never an arbitrary path. `..` is rejected first (it matches
    # no root), so no ref can traverse out of its root.
    while case "$ref" in ?*/) : ;; *) false ;; esac; do ref="${ref%/}"; done
    _root="$(ref_root "$ref")"
    # never the store itself, nor one of its own folders (.special, .paths, .mirror...)
    case "$ref" in "$_root") _root="" ;; "$_root"/.*) case "${ref#"$_root"/}" in */*) : ;; *) _root="" ;; esac ;; esac
    if [ -n "$_root" ] && [ ! -e "$ref" ]; then err ERR_NO_BACKUP "it is not there (is the card inserted?)"; exit 0; fi
    # a Mirror can share its folder with other backups of the app: only its own parts go
    if [ -n "$_root" ] && [ ! -f "$ref/manifest.json" ] && [ -n "$(mirror_parts "$ref")" ]; then
      _dok=1; for _mpc in $(mirror_parts "$ref") .tree; do rm -rf "${ref:?}/${_mpc:?}" || _dok=0; done
      rm -f "${ref:?}/meta.json"; [ -n "$(ls -d "$ref"/*/manifest.json 2>/dev/null)" ] || rm -f "${ref:?}/note.json"; rmdir "$ref" 2>/dev/null
      [ "$_dok" = 1 ] || { err ERR_DELETE "could not delete"; exit 0; }
      printf '{"ts":"%s","op":"delete-backup","ref":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$ref")" >> "$LOGS/audit.jsonl"
      ok "\"deleted\":\"$(jstr "$ref")\""; exit 0
    fi
    # a Full that differential backups are built on: without it they cannot be restored, so say so first
    _dforce="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$(command -v "$BIN/jq" 2>/dev/null || echo jq)" -r '.force // false' 2>/dev/null)"
    _dused=0
    if [ -n "$_root" ] && [ "$_dforce" != true ]; then
      for _dm in "$(dirname "$ref")"/*/manifest.json; do
        [ -f "$_dm" ] && [ "$("$(command -v "$BIN/jq" 2>/dev/null || echo jq)" -r 'select(.mode=="differential") | .base // empty' "$_dm" 2>/dev/null)" = "$(basename "$ref")" ] && _dused=$((_dused+1))
      done
    fi
    if [ -z "$_root" ]; then err ERR_BAD_REF "ref must be under a backups dir"
    elif [ "$_dused" -gt 0 ]; then err ERR_BASE_IN_USE "$_dused differential backup(s) need this one"
    elif rm -rf "$ref"; then
      # Remove now-empty parent dirs up to (not including) the root, so a deleted backup leaves
      # no empty app folder behind. rmdir only removes empty dirs; stop at the root.
      _dd="$(dirname "$ref")"
      while case "$_dd" in "$_root"/?*) : ;; *) false ;; esac && rmdir "$_dd" 2>/dev/null; do
        _dd="$(dirname "$_dd")"
      done
      printf '{"ts":"%s","op":"delete-backup","ref":"%s"}\n' \
        "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$ref")" >> "$LOGS/audit.jsonl"
      ok "\"deleted\":\"$(jstr "$ref")\""
    else err ERR_DELETE "could not delete"; fi ;;

  dests-list)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    printf '{"ok":true,"dests":['
    first=1
    for f in "$STATE/dests"/*.json; do
      [ -f "$f" ] || continue
      row "$("$JQ" -c 'select(type == "object")' "$f" 2>/dev/null)"
    done
    printf ']}\n' ;;

  dest-add)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    id="$(printf '%s' "$j" | "$JQ" -r '.id // empty' 2>/dev/null)"
    case "$id" in ""|*/*|*' '*) err ERR_DEST_ID "invalid or missing dest id"; exit 0 ;; esac
    # Another place under a name already in use would silently redirect every job and backup that uses it.
    # The same place again is an update (a new password). "local" is the internal storage itself.
    if [ "$(printf '%s' "$j" | "$JQ" -r '.force // false' 2>/dev/null)" != true ]; then
      if [ "$id" = local ] || { [ -f "$STATE/dests/$id.json" ] && ! printf '%s' "$j" | "$JQ" -e --slurpfile o "$STATE/dests/$id.json" \
           'def k: [(.type // "local"), .path // "", .remote // "", .repo // ""]; k == ($o[0] | k)' >/dev/null 2>&1; }; then
        err ERR_DEST_EXISTS "a destination named $(jstr "$id") already exists"; exit 0
      fi
    fi
    # A local destination must stay encrypted at rest before first unlock (BFU). Allowlist
    # (deny by default): only credential-encrypted internal storage (/sdcard, /data/media)
    # and removable media (/storage, /mnt/media_rw) are allowed; EVERY other path is refused,
    # so the device-encrypted / system trees readable in the BFU state (/data/adb,
    # /data/system, /data/misc, /data/user_de, /data/local, /metadata, /cache, /persist, ...)
    # can never be a destination. `..` is rejected first so /data/media/../adb and similar
    # traversals cannot escape the allowlist into a pre-BFU tree.
    _dt="$(printf '%s' "$j" | "$JQ" -r '.type // "local"' 2>/dev/null)"
    _dp="$(printf '%s' "$j" | "$JQ" -r '.path // empty' 2>/dev/null)"
    if [ "$_dt" = local ] && [ -n "$_dp" ]; then
      case "$_dp" in *..*) err ERR_DEST_UNSAFE "refusing a backup destination with '..' (path traversal); use an absolute path under user storage"; exit 0 ;; esac
      case "$_dp" in
        /data/media/*|/storage/*|/mnt/media_rw/*|/sdcard/*|/sdcard) : ;;
        *) err ERR_DEST_UNSAFE "refusing a backup destination outside user storage: only internal storage (/sdcard, /data/media) and removable SD/USB (/storage, /mnt/media_rw) stay encrypted before first unlock; system / pre-BFU paths like /data/adb or /data/system are not allowed"; exit 0 ;;
      esac
    fi
    # removable media (SD card / USB) is portable storage: plaintext at rest, not encrypted
    # at all (not just before BFU). Flag it so the UI can warn that a backup there is only
    # protected if the backup itself is encrypted. Internal /storage/emulated is CE, not this.
    _rem=false
    if [ "$_dt" = local ]; then case "$_dp" in
        /mnt/media_rw/*) _rem=true ;;
        /storage/emulated/*|/storage/self/*) : ;;
        /storage/*) _rem=true ;;
      esac; fi
    mkdir -p "$STATE/dests" "$SECRETS/creds"
    printf '%s' "$j" | "$JQ" 'del(.password)' > "$STATE/dests/.$id.tmp" 2>/dev/null && [ -s "$STATE/dests/.$id.tmp" ] \
      && chmod 600 "$STATE/dests/.$id.tmp" && mv -f "$STATE/dests/.$id.tmp" "$STATE/dests/$id.json" \
      || { rm -f "$STATE/dests/.$id.tmp"; err ERR_CONFIG_WRITE "could not store the destination"; exit 0; }
    pw="$(printf '%s' "$j" | "$JQ" -r '.password // empty' 2>/dev/null)"
    [ -n "$pw" ] && { printf '%s' "$pw" > "$SECRETS/creds/$id.pass"; chmod 600 "$SECRETS/creds/$id.pass"; }
    ok "\"saved\":\"$(jstr "$id")\",\"removable\":$_rem" ;;

  dest-del)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    id="$(printf '%s' "$_a" | "$JQ" -r '.id // empty' 2>/dev/null)"
    _force="$(printf '%s' "$_a" | "$JQ" -r '.force // false' 2>/dev/null)"
    case "$id" in ""|*/*) err ERR_DEST_ID "invalid id" ;; *)
      # A local dest is authoritative for its backups: deleting its config would orphan
      # any app backup living under it, it drops out of list/restore/delete and no internal copy is
      # left. Refuse while such backups exist, unless force:true, so the user moves/deletes them
      # first. (Path backups keep an internal copy, and `*` skips the dotted .paths dir, so they do
      # not count.)
      _dj="$STATE/dests/$id.json"; _dcnt=0
      if [ "$_force" != true ] && [ -f "$_dj" ] && [ "$("$JQ" -r '.type // "local"' "$_dj" 2>/dev/null)" = local ]; then
        _dp="$("$JQ" -r '.path // empty' "$_dj" 2>/dev/null)"
        case "$_dp" in ''|null|*..*) : ;; *)
          for _m in "$_dp"/vdbackup/*/*/manifest.json; do [ -f "$_m" ] && _dcnt=$(( _dcnt + 1 )); done
          for _m in "$_dp"/vdbackup/*/ "$_dp"/vdbackup/.user*/*/; do [ -d "$_m" ] && [ -n "$(mirror_parts "${_m%/}")" ] && _dcnt=$(( _dcnt + 1 )); done ;;
        esac
      fi
      if [ "$_dcnt" -gt 0 ]; then err ERR_DEST_HAS_BACKUPS "destination still holds $_dcnt app backup(s); move or delete them first, or pass force"
      else rm -f "$_dj" "$SECRETS/creds/$id.pass"; ok "\"deleted\":\"$(jstr "$id")\""; fi ;;
    esac ;;

  remote-add)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    name="$(printf '%s' "$j" | "$JQ" -r '.name // empty' 2>/dev/null)"
    be="$(printf '%s' "$j" | "$JQ" -r '.backend // empty' 2>/dev/null)"
    case "$name" in ''|*/*|*' '*|*:*|'['*|*']'*) err ERR_REMOTE_NAME "invalid or missing remote name"; exit 0 ;; esac
    # accept any rclone backend (dropbox, onedrive, box, pcloud, mega, b2, ... all ~70):
    # the name must be a plain rclone backend token; rclone itself rejects an unknown one
    # (-> ERR_REMOTE_ADD). Params are passed as separate argv, so there is no injection.
    case "$be" in ''|*[!a-z0-9]*) err ERR_REMOTE_BACKEND "invalid backend"; exit 0 ;; esac
    need_rclone || exit 0
    _rcf="$SECRETS/rclone.conf"; _rt="$("$RCL" --config "$_rcf" config show "$name" 2>/dev/null | sed -n 's/^type = //p' | head -1)"
    if [ -n "$_rt" ] && [ "$_rt" != "$be" ] && [ "$(printf '%s' "$j" | "$JQ" -r '.force // false' 2>/dev/null)" != true ]; then
      err ERR_REMOTE_EXISTS "a remote named $(jstr "$name") already exists"; exit 0
    fi
    set --; OBS=; _acl="$SECRETS/authorize.client"
    # signed in with the user's own client and the page was reloaded since: it is still noted here
    if [ "$(printf '%s' "$j" | "$JQ" -r '.own_client // false' 2>/dev/null)" = true ] && [ -s "$_acl" ]; then
      j="$(printf '%s' "$j" | "$JQ" -c --slurpfile c "$_acl" '.params = ($c[0] + (.params // {}))')"; fi
    for kv in $(printf '%s' "$j" | "$JQ" -r '.params // {} | to_entries[] | "\(.key)=\(.value|@base64)"' 2>/dev/null); do
      k="${kv%%=*}"; v="$(printf '%s' "${kv#*=}" | base64 -d 2>/dev/null)"
      case "$k" in pass|password*) OBS=--obscure ;; esac   # each backend names its own: pass for ftp, sftp, webdav, smb, mega
      case "$be:$k" in ftp:password|sftp:password|webdav:password|smb:password|mega:password) k=pass ;; esac
      set -- "$@" "$k=$v"
    done
    [ -n "$_rt" ] && cp -p "$_rcf" "$_rcf.prev" 2>/dev/null   # signing in again: a failure must leave the remote that was there
    _rcr=create; set -- "$be" "$@"
    # an edit changes only what was filled in: the password and the sign-in stay
    if [ "$(printf '%s' "$j" | "$JQ" -r '.edit // false' 2>/dev/null)" = true ]; then
      [ "$_rt" = "$be" ] || { err ERR_REMOTE_NAME "no such remote"; exit 0; }; _rcr=update; shift; fi
    _ro="$("$RCL" --config "$SECRETS/rclone.conf" config "$_rcr" "$name" "$@" $OBS --non-interactive 2>/dev/null)"; _rrc=$?
    # OneDrive only works once rclone knows which drive to use: it asks after the token, and its own
    # suggestion (the account's main drive) is the answer. Without it every later call fails.
    if [ "$be" = onedrive ]; then
      _ri=0
      while [ "$_ri" -lt 8 ]; do
        _rs="$(printf '%s' "$_ro" | "$JQ" -r '.State // empty' 2>/dev/null)"; [ -n "$_rs" ] || break
        _rr="$(printf '%s' "$_ro" | "$JQ" -r '.Option.DefaultStr // (.Option.Default | tostring)' 2>/dev/null)"
        _ro="$(timeout 60 "$RCL" --config "$SECRETS/rclone.conf" config update "$name" --continue --state "$_rs" --result "$_rr" --non-interactive 2>/dev/null)"
        _ri=$((_ri+1))
      done
      if ! "$RCL" --config "$SECRETS/rclone.conf" config show "$name" 2>/dev/null | grep -q '^drive_id = .'; then
        if [ -f "$_rcf.prev" ]; then mv -f "$_rcf.prev" "$_rcf"; else "$RCL" --config "$_rcf" config delete "$name" >/dev/null 2>&1; fi
        audit_line "\"msg\":\"remote-add $(jstr "$name"): OneDrive did not return a drive\""
        err ERR_REMOTE_ADD "OneDrive did not return a drive for this account (is the device online?)"; exit 0
      fi
    fi
    if [ "$_rrc" = 0 ] && [ "$("$RCL" --config "$_rcf" config show "$name" 2>/dev/null | sed -n 's/^type = //p' | head -1)" = "$be" ]; then
      rm -f "$_rcf.prev" "$STATE/staging/authorize.out" "$_acl"   # the sign-in answer holds the token
      chmod 600 "$SECRETS/rclone.conf" 2>/dev/null; ok "\"name\":\"$(jstr "$name")\",\"backend\":\"$(jstr "$be")\""
    else
      if [ -f "$_rcf.prev" ]; then mv -f "$_rcf.prev" "$_rcf"; else "$RCL" --config "$_rcf" config delete "$name" >/dev/null 2>&1; fi
      err ERR_REMOTE_ADD "could not create the rclone remote"; fi ;;

  remote-authorize)
    # on-device OAuth for backends that need a browser (dropbox/onedrive/box/pcloud/...).
    # `rclone authorize <backend>` starts a local callback server on 127.0.0.1:53682 and
    # prints a consent URL; we open that URL in the phone browser (am VIEW) so the user
    # consents right here, the redirect returns to localhost and rclone captures the
    # token. The WebUI polls remote-authorize-poll for the token, then calls remote-add.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    be="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.backend // empty' 2>/dev/null)"
    case "$be" in ''|*[!a-z0-9]*) err ERR_REMOTE_BACKEND "invalid backend"; exit 0 ;; esac
    # the user's own OAuth client, kept until the remote is created: a token only works with the client that asked for it
    ACL="$SECRETS/authorize.client"; rm -f "$ACL"; CID=""; CSE=""
    printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -c '{client_id,client_secret} | map_values(. // "" | tostring | gsub("\\s"; ""))' > "$ACL.new" 2>/dev/null
    chmod 600 "$ACL.new" 2>/dev/null; CID="$("$JQ" -r .client_id "$ACL.new" 2>/dev/null)"; CSE="$("$JQ" -r .client_secret "$ACL.new" 2>/dev/null)"
    if [ -n "$CID" ] && [ -n "$CSE" ]; then mv -f "$ACL.new" "$ACL"
    else rm -f "$ACL.new"; [ -z "$CID$CSE" ] || { err ERR_AUTHORIZE "a client ID and its secret go together"; exit 0; }; fi
    case "$CID$CSE" in -*|*[!A-Za-z0-9._~-]*) rm -f "$ACL"; err ERR_AUTHORIZE "invalid client ID or secret"; exit 0 ;; esac
    export CID CSE
    need_rclone || exit 0
    mkdir -p "$STATE/staging" 2>/dev/null
    if [ -f "$STATE/staging/authorize.pgid" ]; then kill -- "-$(cat "$STATE/staging/authorize.pgid" 2>/dev/null)" 2>/dev/null; fi
    out="$STATE/staging/authorize.out"; : > "$out"
    RB="$RCL"; pgf="$STATE/staging/authorize.pgid"; rm -f "$pgf"; export RB be out pgf
    # a branded success/failure page in the device browser (path has no spaces).
    TPL="$MODDIR/etc/authorize-landing.html"; [ -f "$TPL" ] || TPL=""; export TPL
    # it records its own group: $! is the pid of setsid, which may have forked
    setsid sh -c 'echo "$$" > "$pgf"; "$RB" authorize "$be" ${CID:+"$CID" "$CSE"} ${TPL:+--template $TPL} > "$out" 2>&1; echo __AUTHDONE__ >> "$out"' >/dev/null 2>&1 </dev/null &
    url=""; i=0
    while [ "$i" -lt 10 ]; do
      url="$(sed -n 's#.*following link: \(http://127\.0\.0\.1:53682/[^ ]*\).*#\1#p' "$out" 2>/dev/null | head -1)"
      [ -n "$url" ] && break
      sleep 1; i=$((i+1))
    done
    [ -n "$url" ] && env -u LD_LIBRARY_PATH /system/bin/am start -a android.intent.action.VIEW -d "$url" >/dev/null 2>&1
    if [ -n "$url" ]; then ok "\"url\":\"$(jstr "$url")\""; else err ERR_AUTHORIZE "no consent URL from rclone (is the device online?)"; fi ;;

  remote-authorize-poll)
    # poll the authorize output: {done:false,url} while waiting, {done:true,token} once
    # the user has consented, or ERR_AUTHORIZE if it finished without a token.
    out="$STATE/staging/authorize.out"
    [ -f "$out" ] || { err ERR_AUTHORIZE "no authorization in progress"; exit 0; }
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    tok="$(sed -n '/Paste the following into your remote machine/,/End paste/p' "$out" 2>/dev/null | grep -m1 '^{.*}$')"
    if [ -n "$tok" ]; then "$JQ" -nc --arg t "$tok" '{ok:true,done:true,token:$t}'
    elif grep -q '__AUTHDONE__' "$out" 2>/dev/null; then err ERR_AUTHORIZE "authorization finished without a token (cancelled or denied)"
    else
      url="$(sed -n 's#.*following link: \(http://127\.0\.0\.1:53682/[^ ]*\).*#\1#p' "$out" 2>/dev/null | head -1)"
      "$JQ" -nc --arg u "$url" '{ok:true,done:false,url:$u}'
    fi ;;

  remote-authorize-cancel)
    if [ -f "$STATE/staging/authorize.pgid" ]; then kill -- "-$(cat "$STATE/staging/authorize.pgid" 2>/dev/null)" 2>/dev/null; fi
    rm -f "$STATE/staging/authorize.out" "$STATE/staging/authorize.pgid" "$SECRETS/authorize.client"
    ok '"cancelled":true' ;;

  remote-list)
    printf '{"ok":true,"remotes":['
    first=1
    "$RCL" --config "$SECRETS/rclone.conf" listremotes --long 2>/dev/null | while IFS= read -r line; do
      nm="${line%%:*}"; ty="$(printf '%s' "${line#*:}" | sed 's/^ *//; s/ *$//')"
      [ -n "$nm" ] || continue
      [ "$first" = 1 ] || printf ','; first=0
      printf '{"name":"%s","type":"%s"}' "$(jstr "$nm")" "$(jstr "$ty")"
    done
    printf ']}\n' ;;

  remote-info)
    # what an edit form may show of a remote: never a password, a token or a secret key
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"; need_rclone || exit 0
    name="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.name // empty' 2>/dev/null)"
    case "$name" in ''|*/*|*' '*|*:*) err ERR_REMOTE_NAME "invalid name"; exit 0 ;; esac
    _ri="$("$RCL" --config "$SECRETS/rclone.conf" config dump 2>/dev/null | "$JQ" -c --arg n "$name" '.[$n] // empty | {ok:true,name:$n,backend:.type,params:(with_entries(select(.key | IN("host","port","url","vendor","user","endpoint","region","provider","access_key_id","account","client_id"))))}' 2>/dev/null)"
    [ -n "$_ri" ] && printf '%s\n' "$_ri" || err ERR_REMOTE_NAME "no such remote" ;;

  remote-del)
    name="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | \
            "$(command -v "$BIN/jq" 2>/dev/null || echo jq)" -r '.name // empty' 2>/dev/null)"
    case "$name" in ''|*/*|*' '*|*:*) err ERR_REMOTE_NAME "invalid name" ;; *)
      "$RCL" --config "$SECRETS/rclone.conf" config delete "$name" >/dev/null 2>&1
      ok "\"deleted\":\"$(jstr "$name")\"" ;; esac ;;

  dest-test)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    id="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.id // empty' 2>/dev/null)"
    f="$STATE/dests/$id.json"; [ -f "$f" ] || { err ERR_DEST_NONE "no such destination"; exit 0; }
    t="$("$JQ" -r '.type // "local"' "$f")"; _lt="$(arg_timeout)"; _de="$STATE/staging/dest.$$"; mkdir -p "$STATE/staging"
    case "$t" in
      local)  p="$("$JQ" -r '.path // empty' "$f")"; [ -d "${p:-$(bdir 0)}" ] && ok '"reachable":true' || err ERR_DEST_UNREACH "path not found" ;;
      rclone) need_rclone || exit 0; rem="$("$JQ" -r '.remote // empty' "$f")"; net_ns "$_lt" "$RCL" --config "$SECRETS/rclone.conf" --contimeout 10s --timeout "${_lt}s" --retries 1 lsd "$rem:" >/dev/null 2>"$_de"; _ec=$?
        if [ "$_ec" = 0 ]; then ok '"reachable":true'; else dest_fail "$_ec" "$_de" "$id"; fi; rm -f "$_de" ;;
      restic) restic_repo "$("$JQ" -r '.repo // empty' "$f")"; _rb="$BIN/restic"; [ -x "$_rb" ] || _rb="$STATE/bin/restic"   # lite: fetched copy
        mkdir -p "$STATE/cache"; net_ns "$_lt" env XDG_CACHE_HOME="$STATE/cache" RESTIC_PASSWORD_FILE="$SECRETS/creds/$id.pass" "$_rb" -r "$RREPO" snapshots --no-lock --tag vdbackup >/dev/null 2>"$_de"; _ec=$?
        if [ "$_ec" = 0 ]; then ok '"reachable":true'; else dest_fail "$_ec" "$_de" "$id"; fi; rm -f "$_de" ;;
      gdrive) cp="ru.vd171.vdbackup"; pm path "$cp" >/dev/null 2>&1 || { err ERR_COMPANION "Google Drive companion not installed"; exit 0; }
        drv="/data/data/$cp/files"; au="$(stat -c %u "/data/data/$cp" 2>/dev/null)"; mkdir -p "$drv" 2>/dev/null
        case "$au" in ''|*[!0-9]*) : ;; *) chown "$au:$au" "$drv" 2>/dev/null ;; esac; restorecon "$drv" 2>/dev/null
        res="$drv/test.$$"; rm -f "$res" "$res.done"
        env -u LD_LIBRARY_PATH -u LD_PRELOAD /system/bin/am start-foreground-service -n "$cp/.DriveCommandService" -e op check -e result "$res" >/dev/null 2>&1
        i=0; while [ ! -f "$res.done" ] && [ "$i" -lt 30 ]; do sleep 1; i=$((i+1)); done
        if [ -f "$res.done" ] && "$JQ" -e '.ok==true' "$res" >/dev/null 2>&1; then rm -f "$res" "$res.done"; ok '"reachable":true'
        else c="$("$JQ" -r '.code // "ERR_DRIVE_TIMEOUT"' "$res" 2>/dev/null)"; rm -f "$res" "$res.done"; err "${c:-ERR_DRIVE}" "Drive not reachable - authorize consent"; fi ;;
      telegram) _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
        _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" check-auth 2>/dev/null)"
        { [ -n "$_o" ] && printf '%s' "$_o" | "$JQ" -e '.is_auth==true' >/dev/null 2>&1; } && ok '"reachable":true' \
          || { if printf '%s' "$_o" | "$JQ" -e '.ok==true' >/dev/null 2>&1; then err ERR_TG_AUTH "Telegram not signed in, open the Telegram login and sign in first"
               else err ERR_DEST_UNREACH "Telegram did not answer"; fi; } ;;
      *) err ERR_DEST_TYPE "unknown type" ;;
    esac ;;

  schedule-set)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    id="$(printf '%s' "$j" | "$JQ" -r '.id // empty' 2>/dev/null)"
    case "$id" in ""|.*|*/*|*' '*) err ERR_JOB_ID "invalid or missing job id"; exit 0 ;; esac
    # target: a single .package, an explicit .packages[], or .all (every user app)
    jk="$(printf '%s' "$j" | "$JQ" -r '.kind // "apps"' 2>/dev/null)"
    case "$jk" in
      apps) : ;;
      adb) j="$(printf '%s' "$j" | "$JQ" -c 'del(.package,.packages,.all,.paths,.items) + {action:"backup",mode:"full"}')" ;;
      files) # absolute, under storage or /data, never /data/adb (it has its own) nor a way up
        printf '%s' "$j" | "$JQ" -e '(.paths | type) == "array" and (.paths | length) > 0 and (.paths | length) <= 64 and all(.paths[]; type == "string" and test("^/(storage|sdcard|data|mnt/media_rw)/[^\\n\\t]+$") and (test("(^|/)\\.\\.(/|$)") or test("^/data/adb(/|$)") | not))' >/dev/null 2>&1 \
          || { err ERR_JOB_PATH "a folder schedule needs paths[] under storage or /data"; exit 0; }
        j="$(printf '%s' "$j" | "$JQ" -c 'del(.package,.packages,.all,.items) + {action:"backup",mode:"full",paths:(.paths | unique)}')" ;;
      *) err ERR_JOB_ACTION "unknown schedule kind"; exit 0 ;;
    esac
    has_t="$(printf '%s' "$j" | "$JQ" -r '(.kind == "files") or (.kind == "adb") or ((.package // "") != "") or (((.packages // []) | length) > 0) or (.all == true)' 2>/dev/null)"
    [ "$has_t" = true ] || { err ERR_JOB_PKG "job needs a package, packages[] or all:true"; exit 0; }
    bad="$(printf '%s' "$j" | "$JQ" -r '([(.package // empty)] + (.packages // [])) | .[] | select((test("[/ ]")) or (test("\\.\\.")))' 2>/dev/null)"
    [ -z "$bad" ] || { err ERR_JOB_PKG "invalid package name in job"; exit 0; }
    action="$(printf '%s' "$j" | "$JQ" -r '.action // "backup"' 2>/dev/null)"
    case "$action" in backup|restore) : ;; *) err ERR_JOB_ACTION "action must be backup or restore"; exit 0 ;; esac
    [ "$(printf '%s' "$j" | mirror_enc_blocked "$STATE/config.json")" = true ] && { err ERR_MIRROR_ENC "a Mirror is not encrypted: send encrypt_data and encrypt_apk as false to schedule it anyway"; exit 0; }
    mkdir -p "$STATE/jobs"; chmod 700 "$STATE/jobs" 2>/dev/null
    old_last=0
    [ -f "$STATE/jobs/$id.json" ] && old_last="$("$JQ" -r '.last_run // 0' "$STATE/jobs/$id.json" 2>/dev/null)"
    case "$old_last" in ''|*[!0-9]*) old_last=0 ;; esac
    tmp="$STATE/jobs/.$id.tmp"
    # optional gate fields (require_wifi/require_charging/min_battery/days) pass through
    # when present and are left unset when absent (no forced defaults); types normalized.
    printf '%s' "$j" | "$JQ" --argjson old_last "$old_last" --argjson now "$(date +%s)" '
        .keep = (.keep // 5) | .cron = (.cron // "daily")
      | .mode = (.mode // "full") | .dest = (.dest // "local")
      | .action = (.action // "backup")
      | .last_run = (.last_run // $old_last) | .since = $now
      | (if has("require_wifi")     then .require_wifi     = (.require_wifi == true)     else . end)
      | (if has("require_charging") then .require_charging = (.require_charging == true) else . end)
      | (if (has("min_battery") and ((.min_battery|type) == "string")) then .min_battery = ((.min_battery|tonumber?) // .min_battery) else . end)
      | (if has("days") then .days = ((.days // []) | map(if type == "string" then (tonumber? // empty) else . end)) else . end)
      | (if has("users") then (if (.users == "all") then .users = "all" elif ((.users | type) == "array") then .users = ((.users) | map(if ((type == "string") and test("^[0-9]+$")) then tonumber elif (type == "number") then . else empty end)) else del(.users) end) else . end)' > "$tmp" 2>/dev/null \
      && mv "$tmp" "$STATE/jobs/$id.json" && chmod 600 "$STATE/jobs/$id.json" \
      && "$JQ" -c '{ok:true,job:.}' "$STATE/jobs/$id.json" \
      || { rm -f "$tmp"; err ERR_JOB_WRITE "could not store job"; } ;;

  schedule-list)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    printf '{"ok":true,"jobs":['
    first=1
    for f in "$STATE/jobs"/*.json; do
      [ -f "$f" ] || continue
      _jbl=""; [ "$(mirror_enc_blocked "$STATE/config.json" < "$f")" = true ] && _jbl=ERR_MIRROR_ENC
      row "$("$JQ" -c --arg b "$_jbl" 'select(type == "object") | if $b == "" then . else . + {blocked:$b} end' "$f" 2>/dev/null)"
    done
    printf ']}\n' ;;

  schedule-delete)
    id="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | \
          "$(command -v "$BIN/jq" 2>/dev/null || echo jq)" -r '.id // empty' 2>/dev/null)"
    case "$id" in
      ""|*/*|*' '*) err ERR_JOB_ID "invalid id" ;;
      *) rm -f "$STATE/jobs/$id.json"
         printf '{"ts":"%s","op":"schedule-delete","id":"%s"}\n' \
           "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" >> "$LOGS/audit.jsonl"
         ok "\"deleted\":\"$(jstr "$id")\"" ;;
    esac ;;

  scheduler-tick)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    now="$(date +%s)"
    # before the first unlock, remote credentials (CE storage) AND app data (/data/data,
    # CE) are both locked: a scheduled backup could neither authenticate nor read anything,
    # so skip the whole tick until the user has unlocked once.
    ce_ready || { printf '{"ok":true,"skipped":"ce_locked"}\n'; exit 0; }
    _lock_take "$STATE/.tick.lock" 5 || { printf '{"ok":true,"skipped":"busy"}\n'; exit 0; }; trap '_lock_free "$STATE/.tick.lock"' EXIT   # two at once would start every due job twice
    mkdir -p "$STATE/jobs"
    [ -n "$(ls "$STATE/pending_sysrestore" 2>/dev/null)" ] && sh "$MODDIR/scripts/helper.sh" sysrestore-sweep >/dev/null 2>&1   # the boot one ran before the first unlock
    RAN=""; checked=0; launchn=0
    # a transient gate skips the job WITHOUT stamping last_run (retries next tick) + audits
    gate_skip() { printf '{"ts":"%s","op":"scheduler-gated","id":"%s","reason":"%s"}\n' \
      "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" "$(jstr "$1")" >> "$LOGS/audit.jsonl"; }
    for f in "$STATE/jobs"/*.json; do
      [ -f "$f" ] || continue
      checked=$(( checked + 1 ))
      id="$("$JQ" -r '.id // empty' "$f" 2>/dev/null)"; [ -n "$id" ] || id="$(basename "$f" .json)"
      cron="$("$JQ" -r '.cron // "daily"' "$f" 2>/dev/null)"
      at="$("$JQ" -r '.at // empty' "$f" 2>/dev/null)"
      last="$("$JQ" -r '.last_run // 0' "$f" 2>/dev/null)"; case "$last" in ''|*[!0-9]*) last=0 ;; esac
      keep="$("$JQ" -r '.keep // 5' "$f" 2>/dev/null)"; case "$keep" in ''|*[!0-9]*) keep=5 ;; esac
      since="$("$JQ" -r '.since // 0' "$f" 2>/dev/null)"; case "$since" in ''|*[!0-9]*) since=0 ;; esac
      [ "$since" -le "$now" ] || since=0
      is_due "$cron" "$at" "$last" "$now" "$since" || continue
      # optional per-job gates (all absent = no constraint). A failed gate skips the job
      # WITHOUT stamping last_run, so it retries on the next heartbeat tick.
      if [ "$("$JQ" -r '.require_wifi // false' "$f" 2>/dev/null)" = true ] && ! sched_is_wifi; then gate_skip wifi; continue; fi
      if [ "$("$JQ" -r '.require_charging // false' "$f" 2>/dev/null)" = true ] && ! sched_charging; then gate_skip charging; continue; fi
      minb="$("$JQ" -r '.min_battery // empty' "$f" 2>/dev/null)"
      case "$minb" in ''|*[!0-9]*) : ;; *) [ "$(sched_batt_level)" -ge "$minb" ] || { gate_skip battery; continue; } ;; esac
      if [ "$("$JQ" -r '((.days // []) | length) > 0' "$f" 2>/dev/null)" = true ]; then
        today="$(date +%w)"; [ "$OCC_BACK" = 1 ] && today=$(( (today + 6) % 7 ))   # the day its time belongs to
        "$JQ" -e --argjson d "$today" --arg ds "$today" '(.days // []) | (index($d) != null) or (index($ds) != null)' "$f" >/dev/null 2>&1 \
          || continue   # not one of its days: nothing was put off, so nothing to log
      fi
      # minimal thermal safety: never launch a scheduled op while critically hot
      if sched_too_hot; then gate_skip thermal; continue; fi
      action="$("$JQ" -r '.action // "backup"' "$f" 2>/dev/null)"
      jmode="$("$JQ" -r '.mode // "full"' "$f" 2>/dev/null)"
      jdest="$("$JQ" -r '.dest // "local"' "$f" 2>/dev/null)"
      jref="$("$JQ" -r '.ref // empty' "$f" 2>/dev/null)"
      jenc="$("$JQ" -c '{encrypt_data,encrypt_apk} | with_entries(select(.value | type == "boolean"))' "$f" 2>/dev/null)"; [ -n "$jenc" ] || jenc='{}'
      jitems="$("$JQ" -c 'if ((.items | type) == "array") and ((.items | length) > 0) then .items else ["apk","data","data_de","obb","external","media"] end' "$f" 2>/dev/null)"
      [ -n "$jitems" ] || jitems='["apk","data","data_de","obb","external","media"]'
      # folders, or /data/adb: one operation, which keeps the newest <keep> of each by itself
      jkind="$("$JQ" -r '.kind // "apps"' "$f" 2>/dev/null)"
      case "$jkind" in files|adb)
        launchn=$(( launchn + 1 )); opid="$(new_opid)-$launchn"; jverb=path-backup; [ "$jkind" = adb ] && jverb=adb-backup
        argj="$("$JQ" -c --argjson k "$keep" --argjson e "$jenc" '{dest:(.dest // "local"),user:(.user // 0),sched:true,keep:$k} + (if .kind == "files" then {paths} else {} end) + $e' "$f")"
        printf '{"ts":"%s","op":"scheduler-run","id":"%s","opid":"%s","action":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" "$(jstr "$opid")" "$jverb" >> "$LOGS/audit.jsonl"
        RAN="$RAN$("$JQ" -cn --arg id "$id" --arg opid "$opid" --arg a "$jverb" '{id:$id,opid:$opid,action:$a}'),"
        detach "$opid" "$jverb" "$(printf '%s' "$argj" | base64 | tr -d '\n')"
        "$JQ" --argjson now "$now" '.last_run=$now' "$f" > "$STATE/jobs/.$id.tmp" 2>/dev/null && mv "$STATE/jobs/.$id.tmp" "$f" && chmod 600 "$f"
        continue ;; esac
      # resolve this job's target users ("all" / explicit list / legacy single) and launch ONE
      # detached batch op PER user: backup-batch of that user's packages, or restore-batch of each
      # one's latest backup for that user. The worker runs them in sequence and prunes each app to
      # <keep> after its backup succeeds, so one schedule can cover the owner and a work profile.
      anyfired=0
      for juser in $(job_users "$JQ" "$f"); do
        case "$juser" in ''|*[!0-9]*) continue ;; esac
        fired=0; items=""
        launchn=$(( launchn + 1 )); opid="$(new_opid)-$launchn"
        for pkg in $(job_targets "$JQ" "$f" "$juser"); do
          if [ "$action" = restore ]; then
            ref="$jref"; [ -n "$ref" ] || ref="$(latest_ref "$juser" "$pkg")"
            [ -n "$ref" ] || { gate_skip "no backup of $pkg to restore"; continue; }
            printf '%s' "$items" | grep -qxF -- "$ref" && continue   # a pinned .ref is restored once
            items="$items$ref
"
          else
            items="$items$pkg
"
          fi
          fired=1
          RAN="$RAN$("$JQ" -cn --arg id "$id" --arg opid "$opid" --arg pkg "$pkg" --arg a "$action" --argjson u "$juser" '{id:$id,opid:$opid,package:$pkg,action:$a,user:$u}'),"
          printf '{"ts":"%s","op":"scheduler-run","id":"%s","opid":"%s","user":%s,"package":"%s","action":"%s"}\n' \
            "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" "$(jstr "$opid")" "$juser" "$(jstr "$pkg")" "$(jstr "$action")" >> "$LOGS/audit.jsonl"
        done
        [ "$fired" = 1 ] || continue   # this user had no target resolved: try the next user
        anyfired=1
        if [ "$action" = restore ]; then
          argj="$(printf '%s' "$items" | "$JQ" -R -s -c --arg u "$([ -n "$jref" ] || echo "$juser")" '{refs:(split("\n")|map(select(length>0)))} + (if $u == "" then {} else {only_user:$u} end)')"
          detach "$opid" restore-batch "$(printf '%s' "$argj" | base64 | tr -d '\n')"
        else
          argj="$(printf '%s' "$items" | "$JQ" -R -s -c --argjson u "$juser" --arg m "$jmode" --arg d "$jdest" --argjson k "$keep" --argjson it "$jitems" --argjson e "$jenc" \
            '{packages:(split("\n")|map(select(length>0))),user:$u,mode:$m,dest:$d,items:$it,sched:true,keep:$k} + $e')"
          detach "$opid" backup-batch "$(printf '%s' "$argj" | base64 | tr -d '\n')"
        fi
      done
      [ "$anyfired" = 1 ] || continue   # due but nothing fired for any user: do not stamp, retry next tick
      tmp="$STATE/jobs/.$id.tmp"
      "$JQ" --argjson now "$now" '.last_run=$now' "$f" > "$tmp" 2>/dev/null && mv "$tmp" "$f" && chmod 600 "$f"
    done
    AUTO=""
    for _ao in $(auto_backup_scan "$JQ" "$now"); do AUTO="$AUTO\"$(jstr "$_ao")\","; done
    RAN="${RAN%,}"; AUTO="${AUTO%,}"
    printf '{"ok":true,"now":%s,"checked":%s,"ran":[%s],"auto":[%s]}\n' "$now" "$checked" "$RAN" "$AUTO" ;;

  companion-status)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    inst=false; pm path ru.vd171.vdbackup >/dev/null 2>&1 && inst=true
    bundled=false; [ -f "$MODDIR/etc/companion.apk" ] && bundled=true
    vc="$(dumpsys package ru.vd171.vdbackup 2>/dev/null | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1)"
    "$JQ" -nc --argjson installed "$inst" --argjson bundled "$bundled" --arg vc "${vc:-}" \
      '{ok:true,installed:$installed,bundled:$bundled,versionCode:$vc}' ;;

  companion-install)
    # optional + on-demand: only ever called when the user picks Google Drive.
    [ -f "$MODDIR/etc/companion.apk" ] || { err ERR_COMPANION "companion APK not bundled in this build"; exit 0; }
    # system_server cannot read /data/adb (adb_data_file); stage under /data/local/tmp
    rm -f "$STATE/companion.sum"; companion_sync pm
    if grep -qE '^[0-9a-f]{64}$' "$STATE/companion.sum" 2>/dev/null; then ok '"installed":true,"hma":true'
    else err ERR_COMPANION_INSTALL "could not install companion"; fi ;;

  list-dirs)
    # folder browser for the local-destination picker. Confined to shared storage
    # (/storage/emulated/<u> and its /data/media/<u> twin); lists sub-folders only.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    p="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.path // empty' 2>/dev/null)"
    case "$p" in ""|null) p=/storage/emulated/0 ;; esac
    case "$p" in *..*) err ERR_BAD_PATH "invalid path"; exit 0 ;; esac
    # internal shared storage plus external removable volumes (SD card / USB), so a backup
    # destination can live on an SD card or USB stick. Never a system / pre-BFU path.
    case "$p" in /storage|/storage/*|/mnt/media_rw|/mnt/media_rw/*|/data/media/*) : ;; *) err ERR_BAD_PATH "outside storage"; exit 0 ;; esac
    [ -d "$p" ] || { err ERR_NO_DIR "no such folder"; exit 0; }
    # parent (up), clamped so it never climbs above a storage root (the volumes list)
    parent="${p%/*}"
    case "$p" in
      /storage|/mnt/media_rw) parent="" ;;
      /storage/emulated|/storage/emulated/0|/data/media/0) parent="/storage" ;;
    esac
    case "$parent" in /storage|/storage/*|/mnt/media_rw|/mnt/media_rw/*|/data/media/*) : ;; *) parent="" ;; esac
    printf '{"ok":true,"path":"%s","parent":"%s","dirs":[' "$(jstr "$p")" "$(jstr "$parent")"
    first=1
    for d in "$p"/*/; do
      [ -d "$d" ] || continue
      name="$(basename "$d")"
      case "$name" in .*) continue ;; esac   # skip dotfolders
      [ "$first" = 1 ] || printf ','; first=0
      printf '"%s"' "$(jstr "$name")"
    done
    printf ']'
    # files too, only when asked (file-only and both pickers); the folder-only picker omits them
    if [ "$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.files // false' 2>/dev/null)" = true ]; then
      printf ',"files":['
      first=1
      for f in "$p"/*; do
        [ -f "$f" ] || continue
        name="$(basename "$f")"; case "$name" in .*) continue ;; esac
        [ "$first" = 1 ] || printf ','; first=0
        printf '"%s"' "$(jstr "$name")"
      done
      printf ']'
    fi
    printf '}\n' ;;

  make-dir)
    # create one sub-folder inside a storage path (the picker's New folder action),
    # so a destination can be picked without ever typing a path. Same storage
    # confinement as list-dirs; the name must be a single plain component.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    d="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.path // empty' 2>/dev/null)"
    nm="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.name // empty' 2>/dev/null)"
    case "$d" in /storage|/storage/*|/mnt/media_rw|/mnt/media_rw/*|/data/media/*) : ;; *) err ERR_BAD_PATH "outside storage"; exit 0 ;; esac
    case "$d" in *..*) err ERR_BAD_PATH "invalid path"; exit 0 ;; esac
    case "$nm" in ""|*/*|*..*|.*) err ERR_BAD_NAME "invalid name"; exit 0 ;; esac
    [ -d "$d" ] || { err ERR_NO_DIR "no such folder"; exit 0; }
    mkdir "$d/$nm" 2>/dev/null || { [ -d "$d/$nm" ] || { err ERR_MKDIR "could not create"; exit 0; }; }
    printf '{"ok":true,"path":"%s"}\n' "$(jstr "$d/$nm")" ;;

  list-volumes)
    # storage volumes a local destination can live on: internal shared storage plus any
    # mounted removable media (SD card / USB), so the picker can jump straight to the card.
    # A volume often appears under both /mnt/media_rw/<id> and /storage/<id>; /mnt/media_rw
    # is the root-writable mount, so prefer it and dedup by id. emulated/self are not volumes.
    printf '{"ok":true,"volumes":[{"path":"/storage/emulated/0","removable":false}'
    seen=" "
    for base in /mnt/media_rw /storage; do
      for v in "$base"/*; do
        [ -d "$v" ] || continue
        id="$(basename "$v")"
        case "$id" in emulated|self) continue ;; esac
        case "$seen" in *" $id "*) continue ;; esac
        seen="$seen$id "
        printf ',{"path":"%s","removable":true,"id":"%s"}' "$(jstr "$v")" "$(jstr "$id")"
      done
    done
    printf ']}\n' ;;

  sysmount-status)
    # is a module mounter that can inject a system app present? NoMount is preferred
    # (live nm rule on KSU), but any manager's overlay/magic mount also mounts our
    # sub-module tree at next boot, so mounting never depends on NoMount being installed.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    nomount=false; [ -d /data/adb/modules/nomount ] && nomount=true
    nm=false; command -v nm >/dev/null 2>&1 && nm=true
    ksu=false; { [ -e /data/adb/ksud ] || [ -d /data/adb/ksu ]; } && ksu=true
    live=false; [ "$nm" = true ] && [ "$ksu" = true ] && live=true
    # which mount metamodule handles /system (KSU modularized mounting into metamodules):
    # NoMount mounts live, the others apply at next boot. Detected by known id, enabled only.
    meta=""
    for _mm in nomount hybrid_mount magic_mount magic_mount_rs meta-magic_mount-rs meta-hybrid_mount; do
      _md="/data/adb/modules/$_mm"
      [ -d "$_md" ] && [ ! -f "$_md/disable" ] && [ ! -f "$_md/remove" ] && { meta="$_mm"; break; }
    done
    "$JQ" -nc --argjson nomount "$nomount" --argjson nm "$nm" --argjson ksu "$ksu" --argjson live "$live" --arg meta "$meta" \
      '{ok:true,nomount:$nomount,nm:$nm,ksu:$ksu,live_capable:$live,metamodule:$meta}' ;;

  install-source-status)
    # Read-only check: report an app's live install source and whether it is a tell (a
    # system app, mounted by us or genuinely preinstalled, that still carries a store
    # installer or initiator). The source lives at the global <package> level, so it is
    # the same for every user. Reflects the LIVE packages.xml, so a pending clear reads
    # as a tell until the next reboot applies it.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    pkg="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.package // empty' 2>/dev/null)"
    valid_pkg "$pkg" || { err ERR_BAD_PKG "invalid package"; exit 0; }
    # decode packages.xml the way the worker does: reset PATH and clear LD_LIBRARY_PATH so
    # the abx2xml shell script resolves its own helpers from /system, not the bundled bin,
    # and write to a file (not stdout). Fall back to the raw file if it is plain XML.
    _ist="$STATE/staging/is-status.$$"; mkdir -p "$STATE/staging" 2>/dev/null
    /system/bin/env -u LD_LIBRARY_PATH -u LD_PRELOAD PATH=/system/bin:/system_ext/bin:/vendor/bin:/product/bin \
      /system/bin/abx2xml /data/system/packages.xml "$_ist" 2>/dev/null
    _issrc="$_ist"; [ -s "$_ist" ] || _issrc=/data/system/packages.xml
    tag="$(grep -oE "<package name=\"$pkg\"[^>]*" "$_issrc" 2>/dev/null | head -1)"
    rm -f "$_ist"
    inst="$(printf '%s' "$tag" | sed -n 's/.* installer="\([^"]*\)".*/\1/p')"
    init="$(printf '%s' "$tag" | sed -n 's/.* installInitiator="\([^"]*\)".*/\1/p')"
    orig="$(printf '%s' "$tag" | sed -n 's/.* installOriginator="\([^"]*\)".*/\1/p')"
    psrc="$(printf '%s' "$tag" | sed -n 's/.* packageSource="\([^"]*\)".*/\1/p')"
    mounted=false
    { [ -e "$SMMOD/system/app/$pkg" ] || [ -e "$SMMOD/system/priv-app/$pkg" ]; } && mounted=true
    sys=false; pkg_paths "$pkg" | grep -qE '^/(system|product|system_ext|vendor)/' && sys=true
    tell=false
    if [ "$mounted" = true ] || [ "$sys" = true ]; then { [ -n "$inst" ] || [ -n "$init" ]; } && tell=true; fi
    "$JQ" -nc --arg pkg "$pkg" --arg inst "$inst" --arg init "$init" --arg orig "$orig" --arg psrc "$psrc" \
      --argjson mounted "$mounted" --argjson sys "$sys" --argjson tell "$tell" \
      '{ok:true,package:$pkg,installer:$inst,initiating:$init,originating:$orig,package_source:$psrc,system_mounted:$mounted,system:$sys,is_tell:$tell}' ;;

  verifier-health)
    # Read-only: report the install-time verifier knobs and whether a residual tell is present.
    # package_verifier_enable is the Play Protect scan switch. A stock device has none, or the 1 the Play Store
    # writes. Any other value is a leftover: it shows to every app and keeps the scan off.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _ven="$(env -u LD_LIBRARY_PATH /system/bin/settings get global package_verifier_enable 2>/dev/null)"
    _vco="$(env -u LD_LIBRARY_PATH /system/bin/settings get global package_verifier_user_consent 2>/dev/null)"
    _vad="$(env -u LD_LIBRARY_PATH /system/bin/settings get global verifier_verify_adb_installs 2>/dev/null)"
    vtell=false; case "$_ven" in ""|null|"null"|1) : ;; *) vtell=true ;; esac
    "$JQ" -nc --arg en "$_ven" --arg co "$_vco" --arg ad "$_vad" --argjson tell "$vtell" \
      '{ok:true,package_verifier_enable:$en,user_consent:$co,adb_installs:$ad,is_tell:$tell}' ;;

  verifier-clean)
    # User-triggered only (never automatic): delete the residual legacy package_verifier_enable so
    # it returns to the stock-absent state. Leaves the modern knobs untouched.
    env -u LD_LIBRARY_PATH /system/bin/settings delete global package_verifier_enable >/dev/null 2>&1
    printf '{"ts":"%s","op":"verifier-clean","deleted":"package_verifier_enable"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$LOGS/audit.jsonl" 2>/dev/null
    ok '"cleaned":true' ;;

  sysmount-add)
    _sysmount_lock || { err ERR_SYSMOUNT_BUSY "a system-app change is already in progress"; exit 0; }; trap '_sysmount_unlock' EXIT
    # mount an installed app's APK(s) as a system app via a VDBackup-owned overlay
    # sub-module (never touches the real /system partition). Copies from the live
    # install path (pm path), so no re-extraction. Live via nm rule when possible,
    # else applied at next reboot by the active mounter.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    pkg="$(printf '%s' "$j" | "$JQ" -r '.package // empty' 2>/dev/null)"
    priv="$(printf '%s' "$j" | "$JQ" -r '.priv // false' 2>/dev/null)"
    valid_pkg "$pkg" || { err ERR_BAD_PKG "invalid package"; exit 0; }
    sub=app; [ "$priv" = true ] && sub=priv-app
    base="$(pkg_paths "$pkg" | grep '/base\.apk$' | head -1)"
    [ -n "$base" ] || base="$(pkg_paths "$pkg" | head -1)"
    [ -n "$base" ] || { err ERR_NO_APK "app not installed or no apk path"; exit 0; }
    MM="$SMMOD"
    force="$(printf '%s' "$j" | "$JQ" -r '.force // false' 2>/dev/null)"
    if [ "$force" != true ] && _coll="$(_sysmount_collision "$pkg")"; then
      "$JQ" -nc --arg by "${_coll%% *}" --arg sub "${_coll##* }" '{ok:false,code:"ERR_ALREADY_MOUNTED",by:$by,sub:$sub}'; exit 0
    fi
    # a privileged app must have its privileged permissions allowlisted, or the platform denies them, and refuses to boot
    # under ro.control_privapp_permissions=enforce. Entries that are not privileged are ignored by it.
    _pfl="$STATE/staging/privperm.$$"; mkdir -p "$STATE/staging"
    if [ "$priv" = true ]; then
      pkg_paths "$pkg" > "$_pfl.l"; privapp_perms "$pkg" "$_pfl" < "$_pfl.l"; _prc=$?; rm -f "$_pfl.l"
      [ "$_prc" = 0 ] || { err ERR_SYSMOUNT "could not read the permissions the app asks for"; exit 0; }
    fi
    dir="$MM/system/$sub/$pkg"
    mkdir -p "$dir"
    _sysmount_seed
    cp -f "$base" "$dir/$pkg.apk" || { rm -rf "$dir"; err ERR_SYSMOUNT "could not stage apk"; exit 0; }
    _sysmount_meta "$sub" "$pkg"
    # splits alongside (best effort; most system apps are single-apk)
    pkg_paths "$pkg" | grep '/split_' | while IFS= read -r sp; do
      [ -f "$sp" ] && cp -f "$sp" "$dir/$(basename "$sp")" 2>/dev/null
    done
    # applies at the next reboot, with the mount
    _ppn=0
    if [ "$priv" = true ]; then
      pdir="$MM/system/etc/permissions"; mkdir -p "$pdir"
      _ppf="$pdir/privapp-permissions-$pkg.xml"
      privapp_xml "$pkg" < "$_pfl" > "$_ppf"; rm -f "$_pfl"
      _ppn="$(grep -c '<permission ' "$_ppf" 2>/dev/null)"; case "$_ppn" in ''|*[!0-9]*) _ppn=0 ;; esac
    fi
    chmod 0755 "$MM" "$MM/system" "$MM/system/$sub" "$dir" 2>/dev/null
    chmod 0644 "$dir"/*.apk 2>/dev/null
    find "$MM" -exec chown 0:0 {} + 2>/dev/null; restorecon -R "$MM" 2>/dev/null
    # system-app content must present system_file to PMS: the mounter preserves the
    # source context, and adb_data_file makes system_server avc-deny the scan (app
    # never installs). Relabel the mounted tree so it reads as a real system partition.
    chcon -R u:object_r:system_file:s0 "$MM/system" 2>/dev/null
    # live inject via NoMount on KSU (no reboot); otherwise next boot by the mounter
    live=false
    if command -v nm >/dev/null 2>&1 && { [ -e /data/adb/ksud ] || [ -d /data/adb/ksu ]; }; then
      ok=1
      for apk in "$dir"/*.apk; do [ -f "$apk" ] || continue
        nm rule add "/system/$sub/$pkg/$(basename "$apk")" "$apk" >/dev/null 2>&1 || ok=0
      done
      [ "$ok" = 1 ] && live=true
    fi
    # a genuine system app has no store install source; a Play installer on a /system
    # app is a stealth tell, so clear the install source to match the real ones.
    # Detached, applies after the next reboot like the mount itself.
    isopid="$(new_opid)"
    detach "$isopid" install-source "$(printf '{"package":"%s","mode":"clear"}' "$pkg" | base64 | tr -d '\n')"
    printf '{"ts":"%s","op":"sysmount-add","package":"%s","priv":%s,"live":%s,"privapp_perms":%s}\n' \
      "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$pkg")" "$priv" "$live" "${_ppn:-0}" >> "$LOGS/audit.jsonl"
    "$JQ" -nc --arg pkg "$pkg" --arg sub "$sub" --argjson live "$live" --arg iso "$isopid" --argjson pp "${_ppn:-0}" \
      '{ok:true,package:$pkg,location:("/system/"+$sub+"/"+$pkg),live:$live,reboot_needed:($live|not),install_source:"cleared",install_source_opid:$iso,privapp_perms:$pp,hide_hint:true}' ;;

  sysmount-apk)
    _sysmount_lock || { err ERR_SYSMOUNT_BUSY "a system-app change is already in progress"; exit 0; }; trap '_sysmount_unlock' EXIT
    # mount a sideloaded APK FILE directly as a system app, without installing it first
    # (no pm-install, no /data entry). A fresh mount carries no recorded install source, so
    # it looks like a real system app by nature. A privileged one gets its allowlist from the
    # APK's own manifest, and is refused when that cannot be read.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    apk="$(printf '%s' "$j" | "$JQ" -r '.apk // empty' 2>/dev/null)"
    priv="$(printf '%s' "$j" | "$JQ" -r '.priv // false' 2>/dev/null)"
    pkg="$(printf '%s' "$j" | "$JQ" -r '.package // empty' 2>/dev/null)"
    case "$apk" in ''|*..*) err ERR_NO_APK "no apk path"; exit 0 ;; esac
    [ -f "$apk" ] || { err ERR_NO_APK "apk file not found"; exit 0; }
    case "$apk" in *.apk|*.APK) : ;; *) err ERR_NO_APK "not an apk file"; exit 0 ;; esac
    sub=app; [ "$priv" = true ] && sub=priv-app
    # folder named by package when the caller knows it (consistent with sysmount-add), else
    # the sanitized apk basename.
    if [ -n "$pkg" ] && [ "$pkg" != null ] && valid_pkg "$pkg" 2>/dev/null; then folder="$pkg"
    else folder="$(basename "$apk" | sed -e 's/\.[Aa][Pp][Kk]$//' -e 's/[^A-Za-z0-9._-]/_/g')"; fi
    # defense-in-depth: the folder feeds mkdir/rm -rf "$MM/system/$sub/$folder"; never let it be empty
    # or a traversal (. or ..), which would target the parent and wipe every mount in the container.
    case "$folder" in ''|.|..) folder="apk-$$" ;; esac
    MM="$SMMOD"
    force="$(printf '%s' "$j" | "$JQ" -r '.force // false' 2>/dev/null)"
    if [ "$force" != true ] && _coll="$(_sysmount_collision "$folder")"; then
      "$JQ" -nc --arg by "${_coll%% *}" --arg sub "${_coll##* }" '{ok:false,code:"ERR_ALREADY_MOUNTED",by:$by,sub:$sub}'; exit 0
    fi
    _pfl="$STATE/staging/privperm.$$"
    if [ "$priv" = true ]; then
      { [ -n "$pkg" ] && valid_pkg "$pkg"; } || { err ERR_SYSMOUNT "could not read the permissions the app asks for"; exit 0; }
      { printf '%s\n' "$apk"; printf '%s' "$j" | "$JQ" -r '.splits // [] | .[]' 2>/dev/null | while IFS= read -r _sp; do [ -f "$_sp" ] && printf '%s\n' "$_sp"; done; } > "$_pfl.l"
      privapp_perms "$pkg" "$_pfl" < "$_pfl.l"; _prc=$?; rm -f "$_pfl.l"
      [ "$_prc" = 0 ] || { err ERR_SYSMOUNT "could not read the permissions the app asks for"; exit 0; }
    fi
    dir="$MM/system/$sub/$folder"
    mkdir -p "$dir"
    _sysmount_seed
    if [ "$priv" = true ]; then
      mkdir -p "$MM/system/etc/permissions"; privapp_xml "$pkg" < "$_pfl" > "$MM/system/etc/permissions/privapp-permissions-$pkg.xml"; rm -f "$_pfl"; fi
    cp -f "$apk" "$dir/$folder.apk" || { rm -rf "$dir"; err ERR_SYSMOUNT "could not stage apk"; exit 0; }
    _sysmount_meta "$sub" "$folder"
    # split APKs alongside the base (a split app is broken without them)
    printf '%s' "$j" | "$JQ" -r '.splits // [] | .[]' 2>/dev/null | while IFS= read -r _sp; do
      [ -n "$_sp" ] && [ -f "$_sp" ] && cp -f "$_sp" "$dir/$(basename "$_sp")" 2>/dev/null
    done
    chmod 0755 "$MM" "$MM/system" "$MM/system/$sub" "$dir" 2>/dev/null
    chmod 0644 "$dir"/*.apk 2>/dev/null
    find "$MM" -exec chown 0:0 {} + 2>/dev/null; restorecon -R "$MM" 2>/dev/null
    chcon -R u:object_r:system_file:s0 "$MM/system" 2>/dev/null
    live=false
    if command -v nm >/dev/null 2>&1 && { [ -e /data/adb/ksud ] || [ -d /data/adb/ksu ]; }; then
      ok=1
      for a in "$dir"/*.apk; do [ -f "$a" ] || continue
        nm rule add "/system/$sub/$folder/$(basename "$a")" "$a" >/dev/null 2>&1 || ok=0
      done
      [ "$ok" = 1 ] && live=true
    fi
    printf '{"ts":"%s","op":"sysmount-apk","folder":"%s","sub":"%s","priv":%s,"live":%s}\n' \
      "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$folder")" "$sub" "$priv" "$live" >> "$LOGS/audit.jsonl"
    "$JQ" -nc --arg folder "$folder" --arg sub "$sub" --argjson live "$live" --argjson priv "$priv" \
      '{ok:true,folder:$folder,location:("/system/"+$sub+"/"+$folder),live:$live,reboot_needed:($live|not),privapp_autogen:(if $priv then true else null end),hide_hint:true}' ;;

  sysmount-list)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    MM="$SMMOD"
    printf '{"ok":true,"mounts":['
    first=1
    for d in "$MM"/system/app/* "$MM"/system/priv-app/*; do
      [ -d "$d" ] || continue
      p="$(basename "$d")"; s="$(basename "$(dirname "$d")")"
      [ "$first" = 1 ] || printf ','; first=0
      "$JQ" -nc --arg pkg "$p" --arg sub "$s" '{package:$pkg,sub:$sub}'
    done
    printf ']}\n' ;;

  sysmount-del)
    _sysmount_lock || { err ERR_SYSMOUNT_BUSY "a system-app change is already in progress"; exit 0; }; trap '_sysmount_unlock' EXIT
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    pkg="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.package // empty' 2>/dev/null)"
    # a mount made from a loose file may carry the file's name instead of a package's
    case "$pkg" in ''|[._-]*|*..*|*[!A-Za-z0-9._-]*) err ERR_BAD_PKG "invalid package"; exit 0 ;; esac
    MM="$SMMOD"
    for sub in app priv-app; do
      d="$MM/system/$sub/$pkg"; [ -d "$d" ] || continue
      if command -v nm >/dev/null 2>&1; then
        for apk in "$d"/*.apk; do [ -f "$apk" ] && nm rule del "/system/$sub/$pkg/$(basename "$apk")" >/dev/null 2>&1; done
      fi
      rm -rf "$d"
      rm -f "$MM/.vdmeta/$sub/$pkg" "$MM/system/etc/permissions/privapp-permissions-$pkg.xml" 2>/dev/null
    done
    cr=false; _sysmount_prune_if_empty || cr=true
    printf '{"ts":"%s","op":"sysmount-del","package":"%s","container_removed":%s}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$pkg")" "$cr" >> "$LOGS/audit.jsonl"
    ok "\"removed\":\"$(jstr "$pkg")\",\"container_removed\":$cr" ;;

  sysmount-gc)
    _sysmount_lock || { err ERR_SYSMOUNT_BUSY "a system-app change is already in progress"; exit 0; }; trap '_sysmount_unlock' EXIT
    # self-heal: remove the sysmount container if no mounts remain (the user may have
    # deleted the mounted apps by hand). Called at boot by service.sh and from the UI.
    cr=false; _sysmount_prune_if_empty || cr=true
    ok "\"container_removed\":$cr" ;;

  sysrestore-sweep)
    # boot hook: apply any deferred restore-as-system data now that PMS has scanned the
    # system mount and the app has a uid + data dir. Each pending is applied once (a
    # data-only restore) then removed; an app not scanned yet is left for the next boot.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    PR="$STATE/pending_sysrestore"
    [ -d "$PR" ] || { ok '"applied":0'; exit 0; }
    ce_ready || { ok '"applied":0,"waiting":"unlock"'; exit 0; }   # the backup and the app data are both locked: later
    _n=0
    for _pf in "$PR"/*.json; do
      [ -e "$_pf" ] || continue
      _pkg="$("$JQ" -r '.package // empty' "$_pf" 2>/dev/null)"
      _ref="$("$JQ" -r '.ref // empty' "$_pf" 2>/dev/null)"
      _pu="$("$JQ" -r '.user // 0' "$_pf" 2>/dev/null)"
      { [ -n "$_pkg" ] && [ -n "$_ref" ]; } || { rm -f "$_pf"; continue; }
      if [ ! -d "$_ref" ]; then   # on a card that is not in yet. After three days the app has a life of its own
        [ -n "$(find "$_pf" -mtime +3 2>/dev/null)" ] && { audit_line "$(printf '"op":"sysrestore-sweep","package":"%s","msg":"gave up: its backup never came back"' "$(jstr "$_pkg")")"; rm -f "$_pf"; }
        continue; fi
      pm path --user "${_pu:-0}" "$_pkg" >/dev/null 2>&1 || continue   # not scanned yet; keep for next boot
      _opid="sysrestore-$(date +%s)-$$-$_n"
      detach "$_opid" restore "$(printf '{"ref":"%s","user":%s,"data_only":true}' "$_ref" "${_pu:-0}" | base64 | tr -d '\n')"
      rm -f "$_pf"; _n=$((_n+1))
    done
    ok "\"applied\":$_n" ;;

  sysmount-migrate)
    _sysmount_lock || { err ERR_SYSMOUNT_BUSY "a system-app change is already in progress"; exit 0; }; trap '_sysmount_unlock' EXIT
    # one-time, idempotent: move mounts from the legacy per-tool module into the shared
    # vdsysmount. On NoMount the transition is live (re-point the rules, then drop the old
    # module); on an overlay metamodule it takes the next reboot (the new module is overlaid
    # then, and the old one is tagged for removal so the same path is not double-mounted).
    # The old module is never removed before the copy succeeds.
    OLD=/data/adb/modules/vdbackup_sysmount
    [ -d "$OLD" ] || { ok '"migrated":0'; exit 0; }
    _sysmount_seed
    n=0
    for sub in app priv-app; do
      [ -d "$OLD/system/$sub" ] || continue
      mkdir -p "$SMMOD/system/$sub"
      for d in "$OLD/system/$sub"/*; do
        [ -d "$d" ] || continue
        p="$(basename "$d")"
        if [ ! -e "$SMMOD/system/$sub/$p" ]; then
          if cp -a "$d" "$SMMOD/system/$sub/$p" 2>/dev/null; then _sysmount_meta "$sub" "$p"; n=$((n+1))
          else rm -rf "${SMMOD:?}/system/${sub:?}/${p:?}"; err ERR_SYSMOUNT "no room to move $(jstr "$p"): the old module stays"; exit 0; fi
        fi
      done
    done
    if [ -d "$OLD/system/etc/permissions" ]; then
      mkdir -p "$SMMOD/system/etc/permissions"
      cp -a "$OLD/system/etc/permissions/privapp-permissions-"*.xml "$SMMOD/system/etc/permissions/" 2>/dev/null
    fi
    find "$SMMOD" -exec chown 0:0 {} + 2>/dev/null; restorecon -R "$SMMOD" 2>/dev/null
    chcon -R u:object_r:system_file:s0 "$SMMOD/system" 2>/dev/null
    if command -v nm >/dev/null 2>&1 && { [ -e /data/adb/ksud ] || [ -d /data/adb/ksu ]; }; then
      for sub in app priv-app; do for d in "$SMMOD/system/$sub"/*; do [ -d "$d" ] || continue
        p="$(basename "$d")"
        for apk in "$d"/*.apk; do [ -f "$apk" ] || continue
          t="/system/$sub/$p/$(basename "$apk")"; nm rule del "$t" >/dev/null 2>&1; nm rule add "$t" "$apk" >/dev/null 2>&1
        done
      done; done
      rm -rf "$OLD"
    else
      : > "$OLD/remove" 2>/dev/null
    fi
    printf '{"ts":"%s","op":"sysmount-migrate","migrated":%s}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$n" >> "$LOGS/audit.jsonl"
    ok "\"migrated\":$n" ;;

  sysmount-verify)
    # health of each system-app mount: live as a system app (pm sees a /system path),
    # SELinux context = the system_file label PMS needs to scan it, and whether it is
    # still waiting for a reboot. The install source (tell) is checked by install-source-status.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    want="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.package // empty' 2>/dev/null)"
    MM="$SMMOD"
    printf '{"ok":true,"verifies":['
    first=1
    for d in "$MM"/system/app/* "$MM"/system/priv-app/*; do
      [ -d "$d" ] || continue
      p="$(basename "$d")"; s="$(basename "$(dirname "$d")")"
      [ -n "$want" ] && [ "$want" != "$p" ] && continue
      ctx_ok=false; ls -Zd "$d" 2>/dev/null | grep -q 'system_file' && ctx_ok=true
      mounted=false; pkg_paths "$p" | grep -q "/system/$s/$p/" && mounted=true
      rp=true; [ "$mounted" = true ] && rp=false
      [ "$first" = 1 ] || printf ','; first=0
      "$JQ" -nc --arg pkg "$p" --arg sub "$s" --argjson ctx "$ctx_ok" --argjson m "$mounted" --argjson rp "$rp" \
        '{package:$pkg,sub:$sub,ctx_ok:$ctx,mounted_system:$m,reboot_pending:$rp,healthy:$ctx}'
    done
    printf ']}\n' ;;

  hma-status)
    # read-only: are the given packages configured to be hidden in HMA-OSS (the user's
    # hide-apps tool)? A package counts as hidden if it is in a blacklist template's
    # appList (isWhitelist=false) or in any per-target extraAppList of the live config.
    # Never changes HMA-OSS: hiding stays the user's job (autonomy). Tolerant of an
    # unknown config shape (yields an empty hidden set = reports not-hidden, never fails).
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    want="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -c '.packages // []' 2>/dev/null)"
    [ -n "$want" ] || want='[]'
    installed=false; pm path org.frknkrc44.hma_oss >/dev/null 2>&1 && installed=true
    cfg="$(ls /data/misc/hide_my_applist_*/config.json 2>/dev/null | head -1)"
    if [ "$installed" = true ] && [ -n "$cfg" ] && [ -r "$cfg" ]; then
      "$JQ" -c --argjson want "$want" \
        '([.templates[]?|select(.isWhitelist==false)|.appList[]?]+[.scope[]?.extraAppList[]?]) as $h
         | {ok:true,hma_installed:true,config:true,results:($want|map({package:.,hidden:(. as $p|($h|index($p))!=null)}))}' \
        "$cfg" 2>/dev/null \
        || "$JQ" -nc --argjson want "$want" '{ok:true,hma_installed:true,config:false,results:($want|map({package:.,hidden:false}))}'
    else
      "$JQ" -nc --argjson inst "$installed" --argjson want "$want" \
        '{ok:true,hma_installed:$inst,config:false,results:($want|map({package:.,hidden:false}))}'
    fi ;;

  provenance)
    # supply-chain audit trail: the PROVENANCE.json built alongside the binaries
    # (source + sha256 of every bundled binary/library). Shipped on-device.
    f="$BIN/PROVENANCE.json"
    if [ -f "$f" ]; then cat "$f"
    else err ERR_NO_PROVENANCE "no provenance manifest in this build"; fi ;;

  log-clear)
    # wipe the activity log, keeping a single stamp that records it was cleared (and when), so the
    # clear is itself auditable. Only ever touches audit.jsonl under the logs dir.
    : > "$LOGS/audit.jsonl" 2>/dev/null
    printf '{"ts":"%s","op":"log-clear"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$LOGS/audit.jsonl" 2>/dev/null
    chmod 600 "$LOGS/audit.jsonl" 2>/dev/null
    ok '"cleared":true' ;;

  log-read)
    # the newest audit entries (delete/restore/schedule/prune), newest first, for the
    # in-UI activity log. Each audit.jsonl line is already one JSON object.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    n="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.limit // 200' 2>/dev/null)"
    case "$n" in ''|*[!0-9]*) n=200 ;; esac
    printf '{"ok":true,"entries":['
    if [ -f "$LOGS/audit.jsonl" ]; then
      first=1
      # audit lines are already one valid JSON object each (our own writer), so a cheap
      # shape check beats spawning jq per line (that made the log slow to open).
      tail -n "$n" "$LOGS/audit.jsonl" 2>/dev/null | sed '1!G;h;$!d' | while IFS= read -r line; do
        case "$line" in *'}{'*) continue ;; '{'*'}') ;; *) continue ;; esac   # two glued by a kill: neither can be trusted
        [ "$first" = 1 ] || printf ','; first=0
        printf '%s' "$line"
      done
    fi
    printf ']}\n' ;;

  log-export)
    # bundle the activity log, the per-operation logs and a short build/device header
    # into one user-visible text file under the backups dir, so a user can attach it to
    # a bug report. The path is returned for the UI to show. No secrets: audit.jsonl
    # holds op metadata and the op logs are the worker's own stdout/stderr (passwords
    # are never passed on the command line or logged).
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    u="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null | "$JQ" -r '.user // 0' 2>/dev/null)"
    case "$u" in ''|*[!0-9]*) u=0 ;; esac
    _bk="$(bdir "$u")"; mkdir -p "$_bk" 2>/dev/null
    out="$_bk/vdbackup-log-$(date -u +%Y%m%dT%H%M%SZ).txt"
    {
      echo "VDBackup activity log export"
      echo "version:     $(sed -n 's/^version=//p' "$MODDIR/module.prop")"
      echo "device:      $(getprop ro.product.device) / Android $(getprop ro.build.version.release) (sdk $(getprop ro.build.version.sdk)) / $(getprop ro.product.cpu.abi)"
      echo "fingerprint: $(getprop ro.build.fingerprint)"
      echo "exported:    $(date -u +%Y-%m-%dT%H:%M:%SZ)"
      echo "For a bug report. App names, destinations and file paths are redacted, so it"
      echo "is safe to share; still review it before posting it publicly."
      echo "-------------------- recent activity (last 200 entries, redacted) --------------------"
      # structured, so redact the identifying fields (which app, which destination, which
      # remote path) and keep the debug signal (operation, error code, timing, opid).
      [ -f "$LOGS/audit.jsonl" ] && tail -n 200 "$LOGS/audit.jsonl" | "$JQ" -c '
          (if has("package") then .package="[app]" else . end)
          | (if has("pkg") then .pkg="[app]" else . end)
          | (if has("ref") then .ref="[backup]" else . end)
          | (if has("dest") then .dest="[dest]" else . end)
          | (if has("rref") then .rref="[remote]" else . end)
          | (if has("folder") then .folder="[folder]" else . end)
          | (if has("msg") then .msg="[redacted]" else . end)
          | (if has("detail") then .detail="[redacted]" else . end)
          | (if has("scope") then .scope="[scope]" else . end)
          | (if has("item") then .item="[item]" else . end)
          | (if has("id") then .id=(.id|gsub("[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z0-9_]+)+";"[app]")) else . end)
        ' 2>/dev/null
      echo ""
      echo "-------------------- recent operation logs (redacted) --------------------"
      # the per-op stdout/stderr holds a failure's real cause; strip the app-identifying
      # paths and package-shaped tokens, keep the error text.
      for _lf in $(ls -1t "$LOGS"/op-*.out 2>/dev/null | head -n 20); do
        [ -s "$_lf" ] || continue
        echo ""; echo "===== $(basename "$_lf")  $(stat -c '%y' "$_lf" 2>/dev/null) ====="
        tail -c 65536 "$_lf" | sed -E 's#/data/(data|user|user_de|media|app|misc_ce|misc_de|system)/[0-9]*/?[A-Za-z0-9._@+-]+#/data/\1/[app]#g; s#[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+){2,}#[app]#g; s#(^|[^A-Za-z0-9_.])(com|org|net|io|me|app|dev|co|tv|ai|info|eu|de|fr|it|es|br|ru|uk|jp|cn|in|us)\.[A-Za-z0-9_]+#\1[app]#g'
      done
      echo ""
      echo "-------------------- recent progress snapshots (redacted) --------------------"
      for _pf in $(ls -1t "$LOGS"/progress-op-*.json 2>/dev/null | head -n 10); do
        echo "$(basename "$_pf"): $(cat "$_pf" 2>/dev/null | "$JQ" -c 'if has("item") then .item="[item]" else . end | if has("cur") then .cur="[item]" else . end' 2>/dev/null)"
      done
    } > "$out" 2>/dev/null
    _mo="$(stat -c '%u:%g' "/data/media/$u" 2>/dev/null)"
    case "$_mo" in *[0-9]:*[0-9]) chown "$_mo" "$out" 2>/dev/null ;; esac
    restorecon "$out" 2>/dev/null
    if [ -s "$out" ]; then ok "\"path\":\"$(jstr "$out")\""; else err ERR_LOG_EXPORT "could not write the log export"; fi ;;

  prune)
    # manual retention: keep the newest <keep> backups of a package, delete the rest.
    # Same guard as delete-backup (only ever touches paths under the backups dir).
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"
    pkg="$(printf '%s' "$j" | "$JQ" -r '.package // empty' 2>/dev/null)"
    u="$(printf '%s' "$j" | "$JQ" -r '.user // 0' 2>/dev/null)"; case "$u" in ''|*[!0-9]*) u=0 ;; esac
    keep="$(printf '%s' "$j" | "$JQ" -r '.keep // 5' 2>/dev/null)"; case "$keep" in ''|*[!0-9]*) keep=5 ;; esac
    valid_pkg "$pkg" || { err ERR_BAD_REF "invalid package"; exit 0; }
    printf '{"ok":true,"pruned":['
    first=1
    for r in $(prune_pkg "$u" "$pkg" "$keep"); do
      [ "$first" = 1 ] || printf ','; first=0
      printf '"%s"' "$(jstr "$r")"
      printf '{"ts":"%s","op":"prune","ref":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$r")" >> "$LOGS/audit.jsonl"
    done
    printf ']}\n' ;;

  *)
    err ERR_UNKNOWN_VERB "unknown verb: $verb" ;;

esac
