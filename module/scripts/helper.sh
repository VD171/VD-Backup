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
#     ksu.exec("sh $MODDIR/scripts/helper.sh <verb> <base64 or sealed request>")
#  Prints a single JSON object on stdout. Long operations (backup/restore)
#  are detached (setsid) so closing the WebUI never interrupts them.

d="${0%/*}"; [ "$d" = "$0" ] && d="."; MODDIR="$(cd "$d/.." 2>/dev/null && pwd || echo "${d%/*}")"
. "$MODDIR/scripts/common.sh"   # shared backend SSOT: STATE/BIN/PATH/JQ, jstr/ok/err/jget/cfg/valid_pkg, pm/dumpsys/cmd/fw/exec_ns, sysmount + staging + ABX + audit_line
umask 077
SQLITE="$BIN/sqlite3"
RCL="$BIN/rclone"; [ -x "$RCL" ] || RCL="$STATE/bin/rclone"   # lite: the copy fetched on demand
# rclone is needed and absent: say whether this build can fetch it, so the UI can offer the download
need_rclone() { [ -x "$RCL" ] && return 0
  if [ -f "$MODDIR/etc/cloud_addons.json" ]; then err ERR_CLOUD_FETCHABLE "rclone is not downloaded yet"; else err ERR_NO_CLOUD "rclone is not in this build"; fi; return 1; }
. "$MODDIR/scripts/restore.sh"
. "$MODDIR/scripts/repository.sh"
. "$MODDIR/scripts/network.sh"
. "$MODDIR/scripts/flock.sh"
. "$MODDIR/scripts/vault.sh"

# A remote list/reachability probe must never hang the manager's single-threaded exec queue (a slow
# or unreachable remote would otherwise freeze the app list, icons and navigation). Bound every such
# call with a wall-clock timeout AND run it in init's mount namespace, matching the write path so a
# local/bind-mounted/FUSE repo is listed in the same view it was written in. The WebUI also races
# each call client-side. `timeout` is toybox on Android; fall back to a plain ns-exec without it.
net_ns() {   # <seconds> <cmd...>
  _nsecs="$1"; shift
  if command -v timeout >/dev/null 2>&1; then exec_ns timeout "$_nsecs" "$@"; else exec_ns "$@"; fi
}
# Never log or return tool stderr. It can contain URLs and credentials.
dest_error_code() {   # <exit status> <stderr file> <fallback code>
  case "$1:$(tr 'A-Z' 'a-z' < "$2" 2>/dev/null | head -c 8192)" in
    *'connection refused'*|*'no such host'*|*'network is unreachable'*|*'no route to host'*) _dfc=ERR_DEST_UNREACH ;;
    124:*|137:*|143:*|*'rate limit'*|*ratelimit*|*'timed out'*|*'deadline exceeded'*|*'i/o timeout'*) _dfc=ERR_DEST_TIMEOUT ;;
    12:*|*' 401'*|*unauthorized*|*'wrong password'*) _dfc=ERR_DEST_AUTH ;;
    *' 403'*|*forbidden*|*'permission denied'*|*'access denied'*) _dfc=ERR_DEST_DENIED ;;
    *'dial tcp'*) _dfc=ERR_DEST_UNREACH ;;
    10:*|*' 404'*|*'directory not found'*|*'repository does not exist'*) _dfc=ERR_DEST_PATH ;;
    *) _dfc="$3" ;;
  esac
}
dest_fail() {   # <exit status> <file with the tool's stderr> <destination id>
  dest_error_code "$1" "$2" ERR_DEST_AUTH
  audit_line "$(printf '"op":"%s","opid":"%s","detail":"%s"' "$verb" "$(jstr "$3")" "$(jstr "$_dfc (rc $1)")")"
  err "$_dfc" "the destination did not answer as expected"
}
# default probe budget (seconds); the WebUI may pass a shorter .timeout on the auto-open path
arg_timeout() { _at="$(args_json | "$JQ" -r '.timeout // empty' 2>/dev/null)"; case "$_at" in ''|*[!0-9]*|0) _at=30 ;; esac; printf '%s' "$_at"; }

# HTTP failures often all have rclone exit status 1. Keep stderr (which can
# contain URLs, credentials or a server response) out of both JSON and logs.
rclone_list_code() {   # <exit status>, _rcerr holds the captured stderr
  case "$1" in
    0) echo OK; return ;;
    124|137|143) echo ERR_DEST_TIMEOUT; return ;;
    126|127) echo ERR_DEST_TOOL; return ;;
  esac
  # Remove quoted targets before matching errors (paths can contain e.g. "timeout").
  case " $(secret_out "$_rcerr" | sed 's/"[^"]*"//g' | tr A-Z a-z) " in
    # A file in place of a directory prints an unquoted target in this diagnostic.
    *"limit to single files"*) echo ERR_DEST_PATH ;;
    *" 401 "*|*unauthorized*|*"authentication failed"*) echo ERR_DEST_AUTH ;;
    *" 403 "*|*forbidden*|*"permission denied"*|*"access denied"*) echo ERR_DEST_PERMISSION ;;
    *" 408 "*|*" 504 "*|*timeout*|*"timed out"*|*"deadline exceeded"*) echo ERR_DEST_TIMEOUT ;;
    *"config file"*|*"config section"*|*"find backend"*|*"unknown backend"*) echo ERR_DEST_CONFIG ;;
    *"protocol scheme"*|*"invalid url"*|*"invalid port"*|*"no host in request url"*) echo ERR_DEST_PATH ;;
    *"first path segment in url"*|*"missing ']' in host"*) echo ERR_DEST_PATH ;;
    *" 400 "*|*" 405 "*|*" 409 "*|*" 414 "*|*"not a directory"*|*"invalid path"*|*"malformed path"*) echo ERR_DEST_PATH ;;
    *" 404 "*|*"directory not found"*|*"directory does not exist"*|*"path does not exist"*) echo MISSING ;;
    *"connection refused"*|*"no such host"*|*"network is unreachable"*|*"dial tcp"*|*"no route to host"*) echo ERR_DEST_UNREACH ;;
    *"xml syntax"*|*"invalid json"*|*"unexpected eof"*|*"metadata failed: eof"*) echo ERR_DEST_PARSE ;;
    *"unknown flag"*|*"cannot link executable"*) echo ERR_DEST_TOOL ;;
    *) case "$1" in 3) echo MISSING ;; *) echo ERR_DEST_LIST ;; esac ;;
  esac
}

rclone_query() {   # <probe|target|parent> <lsjson args...>, share one wall-clock budget
  _rcstage="$1"; shift
  _rcstart="$(date +%s)"
  if [ "$_rcstage" != parent ]; then _rcdeadline=$((_rcstart + _rcleft))
  else _rcleft=$((_rcdeadline - _rcstart)); fi
  if [ "$_rcleft" -le 0 ]; then _rccode=ERR_DEST_TIMEOUT; return; fi
  # A read-only probe must release the serial bridge even if rclone ignores TERM.
  _rcerr="$(exec_ns timeout -s KILL "$_rcleft" "$RCL" --config "$SECRETS/rclone.conf" \
    --contimeout 10s --timeout "${_rcleft}s" --retries 1 --low-level-retries 1 \
    lsjson --no-modtime --no-mimetype "$@" 2>&1 >"$_rcout")"; _rcexit=$?
  _rccode="$(rclone_list_code "$_rcexit")"
  audit_line "\"op\":\"$verb\",\"stage\":\"$_rcstage\",\"rc\":$_rcexit,\"seconds\":$(( $(date +%s) - _rcstart )),\"code\":\"$_rccode\""
}

# Match the version names accepted by pull and delete. rclone's regex
# include alone leaves directory traversal unrestricted, so explicitly
# filter out sibling directories such as a mirror's data/.
RC_VERSION="{{${REPO_STAMP_RE}_[0-9]+}}"

# Test checks the configured folder. Only List walks the archive index.
# Neither mirrors (meta.json) nor snapshots (vdbackup-restic) use that index.
rclone_probe() {   # <destination JSON> <id> <timeout>
  need_rclone || return 0
  _rcdest="$(cat "$1")"
  _rcrem="$(jget "$_rcdest" '.remote // empty')"
  case "$_rcrem" in ''|-*|*:*|*/*) err ERR_DEST_CONFIG "invalid rclone remote"; return ;; esac
  _rcpath="$(jget "$_rcdest" '.path // empty')"
  case "/$_rcpath/" in */../*) err ERR_DEST_PATH "invalid destination path"; return ;; esac
  while [ "$_rcpath" != / ] && [ "${_rcpath%/}" != "$_rcpath" ]; do _rcpath="${_rcpath%/}"; done
  _rcparent="$_rcrem:$_rcpath"
  _rcout="$(mktemp "$STAGING/rclone.XXXXXX")" || { err ERR_DEST_LIST "cannot stage listing"; return; }
  trap 'rm -f "$_rcout"' EXIT
  _rcleft="$3"
  if [ "$verb" = dest-test ]; then
    rclone_query probe --include /vdbackup --include /vdbackup/ "$_rcparent"
  else
    rclone_query target -R --max-depth 3 --files-only \
      --filter "+ /*/$RC_VERSION/" --filter "+ /*/$RC_VERSION/manifest.json" \
      --filter "- /*/*/" --filter "- **" "$_rcrem:$(repo_prefix "$_rcpath")"
    if [ "$_rccode" = MISSING ]; then
      # Only a listable parent with no vdbackup entry confirms a fresh destination.
      rclone_query parent --include /vdbackup --include /vdbackup/ "$_rcparent"
    fi
  fi
  [ "$_rccode" != MISSING ] || _rccode=ERR_DEST_PATH
  [ "$_rccode" = OK ] || { err "$_rccode" "rclone listing failed"; return; }
  "$JQ" -ces --arg d "$2" --arg stage "$_rcstage" '
    if length != 1 or (.[0] | type) != "array" then error("invalid listing")
    elif $stage=="probe" then
      if any(.[0][]; .Path=="vdbackup" and .IsDir!=true) then {ok:false,code:"ERR_DEST_PATH"}
      else {ok:true,reachable:true} end
    elif $stage=="parent" and (.[0] | length) > 0 then {ok:false,code:"ERR_DEST_PATH"}
    else
      [.[0][] | .Path | split("/") |
        select(length == 3 and .[0] != "" and .[1] != "" and .[2] == "manifest.json") |
        {dest:$d, rref:(.[0]+"/"+.[1]), package:.[0], tsvc:.[1]}] as $items |
      {ok:true, dest:$d, reachable:true, listed:($stage=="target"), empty:($items == []),
       count:($items | length), backups:$items}
    end' "$_rcout" 2>/dev/null || err ERR_DEST_PARSE "invalid rclone listing"
}

# Check references and purge under the same per-app lock as publication.
# A separate subshell owns the temporary manifest list and its EXIT trap.
rclone_delete_version() (
  _fhash="$(file_hash "$f")" || { err ERR_DEST_CONFIG "unreadable destination"; exit 0; }
  _versions="$(rclone_probe "$f" "$id" 20 |
    "$JQ" -er --arg r "$rref" --arg p "${rref%/*}" '
      select(.ok==true and ([.backups[] | select(.rref==$r)]|length)==1) |
      [.backups[] | select(.package==$p)] | length')" \
    || { err ERR_INVALID_REF "version not listed"; exit 0; }
  rem="$("$JQ" -r '.remote // empty' "$f")"; dp="$("$JQ" -r '.path // empty' "$f")"; pfx="$(repo_prefix "$dp")"
  # A full is pinned by every differential that names it. Read only this
  # app's manifests and refuse deletion on an incomplete dependency check.
  if [ "$_versions" -gt 1 ]; then
    _manifests="$(mktemp "$STAGING/deps.XXXXXXXX")" || { err ERR_DELETE "cannot check dependencies"; exit 0; }
    trap 'rm -f "$_manifests"' EXIT
    net_ns 20 "$RCL" --config "$SECRETS/rclone.conf" cat --max-depth 2 \
      --filter "+ /$RC_VERSION/" --filter "+ /$RC_VERSION/manifest.json" --filter "- /*/" --filter "- **" \
      "$rem:$pfx/${rref%/*}" > "$_manifests" 2>/dev/null &&
      _deps="$("$JQ" -es --arg base "${rref##*/}" --argjson n "$_versions" '
        select(length==$n and all(.[];type=="object")) |
        [.[]|select(.mode=="differential" and .base==$base)]|length' "$_manifests" 2>/dev/null)" ||
      { err ERR_DELETE "cannot check dependencies"; exit 0; }
    [ "$_deps" = 0 ] || { err ERR_BASE_IN_USE; exit 0; }
  fi
  [ "$_fhash" = "$(file_hash "$f")" ] || { err ERR_DEST_CONFIG "destination changed"; exit 0; }
  if net_ns 120 "$RCL" --config "$SECRETS/rclone.conf" purge "$rem:$pfx/$rref" >/dev/null 2>&1; then
    printf '{"ts":"%s","op":"rclone-delete","dest":"%s","rref":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" "$(jstr "$rref")" >> "$LOGS/audit.jsonl"
    ok "\"deleted\":\"$(jstr "$rref")\""
  else err ERR_DELETE "could not delete the remote backup"; fi
)

# One bounded request per selected ID. Each child inherits both repository
# mutexes, even if the helper is interrupted. Give restic time to unlock on TERM.
snapshot_forget_run() {
  _sf_left=$((_sf_deadline - $(date +%s)))
  [ "$_sf_left" -gt 0 ] || { err ERR_DEST_TIMEOUT "snapshot deletion timed out"; exit 0; }
  if TMPDIR="$SNAP_TMP" XDG_CACHE_HOME="$STATE/cache" GOMAXPROCS=2 RESTIC_READ_CONCURRENCY=1 \
      snapshot_lock_exec timeout -k 2 "$_sf_left" "$RESTIC" -r "$RREPO" "$@" \
        >"$SNAP_TMP/$1.out" 2>"$SNAP_TMP/$1.err"; then return 0
  else _sf_rc=$?; fi
  if snapshot_is_lock_error "$1" "$_sf_rc"; then _dfc=ERR_RESTIC_LOCKED
  elif grep -qiE 'failed to load snapshot.*(no such file|not found|does not exist)|no matching ID found' "$SNAP_TMP/$1.err"; then
    _dfc=ERR_SNAPSHOT_NOT_FOUND
  else
    dest_error_code "$_sf_rc" "$SNAP_TMP/$1.err" ERR_DELETE
    [ "$_dfc" != ERR_DEST_DENIED ] || _dfc=ERR_SNAPSHOT_DENIED
  fi
  err "$_dfc" "snapshot deletion failed"
  exit 0
}

# Called under the configuration lock so neither the descriptor nor its
# rclone remote can be edited between identifying the repository and writing.
snapshot_forget() (
  f="$STATE/dests/$id.json"
  [ ! -L "$f" ] && [ -f "$f" ] && "$JQ" -e '.type=="restic" or .type=="rclone"' "$f" >/dev/null 2>&1 ||
    { err ERR_DEST_NONE "no such restic destination"; exit 0; }
  restic_repo "$f" "$id" || { err ERR_CREDENTIAL_WRITE "invalid repository credentials"; exit 0; }
  RESTIC="$BIN/restic"; [ -x "$RESTIC" ] || RESTIC="$STATE/bin/restic"
  [ -x "$RESTIC" ] || { err ERR_NO_CLOUD "restic unavailable"; exit 0; }
  case "$RREPO" in rclone:*) need_rclone || exit 0 ;; esac

  . "$MODDIR/scripts/snapshot-lock.sh"
  . "$MODDIR/scripts/snapshot.sh"
  SNAP_TMP=""
  OPID="forget.$$" snapshot_prepare || { err ERR_DELETE "cannot stage deletion"; exit 0; }
  trap 'snapshot_lock_release; rm -rf "$SNAP_TMP"' EXIT
  trap 'exit 1' TERM INT HUP
  for _key in "$RREPO" "id:$_repo_id"; do
    snapshot_lock_acquire "$_key" || {
      if [ "$?" = 1 ]; then err ERR_SNAPSHOT_BUSY "repository busy"
      else err ERR_SNAPSHOT_MUTEX "repository mutex unavailable"; fi
      exit 0
    }
  done
  _sf_deadline=$(( $(date +%s) + 22 ))
  # Verify the expected repository before touching even stale locks. Never
  # initialize an absent repository or override a live lock.
  snapshot_forget_run cat --no-lock config
  [ "$(snapshot_config_id "$SNAP_TMP/cat.out")" = "$_repo_id" ] ||
    { err ERR_SNAPSHOT_REPO_CHANGED "repository changed"; exit 0; }
  snapshot_forget_run unlock
  # Restic ignores --tag filters with an explicit ID. Check membership in
  # the actual result, under a normal restic read lock, before forgetting.
  snapshot_forget_run snapshots --json "$snap"
  _member="$("$JQ" -rs --arg s "$snap" '
    select(length==1) | .[0] | arrays |
    length==1 and (.[0] | .id==$s and any(.tags[]?; .=="vdbackup"))' "$SNAP_TMP/snapshots.out" 2>/dev/null)"
  case "$_member" in
    true) ;;
    false) err ERR_SNAPSHOT_NOT_FOUND "snapshot not in VD Backup"; exit 0 ;;
    *) err ERR_DEST_PARSE "invalid snapshot listing"; exit 0 ;;
  esac
  # Exactly one validated full ID, with restic's exclusive lock. No retention
  # filters and no prune: leave pack reclamation to repository maintenance.
  snapshot_forget_run forget -- "$snap"
  # Restic 0.14 can silently succeed on a concurrent removal except for
  # this warning. Do not attribute someone else's deletion to this request.
  if grep -qi 'no matching ID found' "$SNAP_TMP/forget.err" "$SNAP_TMP/forget.out"; then
    err ERR_SNAPSHOT_NOT_FOUND "snapshot no longer present"; exit 0
  fi
  audit_line "\"op\":\"snapshot-forget\",\"dest\":\"$(jstr "$id")\",\"snapshot\":\"$snap\""
  ok "\"deleted\":\"$snap\""
)

bdir() { case "$1" in ''|*[!0-9]*) set -- 0 ;; esac; printf '/data/media/%s/VDBackup' "$1"; }  # /sdcard/VDBackup per Android user (credential-encrypted)
backup_roots() { printf '%s\n' "$(bdir "$1")"; local_dest_roots; }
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
    _physical="$(direct_root "$_rr")" || continue
    case "$1" in "$_physical"/*) printf '%s' "$_physical"; return 0 ;; esac
  done <<EOF
$(local_dest_roots)
EOF
  return 1
}
# Secrets (remote credentials, the age keypair, the rclone config) live on CREDENTIAL-
# ENCRYPTED storage, locked until the user's first unlock (BFU), NOT in /data/adb which is
# device-encrypted and readable before first unlock. Scheduled backups never need them
# earlier: app data (/data/data, /data/app) is itself CE-locked before first unlock, so a
# pre-unlock backup could read nothing anyway. secrets_init MOVES any legacy secrets out of
# the DE tree permanently (historical installs kept them in /data/adb). See docs/SECURITY.md.
SECRETS=/data/misc_ce/0/vdbackup
. "$MODDIR/scripts/secrets.sh"
SECRETS_READY=0
secrets_init 2>/dev/null && SECRETS_READY=1
export RCLONE_CONFIG="$SECRETS/rclone.conf"
# restic runs rclone by name, including in the lite edition.
export PATH="$BIN:$STATE/bin:$PATH"
[ -f "$MODDIR/etc/curl-ca.sh" ] && . "$MODDIR/etc/curl-ca.sh"

. "$MODDIR/scripts/crypto.sh"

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
    _bl_s="$(timeout -s KILL 5 "$AGE" -d -i "$SECRETS/keys/age.key" "$_bl_ref/stub.dev.age" 2>/dev/null)" || _bl_s=""
    if [ -n "$_bl_s" ]; then
      printf '%s' "$_bl_s" | "$JQ" -c '{package:.package.name, label:(.package.label // .package.name),
        icon:(.package.icon // ""), versionName:(.package.versionName // ""), versionCode:(.package.versionCode // 0),
        created_at:.created_at, mode:.mode, has_apk:.has_apk, types:(.types // []), keystore_secrets:(.keystore_secrets // false), keystore_backend:(.keystore_backend // null), encrypted:true, locked:false}' 2>/dev/null
    else
      _bl_pkg="$(basename "$(dirname "$_bl_ref")")"
      "$JQ" -c -n --arg pkg "$_bl_pkg" --slurpfile mm "$_bl_m" \
        '{package:$pkg, label:$pkg, icon:"", versionName:"", versionCode:0,
          created_at:($mm[0].created_at // null), mode:($mm[0].mode // "full"), types:[], keystore_secrets:false, keystore_backend:null, encrypted:true, locked:true}' 2>/dev/null
    fi
  else
    "$JQ" -c '{package:.package.name, label:(.package.label // .package.name),
      icon:(.package.icon // ""), versionName:.package.versionName, versionCode:.package.versionCode,
      created_at:.created_at, mode:.mode, has_apk:((.package.apk.files|length)>0), types:[.items[].type], keystore_secrets:(.summary.keystore_secrets // false), keystore_backend:(.summary.keystore_backend // null), encrypted:false, locked:false}' "$_bl_m" 2>/dev/null
  fi
}

# Reveal: decrypt the full manifest of an encrypted backup with the passphrase, so the info
# panel can show the sealed details (permissions/items/device) on demand WITHOUT restoring. age reads
# the passphrase from a controlling terminal, so it runs under a pty (`script`), like worker.sh.
# Return a file in _dpw to preserve the final newline for the hash check.
dec_mani_pw() {   # <passphrase> <age-file>
  [ -n "$1" ] || { CRYPTO_CODE=ERR_CRYPTO_PASS; return 1; }
  crypto_available || return 1
  _dpw="$(mktemp "$STAGING/reveal.XXXXXX")" || { CRYPTO_CODE=ERR_CRYPTO_WRITE; return 1; }
  secret_line "$1" | age_pty -d "$2" "$_dpw" 20 >/dev/null 2>&1
  _dpw_rc=$?
  [ "$_dpw_rc" = 0 ] && [ -s "$_dpw" ] && return 0
  rm -f "$_dpw"
  case "$_dpw_rc" in
    124|137|143) CRYPTO_CODE=ERR_CRYPTO_TIMEOUT ;;
    126|127) CRYPTO_CODE=ERR_CRYPTO_EXEC ;;
    0) CRYPTO_CODE=ERR_CRYPTO_WRITE ;;
    *) CRYPTO_CODE=ERR_CRYPTO_PASS ;;
  esac
  return 1
}
# Listing metadata for a special/path/adb backup dir (like backup_listing, but generic, these
# have no app label/icon). Plaintext -> the manifest; encrypted -> the device-key stub (fast, no
# passphrase); moved here from another device -> the thin marker + locked:true (fields stay hidden).
read_meta() {
  _rm="$1"
  if [ -f "$_rm/manifest.full.age" ]; then
    _rs="$(timeout -s KILL 5 "$AGE" -d -i "$SECRETS/keys/age.key" "$_rm/stub.dev.age" 2>/dev/null)" || _rs=""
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
. "$MODDIR/scripts/operations.sh"

# --- detach a long operation (survives WebUI close) ---------------------
detach() {               # detach <opid> <worker-verb> <b64args>
  opid="$1"; wverb="$2"; wargs="$3"
  # never spawn on an empty or garbage opid: it would write progress-.json and orphan a
  # worker the UI can never track. opids come from new_opid() (op-<epoch>-<pid>).
  case "$opid" in ''|scheduler.loop|*[!A-Za-z0-9._-]*) return 1 ;; esac
  # Publish the launch marker BEFORE spawning. Only the actual worker knows
  # its final PID, and it may already have exited by the time setsid returns.
  printf '{"opid":"%s","percent":0,"phase":"starting","item":"","done":false}\n' "$opid" > "$LOGS/progress-$opid.json" &&
    printf 'starting %s\n' "$(date +%s)" > "$LOGS/$opid.pid.tmp" &&
    mv -f "$LOGS/$opid.pid.tmp" "$LOGS/$opid.pid" &&
    printf '' > "$STATE/apply.busy" || { op_ended "$opid" ERR_WORKER_DIED >/dev/null; op_forget "$opid"; return 1; }
  secret_out "$wargs" | setsid nohup "$MODDIR/scripts/worker.sh" "$wverb" "$opid" --stdin \
      >"$LOGS/$opid.out" 2>&1 &
  return 0
}

pkg_paths() {
  for _ppu in 0 $(pm list users 2>/dev/null | sed -n 's/.*UserInfo{\([0-9][0-9]*\):.*/\1/p'); do
    _ppo="$(pm path --user "$_ppu" "$1" 2>/dev/null | sed -n 's/^package://p')"
    [ -n "$_ppo" ] && { printf '%s\n' "$_ppo"; return 0; }
  done
  return 1
}

# call the Drive companion synchronously (list/delete/check are quick): drive_hcmd <op> [-e k v...]
# -> prints the companion's result JSON, or a failure JSON on timeout/missing companion. The companion
# runs as its own app uid and writes the result into its own sandbox, which root reads back.
drive_hcmd() {
  _dop="$1"; shift
  _dcp="ru.vd171.vdbackup"
  pm path "$_dcp" >/dev/null 2>&1 || { printf '{"ok":false,"code":"ERR_COMPANION"}\n'; return 1; }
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
  find "$LOGS" -maxdepth 1 -type f \( -name 'progress-*.json' -o -name '*.out' -o -name '*.restic.jsonl' -o -name '*.pid' \) ! -name 'scheduler.loop.pid' \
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
#   weekly           every 7d,  or at "at" at least seven local dates after the last run
#   "HH:MM" as cron  shorthand for daily at that time
# Intervals use elapsed time. Wall-clock jobs use local calendar dates and HH:MM,
# so a recent run before today's slot does not suppress a newly edited time.
# A tick after the slot on an eligible date can catch up without double-running.
is_due() {                                         # <cron> <at> <last_run> <now>; 2 means invalid
  _due_cron="$1"; _due_at="$2"; _due_last="$3"; _due_now="$4"
  case "$_due_cron" in [0-9][0-9]:[0-9][0-9]) _due_at="$_due_cron"; _due_cron=daily ;; esac
  case "$_due_cron" in
    hourly) [ $(( _due_now - _due_last )) -ge 3600 ]; return $? ;;
    weekly) _due_period=604800 ;;
    *)      _due_period=86400 ;;
  esac
  case "$_due_at" in
    ''|null) [ "$((_due_now - _due_last))" -ge "$_due_period" ]; return $? ;;
    [01][0-9]:[0-5][0-9]|2[0-3]:[0-5][0-9]) ;;
    *) return 2 ;;
  esac
  [ "1${_due_time%:*}${_due_time#*:}" -ge "1${_due_at%:*}${_due_at#*:}" ] || return 1
  [ "$_due_last" -le "$_due_now" ] || return 1
  [ "$_due_last" -gt 0 ] || return 0
  _due_history="$(date -d "@$_due_last" '+%Y-%m-%d %H:%M' 2>/dev/null)" || return 2
  _due_last_day="${_due_history% *}"
  if [ "$_due_cron" = weekly ]; then
    # Use UTC only to count calendar dates. Comparing local epochs across daylight
    # saving changes could otherwise defer a run an extra hour or an extra week.
    _due_today_midnight="$(date -u -d "$_due_day 00:00:00" +%s 2>/dev/null)" || return 2
    _due_last_midnight="$(date -u -d "$_due_last_day 00:00:00" +%s 2>/dev/null)" || return 2
    [ "$((_due_today_midnight - _due_last_midnight))" -ge "$_due_period" ]
  else
    [ "$_due_day" != "$_due_last_day" ] && return 0
    _due_last_time="${_due_history#* }"
    [ "1${_due_last_time%:*}${_due_last_time#*:}" -lt "1${_due_at%:*}${_due_at#*:}" ]
  fi
}

# Report the latest expired eligible date in the gap, without replaying old
# backup or restore jobs. The regular due check still owns today's decisions.
audit_expired_slot() (  # called only when a completed daemon check was on an earlier date
  case "$cron" in
    hourly) return 0 ;;
    [0-9][0-9]:[0-9][0-9]) at="$cron" ;;
  esac
  case "$at" in [01][0-9]:[0-5][0-9]|2[0-3]:[0-5][0-9]) ;; *) return 0 ;; esac
  changed="$(stat -c %Y "$job_path" 2>/dev/null)" || return 0
  case "$changed" in ''|*[!0-9]*) return 0 ;; esac
  # Use UTC midnights to walk calendar dates, including across DST. At most
  # seven dates are needed to find the latest selected weekday.
  slot=$((today_midnight - 86400)); seen=0
  while [ "$slot" -ge "$previous_midnight" ] && [ "$seen" -lt 7 ]; do
    local_slot="$(date -u -d "@$slot" '+%Y-%m-%d %w' 2>/dev/null)" || return 0
    IFS=' ' read -r _due_day weekday <<EOF
$local_slot
EOF
    if schedule_day_allowed "$weekday"; then
      close="$(date -d "$_due_day 23:59:59" +%s 2>/dev/null)" || return 0
      _due_time=23:59
      if [ "$changed" -le "$close" ] && is_due "$cron" "$at" "$last" "$close" && cmp -s "$job_path" "$f"; then
        audit_line "\"op\":\"scheduler-skipped\",\"id\":\"$(jstr "$id")\",\"reason\":\"window_expired\",\"slot_date\":\"$_due_day\",\"at\":\"$at\""
      fi
      return 0
    fi
    slot=$((slot - 86400)); seen=$((seen + 1))
  done
)

# Retention: keep the newest <keep> backups under backups/<pkg>, delete the
# rest. Backup dir names are UTC timestamps, so reverse lexical sort is
# newest-first. Only ever removes paths under the backups dir (delete-backup
# guard). Echoes one "pkg/dir" line per pruned backup.
prune_pkg() {                                    # <user> <pkg> <keep>
  _pr_user="$1"; _bk="$(bdir "$1")"; shift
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
    [ -f "$_d/$_sub/manifest.json" ] || continue
    # a pinned backup is exempt from retention: it never counts toward <keep> nor is deleted, so a
    # user can keep a known-good backup forever while newer ones still rotate (a `.pinned` marker
    # file in the backup dir, set via pin-set; it travels with the backup on export/import).
    [ -f "$_d/$_sub/.pinned" ] && continue
    case "$_bases" in *" $_sub "*) continue ;; esac   # a Full still referenced by a differential is pinned-by-dependency
    _n=$(( _n + 1 ))
    [ "$_n" -gt "$_keep" ] || continue
    case "$_d/$_sub" in
      "$_bk/"*) repo_remove "$_d/$_sub" "$_pr_user" && printf '%s/%s\n' "$1" "$_sub" ;;
    esac
  done
}

# Auto-backup observer: when enabled in config, each scheduler tick compares the
# installed user apps (package + versionCode) against the last-seen snapshot and
# backs up any app that is new or whose versionCode changed. The first run only
# seeds the snapshot (never mass-backs-up an existing device). Honors the blocklist.
# Framework-free degradation: without the dex helper only new installs are seen
# (no versionCode), so updates are missed but installs still trigger.
# write the current non-system user apps as {pkg:versionCode} JSON to <outfile> (dex gives the
# real versionCode; the pm fallback gives 0). Shared by the auto-backup scan and its seed.
autobackup_snapshot() {   # <jq> <user> <outfile>
  if [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
    LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" /system/bin \
      ru.vd171.vdbackup.Helper list-apps "$2" 2>/dev/null \
      | "$1" -c '[.apps[]? | select(.system|not) | {(.package): (.versionCode // 0)}] | add // {}' > "$3" 2>/dev/null
  else
    pm list packages -3 --user "$2" 2>/dev/null | sed 's/^package://' \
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
mirror_allowed() {
  [ "$1" != mirror ] || "$JQ" -e 'type == "object" and
    (.encrypt_apk == false or .encrypt_apk == null) and
    (.encrypt_data == false or .encrypt_data == null)' "$CONFIG" >/dev/null 2>&1
}
auto_backup_scan() {                              # <jq> <now>; echoes the detached opid
  _jq="$1"; _now="$2"
  [ -f "$STATE/config.json" ] || return 0
  _on="$("$_jq" -r '.auto_backup // false' "$STATE/config.json" 2>/dev/null)"
  [ "$_on" = true ] || return 0
  _mode="$("$_jq" -r '.auto_backup_mode // .default_mode // "full"' "$STATE/config.json")"
  mirror_allowed "$_mode" || { audit_line '"op":"auto-backup","code":"ERR_MIRROR_ENC"'; return 0; }
  _dest="$("$_jq" -r '.auto_backup_dest // .default_dest // "local"' "$STATE/config.json")"
  _keep="$("$_jq" -r '.auto_backup_keep // 5' "$STATE/config.json")"; case "$_keep" in ''|*[!0-9]*) _keep=5 ;; esac
  _u="$("$_jq" -r '.user // 0' "$STATE/config.json")"; case "$_u" in ''|*[!0-9]*) _u=0 ;; esac
  _seen="$STATE/autobackup_seen.json"
  _cur="$STATE/staging/autobackup_cur.$$.json"; mkdir -p "$STATE/staging"
  autobackup_snapshot "$_jq" "$_u" "$_cur"
  [ -s "$_cur" ] || { rm -f "$_cur"; return 0; }
  if [ ! -f "$_seen" ]; then cp "$_cur" "$_seen"; chmod 600 "$_seen"; rm -f "$_cur"; return 0; fi   # seed only
  # packages whose vc is new or changed vs the snapshot, minus the blocklist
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
# newest backup ref (dir holding manifest.json) for a package, for restore jobs
latest_ref() {                                    # <user> <pkg>
  _ld="$(bdir "$1")/$2"; [ -d "$_ld" ] || return 0
  for _c in $(ls -1 "$_ld" 2>/dev/null | sort -r); do
    [ -f "$_ld/$_c/manifest.json" ] && { printf '%s\n' "$_ld/$_c"; return 0; }
  done
}

# --- scheduler gate probes (used by scheduler-tick; scheduler-launched ops only) ----
sched_is_wifi() {
  _sched_transport="$(net_transport)"
  [ "$_sched_transport" = wifi ]
}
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

verb="$1"; ARGS_B64="$2"
JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
require_credentials() {
  [ "$SECRETS_READY" = 1 ] && return 0
  if ce_ready; then err ERR_CREDENTIAL_WRITE "credential migration pending"
  else err ERR_LOCKED "unlock device first"; fi
  exit 0
}
if [ "$verb" = credential-key ]; then
  require_credentials
  credential_bridge issue || err ERR_CREDENTIAL_KEY "cannot issue a one-use key"
  exit 0
fi
case "$ARGS_B64" in
  # Keep the encoder status. The private pipe and base64 -d both accept
  # wrapped output, so no trailing filter is needed here.
  --stdin) ARGS_B64="$(base64)" || { err ERR_INVALID_ARGS "unreadable input"; exit 0; } ;;
  sealed:*)
    require_credentials
    ARGS_B64="$(secret_out "${ARGS_B64#sealed:}" | credential_bridge "$verb")" &&
      [ -n "$ARGS_B64" ] || { err ERR_CREDENTIAL_BRIDGE "invalid or expired request"; exit 0; } ;;
esac
# A failed decoder may already have emitted a complete JSON prefix. Never
# let jq accept that prefix and commit a partial update or launch a worker.
_decoded_args=""
if [ -n "$ARGS_B64" ]; then
  _decoded_args="$(secret_out "$ARGS_B64" | base64 -d 2>/dev/null)" ||
    { err ERR_INVALID_ARGS "unreadable input"; exit 0; }
fi
args_json() { secret_out "$_decoded_args"; }

case "$verb" in

  ping)
    # The bridge serializes startup calls. Defer the scrypt round trip to first use.
    _cok=false; crypto_available quick && _cok=true
    ok "\"version\":\"$(sed -n 's/^version=//p' "$MODDIR/module.prop")\",\"abi\":\"$abi\",\"crypto_ok\":$_cok,\"crypto_code\":\"$CRYPTO_CODE\"" ;;

  log-prune)
    log_prune; ok '"pruned":true' ;;

  sanitize)
    # Re-assert backup-folder visibility across every Android user. A raw root copy
    # (or a backup made before v1.03.2) can leave 0700 dirs that a file manager cannot
    # open under /sdcard/VDBackup; restore the media owner/context and grant the group
    # access. Metadata-only chmod, so it is cheap even over many backups. Called on
    # install, on boot, and once per WebUI load.
    . "$MODDIR/scripts/rollback.sh"
    _n=0; _legacy_pending=0
    for _bd in /data/media/*/VDBackup; do
      [ -d "$_bd" ] || continue
      _u="${_bd#/data/media/}"; _u="${_u%/VDBackup}"
      case "$_u" in ''|*[!0-9]*) continue ;; esac
      [ "$(realpath "$_bd")" = "$_bd" ] || continue
      if ! rollback_migrate "$_bd" "$_u" 2>/dev/null; then
        audit_line '"op":"sanitize","code":"ERR_ROLLBACK_MIGRATION"'
        _legacy_pending=$((_legacy_pending + 1))
      fi
      _mo="$(stat -c '%u:%g' "/data/media/$_u" 2>/dev/null)"
      # A Mirror is the app's files as they are: their owners and modes belong to the app and a restore puts them
      # back, so below .mirror only the folders leading to each app are touched.
      for _se in "$_bd" "$_bd"/* "$_bd"/.[!.]* "$_bd"/.mirror/* "$_bd"/.mirror/vdbackup/*; do
        [ -e "$_se" ] && [ ! -L "$_se" ] || continue
        # A pending migration must not expose a legacy plaintext rollback.
        case "$_se" in "$_bd"/.adb_rollback|"$_bd"/.keystore_rollback) continue ;; esac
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
    ok "\"sanitized\":$_n,\"rollback_migration_pending\":$_legacy_pending" ;;

  boot-sweep)
    # Reap backup leftovers from an UNCATCHABLE kill (watchdog kill -9 / LMK / OOM),
    # which no in-process EXIT trap can clean. BOOT-ONLY (called from service.sh), so it never
    # races a detached backup in progress, unlike sanitize, which also runs on WebUI load.
    # Workers now publish from private staging. A timestamp and missing manifest
    # in shared storage prove neither ownership nor that a directory is disposable.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    for _m in "$STAGEREG"/*; do
      [ -f "$_m" ] || continue
      _stage_free "/data/local/tmp/.${_m##*/}" || audit_line '"op":"boot-sweep","detail":"unverified APK staging directory"'
    done
    if [ ! -L "$STAGING" ] && [ "$(realpath "$STAGING")" = "$STAGING" ]; then
      rm -rf "$STAGING"/* 2>/dev/null
    fi
    # KeyStore vault: reap orphan decrypted staging (a restore superseded or killed before the boot swap).
    # Keep the one ksvault.pending still references so post-fs-data can apply it.
    locked_operation vault vault_sweep || audit_line '"op":"boot-sweep","detail":"vault sweep deferred"'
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
    # Upgrades may have a snapshot from a killed legacy worker. No new
    # operation modifies verifier policy. Retire legacy state only after both
    # values are verified. Never treat failed/empty reads as absent settings.
    legacy_verifier_value() {
      _actual="$(fw settings get global "$1" 2>/dev/null)" || return 1
      [ "$_actual" != "$2" ] || return 0
      [ "$_actual" = "$3" ] || return 1  # respect a subsequent policy change
      if [ "$2" = null ]; then
        fw settings delete global "$1" >/dev/null 2>&1 || return 1
      else
        fw settings put global "$1" "$2" >/dev/null 2>&1 || return 1
      fi
      _actual="$(fw settings get global "$1" 2>/dev/null)" && [ "$_actual" = "$2" ]
    }
    legacy_verifier_recover() {
      [ ! -L "$1" ] && [ "$(wc -l < "$1")" -eq 2 ] || return 1
      _vq="$(sed -n 1p "$1")" && _vp="$(sed -n 2p "$1")" || return 1
      case "$_vq" in null|0|1) ;; *) return 1 ;; esac
      case "$_vp" in null|-1|0|1) ;; *) return 1 ;; esac
      legacy_verifier_value verifier_verify_adb_installs "$_vq" 0 &&
        legacy_verifier_value package_verifier_user_consent "$_vp" -1 && rm -f "$1"
    }
    legacy_verifier_sweep() {
      # v1.30 shares its recovery record with the other installer. Use the
      # same mutex and leave both records alone while it has a live holder.
      { [ -f "$VFDIR/snap" ] || [ -f "$STATE/verifier.snap" ]; } || return 0
      _lock_take "$VFDIR.lock" 50 || return 1
      _vfr=0
      if ! _vf_held; then
        if [ -f "$VFDIR/snap" ]; then
          legacy_verifier_recover "$VFDIR/snap" || _vfr=1
        elif [ -f "$STATE/verifier.snap" ]; then
          legacy_verifier_recover "$STATE/verifier.snap" || _vfr=1
        fi
      fi
      _lock_free "$VFDIR.lock"
      return "$_vfr"
    }
    legacy_verifier_sweep || audit_line '"op":"boot-sweep","detail":"legacy verifier recovery pending"'
    ok '"reaped":0' ;;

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
    _ut="$(args_json | "$JQ" -r '.timeout // empty' 2>/dev/null)"; case "$_ut" in ''|*[!0-9]*|0) _ut=20 ;; esac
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
    lv="$(secret_out "$j" | "$JQ" -r '.version // empty' 2>/dev/null)"
    lc="$(secret_out "$j" | "$JQ" -r '.versionCode // 0' 2>/dev/null)"; case "$lc" in ''|*[!0-9]*) lc=0 ;; esac
    { [ -n "$lv" ] && [ "$lc" -gt 0 ]; } || { err ERR_UPDATE_CHECK "invalid update manifest"; exit 0; }
    zu="$(secret_out "$j" | "$JQ" -r '.zipUrl // empty' 2>/dev/null)"
    cl="$(secret_out "$j" | "$JQ" -r '.changelog // empty' 2>/dev/null)"
    nt="$(secret_out "$j" | "$JQ" -r '.notes // empty' 2>/dev/null)"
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
    if [ -s "$STATE/config.json" ]; then "$JQ" -c 'del(.password,.batch_password)' "$CONFIG"; else echo '{}'; fi ;;

  config-set)
    # MERGE the incoming config onto the stored one (never a blind overwrite): the WebUI may
    # omit keys it does not manage (new defaults, format_version), and a full overwrite once
    # reduced config.json to a {"blocklist":[]} stub. Always stamp format_version so a future
    # schema migration has an anchor. jq `*` deep-merges; arrays (blocklist/presets/app_tags)
    # are UI-authoritative and replace, which is what we want.
    merge_settings() {
      [ ! -e "$STATE/.config-pending" ] && [ ! -L "$CONFIG" ] || return 1
      _cur="$CONFIG"; [ -s "$_cur" ] || _cur=/dev/null
      _cfgmerged="$(args_json | "$JQ" -ecs --slurpfile cur "$_cur" '
        select(length==1 and ($cur|length)<=1)|.[0]|
        select(type=="object" and (has("password")|not) and (has("batch_password")|not))|
        . as $new | (($cur[0] // {}) * $new) |
        reduce ("app_items","app_tags","app_note") as $k (.; if ($new|has($k)) then .[$k]=$new[$k] else . end) | .format_version = (.format_version // 1) |
        del(.password,.batch_password)' 2>/dev/null)" &&
        secret_save "$CONFIG" "$_cfgmerged"
    }
    locked_operation config merge_settings || { err ERR_CONFIG_WRITE "config merge or write failed"; exit 0; }
    if [ "$("$JQ" -r '.auto_backup // false' "$CONFIG")" = true ]; then
      seed_autobackup "$JQ" "$("$JQ" -r '.user // 0' "$CONFIG")"
    else rm -f "$STATE/autobackup_seen.json"; fi
    ok '"saved":true' ;;

  keygen)
    # device age keypair for unattended (recipient) encryption; private key stays local
    require_credentials
    KG="$(command -v "$BIN/age-keygen" 2>/dev/null || echo age-keygen)"
    mkdir -p "$SECRETS/keys"; chmod 700 "$SECRETS/keys"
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
    u="$(args_json | \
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
      if [ -n "$_out" ]; then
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
    j="$(args_json)"
    pkg="$(secret_out "$j" | "$JQ" -r '.package // empty' 2>/dev/null)"
    u="$(secret_out "$j" | "$JQ" -r '.user // 0' 2>/dev/null)"; case "$u" in ''|*[!0-9]*) u=0 ;; esac
    vc="$(secret_out "$j" | "$JQ" -r '.vc // 0' 2>/dev/null)"; case "$vc" in ''|*[!0-9]*) vc=0 ;; esac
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
    j="$(args_json)"
    u="$(secret_out "$j" | "$JQ" -r '.user // 0' 2>/dev/null)"; case "$u" in ''|*[!0-9]*) u=0 ;; esac
    mkdir -p "$STATE/iconcache" "$STATE/staging" 2>/dev/null
    TAB="$(printf '\t')"
    lst="$STATE/staging/icons.$$.lst"; : > "$lst"
    secret_out "$j" | "$JQ" -r '.items[]? | "\(.package // "")\t\(.vc // 0)"' 2>/dev/null | while IFS="$TAB" read -r pkg vc; do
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
    secret_out "$j" | "$JQ" -r '.items[]? | "\(.package // "")\t\(.vc // 0)"' 2>/dev/null | while IFS="$TAB" read -r pkg vc; do
      valid_pkg "$pkg" || continue
      case "$vc" in ''|*[!0-9]*) vc=0 ;; esac
      png="$STATE/iconcache/$pkg-$vc.png"; [ -s "$png" ] || continue
      [ "$first" = 1 ] || printf ','; first=0
      printf '"%s":"%s"' "$(jstr "$pkg")" "$(base64 < "$png" | tr -d '\n')"
    done
    printf '}}\n' ;;

  backup|backup-batch|restore|restore-batch|import|special-backup|special-restore|special-import|cloud-fetch|path-backup|path-restore|adb-backup|adb-restore|keystore-backup|keystore-restore|keystore-safeguard-restore|config-export|config-import|telegram-pull|rclone-pull|gdrive-pull|install-source|integrity-sweep)
    opid="$(new_opid)"
    detach "$opid" "$verb" "$ARGS_B64" || { err ERR_WORKER_DIED "could not start worker"; exit 0; }
    ok "\"opid\":\"$opid\"" ;;

  sweep-result)
    # the last integrity sweep's tally (checked/ok/failed), written by the detached worker
    _sr="$STATE/sweep_result.json"
    if [ -f "$_sr" ]; then ok "\"result\":$(cat "$_sr")"; else ok '"result":null'; fi ;;

  import-result)
    # the last cross-device special-import tally (per-category imported/locked/unsupported)
    _ir="$STATE/import_result.json"
    if [ -f "$_ir" ]; then ok "\"result\":$(cat "$_ir")"; else ok '"result":null'; fi ;;

  keystore-info)
    # the active KeyStore/KeyMint backend, so the UI can show what KeyStore-backed secrets depend on
    # and guide the user to preserve it (switching it logs out every app with such secrets).
    ok "\"backend\":\"$(jstr "$(keystore_backend)")\""  ;;

  telegram-list)
    # list backups stored in the Telegram channel (the authoritative offsite index). Pass the
    # engine's list-remote JSON through; the WebUI parses the self-describing <pkg>__<ts>_<vc>.vdb.tar names.
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" list-remote 2>/dev/null)"
    [ -n "$_o" ] && printf '%s\n' "$_o" || err ERR_TG_LIST "could not list the Telegram channel" ;;

  rclone-list)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    id="$(args_json | "$JQ" -r '.dest // empty' 2>/dev/null)"
    f="$STATE/dests/$id.json"
    { [ -n "$id" ] && [ -f "$f" ] && [ "$("$JQ" -r '.type // empty' "$f")" = rclone ]; } || { err ERR_DEST_NONE "no such rclone destination"; exit 0; }
    rclone_probe "$f" "$id" "$(arg_timeout)" ;;

  snapshot-list)
    # list restic snapshots this tool created on a restic destination: one entry per snapshot, the
    # package read from its per-package tag. The WebUI merges these (tagged by dest id), like rclone-list.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    id="$(args_json | "$JQ" -r '.dest // empty' 2>/dev/null)"
    f="$STATE/dests/$id.json"
    dest_id_ok "$id" && [ -f "$f" ] && "$JQ" -e '.type=="restic" or .type=="rclone"' "$f" >/dev/null ||
      { err ERR_DEST_NONE "no such restic destination"; exit 0; }
    restic_repo "$f" "$id" || { err ERR_CREDENTIAL_WRITE "invalid repository credentials"; exit 0; }
    _rb="$BIN/restic"; [ -x "$_rb" ] || _rb="$STATE/bin/restic"   # lite: fetched copy
    mkdir -p "$STATE/cache"; _lt="$(arg_timeout)"
    # a read needs no lock: a repository locked by another client, or read-only, still lists
    _de="$STATE/staging/dest.$$"; mkdir -p "$STATE/staging"; _sl_started="$(date +%s)"
    # RREPO is resolved once, but rclone resolves the remote afresh at each
    # invocation. Discard the delete binding if its config changes mid-list.
    case "$RREPO" in rclone:*) _sl_remote="$(file_hash "$RCLONE_CONFIG" 2>/dev/null)" ;; esac
    net_ns "$_lt" env XDG_CACHE_HOME="$STATE/cache" "$_rb" -r "$RREPO" snapshots --no-lock --tag vdbackup --json >"$_de.json" 2>"$_de"; _ec=$?
    if [ "$_ec" != 0 ]; then dest_fail "$_ec" "$_de" "$id"
    else
      # Bind deletions to the listed repository. Keep restore available
      # even if the optional identity lookup fails or has no time left.
      . "$MODDIR/scripts/snapshot.sh"
      _repo_id=""
      _sl_left=$((_lt - ($(date +%s) - _sl_started)))
      [ "$_sl_left" -le 5 ] || _sl_left=5
      if [ "$_sl_left" -gt 0 ] && "$JQ" -e 'type=="array" and length>0' "$_de.json" >/dev/null 2>&1 &&
          net_ns "$_sl_left" env XDG_CACHE_HOME="$STATE/cache" "$_rb" -r "$RREPO" cat --no-lock config >"$_de" 2>/dev/null; then
        _repo_id="$(snapshot_config_id "$_de")" || _repo_id=""
        case "$RREPO" in rclone:*)
          [ -n "$_sl_remote" ] && [ "$_sl_remote" = "$(file_hash "$RCLONE_CONFIG" 2>/dev/null)" ] || _repo_id="" ;;
        esac
      fi
      # Current and previous snapmeta paths identify the user even for APK-only backups.
      # Older snapshots only have that information in their app data paths. Keep paths
      # private and leave missing or conflicting users unknown. Restore checks the metadata.
      _sl="$("$JQ" -ces --arg d "$id" --arg repo "$_repo_id" '
        def source_user($pkg):
          [.paths[]? | strings |
            (capture("/snapmeta/(?:[a-f0-9]{64}/)?(?<id>[0-9]+)/(?<pkg>[^/]+)\\.json$"),
             capture("/data/user(?:_de)?/(?<id>[0-9]+)/(?<pkg>[^/]+)$"),
             capture("/data/media/(?<id>[0-9]+)/Android/(?:data|obb|media)/(?<pkg>[^/]+)$")) |
            select(.pkg==$pkg) | .id] | unique |
          if length==1 and (.[0] | test("^(0|[1-9][0-9]{0,4})$") and tonumber<=21474)
          then .[0] | tonumber else null end;
        select(length==1 and (.[0]|type=="array")) | .[0] |
        {ok:true,dest:$d,backups:[.[] |
          [.tags[]? | strings | select(startswith("vdsize:"))] as $size |
          # Earlier test builds wrote size- tags based on allocated blocks.
          # Android package tags contain no hyphen or colon.
          ([.tags[]? | strings | select(test("^[a-zA-Z0-9_]+(\\.[a-zA-Z0-9_]+)+\\z"))][0] // "?") as $pkg |
          {dest:$d,snapshot:.short_id,snapshot_id:.id,repo_id:(if $repo=="" then null else $repo end),
           package:$pkg,user:source_user($pkg),time:.time,
           tsvc:((.time//"")|sub("T";" ")|sub("\\..*";"")),host:(.hostname//""),
           size:(if ($size|length)==1 and ($size[0] | test("^vdsize:(0|[1-9][0-9]{0,15})\\z"))
             then ($size[0] | ltrimstr("vdsize:") | tonumber | if .<=9007199254740991 then . else null end)
             else null end)}]}' "$_de.json" 2>/dev/null)" &&
        printf '%s\n' "$_sl" || err ERR_DEST_PARSE "unreadable snapshot list"
    fi; rm -f "$_de" "$_de.json" ;;

  snapshot-forget)
    # Reject partial IDs, "latest", options, arrays and concatenated JSON.
    _req="$(args_json | "$JQ" -ces '
      def full_id: strings | test("\\A[0-9a-f]{64}\\z");
      select(length==1) | .[0] |
      select((.dest | strings | test("[[:cntrl:]]") | not) and
        (.snapshot | full_id) and (.repo_id | full_id))' 2>/dev/null)" ||
      { err ERR_BAD_REF "invalid snapshot reference"; exit 0; }
    id="$(jget "$_req" .dest)"
    dest_id_ok "$id" || { err ERR_DEST_NONE "invalid destination"; exit 0; }
    snap="$(jget "$_req" .snapshot)"
    _repo_id="$(jget "$_req" .repo_id)"
    locked_operation config snapshot_forget 2>/dev/null || err ERR_SNAPSHOT_CONFIG_LOCK "cannot lock destination configuration" ;;

  snapshot-size)
    # Older snapshots have no size tag. Resolve one snapshot only when its
    # history is expanded in the UI, keeping the initial list request bounded.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    id="$(args_json | "$JQ" -r '.dest // empty' 2>/dev/null)"
    snap="$(args_json | "$JQ" -er '.snapshot | strings | select(test("^[a-f0-9]{8,64}\\z"))' 2>/dev/null)" ||
      { err ERR_BAD_REF "invalid snapshot ID"; exit 0; }
    f="$STATE/dests/$id.json"
    dest_id_ok "$id" && [ -f "$f" ] && "$JQ" -e '.type=="restic" or .type=="rclone"' "$f" >/dev/null ||
      { err ERR_DEST_NONE "no such restic destination"; exit 0; }
    restic_repo "$f" "$id" || { err ERR_CREDENTIAL_WRITE "invalid repository credentials"; exit 0; }
    _rb="$BIN/restic"; [ -x "$_rb" ] || _rb="$STATE/bin/restic"
    mkdir -p "$STATE/cache"; _lt="$(arg_timeout)"
    _de="$STATE/staging/dest.$$"; mkdir -p "$STATE/staging"
    net_ns "$_lt" env XDG_CACHE_HOME="$STATE/cache" "$_rb" -r "$RREPO" stats --no-lock --mode restore-size --json "$snap" >"$_de.json" 2>"$_de"; _ec=$?
    if [ "$_ec" != 0 ]; then dest_fail "$_ec" "$_de" "$id"
    else
      # Restic 0.14 may exit successfully with zero matching snapshots.
      _sz="$("$JQ" -es 'select(length==1) | .[0] | select(.snapshots_count==1) | .total_size |
        select(type=="number" and .>=0 and .<=9007199254740991 and floor==.)' "$_de.json" 2>/dev/null)" &&
        ok "\"size\":$_sz" || err ERR_DEST_PARSE "unreadable snapshot size"
    fi; rm -f "$_de" "$_de.json" ;;

  gdrive-list)
    # list Full backups stored on a Google Drive destination (via the companion, which walks the
    # vdbackup/<pkg>/<ts_vc>/ Drive folders). Same entry shape as rclone-list plus a Drive `folder` id
    # that gdrive-pull/-delete use. The WebUI merges these with the rclone ones.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    id="$(args_json | "$JQ" -r '.dest // empty' 2>/dev/null)"
    f="$STATE/dests/$id.json"
    { [ -n "$id" ] && [ -f "$f" ] && [ "$("$JQ" -r '.type // empty' "$f")" = gdrive ]; } || { err ERR_DEST_NONE "no such gdrive destination"; exit 0; }
    dp="$("$JQ" -r '.path // empty' "$f")"; pfx="$(repo_prefix "$dp")"
    _o="$(drive_hcmd backups -e name "$pfx")"
    printf '%s' "$_o" | "$JQ" --arg d "$id" '
      if .ok==true then {ok:true,dest:$d,backups:[(.data.backups[]? | {dest:$d,rref:(.package+"/"+.tsvc),package:.package,tsvc:.tsvc,folder:.folder})]}
      else {ok:false,code:(.code//"ERR_DRIVE"),message:"could not list the Drive backups"} end' 2>/dev/null \
      || err ERR_DRIVE "could not list the Drive backups" ;;

  # ---- Telegram login flow (the session lands in CE $SECRETS/telegram) ----
  # Each passes the engine's JSON straight through so the WebUI can read user/channel/code.
  telegram-check)
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" check-auth 2>/dev/null)"
    [ -n "$_o" ] && secret_line "$_o" || err ERR_TG_BIN "telegram binary missing" ;;

  telegram-send-code)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    _ph="$(args_json | "$JQ" -r '.phone // empty' 2>/dev/null)"
    [ -n "$_ph" ] || { err ERR_INVALID_PHONE "no phone"; exit 0; }
    _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" send-code --phone "$_ph" 2>/dev/null)"
    [ -n "$_o" ] && secret_line "$_o" || err ERR_SEND_CODE "send-code failed" ;;

  telegram-sign-in)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    _a="$(args_json)"
    _ph="$(secret_out "$_a" | "$JQ" -r '.phone // empty' 2>/dev/null)"
    _cd="$(secret_out "$_a" | "$JQ" -r '.code // empty' 2>/dev/null)"
    _pw="$(secret_out "$_a" | "$JQ" -r '.password // empty' 2>/dev/null)"
    { [ -n "$_ph" ] && [ -n "$_cd" ]; } || { err ERR_INVALID_ARGS "phone and code required"; exit 0; }
    # The external mtproto-store sign-in contract only accepts flags. This
    # one invocation still needs argv until that client supports private input.
    if [ -n "$_pw" ]; then
      _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" sign-in --phone "$_ph" --code "$_cd" --password "$_pw" 2>/dev/null)"
    else
      _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" sign-in --phone "$_ph" --code "$_cd" 2>/dev/null)"
    fi
    [ -n "$_o" ] && secret_line "$_o" || err ERR_SIGN_IN "sign-in failed" ;;

  telegram-logout)
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" logout 2>/dev/null
    ok "\"loggedout\":true" ;;

  telegram-delete)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _tgb="$(command -v "$BIN/mtproto-store" 2>/dev/null || command -v "$STATE/bin/mtproto-store" 2>/dev/null || echo mtproto-store)"
    _mid="$(args_json | "$JQ" -r '.message_id // empty' 2>/dev/null)"
    case "$_mid" in ''|*[!0-9]*) err ERR_INVALID_REF "invalid message_id"; exit 0 ;; esac
    _name="$(args_json | "$JQ" -r '.name // empty')"
    repo_telegram_name "$_name" && MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" list-remote 2>/dev/null |
      "$JQ" -e --arg id "$_mid" --arg name "$_name" '.ok==true and
        ([.backups[] | select((.message_id|tostring)==$id and .name==$name)]|length)==1' >/dev/null \
      || { err ERR_INVALID_REF "version not listed"; exit 0; }
    _o="$(MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$SECRETS/telegram" "$_tgb" delete --ref "$_mid" 2>/dev/null)"
    [ -n "$_o" ] && printf '%s\n' "$_o" || err ERR_TG_DELETE "delete failed" ;;

  rclone-delete)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(args_json)"
    id="$(secret_out "$_a" | "$JQ" -r '.dest // empty' 2>/dev/null)"
    rref="$(secret_out "$_a" | "$JQ" -r '.rref // empty' 2>/dev/null)"
    case "$id" in ''|.*|*/*|*[[:cntrl:]]*) err ERR_DEST_ID "invalid destination"; exit 0 ;; esac
    f="$STATE/dests/$id.json"
    { [ -n "$id" ] && [ -f "$f" ] && [ "$("$JQ" -r '.type // empty' "$f")" = rclone ]; } || { err ERR_DEST_NONE "no such rclone destination"; exit 0; }
    repo_app_ref "$rref" || { err ERR_INVALID_REF "invalid version"; exit 0; }
    locked_operation "rclone.${rref%/*}" rclone_delete_version 2>/dev/null || err ERR_DELETE "remote backup in use" ;;

  gdrive-delete)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(args_json)"
    id="$(secret_out "$_a" | "$JQ" -r '.dest // empty' 2>/dev/null)"
    fld="$(secret_out "$_a" | "$JQ" -r '.folder // empty' 2>/dev/null)"
    case "$id" in ''|.*|*/*|*[[:cntrl:]]*) err ERR_DEST_ID "invalid destination"; exit 0 ;; esac
    f="$STATE/dests/$id.json"
    { [ -n "$id" ] && [ -f "$f" ] && [ "$("$JQ" -r '.type // empty' "$f")" = gdrive ]; } || { err ERR_DEST_NONE "no such gdrive destination"; exit 0; }
    case "$fld" in ''|*[!A-Za-z0-9_-]*) err ERR_INVALID_REF "invalid folder id"; exit 0 ;; esac
    rref="$(jget "$_a" '.rref // empty')"
    repo_app_ref "$rref" || { err ERR_INVALID_REF "invalid version"; exit 0; }
    dp="$("$JQ" -r '.path // empty' "$f")"
    drive_hcmd backups -e name "$(repo_prefix "$dp")" |
      "$JQ" -e --arg r "$rref" --arg f "$fld" '.ok==true and
        ([.data.backups[] | select(.folder==$f and (.package+"/"+.tsvc)==$r)]|length)==1' >/dev/null &&
      drive_hcmd list-folder -e id "$fld" | "$JQ" -e '.ok==true and any(.data.files[]; .name=="manifest.json")' >/dev/null \
      || { err ERR_INVALID_REF "version not listed"; exit 0; }
    _o="$(drive_hcmd delete -e id "$fld")"
    if printf '%s' "$_o" | "$JQ" -e '.ok==true' >/dev/null 2>&1; then
      printf '{"ts":"%s","op":"gdrive-delete","dest":"%s","folder":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" "$(jstr "$fld")" >> "$LOGS/audit.jsonl"
      ok "\"deleted\":\"$(jstr "$fld")\""
    else err ERR_DELETE "could not delete the Drive backup"; fi ;;

  config-exports)
    # list the encrypted config bundles available to import (newest first). Optional .dest: a
    # configured local-dir destination (SD) lists its own .export; otherwise internal.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _did="$(args_json | "$JQ" -r '.dest // empty')"
    _xd="$(local_store "$_did" "$(bdir 0)")" || { err ERR_BAD_REF "invalid export folder"; exit 0; }
    _xd="$_xd/.export"
    printf '{"ok":true,"exports":['
    first=1
    for f in "$_xd"/vdbackup-config-*.tar.zst.age; do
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
    require_credentials
    wipe_logins() {
      rm -f "$SECRETS/creds"/* "$SECRETS/keys"/* "$SECRETS/rclone.conf" &&
        rm -rf "$SECRETS/telegram"
    }
    locked_operation config wipe_logins 2>/dev/null &&
      ok '"wiped":true' || err ERR_CREDENTIAL_WRITE "cannot clear credentials" ;;

  reset-data)
    # Scoped self-reset to start fresh. DESTRUCTIVE, the WebUI gates it behind an explicit
    # confirm. Only ever touches this module's own state ($STATE), its credentials ($SECRETS) and
    # the backup roots (each guarded to a */VDBackup or */vdbackup path), never anything else and
    # never a cloud remote. ARGS: {config:bool, backups:bool}; either/both.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _j="$(args_json)"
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
    u="$(args_json | \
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

  special-preview)
    # A portable backup may have no usable device stub. Show the actual
    # categories before asking the user to choose what to replace.
    _a="$(args_json)"
    REF="$(jget "$_a" '.ref')"; U="$(jget "$_a" '.user')"
    typed_ref .special && regular_input "$REF/manifest.full.age" ||
      { err ERR_BAD_REF; exit; }
    dec_mani_pw "$(jget "$_a" '.password // empty')" "$REF/manifest.full.age" ||
      { err "$CRYPTO_CODE"; exit; }
    "$JQ" -ces 'select(length==1) | .[0] |
      select(.kind=="special" and (.categories|type=="array" and length>0 and all(.[];type=="string"))) |
      {ok:true,categories}' "$_dpw" || err ERR_NO_CATEGORY
    rm -f "$_dpw" ;;

  special-list)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(args_json)"
    u="$(printf '%s' "$_a" | "$JQ" -r '.user // 0' 2>/dev/null)"
    case "$u" in ''|*[!0-9]*) u=0 ;; esac
    # Optional .dest: a configured local-dir destination (SD) lists its own .special; otherwise internal.
    _did="$(jget "$_a" '.dest // empty')"
    _bk="$(local_store "$_did" "$(bdir "$u")")" || { err ERR_BAD_REF "invalid special folder"; exit 0; }
    _bk="$_bk/.special"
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
    p="$(args_json | "$JQ" -r '.path // "/data/adb"' 2>/dev/null)"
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
    p="$(args_json | "$JQ" -r '.path // empty' 2>/dev/null)"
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
    _d="$(args_json)"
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
    for _p in data/misc/keystore data/adb/teesim data/adb/tricky_store; do exec_ns test -e "/$_p" && printf '%s\n' "$_p" >> "$_sgl"; done
    [ -s "$_sgl" ] || { rm -f "$_sgl"; ok '"skipped":"empty"'; exit 0; }
    _ts="$(date -u +%Y%m%dT%H%M%SZ)"
    # a failed tar still leaves a tiny valid zstd frame: its exit code decides, not the size
    { exec_ns "$_TAR" $_TC -C / -c -T "$_sgl" 2>/dev/null || { [ $? -gt 1 ] && : > "$_sgl.bad"; }; } | "$_ZSTD" -q -T0 -c > "$_sgd/$_ts.tar.zst" 2>/dev/null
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

  keystore-vault-apply)
    locked_operation vault vault_apply || audit_line '"op":"keystore-vault-apply","detail":"activation pending, inspect recovery state"'
    exit 0 ;;

  adb-index)
    # the stored verbose file listing of one /data/adb backup, for the restore tree picker
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    ref="$(args_json | "$JQ" -r '.ref // empty' 2>/dev/null)"
    case "$ref" in /data/media/*/VDBackup/.adb/*) : ;; *) err ERR_BAD_REF "bad ref"; exit 0 ;; esac
    case "$ref" in *..*) err ERR_BAD_REF "traversal"; exit 0 ;; esac
    _bipw="$(args_json | "$JQ" -r '.password // empty' 2>/dev/null)"
    # An encrypted /data/adb backup seals its file index too; the tree picker needs the passphrase.
    if [ -f "$ref/index.txt.gz.age" ]; then
      [ -n "$_bipw" ] || { err ERR_CRYPTO_PASS "passphrase required"; exit 0; }
      dec_mani_pw "$_bipw" "$ref/index.txt.gz.age" || { err "$CRYPTO_CODE" "decryption failed"; exit 0; }; _ix="$_dpw"
      gzip -dc "$_ix" 2>/dev/null | "$JQ" -R -s -c '{ok:true,lines:(split("\n")|map(select(length>0)))}'; rm -f "$_ix"
    elif [ -f "$ref/index.txt.gz" ]; then
      gzip -dc "$ref/index.txt.gz" 2>/dev/null | "$JQ" -R -s -c '{ok:true,lines:(split("\n")|map(select(length>0)))}'
    else err ERR_NO_BACKUP "no index"; exit 0; fi ;;

  progress|cancel)
    opid="$(args_json)"
    case "$opid" in ''|scheduler.loop|*[!A-Za-z0-9._-]*) err ERR_BAD_OPID "invalid opid"; exit 0 ;; esac
    f="$LOGS/progress-$opid.json"
    if op_live "$opid"; then
      if [ "$verb" = progress ]; then
        if [ -s "$f" ]; then cat "$f"
        else ok "\"opid\":\"$opid\",\"phase\":\"starting\",\"percent\":0,\"done\":false"; fi
        exit 0
      fi
      if ! op_terminal "$f" && op_signal "$opid"; then
        ok "\"cancelling\":true,\"opid\":\"$opid\""; exit 0
      fi
      if op_live "$opid" && ! op_terminal "$f"; then
        err ERR_CANCEL_FAILED "could not signal worker"; exit 0
      fi
    fi
    # SIGKILL/LMK bypass EXIT. Re-read after the liveness check to preserve
    # any final result written while the helper was checking the process.
    # Stream big batch results instead of passing them as one printf argument.
    if [ "$verb" = cancel ]; then
      status=worker_gone; op_terminal "$f" && status=already_done
      printf '{"ok":true,"%s":true,"opid":"%s","progress":' "$status" "$opid"
    fi
    op_ended "$opid" ERR_WORKER_DIED
    if [ "$verb" = cancel ]; then printf '}\n'; fi
    op_live "$opid" || op_forget "$opid" ;;

  list-ops)
    printf '{"ok":true,"ops":['
    first=1
    for p in "$LOGS"/*.pid; do
      [ -f "$p" ] || continue
      id="${p##*/}"; id="${id%.pid}"
      case "$id" in ''|scheduler.loop|*[!A-Za-z0-9._-]*) continue ;; esac
      f="$LOGS/progress-$id.json"
      if ! op_live "$id"; then
        op_ended "$id" ERR_WORKER_DIED >/dev/null
        op_forget "$id"
        continue
      fi
      op_terminal "$f" && continue
      [ "$first" = 1 ] || printf ','; first=0
      printf '{"opid":"%s","progress":' "$id"
      if [ -s "$f" ]; then cat "$f"; else printf '{}'; fi
      printf '}'
    done
    printf ']}\n' ;;

  import-scan)
    # list importable backups from another app (read-only). from=neo|databackup
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    a="$(args_json)"
    from="$(printf '%s' "$a" | "$JQ" -r '.from // "neo"')"
    path="$(printf '%s' "$a" | "$JQ" -r '.path // empty')"
    _u="$(jget "$a" '.user // 0')"
    repo_user "$_u" || { err ERR_BAD_REF "invalid user"; exit 0; }
    case "$from" in
      neo)
        [ -n "$path" ] || path="/storage/emulated/$_u/NeoBackup"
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
        [ -n "$path" ] || path="/storage/emulated/$_u/DataBackup"
        printf '{"ok":true,"from":"databackup","backups":['
        first=1
        for cfg in "$path"/apps/*/user_"$_u"/package_restore_config.json; do
          [ -f "$cfg" ] || continue
          dir="${cfg%/package_restore_config.json}"; pkg="$(basename "$(dirname "$dir")")"
          [ "$first" = 1 ] || printf ','; first=0
          "$JQ" -c --arg dir "$dir" --arg pkg "$pkg" \
            '{source:"databackup", ref:$dir, package:($pkg),
              versionName:(.versionName // .packageInfo.versionName // null),
              versionCode:(.versionCode // .packageInfo.versionCode // null),
              encrypted:false, compression:"zstd"}' "$cfg" 2>/dev/null \
            || printf '{"source":"databackup","ref":"%s","package":"%s","encrypted":false}' "$dir" "$pkg"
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
    _u="$(args_json | "$JQ" -r '.user // 0' 2>/dev/null)"
    case "$_u" in ''|*[!0-9]*) _u=0 ;; esac
    {
      while IFS= read -r _bk; do
        [ -n "$_bk" ] || continue
        _dr="$(direct_root "$_bk")"; [ -d "$_dr" ] || continue
        find "$_dr" -mindepth 2 -maxdepth 2 -type d ! -path "$_dr/.*/*" ! -name '.*' 2>/dev/null
        find "$_dr/.mirror/vdbackup" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sed 's#$#/_0#'
      done <<EOF
$(backup_roots "$_u")
EOF
    } | "$JQ" -R -s -c '{ok:true,index:(split("\n")|map(select(length>1)|split("/")
        |{p:.[-2],v:((.[-1]|split("_")|last|tonumber?)//0)}|select(.p|startswith(".")|not))
        |reduce .[] as $x ({}; .[$x.p]=([.[$x.p]//0,$x.v]|max)))}' ;;

  list-backups)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(args_json)"
    pkg="$(secret_out "$_a" | "$JQ" -r '.package // empty' 2>/dev/null)"
    case "$pkg" in '') : ;; *) valid_pkg "$pkg" || { err ERR_BAD_PKG "invalid package"; exit 0; } ;; esac   # the UI may fetch a single app's backups
    _u="$(secret_out "$_a" | "$JQ" -r '.user // 0' 2>/dev/null)"
    printf '{"ok":true,"backups":['
    first=1
    while IFS= read -r _bk; do
    [ -n "$_bk" ] || continue
    _dr="$(direct_root "$_bk")"   # read manifests from the raw mount (fast); ref stays the original root
    for m in "$_dr"/${pkg:-*}/*/manifest.json; do
      [ -f "$m" ] || continue
      _rdir="$(dirname "$m")"; ref="$_bk/${_rdir#"$_dr"/}"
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
          items:((if .has_apk or $hasapk then ["apk"] else [] end) + .types)}' 2>/dev/null)"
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
    _mroot="$(bdir "$_u")/.mirror/vdbackup"
    for _md in "$_mroot"/${pkg:-*}/.; do
      _mp="${_md%/.}"; [ -d "$_mp" ] || continue
      _mpkg="${_mp##*/}"; case "$_mpkg" in ''|'*') continue ;; esac
      _mit=""; for _c in data data_de external obb media apk; do [ -d "$_mp/$_c" ] && _mit="$_mit\"$_c\","; done
      [ -n "$_mit" ] || continue   # a dir with no restorable component is not a backup
      _mts="$(stat -c %Y "$_mp" 2>/dev/null || echo 0)"; case "$_mts" in ''|*[!0-9]*) _mts=0 ;; esac
      _mnt="$("$JQ" -c '{note:(.note//""),tags:((.tags//[])|map(select(type=="string")))}' "$_mp/note.json" 2>/dev/null)"; case "$_mnt" in '') _mnt='{"note":"","tags":[]}' ;; esac
      _mlb="$("$JQ" -r '.package.label // empty' "$_mp/meta.json" 2>/dev/null)"; [ -n "$_mlb" ] || _mlb="$_mpkg"
      [ "$first" = 1 ] || printf ','; first=0
      printf '{"ref":"%s","package":"%s","label":"%s","mode":"mirror","dest":"local","versionName":"","versionCode":0,"created_at":%s000,"note":%s,"tags":%s,"items":[%s]}' \
        "$(jstr "$_mp")" "$(jstr "$_mpkg")" "$(jstr "$_mlb")" "$_mts" \
        "$(printf '%s' "$_mnt" | "$JQ" -c '.note')" "$(printf '%s' "$_mnt" | "$JQ" -c '.tags')" "${_mit%,}"
    done
    printf ']}\n' ;;

  note-set)
    # set or clear a backup's user name + tags (sidecar note.json in the backup dir, so it
    # travels with the backup on export/import). ref must be inside a VDBackup store; no traversal.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(args_json)"
    ref="$(secret_out "$_a" | "$JQ" -r '.ref // empty' 2>/dev/null)"
    repo_resolve "$ref" "$(jget "$_a" '.user // 0')" && [ ! -L "$REPO_LEAF/note.json" ] ||
      { err ERR_BAD_REF "bad ref"; exit 0; }
    ref="$REPO_LEAF"
    _nt="$(secret_out "$_a" | "$JQ" -c '{note:((.note//"")|tostring|.[0:200]),tags:((.tags//[])|map(select(type=="string")|.[0:40])|map(select(length>0))|unique|.[0:32])}' 2>/dev/null)"
    case "$_nt" in '') _nt='{"note":"","tags":[]}' ;; esac
    if [ "$(printf '%s' "$_nt" | "$JQ" -r '(.note=="" and (.tags|length)==0)' 2>/dev/null)" = true ]; then
      rm -f "$ref/note.json"
    else
      printf '%s\n' "$_nt" > "$ref/note.json"
    fi || { err ERR_WRITE "note"; exit 0; }
    printf '{"ok":true}\n' ;;

  pin-set)
    # pin/unpin a backup so retention (prune_pkg) never deletes it. A `.pinned` marker file in the
    # backup dir: its presence = pinned. It lives in the backup dir, so it travels on export/import.
    # Same ref guards as note-set (must be under a VDBackup store, no traversal).
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(args_json)"
    ref="$(secret_out "$_a" | "$JQ" -r '.ref // empty' 2>/dev/null)"
    repo_resolve "$ref" "$(jget "$_a" '.user // 0')" && [ ! -L "$REPO_LEAF/.pinned" ] ||
      { err ERR_BAD_REF "bad ref"; exit 0; }
    ref="$REPO_LEAF"
    _pin="$(secret_out "$_a" | "$JQ" -r '.pinned // false' 2>/dev/null)"
    if [ "$_pin" = true ]; then touch "$ref/.pinned"; else _pin=false; rm -f "$ref/.pinned"; fi ||
      { err ERR_WRITE "pin"; exit 0; }
    printf '{"ok":true,"pinned":%s}\n' "$_pin" ;;

  pass-set-global|pass-set-app)
    require_credentials
    _a="$_decoded_args"
    _file="$SECRETS/creds/pass.global"
    if [ "$verb" = pass-set-app ]; then
      _pk="$(jget "$_a" '.package // empty')"
      valid_pkg "$_pk" || { err ERR_NO_PACKAGE "bad package"; exit 0; }
      _file="$SECRETS/creds/pass.app.$_pk"
    fi
    # Only an explicit empty string may clear a value. A malformed request
    # or a failed decode must leave the previous credential intact.
    _pw="$(secret_out "$_a" | "$JQ" -ers 'select(length==1)|.[0].password|strings|select(test("[\\x00\\r\\n]")|not)' 2>/dev/null)" ||
      { err ERR_INVALID_ARGS "invalid passphrase"; exit 0; }
    if [ -z "$_pw" ]; then
      locked_operation config rm -f "$_file" && [ ! -e "$_file" ] && ok '"set":false' || err ERR_CREDENTIAL_WRITE "cannot remove passphrase"
    else
      locked_operation config secret_save "$_file" "$_pw" && ok '"set":true' || err ERR_CREDENTIAL_WRITE "cannot save passphrase"
    fi ;;
  pass-status)
    require_credentials
    _pk="$(args_json | "$JQ" -r '.package // ""' 2>/dev/null)"
    _ap=false; case "$_pk" in ''|*/*|*' '*|*..*) : ;; *) [ -f "$SECRETS/creds/pass.app.$_pk" ] && _ap=true ;; esac
    ok "\"global\":$([ -f "$SECRETS/creds/pass.global" ] && echo true || echo false),\"app\":$_ap" ;;

  path-preview)
    _a="$(args_json)"
    REF="$(jget "$_a" '.ref')"; U="$(jget "$_a" '.user')"
    typed_ref .paths && path_manifest && [ "$PATH_HASH" = "$(jget "$_a" '.manifest_hash')" ] &&
      [ "$PATH_MANIFEST" = "$REF/manifest.full.age" ] || { err ERR_BAD_REF; exit; }
    dec_mani_pw "$(jget "$_a" '.password // empty')" "$PATH_MANIFEST" || { err "$CRYPTO_CODE"; exit; }
    "$JQ" -ce 'select(.kind=="path" and (.source|type=="string")) | {ok:true,source}' "$_dpw" || err ERR_BAD_PATH
    rm -f "$_dpw" ;;

  path-list)
    # standalone folder/file backups (kind:"path") live under .paths/ in the backups
    # dir and are not app backups, so list-backups skips them. Same manifest shape.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(args_json)"
    _bk="$(bdir "$(secret_out "$_a" | "$JQ" -r '.user // 0' 2>/dev/null)")"
    printf '{"ok":true,"backups":['
    first=1
    for m in "$_bk"/.paths/*/manifest.json; do
      [ -f "$m" ] || continue
      [ "$("$JQ" -r '.kind // empty' "$m" 2>/dev/null)" = path ] || continue
      _r="$(dirname "$m")"; REF="$_r"; path_manifest || continue
      row "$(printf '%s' "$(read_meta "$_r")" | "$JQ" -c --arg ref "$_r" --arg hash "$PATH_HASH" \
        '{ref:$ref, manifest_hash:$hash, source:(.source // ""), created_at:(.created_at // ""),
          encryption:(.encryption // (if .encrypted then "age" else "none" end)), compression:(.compression // ""),
          encrypted:.encrypted, locked:.locked}' 2>/dev/null)"
    done
    printf ']}\n' ;;

  overview)
    # aggregate stats for the home/overview UI: app-backup counts, standalone path
    # backups, scheduled jobs, total backups size and the filesystem free/total.
    # Read-only; returns immediately. du is cheap on this tree.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(args_json)"
    u="$(secret_out "$_a" | "$JQ" -r '.user // 0' 2>/dev/null)"; case "$u" in ''|*[!0-9]*) u=0 ;; esac
    bk="$(bdir "$u")"
    # Count across EVERY backup root (internal store + each configured local destination), exactly
    # like list-backups: a backup sent to a local dest lives there, not in the internal store, so
    # counting only bdir reported 0 for a user whose backups sit on an SD/USB local dest.
    # apps is de-duplicated by package (an app backed up to two roots is one app, N instances).
    apps=0; insts=0; paths=0; size=0
    _ovapps="$STATE/staging/overview.$$.apps"; mkdir -p "$STATE/staging"; : > "$_ovapps"
    while IFS= read -r _r; do
      _dr="$(direct_root "$_r")"                 # count/du over the raw mount (fast on an SD/USB FUSE root)
      [ -d "$_dr" ] || continue
      for d in "$_dr"/*/; do
        [ -d "$d" ] || continue
        case "$d" in "$_dr"/.paths/) continue ;; esac
        _c=0; for s in "$d"*/; do [ -d "$s" ] && _c=$(( _c + 1 )); done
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
    done <<EOF
$(backup_roots "$u")
EOF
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
    _bi="$(args_json)"
    ref="$(secret_out "$_bi" | "$JQ" -r '.ref // empty' 2>/dev/null)"
    _bipw="$(secret_out "$_bi" | "$JQ" -r '.password // empty' 2>/dev/null)"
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
        dec_mani_pw "$_bipw" "$ref/manifest.full.age" || { err "$CRYPTO_CODE" "decryption failed"; exit 0; }; _fm="$_dpw"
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
      "$JQ" -c --argjson size "${size:-0}" --arg ref "$ref" --argjson enc false "$_bi_full" "$m" 2>/dev/null
    fi ;;

  backup-icon)
    # the app icon (base64 PNG) stored in the backup manifest, so the Backups list
    # shows it even when the app is no longer installed. No live app/APK needed.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    ref="$(args_json | "$JQ" -r '.ref // empty' 2>/dev/null)"
    [ -n "$(ref_root "$ref")" ] || { err ERR_BAD_REF "invalid ref"; exit 0; }
    m="$ref/manifest.json"; [ -f "$m" ] || { err ERR_NO_BACKUP "manifest not found"; exit 0; }
    if [ -f "$ref/manifest.full.age" ]; then ic="$(backup_listing "$ref" | "$JQ" -r '.icon // empty' 2>/dev/null)"
    else ic="$("$JQ" -r '.package.icon // empty' "$m" 2>/dev/null)"; fi
    if [ -n "$ic" ]; then ok "\"icon\":\"$ic\""; else err ERR_ICON "no icon in manifest"; fi ;;

  backup-icons)
    # batched backup-icon: {refs:[...]} -> {ok:true,icons:{<ref>:<b64 or "">}}, "" = the backup
    # has no icon. Invalid refs and refs without a manifest are left out of the map.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    args_json | "$JQ" -r '.refs[]? | strings' 2>/dev/null \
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
    _a="$(args_json)"
    ref="$(jget "$_a" '.ref // empty | select(type=="string" and (test("[[:cntrl:]]")|not))')"
    _u="$(jget "$_a" '.user // empty')"
    if ! repo_resolve "$ref" "$_u"; then err ERR_BAD_REF "not a backup for this user"
    elif ! _deps="$(dependent_versions "$REPO_LEAF")"; then err ERR_DELETE "cannot check dependencies"
    elif [ -n "$_deps" ]; then err ERR_BASE_IN_USE "$_deps"
    elif repo_remove "$ref" "$_u"; then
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
      id="${f##*/}"; id="${id%.json}"
      _ready=false
      # Wiping credentials leaves the descriptor in place. Check its CE
      # reference without exporting the password path to the WebUI.
      if "$JQ" -e '.type=="rclone" and .pass_file!=null' "$f" >/dev/null 2>&1 &&
          (restic_repo "$f" "$id"); then _ready=true; fi
      # Also redact legacy URLs if CE is locked or migration failed.
      _item="$("$JQ" -ces --arg id "$id" --argjson ready "$_ready" '
        select(length==1)|.[0]|select(type=="object")|
        {id:$id,name:((.name | strings | select(length>0)) // $id),type:(.type // "local"),path,remote,repo} +
        (if .type=="rclone" then {snapshot_ready:$ready} else {} end) |
        if ((.repo // "")|test("@|[?]")) then del(.repo) else . end' "$f" 2>/dev/null)" || continue
      [ "$first" = 1 ] || printf ','; first=0
      printf '%s' "$_item"
    done
    printf ']}\n' ;;

  dest-add)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(args_json)"
    id="$(jget "$j" '.id | strings | select(test("[[:cntrl:]]")|not)')"
    dest_id_ok "$id" || { err ERR_DEST_ID "invalid or missing dest id"; exit 0; }
    _edit="$(jget "$j" 'if has("edit") then (.edit|booleans) else "legacy" end')"
    case "$_edit" in
      true|false)
        _name="$(jget "$j" '(.name // .id) | strings | select(test("[[:cntrl:]]|^\\s|\\s$")|not)')"
        [ -n "$_name" ] && [ "$_name" != local ] || { err ERR_DEST_ID "invalid destination name"; exit 0; } ;;
      legacy) : ;;
      *) err ERR_INVALID_ARGS "invalid edit flag"; exit 0 ;;
    esac
    # A local destination must stay encrypted at rest before first unlock (BFU). Allowlist
    # (deny by default): only credential-encrypted internal storage (/sdcard, /data/media)
    # and removable media (/storage, /mnt/media_rw) are allowed; EVERY other path is refused,
    # so the device-encrypted / system trees readable in the BFU state (/data/adb,
    # /data/system, /data/misc, /data/user_de, /data/local, /metadata, /cache, /persist, ...)
    # can never be a destination. `..` is rejected first so /data/media/../adb and similar
    # traversals cannot escape the allowlist into a pre-BFU tree.
    _dt="$(jget "$j" '.type // "local"')"
    _dp="$(secret_out "$j" | "$JQ" -er '(.path // "")|strings|select(test("[[:cntrl:]]")|not)' 2>/dev/null)" ||
      { err ERR_DEST_PATH "invalid destination path"; exit 0; }
    case "$_dt" in
      local) [ -z "$_dp" ] || safe_local_dest "$_dp" || { err ERR_DEST_UNSAFE "refusing a backup destination outside user storage"; exit 0; } ;;
      rclone) rclone_location_ok "$(jget "$j" '.remote | strings | select(test("[[:cntrl:]]")|not)')" "$_dp" ||
        { err ERR_DEST_CONFIG "invalid rclone remote or path"; exit 0; } ;;
      restic|gdrive|telegram) : ;;
      *) err ERR_DEST_TYPE "unknown type"; exit 0 ;;
    esac
    # removable media (SD card / USB) is portable storage: plaintext at rest, not encrypted
    # at all (not just before BFU). Flag it so the UI can warn that a backup there is only
    # protected if the backup itself is encrypted. Internal /storage/emulated is CE, not this.
    _rem=false
    if [ "$_dt" = local ]; then case "$_dp" in
        /mnt/media_rw/*) _rem=true ;;
        /storage/emulated/*|/storage/self/*) : ;;
        /storage/*) _rem=true ;;
      esac; fi
    if [ "$_dt" = restic ] || { [ "$_dt" = rclone ] && [ -n "$(jget "$j" '.password // empty')" ]; }; then
      require_credentials
    fi
    store_dest() {
      _dj="$STATE/dests/$id.json"
      [ ! -e "$STATE/.config-pending" ] && [ ! -L "$STATE/dests" ] && mkdir -p "$STATE/dests" || return 1
      if [ "$_edit" = true ]; then
        [ ! -L "$_dj" ] && [ -f "$_dj" ] &&
          "$JQ" -e --arg t "$_dt" '(.type // "local")==$t' "$_dj" >/dev/null ||
          { err ERR_DEST_NONE "destination missing or changed"; return; }
      elif [ "$_edit" = false ] && { [ -e "$_dj" ] || [ "$id" = local ]; }; then
        err ERR_DEST_EXISTS "destination already exists"; return
      fi
      if [ "$_edit" != legacy ]; then
        for _other in "$STATE/dests"/*.json; do
          [ -f "$_other" ] && [ "$_other" != "$_dj" ] || continue
          _oid="${_other##*/}"; _oid="${_oid%.json}"
          if [ "$_oid" = "$_name" ] || "$JQ" -e --arg n "$_name" '.name==$n' "$_other" >/dev/null 2>&1; then
            err ERR_DEST_EXISTS "destination already exists"; return
          fi
        done
      fi
      # Changing the only root of local backups would hide them from restore.
      if [ -f "$_dj" ] && _oldpath="$("$JQ" -er 'select((.type // "local")=="local") | .path // empty' "$_dj")" &&
         safe_local_dest "$_oldpath" && { [ "$_dt" != local ] || [ "$(repo_prefix "$_oldpath")" != "$(repo_prefix "$_dp")" ]; }; then
        for _m in "$_oldpath"/vdbackup/*/*/manifest.json; do
          if [ -f "$_m" ]; then err ERR_DEST_HAS_BACKUPS "destination still holds backups"; return; fi
        done
      fi
      save_destination "$_dj" "$SECRETS/creds" "$j" || return 1
      if [ "$_edit" = true ]; then audit_line "\"op\":\"dest-edit\",\"id\":\"$(jstr "$id")\""; fi
      ok "\"saved\":\"$(jstr "$id")\",\"removable\":$_rem"
    }
    locked_operation config store_dest || err ERR_CREDENTIAL_WRITE "cannot save destination" ;;

  dest-del)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    _a="$(args_json)"
    id="$(secret_out "$_a" | "$JQ" -r '.id // empty' 2>/dev/null)"
    _force="$(secret_out "$_a" | "$JQ" -r '.force // false' 2>/dev/null)"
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
          for _m in "$_dp"/vdbackup/*/*/manifest.json; do [ -f "$_m" ] && _dcnt=$(( _dcnt + 1 )); done ;;
        esac
      fi
      if [ "$_dcnt" -gt 0 ]; then err ERR_DEST_HAS_BACKUPS "destination still holds $_dcnt app backup(s); move or delete them first, or pass force"
      else
        locked_operation config rm -f "$_dj" "$SECRETS/creds/$id.pass" "$SECRETS/creds/$id.rest."???????? \
          "$SECRETS/creds/$id.pass."???????? "$SECRETS/creds/$id.json.legacy."???????? ||
          { err ERR_CREDENTIAL_WRITE "cannot remove destination"; exit 0; }
        ok "\"deleted\":\"$(jstr "$id")\""; fi ;;
    esac ;;

  remote-get|remote-add)
    require_credentials
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(args_json)"
    name="$(jget "$j" '.name | strings | select(test("[[:cntrl:]]")|not)')"
    case "$name" in ''|-*|*/*|*:*|*'['*|*']'*|*[[:space:][:cntrl:]]*) err ERR_REMOTE_NAME "invalid or missing remote name"; exit 0 ;; esac
    if [ "$verb" = remote-get ]; then
      remote_details "$name" 2>/dev/null || err ERR_DEST_CONFIG "cannot load the rclone remote"
      exit 0
    fi
    be="$(jget "$j" '.backend // empty')"
    case "$be" in ''|*[!a-z0-9]*) err ERR_REMOTE_BACKEND "invalid backend"; exit 0 ;; esac
    _edit="$(jget "$j" '.edit == true')"
    if locked_operation config save_remote "$name" "$be" "$j" >/dev/null 2>&1; then
      if [ "$_edit" = true ]; then audit_line "\"op\":\"remote-edit\",\"name\":\"$(jstr "$name")\""; fi
      ok "\"name\":\"$(jstr "$name")\",\"backend\":\"$(jstr "$be")\""
    elif [ "$_edit" = true ]; then err ERR_DEST_CONFIG "could not save the rclone remote"
    else err ERR_REMOTE_ADD "could not create the rclone remote"; fi ;;

  remote-authorize)
    require_credentials
    umask 077
    # on-device OAuth for backends that need a browser (dropbox/onedrive/box/pcloud/...).
    # `rclone authorize <backend>` starts a local callback server on 127.0.0.1:53682 and
    # prints a consent URL; we open that URL in the phone browser (am VIEW) so the user
    # consents right here, the redirect returns to localhost and rclone captures the
    # token. The WebUI polls remote-authorize-poll for the token, then calls remote-add.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    be="$(args_json | "$JQ" -r '.backend // empty' 2>/dev/null)"
    case "$be" in ''|*[!a-z0-9]*) err ERR_REMOTE_BACKEND "invalid backend"; exit 0 ;; esac
    need_rclone || exit 0
    mkdir -p "$STATE/staging" 2>/dev/null
    if [ -f "$STATE/staging/authorize.pgid" ]; then kill -- "-$(cat "$STATE/staging/authorize.pgid" 2>/dev/null)" 2>/dev/null; fi
    out="$SECRETS/authorize.out"
    secret_save "$out" "" || { err ERR_CREDENTIAL_WRITE "cannot stage authorization"; exit 0; }
    RB="$RCL"; pgf="$STATE/staging/authorize.pgid"; rm -f "$pgf"; export RB be out pgf
    # a branded success/failure page in the device browser (path has no spaces).
    TPL="$MODDIR/etc/authorize-landing.html"; [ -f "$TPL" ] || TPL=""; export TPL
    # it records its own group: $! is the pid of setsid, which may have forked
    setsid sh -c 'echo "$$" > "$pgf"; "$RB" authorize "$be" ${TPL:+--template $TPL} > "$out" 2>&1; echo __AUTHDONE__ >> "$out"' &
    url=""; i=0
    while [ "$i" -lt 10 ]; do
      url="$(sed -n 's#.*following link: \(http://127\.0\.0\.1:53682/[^ ]*\).*#\1#p' "$out" 2>/dev/null | head -1)"
      [ -n "$url" ] && break
      sleep 1; i=$((i+1))
    done
    [ -n "$url" ] && env -u LD_LIBRARY_PATH /system/bin/am start -a android.intent.action.VIEW -d "$url" >/dev/null 2>&1
    if [ -n "$url" ]; then ok "\"url\":\"$(jstr "$url")\""; else err ERR_AUTHORIZE "no consent URL from rclone (is the device online?)"; fi ;;

  remote-authorize-poll)
    require_credentials
    # poll the authorize output: {done:false,url} while waiting, {done:true,token} once
    # the user has consented, or ERR_AUTHORIZE if it finished without a token.
    out="$SECRETS/authorize.out"
    [ -f "$out" ] || { err ERR_AUTHORIZE "no authorization in progress"; exit 0; }
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    tok="$(sed -n '/Paste the following into your remote machine/,/End paste/p' "$out" 2>/dev/null | grep -m1 '^{.*}$')"
    if [ -n "$tok" ]; then rm -f "$out" "$STATE/staging/authorize.pgid"; secret_out "$tok" | "$JQ" -Rc '{ok:true,done:true,token:.}'
    elif grep -q '__AUTHDONE__' "$out" 2>/dev/null; then err ERR_AUTHORIZE "authorization finished without a token (cancelled or denied)"
    else
      url="$(sed -n 's#.*following link: \(http://127\.0\.0\.1:53682/[^ ]*\).*#\1#p' "$out" 2>/dev/null | head -1)"
      "$JQ" -nc --arg u "$url" '{ok:true,done:false,url:$u}'
    fi ;;

  remote-authorize-cancel)
    if [ -f "$STATE/staging/authorize.pgid" ]; then kill -- "-$(cat "$STATE/staging/authorize.pgid" 2>/dev/null)" 2>/dev/null; fi
    rm -f "$SECRETS/authorize.out" "$STATE/staging/authorize.pgid"
    ok '"cancelled":true' ;;

  remote-list)
    printf '{"ok":true,"remotes":['
    first=1
    "$(rclone_tool)" --config "$SECRETS/rclone.conf" listremotes --long 2>/dev/null | while IFS= read -r line; do
      nm="${line%%:*}"; ty="$(printf '%s' "${line#*:}" | sed 's/^[[:space:]]*//; s/[[:space:]].*//')"
      [ -n "$nm" ] || continue
      [ "$first" = 1 ] || printf ','; first=0
      printf '{"name":"%s","type":"%s"}' "$(jstr "$nm")" "$(jstr "$ty")"
    done
    printf ']}\n' ;;

  remote-del)
    require_credentials
    name="$(args_json | \
            "$(command -v "$BIN/jq" 2>/dev/null || echo jq)" -r '.name // empty' 2>/dev/null)"
    case "$name" in ''|-*|*/*|*' '*|*:*) err ERR_REMOTE_NAME "invalid name" ;; *)
      locked_operation config "$(rclone_tool)" --config "$SECRETS/rclone.conf" config delete "$name" >/dev/null 2>&1 &&
        ok "\"deleted\":\"$(jstr "$name")\"" || err ERR_CREDENTIAL_WRITE "cannot remove remote" ;; esac ;;

  dest-test)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    id="$(args_json | "$JQ" -r '.id // empty' 2>/dev/null)"
    f="$STATE/dests/$id.json"; [ -f "$f" ] || { err ERR_DEST_NONE "no such destination"; exit 0; }
    t="$("$JQ" -r '.type // "local"' "$f")"; _lt="$(arg_timeout)"; _de="$STATE/staging/dest.$$"; mkdir -p "$STATE/staging"
    case "$t" in
      local)  p="$("$JQ" -r '.path // empty' "$f")"; [ -d "${p:-$(bdir 0)}" ] && ok '"reachable":true' || err ERR_DEST_UNREACH "path not found" ;;
      rclone) rclone_probe "$f" "$id" "$_lt" ;;
      restic) restic_repo "$f" "$id" || { err ERR_CREDENTIAL_WRITE "invalid repository credentials"; exit 0; }
        _rb="$BIN/restic"; [ -x "$_rb" ] || _rb="$STATE/bin/restic"   # lite: fetched copy
        mkdir -p "$STATE/cache"; net_ns "$_lt" env XDG_CACHE_HOME="$STATE/cache" "$_rb" -r "$RREPO" snapshots --no-lock --tag vdbackup >/dev/null 2>"$_de"; _ec=$?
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
        { [ -n "$_o" ] && secret_out "$_o" | "$JQ" -e '.is_auth==true' >/dev/null 2>&1; } && ok '"reachable":true' \
          || err ERR_DEST_AUTH "Telegram not signed in, open the Telegram login and sign in first" ;;
      *) err ERR_DEST_TYPE "unknown type" ;;
    esac ;;

  schedule-set)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(args_json)"
    id="$(jget "$j" '.id | strings | select(test("[[:cntrl:]]")|not)')"
    dest_id_ok "$id" || { err ERR_JOB_ID "invalid or missing job id"; exit 0; }
    # target: a single .package, an explicit .packages[], or .all (every user app)
    has_t="$(secret_out "$j" | "$JQ" -r '((.package // "") != "") or (((.packages // []) | length) > 0) or (.all == true)' 2>/dev/null)"
    [ "$has_t" = true ] || { err ERR_JOB_PKG "job needs a package, packages[] or all:true"; exit 0; }
    bad="$(secret_out "$j" | "$JQ" -r '([(.package // empty)] + (.packages // [])) | .[] | select((test("[/ ]")) or (test("\\.\\.")))' 2>/dev/null)"
    [ -z "$bad" ] || { err ERR_JOB_PKG "invalid package name in job"; exit 0; }
    action="$(secret_out "$j" | "$JQ" -r '.action // "backup"' 2>/dev/null)"
    case "$action" in backup|restore) : ;; *) err ERR_JOB_ACTION "action must be backup or restore"; exit 0 ;; esac
    if [ "$action" = backup ] && [ "$(jget "$j" '.mode')" = mirror ]; then
      mirror_allowed mirror && [ "$(jget "$j" '.encrypt_data or .encrypt_apk or ((.password // "") != "")')" = false ] ||
        { err ERR_MIRROR_ENC "mirror uses plaintext"; exit 0; }
    fi
    # edit:true replaces just the form fields. Absent gates are cleared, but the
    # latest run time and other settings belong to the job on disk. Old callers
    # without an edit flag can still replace or create a complete job.
    save_schedule() {
      _file="$STATE/jobs/$id.json"; _old=/dev/null
      [ ! -e "$STATE/.config-pending" ] && [ ! -L "$STATE/jobs" ] && [ ! -L "$_file" ] &&
        mkdir -p "$STATE/jobs" && chmod 700 "$STATE/jobs" || return 1
      if [ -e "$_file" ]; then [ -f "$_file" ] && [ -s "$_file" ] || return 1; _old="$_file"; fi
      _job="$(secret_out "$j" | "$JQ" -ces --slurpfile old "$_old" '
        def targets:
          [(if .all then "all" else ([.package // empty] + (.packages // []) | sort) end),
           (if .users == "all" then "all" else (.users // [.user // 0] | map(tonumber) | sort) end)];
        select(length==1 and ($old|length)<=1) | .[0] |
        if .edit == true then
          . as $inputJob | $old[0] | select(type=="object" and (.id // $inputJob.id)==$inputJob.id) |
          reduce ["id","action","package","packages","all","user","users","cron","at","mode","dest","keep",
                  "require_wifi","require_charging","min_battery","days"][] as $k
            (.; if ($inputJob|has($k)) then .[$k]=$inputJob[$k] else del(.[$k]) end) |
          if .action=="restore" and $old[0].action=="restore" and targets==($old[0]|targets)
          then . else del(.ref) end
        elif .edit == false then select(($old|length)==0)
        else select(has("edit")|not) end
        | del(.edit,.password,.batch_password) | .keep = (.keep // 5) | .cron = (.cron // "daily")
        | .mode = (.mode // "full") | .dest = (.dest // "local")
        | .action = (.action // "backup")
        | .last_run = (.last_run // (($old[0].last_run | tostring | select(test("^[0-9]+$")) | tonumber) // 0))
        | (if has("require_wifi")     then .require_wifi     = (.require_wifi == true)     else . end)
        | (if has("require_charging") then .require_charging = (.require_charging == true) else . end)
        | (if (has("min_battery") and ((.min_battery|type) == "string")) then .min_battery = ((.min_battery|tonumber?) // .min_battery) else . end)
        | (if has("days") then .days = ((.days // []) | map(if type == "string" then (tonumber? // empty) else . end)) else . end)
        | (if has("users") then (if (.users == "all") then .users = "all" elif ((.users | type) == "array") then .users = ((.users) | map(if ((type == "string") and test("^[0-9]+$")) then tonumber elif (type == "number") then . else empty end)) else del(.users) end) else . end)' 2>/dev/null)" &&
        secret_save "$_file" "$_job" || return 1
      [ -L "$STAGING/scheduler-gates" ] || rm -f "$STAGING/scheduler-gates/$id.gate"
      if [ "$(jget "$j" .edit)" = true ]; then audit_line "\"op\":\"schedule-edit\",\"id\":\"$(jstr "$id")\""; fi
      printf '{"ok":true,"job":%s}\n' "$_job"
    }
    if locked_operation config save_schedule; then
      # The tick rereads jobs from disk. Start the loop if it died or this
      # device was upgraded live, after releasing the config write lock.
      sh "$MODDIR/scripts/scheduler-service.sh" ensure >/dev/null 2>&1
    else err ERR_JOB_WRITE "could not store job"; fi
    exit 0 ;;

  schedule-list)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    printf '{"ok":true,"jobs":['
    first=1
    for f in "$STATE/jobs"/*.json; do
      [ -f "$f" ] || continue
      id="${f##*/}"
      job="$("$JQ" -ces --arg id "${id%.json}" 'select(length==1)|.[0]|select(type=="object")|
        .id=$id|del(.password,.batch_password)' "$f" 2>/dev/null)" || continue
      [ "$first" = 1 ] || printf ','; first=0
      printf '%s' "$job"
    done
    printf ']}\n' ;;

  schedule-delete)
    id="$(args_json | \
          "$(command -v "$BIN/jq" 2>/dev/null || echo jq)" -r '.id // empty' 2>/dev/null)"
    case "$id" in
      ""|*/*|*' '*) err ERR_JOB_ID "invalid id" ;;
      *) locked_operation config rm -f "$STATE/jobs/$id.json" || { err ERR_JOB_WRITE "could not remove job"; exit 0; }
         [ -L "$STAGING/scheduler-gates" ] || rm -f "$STAGING/scheduler-gates/$id.gate"
         printf '{"ts":"%s","op":"schedule-delete","id":"%s"}\n' \
           "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" >> "$LOGS/audit.jsonl"
         ok "\"deleted\":\"$(jstr "$id")\"" ;;
    esac ;;

  scheduler-auto-tick)
    ce_ready || { ok '"skipped":"ce_locked"'; exit 0; }
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    AUTO=""
    for _ao in $(auto_backup_scan "$JQ" "$(date +%s)"); do AUTO="$AUTO\"$(jstr "$_ao")\","; done
    printf '{"ok":true,"auto":[%s]}\n' "${AUTO%,}" ;;

  scheduler-tick|scheduler-jobs-tick)
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    now="$(date +%s)"
    case "$now" in ''|*[!0-9]*) err ERR_JOB_CLOCK "cannot read scheduler clock"; exit 0 ;; esac
    _due_local="$(date -d "@$now" '+%Y-%m-%d %H:%M %w' 2>/dev/null)" || { err ERR_JOB_CLOCK "cannot read local scheduler clock"; exit 0; }
    IFS=' ' read -r _due_day _due_time today <<EOF
$_due_local
EOF
    # CE storage holds both remote credentials and app data. Audit due jobs
    # before the first unlock, then retry without stamping their last run.
    blocked_ce=false; ce_ready || blocked_ce=true
    mkdir -p "$STATE/jobs"
    gate_dir="$STAGING/scheduler-gates"
    if [ "$verb" = scheduler-jobs-tick ] && [ ! -L "$gate_dir" ]; then (umask 077; mkdir -p "$gate_dir"); fi
    # Store the first completed check on each local date. Keep this cursor
    # across daemon restarts and boots, independently of the diagnostic logs.
    cursor="$LOGS/scheduler.last-check"
    crossed_date=false; previous_day=
    if [ "$verb" = scheduler-jobs-tick ] && [ -f "$cursor" ] && [ ! -L "$cursor" ]; then
      IFS= read -r previous < "$cursor" || :
      case "$previous" in
        ''|*[!0-9]*) ;;
        *)
          if [ "$previous" -lt "$now" ]; then
            previous_day="$(date -d "@$previous" +%Y-%m-%d 2>/dev/null)"
            if [ -n "$previous_day" ] && [ "$previous_day" != "$_due_day" ] &&
               previous_midnight="$(date -u -d "$previous_day 00:00:00" +%s 2>/dev/null)" &&
               today_midnight="$(date -u -d "$_due_day 00:00:00" +%s 2>/dev/null)" &&
               [ "$previous_midnight" -lt "$today_midnight" ]; then crossed_date=true; fi
          fi ;;
      esac
    fi
    schedule_day_allowed() {
      "$JQ" -e --argjson d "$1" --arg ds "$1" '(.days // []) | (length == 0) or (index($d) != null) or (index($ds) != null)' "$f" >/dev/null 2>&1
    }
    RAN=""; checked=0; launchn=0
    # Retry every tick. Coalesce an unchanged daemon gate for 15 minutes so
    # an offline job cannot push all other events out of the exported log.
    gate_skip() (
      _extra=""; _transport="-"
      if [ "$1" = wifi ]; then
        _transport="${_sched_transport:-unknown}"
        _extra=",\"transport\":\"$(jstr "$_transport")\""
      fi
      if [ "$verb" = scheduler-jobs-tick ] && [ ! -L "$gate_dir" ] && [ -f "$gate_file" ] && [ ! -L "$gate_file" ]; then
        read -r _when _why _old_transport < "$gate_file" || :
        case "$_when" in ''|*[!0-9]*) _when=0 ;; esac
        if [ "$_why" = "$1" ] && [ "$_old_transport" = "$_transport" ] &&
           [ "$now" -ge "$_when" ] && [ "$(( now - _when ))" -lt 900 ]; then exit 0; fi
      fi
      if audit_line "\"op\":\"scheduler-gated\",\"id\":\"$(jstr "$id")\",\"reason\":\"$(jstr "$1")\"$_extra" &&
         [ "$verb" = scheduler-jobs-tick ] && [ ! -L "$gate_dir" ]; then
        secret_save "$gate_file" "$now $1 $_transport" 2>/dev/null
      fi
    )
    # Resolve users, gates and packages from one version. At the first runnable
    # target, claim that version under the same lock as edit/delete. If it has
    # changed, defer to the next tick without launching or rewriting a stale job.
    claim_job() {
      [ ! -e "$STATE/.config-pending" ] && [ ! -L "$job_path" ] && cmp -s "$job_path" "$f" &&
        _stamped="$("$JQ" -ce --argjson now "$now" '.last_run=$now' "$f" 2>/dev/null)" &&
        secret_save "$job_path" "$_stamped"
    }
    f="$(mktemp "$STAGING/job.XXXXXXXX")" || { err ERR_JOB_WRITE "cannot stage jobs"; exit 0; }
    trap 'rm -f "$f"' EXIT
    for job_path in "$STATE/jobs"/*.json; do
      [ -f "$job_path" ] && [ ! -L "$job_path" ] && cat "$job_path" > "$f" || continue
      checked=$(( checked + 1 ))
      id="$(basename "$job_path" .json)"
      gate_file="$gate_dir/$id.gate"
      cron="$("$JQ" -r '.cron // "daily"' "$f" 2>/dev/null)"
      at="$("$JQ" -r '.at // empty' "$f" 2>/dev/null)"
      last="$("$JQ" -r '.last_run // 0' "$f" 2>/dev/null)"; case "$last" in ''|*[!0-9]*) last=0 ;; esac
      keep="$("$JQ" -r '.keep // 5' "$f" 2>/dev/null)"; case "$keep" in ''|*[!0-9]*) keep=5 ;; esac
      [ "$crossed_date" != true ] || audit_expired_slot
      is_due "$cron" "$at" "$last" "$now" || {
        if [ "$?" = 2 ]; then gate_skip invalid_schedule
        elif [ "$verb" = scheduler-jobs-tick ] && [ ! -L "$gate_dir" ]; then rm -f "$gate_file"; fi
        continue
      }
      # optional per-job gates (all absent = no constraint). A failed gate skips the job
      # WITHOUT stamping last_run, so it retries on the next heartbeat tick.
      if [ "$blocked_ce" = true ]; then gate_skip ce_locked; continue; fi
      if [ "$("$JQ" -r '.require_wifi // false' "$f" 2>/dev/null)" = true ] && ! sched_is_wifi; then gate_skip wifi; continue; fi
      if [ "$("$JQ" -r '.require_charging // false' "$f" 2>/dev/null)" = true ] && ! sched_charging; then gate_skip charging; continue; fi
      minb="$("$JQ" -r '.min_battery // empty' "$f" 2>/dev/null)"
      case "$minb" in ''|*[!0-9]*) : ;; *) [ "$(sched_batt_level)" -ge "$minb" ] || { gate_skip battery; continue; } ;; esac
      if [ "$("$JQ" -r '((.days // []) | length) > 0' "$f" 2>/dev/null)" = true ]; then
        schedule_day_allowed "$today" || { gate_skip days; continue; }
      fi
      # minimal thermal safety: never launch a scheduled op while critically hot
      if sched_too_hot; then gate_skip thermal; continue; fi
      action="$("$JQ" -r '.action // "backup"' "$f" 2>/dev/null)"
      jmode="$("$JQ" -r '.mode // "full"' "$f" 2>/dev/null)"
      if [ "$action" = backup ] && ! mirror_allowed "$jmode"; then gate_skip ERR_MIRROR_ENC; continue; fi
      jdest="$("$JQ" -r '.dest // "local"' "$f" 2>/dev/null)"
      jref="$("$JQ" -r '.ref // empty' "$f" 2>/dev/null)"
      jitems="$("$JQ" -c 'if ((.items | type) == "array") and ((.items | length) > 0) then .items else ["apk","data","data_de","obb","external","media"] end' "$f" 2>/dev/null)"
      [ -n "$jitems" ] || jitems='["apk","data","data_de","obb","external","media"]'
      # resolve this job's target users ("all" / explicit list / legacy single) and launch ONE
      # detached batch op PER user: backup-batch of that user's packages, or restore-batch of each
      # one's latest backup for that user. The worker runs them in sequence and prunes each app to
      # <keep> after its backup succeeds, so one schedule can cover the owner and a work profile.
      anyfired=0; claim_failed=0
      for juser in $(job_users "$JQ" "$f"); do
        case "$juser" in ''|*[!0-9]*) continue ;; esac
        fired=0; items=""
        launchn=$(( launchn + 1 )); opid="$(new_opid)-$launchn"
        for pkg in $(job_targets "$JQ" "$f" "$juser"); do
          if [ "$action" = restore ]; then
            ref="$jref"; [ -n "$ref" ] || ref="$(latest_ref "$juser" "$pkg")"
            [ -n "$ref" ] || continue   # nothing to restore for this pkg
            printf '%s' "$items" | grep -qxF -- "$ref" && continue   # a pinned .ref is restored once
            items="$items$ref
"
          else
            items="$items$pkg
"
          fi
          if [ "$anyfired" = 0 ]; then
            locked_operation config claim_job || { claim_failed=1; break 2; }
            anyfired=1
          fi
          fired=1
          RAN="$RAN$("$JQ" -cn --arg id "$id" --arg opid "$opid" --arg pkg "$pkg" --arg a "$action" --argjson u "$juser" '{id:$id,opid:$opid,package:$pkg,action:$a,user:$u}'),"
          printf '{"ts":"%s","op":"scheduler-run","id":"%s","opid":"%s","user":%s,"package":"%s","action":"%s"}\n' \
            "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(jstr "$id")" "$(jstr "$opid")" "$juser" "$(jstr "$pkg")" "$(jstr "$action")" >> "$LOGS/audit.jsonl"
        done
        [ "$fired" = 1 ] || continue   # this user had no target resolved: try the next user
        if [ "$action" = restore ]; then
          argj="$(printf '%s' "$items" | "$JQ" -R -s -c --argjson u "$juser" '{user:$u,refs:(split("\n")|map(select(length>0)))}')"
          detach "$opid" restore-batch "$(printf '%s' "$argj" | base64 | tr -d '\n')"
        else
          argj="$(printf '%s' "$items" | "$JQ" -R -s -c --argjson u "$juser" --arg m "$jmode" --arg d "$jdest" --argjson k "$keep" --argjson it "$jitems" \
            '{packages:(split("\n")|map(select(length>0))),user:$u,mode:$m,dest:$d,items:$it,sched:true,keep:$k}')"
          detach "$opid" backup-batch "$(printf '%s' "$argj" | base64 | tr -d '\n')"
        fi
      done
      if [ "$claim_failed" = 1 ]; then gate_skip job_changed
      elif [ "$anyfired" = 0 ]; then gate_skip no_targets
      elif [ "$verb" = scheduler-jobs-tick ] && [ ! -L "$gate_dir" ]; then rm -f "$gate_file"; fi
    done
    AUTO=""
    if [ "$verb" = scheduler-tick ] && [ "$blocked_ce" = false ]; then
      for _ao in $(auto_backup_scan "$JQ" "$now"); do AUTO="$AUTO\"$(jstr "$_ao")\","; done
    fi
    if [ "$verb" = scheduler-jobs-tick ] && [ "$previous_day" != "$_due_day" ] && ! secret_save "$cursor" "$now"; then
      err ERR_JOB_WRITE "cannot store scheduler check time"; exit 0
    fi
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
    _stage_new || { err ERR_COMPANION_INSTALL "staging failed"; exit 0; }
    _cs="$STAGE_NEW"; capk="$_cs/a.apk"
    if cp "$MODDIR/etc/companion.apk" "$capk" && chmod 644 "$capk" && chmod 711 "$_cs" &&
       pm install -r "$capk" >/dev/null 2>&1; then _stage_free "$_cs"; ok '"installed":true,"hma":true'
    else _stage_free "$_cs"; err ERR_COMPANION_INSTALL "could not install companion"; fi ;;

  list-dirs)
    # folder browser for the local-destination picker. Confined to shared storage
    # (/storage/emulated/<u> and its /data/media/<u> twin); lists sub-folders only.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    p="$(args_json | "$JQ" -r '.path // empty' 2>/dev/null)"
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
    if [ "$(args_json | "$JQ" -r '.files // false' 2>/dev/null)" = true ]; then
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
    d="$(args_json | "$JQ" -r '.path // empty' 2>/dev/null)"
    nm="$(args_json | "$JQ" -r '.name // empty' 2>/dev/null)"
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
    pkg="$(args_json | "$JQ" -r '.package // empty' 2>/dev/null)"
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
    j="$(args_json)"
    pkg="$(secret_out "$j" | "$JQ" -r '.package // empty' 2>/dev/null)"
    priv="$(secret_out "$j" | "$JQ" -r '.priv // false' 2>/dev/null)"
    valid_pkg "$pkg" || { err ERR_BAD_PKG "invalid package"; exit 0; }
    sub=app; [ "$priv" = true ] && sub=priv-app
    base="$(pkg_paths "$pkg" | grep '/base\.apk$' | head -1)"
    [ -n "$base" ] || base="$(pkg_paths "$pkg" | head -1)"
    [ -n "$base" ] || { err ERR_NO_APK "app not installed or no apk path"; exit 0; }
    MM="$SMMOD"
    force="$(secret_out "$j" | "$JQ" -r '.force // false' 2>/dev/null)"
    if [ "$force" != true ] && _coll="$(_sysmount_collision "$pkg")"; then
      "$JQ" -nc --arg by "${_coll%% *}" --arg sub "${_coll##* }" '{ok:false,code:"ERR_ALREADY_MOUNTED",by:$by,sub:$sub}'; exit 0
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
    # a privileged app must have its privileged permissions allowlisted, or the platform
    # denies them (and logs them under ro.control_privapp_permissions=enforce). Emit the
    # allowlist from the app's own requested permissions into the mounted /system. Any
    # non-privileged entry is ignored by the platform, so listing them all is safe and
    # keeps the privileged ones granted. Applies at the next reboot with the mount.
    _ppn=0
    if [ "$priv" = true ]; then
      pdir="$MM/system/etc/permissions"; mkdir -p "$pdir"
      _ppf="$pdir/privapp-permissions-$pkg.xml"
      { printf '<?xml version="1.0" encoding="utf-8"?>\n<permissions>\n    <privapp-permissions package="%s">\n' "$pkg"
        dumpsys package "$pkg" 2>/dev/null | sed -n '/requested permissions:/,/^ *[A-Za-z][^:]*:$/p' \
          | grep -oE '[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z0-9_]+){2,}' | sort -u \
          | while IFS= read -r _perm; do printf '        <permission name="%s"/>\n' "$_perm"; done
        printf '    </privapp-permissions>\n</permissions>\n'; } > "$_ppf"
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
    # it looks like a real system app by nature. A privileged (priv-app) raw apk is NOT
    # auto-allowlisted: an uninstalled package cannot be dumpsys'd for its permissions, so
    # install it then use sysmount-add if a privileged app needs its privileged perms.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    j="$(args_json)"
    apk="$(secret_out "$j" | "$JQ" -r '.apk // empty' 2>/dev/null)"
    priv="$(secret_out "$j" | "$JQ" -r '.priv // false' 2>/dev/null)"
    pkg="$(secret_out "$j" | "$JQ" -r '.package // empty' 2>/dev/null)"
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
    force="$(secret_out "$j" | "$JQ" -r '.force // false' 2>/dev/null)"
    if [ "$force" != true ] && _coll="$(_sysmount_collision "$folder")"; then
      "$JQ" -nc --arg by "${_coll%% *}" --arg sub "${_coll##* }" '{ok:false,code:"ERR_ALREADY_MOUNTED",by:$by,sub:$sub}'; exit 0
    fi
    dir="$MM/system/$sub/$folder"
    # Never publish only the base of a split app, or damage an existing
    # mount when staging one of the splits fails.
    _stage_mount() (
      umask 077
      work="$(mktemp -d "$STAGING/sysmount.XXXXXXXX")" || exit 1
      trap 'rm -rf "$work"' EXIT
      mkdir "$work/apks" && cp "$apk" "$work/apks/$folder.apk" &&
        cmp -s "$apk" "$work/apks/$folder.apk" || exit 1
      secret_out "$j" | "$JQ" -r '
        (.splits // []) |
        if type=="array" and all(.[]; (test("[[:cntrl:]]")|not) and endswith(".apk"))
        then .[] else error("invalid splits") end' > "$work/splits" || exit 1
      while IFS= read -r _sp; do
        dst="$work/apks/${_sp##*/}"
        regular_input "$_sp" && [ ! -e "$dst" ] && cp "$_sp" "$dst" &&
          cmp -s "$_sp" "$dst" || exit 1
      done < "$work/splits"
      chmod 755 "$work/apks" && chmod 644 "$work/apks/"*.apk &&
        mkdir -p "$MM/system/$sub" && _sysmount_seed && replace_leaf "$work/apks" "$dir"
    )
    _stage_mount && _sysmount_meta "$sub" "$folder" ||
      { err ERR_SYSMOUNT "could not stage apk set"; exit 0; }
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
      '{ok:true,folder:$folder,location:("/system/"+$sub+"/"+$folder),live:$live,reboot_needed:($live|not),privapp_autogen:(if $priv then false else null end),hide_hint:true}' ;;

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
    pkg="$(args_json | "$JQ" -r '.package // empty' 2>/dev/null)"
    valid_pkg "$pkg" || { err ERR_BAD_PKG "invalid package"; exit 0; }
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
    _n=0
    for _pf in "$PR"/*.json; do
      [ -e "$_pf" ] || continue
      _pkg="$("$JQ" -r '.package // empty' "$_pf" 2>/dev/null)"
      _ref="$("$JQ" -r '.ref // empty' "$_pf" 2>/dev/null)"
      _pu="$("$JQ" -r '.user // 0' "$_pf" 2>/dev/null)"
      { [ -n "$_pkg" ] && [ -n "$_ref" ] && [ -d "$_ref" ]; } || { rm -f "$_pf"; continue; }
      pm path --user "${_pu:-0}" "$_pkg" >/dev/null 2>&1 || continue   # not scanned yet; keep for next boot
      _opid="sysrestore-$(date +%s)-$$-$_n"
      _request="$("$JQ" -ce '{ref,user,package,items,signers,approved_sha256,data_only:true}' "$_pf")" || continue
      detach "$_opid" restore "$(printf '%s' "$_request" | base64 | tr -d '\n')" || continue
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
          cp -a "$d" "$SMMOD/system/$sub/$p" 2>/dev/null && { _sysmount_meta "$sub" "$p"; n=$((n+1)); }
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
    want="$(args_json | "$JQ" -r '.package // empty' 2>/dev/null)"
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
    want="$(args_json | "$JQ" -c '.packages // []' 2>/dev/null)"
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
    # clear is itself auditable. Reset gate coalescing so the next blocked tick is visible.
    : > "$LOGS/audit.jsonl" 2>/dev/null
    [ -L "$STAGING/scheduler-gates" ] || rm -f "$STAGING/scheduler-gates/"*.gate
    printf '{"ts":"%s","op":"log-clear"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$LOGS/audit.jsonl" 2>/dev/null
    chmod 600 "$LOGS/audit.jsonl" 2>/dev/null
    ok '"cleared":true' ;;

  log-read)
    # the newest audit entries (delete/restore/schedule/prune), newest first, for the
    # in-UI activity log. Each audit.jsonl line is already one JSON object.
    JQ="$(command -v "$BIN/jq" 2>/dev/null || echo jq)"
    n="$(args_json | "$JQ" -r '.limit // 200' 2>/dev/null)"
    case "$n" in ''|*[!0-9]*) n=200 ;; esac
    printf '{"ok":true,"entries":['
    if [ -f "$LOGS/audit.jsonl" ]; then
      first=1
      # audit lines are already one valid JSON object each (our own writer), so a cheap
      # shape check beats spawning jq per line (that made the log slow to open).
      tail -n "$n" "$LOGS/audit.jsonl" 2>/dev/null | sed '1!G;h;$!d' | while IFS= read -r line; do
        case "$line" in '{'*'}') ;; *) continue ;; esac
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
    u="$(args_json | "$JQ" -r '.user // 0' 2>/dev/null)"
    case "$u" in ''|*[!0-9]*) u=0 ;; esac
    _bk="$(bdir "$u")"; mkdir -p "$_bk" 2>/dev/null
    out="$_bk/vdbackup-log-$(date -u +%Y%m%dT%H%M%SZ).txt"
    {
      echo "VDBackup activity log export"
      echo "version:     $(sed -n 's/^version=//p' "$MODDIR/module.prop")"
      echo "device:      $(getprop ro.product.device) / Android $(getprop ro.build.version.release) (sdk $(getprop ro.build.version.sdk)) / $(getprop ro.product.cpu.abi)"
      echo "fingerprint: $(getprop ro.build.fingerprint)"
      echo "exported:    $(date -u +%Y-%m-%dT%H:%M:%SZ)"
      echo "scheduler:   $(sh "$MODDIR/scripts/scheduler-service.sh" status 2>/dev/null || echo unknown)"
      echo "watchdog:    $(sh "$MODDIR/scripts/scheduler-service.sh" watch-status 2>/dev/null || echo unknown)"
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
          | (if has("detail") then .detail="[redacted]" else . end)
          | (if has("scope") then .scope="[scope]" else . end)
          | (if has("item") then .item="[item]" else . end)
          | (if has("id") then .id=(.id|gsub("[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z0-9_]+)+";"[app]")) else . end)
        ' 2>/dev/null
      echo ""
      echo "-------------------- scheduler checks (last 4096 entries) --------------------"
      # Checks contain only timestamps, PID and fixed labels. Read both
      # generations in order so rotation does not hide the previous checks.
      for _hf in "$LOGS/scheduler-heartbeat.jsonl.1" "$LOGS/scheduler-heartbeat.jsonl"; do
        [ ! -f "$_hf" ] || cat "$_hf" 2>/dev/null
      done | tail -n 4096
      echo ""
      echo "-------------------- recent operation logs (redacted) --------------------"
      # the per-op stdout/stderr holds a failure's real cause; strip the app-identifying
      # paths and package-shaped tokens, keep the error text.
      for _lf in $(ls -1t "$LOGS"/op-*.out 2>/dev/null | head -n 20); do
        [ -s "$_lf" ] || continue
        echo ""; echo "===== $(basename "$_lf")  $(stat -c '%y' "$_lf" 2>/dev/null) ====="
        tail -c 65536 "$_lf" | sed -E 's#/data/(data|user|user_de|media|app|misc_ce|misc_de|system)/[0-9]*/?[A-Za-z0-9._@+-]+#/data/\1/[app]#g; s#[a-z][a-z0-9_]*(\.[a-z0-9_]+){2,}#[app]#g'
      done
      echo ""
      echo "-------------------- recent progress snapshots (redacted) --------------------"
      for _pf in $(ls -1t "$LOGS"/progress-op-*.json 2>/dev/null | head -n 10); do
        echo "$(basename "$_pf"): $("$JQ" -c '
          if has("item") then .item="[item]" else . end |
          if has("cur") then .cur="[item]" else . end |
          if has("package") then .package="[app]" else . end |
          if has("path") then .path="[path]" else . end |
          if .failed | type=="array" then .failed |= map({code,index} | with_entries(select(.value!=null))) else . end |
          if has("plan") then .plan="[redacted]" else . end' "$_pf" 2>/dev/null)"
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
    j="$(args_json)"
    pkg="$(secret_out "$j" | "$JQ" -r '.package // empty' 2>/dev/null)"
    u="$(secret_out "$j" | "$JQ" -r '.user // 0' 2>/dev/null)"; case "$u" in ''|*[!0-9]*) u=0 ;; esac
    keep="$(secret_out "$j" | "$JQ" -r '.keep // 5' 2>/dev/null)"; case "$keep" in ''|*[!0-9]*) keep=5 ;; esac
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
