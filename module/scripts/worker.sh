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
#  Detached engine (setsid by helper.sh). Runs the backup/restore
#  pipeline as an independent root process and reports progress to
#  logs/progress-<opid>.json. Closing the WebUI does NOT stop it.
#
#  Modes: Full, Differential (tar), Snapshot (restic), Mirror (rclone/rsync). Items:
#  apk + data + data_de + obb + external + media, with SELinux/uid-gid/xattr/
#  mode preservation. Encryption via age. Destinations: local, rclone, restic,
#  Google Drive companion. Runtime permissions and AppOps are recorded only.
#  SSAID restore is opt-in; verify, dry-run and restore-test are supported.

d="${0%/*}"; [ "$d" = "$0" ] && d="."; MODDIR="$(cd "$d/.." 2>/dev/null && pwd || echo "${d%/*}")"
. "$MODDIR/scripts/common.sh"   # shared backend SSOT (STATE/BIN/PATH/JQ, jstr/ok/err/jget/cfg/valid_pkg, wrappers, sysmount + staging + ABX + audit_line)
umask 077
. "$MODDIR/scripts/restore.sh"
. "$MODDIR/scripts/apk.sh"
. "$MODDIR/scripts/flock.sh"
. "$MODDIR/scripts/snapshot-lock.sh"
. "$MODDIR/scripts/snapshot.sh"
. "$MODDIR/scripts/operations.sh"
. "$MODDIR/scripts/versions.sh"
. "$MODDIR/scripts/repository.sh"
. "$MODDIR/scripts/network.sh"
. "$MODDIR/scripts/vault.sh"
. "$MODDIR/scripts/payload.sh"

VERB="$1"; OPID="$2"
# Helper launches use a private pipe. Direct non-WebUI calls retain the
# legacy CLI syntax for local scripts.
if [ "$3" = --stdin ]; then ARGS_B64="$(cat)" || exit 1
else ARGS_B64="$3"; fi
case "$OPID" in ''|scheduler.loop|*[!A-Za-z0-9._-]*) exit 1 ;; esac
PROG="$LOGS/progress-$OPID.json"
EXIT_CODE=ERR_WORKER_DIED
BK_FAIL=""
# A cloud upload cut short (cancelled, killed, no server) leaves files that no list shows but that take up space.
# Each upload is noted here before it starts and the note goes away once it is settled, so only folders that this
# device began are ever removed, never an upload of another operation or another device.
RCLEFT="$STATE/rcleft"
rclone_left_add()  { mkdir -p "$RCLEFT" && printf '%s\n%s\n' "$OPID" "$1" > "$RCLEFT/$OPID.${PKG##*/}"; }
rclone_left_done() { rm -f "$RCLEFT/$OPID.${PKG##*/}"; }
# Detached: a cancel must not wait for the network. What cannot be reached stays noted for the end of the next operation.
rclone_left_sweep() {
  ls "$RCLEFT"/* >/dev/null 2>&1 || return 0
  ( trap - EXIT TERM INT HUP
    sleep 2   # the upload just stopped: let the server settle its last file
    # rclone keeps its own low-level retries here: Google Drive often answers "rate limit, try again"
    for _ln in "$RCLEFT"/*; do
      { read -r _lo; read -r _ld; } < "$_ln" || continue
      case "$_ld" in *..*) rm -f "$_ln"; continue ;; *:*vdbackup/?*/?*) : ;; *) rm -f "$_ln"; continue ;; esac
      [ "$_lo" != "$OPID" ] && op_live "$_lo" && continue
      _ll="$(exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" --contimeout 10s --timeout 30s --retries 2 lsf "$_ld" 2>/dev/null)"
      case "$?" in
        0) if printf '%s\n' "$_ll" | grep -qx manifest.json; then rm -f "$_ln"   # whole: it is a backup
           elif exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" --contimeout 10s --timeout 30s --retries 2 purge "$_ld" >/dev/null 2>&1; then
             rm -f "$_ln"; audit "removed an unfinished cloud upload: $_ld"; fi ;;
        3) rm -f "$_ln" ;;   # nothing there
        *) [ -n "$(find "$_ln" -mtime +30 2>/dev/null)" ] && rm -f "$_ln" ;;   # the remote may be gone for good
      esac
    done ) </dev/null >/dev/null 2>&1 &
}
cleanup() {
  trap '' TERM INT HUP
  # Preserve any explicit finish, including rich results (batch, dry run,
  # restore test). An early return or signal must also leave a terminal state.
  op_ended "$OPID" "$EXIT_CODE" >/dev/null
  if [ -n "$BK_FAIL" ]; then rm -rf "$BK_FAIL" 2>/dev/null; fi
  echo "vdbackup_$OPID" > /sys/power/wake_unlock 2>/dev/null || true
  relaunch_thawed
  # A shorter opid can prefix a sibling's (e.g. scheduled items -1 and -10).
  [ "${STAGING_READY:-}" = 1 ] && rm -rf "$STAGING/"*."$OPID" "$STAGING/"*."$OPID".* "$STAGING/.frz.$OPID".* 2>/dev/null
  _stage_free_all
  snapshot_lock_release
  op_forget "$OPID"
  [ -z "${RCLONE:-}" ] || rclone_left_sweep
}
# Bring back a quiesced app only for single operations, never each batch item.
relaunch_thawed() {
  [ -n "${_THAW:-}" ] || return 0
  [ "$(cfg .relaunch_apps)" = true ] && fw monkey -p "$_THAW" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  _THAW=""
}
trap cleanup EXIT
trap 'EXIT_CODE=ERR_CANCELLED; exit 143' TERM
trap 'exit 130' INT
trap 'exit 129' HUP
op_register "$OPID" || exit 1
# A delayed launch can outlive its starting marker. Never start work after
# the helper has already reported that launch as failed.
op_terminal "$PROG" && exit 1
private_staging || { EXIT_CODE=ERR_BACKUP; exit 1; }
STAGING_READY=1
# Best-effort protection from the low-memory killer and sleep while detached.
echo -1000 > /proc/$$/oom_score_adj 2>/dev/null || true
echo "vdbackup_$OPID" > /sys/power/wake_lock 2>/dev/null || true

# Secrets (remote credentials, the age keypair, the rclone config) live on CREDENTIAL-
# ENCRYPTED storage, locked until first unlock (BFU), NOT in /data/adb (device-encrypted,
# readable before first unlock). secrets_init MOVES any legacy secrets out of the DE tree
# permanently (historical installs kept them in /data/adb). See docs/SECURITY.md.
SECRETS=/data/misc_ce/0/vdbackup
. "$MODDIR/scripts/secrets.sh"
SECRETS_READY=0
secrets_init 2>/dev/null && SECRETS_READY=1
# restic shells out to rclone for rclone: repos; point it at the module config.
export RCLONE_CONFIG="$SECRETS/rclone.conf"
# Backups live on credential-encrypted, user-visible storage (/sdcard/VDBackup,
# per Android user), NOT in /data/adb (device-encrypted, readable before first
# unlock). BACKUPS is resolved per operation from the target user $U (see backup()).
backups_dir() { printf '/data/media/%s/VDBackup' "${1:-0}"; }
# version_begin allocates private work for both local and remote versions.
# Whether this backup keeps NO local copy (its data lives only at the destination). The user's
# .local_copy toggle governs it: true keeps a local copy always; otherwise a backup is remote-only on
# destinations that can be listed and restored on their own, Telegram (the channel is the index), an
# rclone remote (listed/pulled/deleted via rclone-list/-pull/-delete) and a non-default local dir (the
# dir is the store). gdrive has rclone-style remote ops (gdrive-list/-pull/-delete) but they are NOT
# yet verified on-device, so gdrive deliberately stays keep-local (absent from the case) until proven;
# to enable gdrive remote-only after a real end-to-end test, add `gdrive` to the telegram|rclone case.
remote_only() {
  [ "$(cfg .local_copy)" = true ] && return 1
  case "$DTYPE" in
    telegram|rclone) return 0 ;;
    local) [ -n "$DPATH" ] && [ "$DPATH" != "$BACKUPS" ] && return 0 ;;
  esac
  return 1
}

CLOUD="$STATE/bin"                 # on-demand cloud binaries (rclone/restic), fetched + sha256-verified
CLOUD_MANIFEST="$MODDIR/etc/cloud_addons.json"
# common.sh resolved BIN and put it first on PATH/LD_LIBRARY_PATH; prepend the on-demand cloud-addon dir too.
export PATH="$BIN:$CLOUD:$PATH"
export LD_LIBRARY_PATH="$BIN/lib:$CLOUD/lib:${LD_LIBRARY_PATH:-}"

# Reading, editing and writing back a system XML is one step: two operations at once would each write their
# own copy and the last would drop the other's change. The lock is shared with the other tools that edit
# packages.xml.
PXLOCK=/data/adb/.vdpkgxml.lock
_xml_lock() { _lock_take "$PXLOCK" 375; }   # up to 75 s
_xml_unlock() { _lock_free "$PXLOCK"; }
xml_locked() {   # same arguments and result as xml_edit
  _xml_lock || { audit "xml lock busy: $1"; return 1; }
  xml_edit "$@"; _xlr=$?; _xml_unlock; return "$_xlr"
}
# ABX-aware system-XML editing (is_abx / abx_to_xml / xml_to_abx / xml_edit) comes from common.sh.

ssaid_restore() {
  _p="$1"; _u="$2"; _val="$3"
  _pq="$(printf '%s' "$_p" | sed 's/[.]/\\./g')"   # package used as a grep/sed PATTERN: escape the dots so a name like com.x.y matches literally, not as a wildcard
  _f="/data/system/users/$_u/settings_ssaid.xml"; [ -f "$_f" ] || { audit "ssaid no file $_p"; return 0; }
  _sse() {  # <in-xml> <out-xml>: normalize to one <setting/> per line (the standalone converter may
    # emit one long line), then update-or-insert this package's value so the per-package edit can
    # never touch a neighbour's value.
    _stag="$(grep -o '<settings[^>]*>' "$1" | head -1)"; [ -n "$_stag" ] || _stag='<settings version="-1">'
    grep -o '<setting [^>]*>' "$1" | sed -E 's@ */?>$@ />@' > "$1.body"
    _old="$(grep "package=\"$_pq\"" "$1.body" | grep -o 'value="[0-9a-fA-F]*"' | head -1 | sed 's/value="//;s/"//')"
    if grep -q "package=\"$_pq\"" "$1.body"; then
      sed -i -E "/package=\"$_pq\"/ s/value=\"[0-9a-fA-F]+\"/value=\"$_val\"/" "$1.body"
    else
      _uid="$(stat -c %u "/data/user/$_u/$_p" 2>/dev/null)"; case "$_uid" in ''|*[!0-9]*) rm -f "$1.body"; return 1 ;; esac
      _nid="$(grep -o 'id="[0-9]*"' "$1.body" | grep -o '[0-9]*' | sort -n | tail -1)"; _nid=$(( ${_nid:-0} + 1 ))
      printf '<setting id="%s" name="%s" value="%s" package="%s" defaultValue="%s" defaultSysSet="true" tag="null" />\n' \
        "$_nid" "$_uid" "$_val" "$_p" "$_val" >> "$1.body"
    fi
    # Android 17 may write a second root element after </settings> (<namespaceHashes />): keep it. Pure
    # shell on purpose: older devices ship an awk that only honours the first character of RS.
    _tail="$(cat "$1")"; case "$_tail" in *'</settings>'*) _tail="${_tail##*</settings>}" ;; *) _tail="" ;; esac
    { printf "<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>\n%s\n" "$_stag"; cat "$1.body"; printf '</settings>'; printf '%s\n' "$_tail"; } > "$2"
    rm -f "$1.body"
  }
  _ssv() {  # <chk-xml>: the target package must carry the new value after the ABX round trip
    grep -o '<setting [^>]*>' "$1" 2>/dev/null | grep "package=\"$_pq\"" | grep -q "value=\"$_val\""
  }
  if xml_locked "$_f" _sse '<setting ' _ssv "$STATE/ssaid_backups"; then
    audit "ssaid restored $_p old=${_old:-none} new=$_val backup=$XMLEDIT_BAK (applies after reboot)"
  else audit "ssaid restore skipped or failed, live untouched $_p"; fi
}

# Per-app network policy (opt-in). Some ROMs (LineageOS and derivatives) store a per-app
# "deny network" toggle as a <uid-policy uid=.. policy=..> entry in /data/system/netpolicy.xml
# (ABX), keyed by uid, not an AppOp, so it is not carried by the permission/appops path.
# On restore the app gets a fresh uid, so the captured policy is written for the
# NEW uid: decode the ABX, update-or-insert the uid-policy, verify a round-trip, back up the
# live file byte-exact, then overwrite. Applies after reboot (the service caches it).
netpolicy_restore() {   # <pkg> <user> <policy-int>
  _p="$1"; _u="$2"; _pol="$3"
  case "$_pol" in ''|*[!0-9]*|0) return 0 ;; esac   # nothing to restore for no/zero policy
  _nuid="$(stat -c %u "/data/user/$_u/$_p" 2>/dev/null)"; case "$_nuid" in ''|*[!0-9]*) audit "netpolicy no uid $_p"; return 0 ;; esac
  # Preferred: apply the policy through NetworkPolicyManager (setUidPolicy), which applies it
  # live and persists it itself. Editing netpolicy.xml behind the running service is unreliable
  #, NPMS rewrites that file, so the offline edit never took even after a reboot.
  # The XML path below stays as a fallback for ROMs where the framework call is unavailable.
  if [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
    _hr="$(LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" \
        /system/bin ru.vd171.vdbackup.Helper netpolicy-set "$_nuid" "$_pol" 2>/dev/null)"
    case "$_hr" in *'"ok":true'*) audit "netpolicy restored via framework $_p uid=$_nuid policy=$_pol resp=$_hr"; return 0 ;; esac
    audit "netpolicy framework did not stick ($_hr), falling back to xml $_p"
  fi
  _f=/data/system/netpolicy.xml; [ -f "$_f" ] || { audit "netpolicy no file $_p"; return 0; }
  _npe() {  # <in-xml> <out-xml>: update the uid-policy in place, or insert it (nested </policy-list>
    # style, or flat self-closed <policy-list/> as on A17/Infinity-X where entries are siblings).
    if grep -q "<uid-policy uid=\"$_nuid\"" "$1"; then
      sed -E "s@(<uid-policy uid=\"$_nuid\" policy=)\"[0-9]+\"@\1\"$_pol\"@" "$1" > "$2"
    elif grep -q '</policy-list>' "$1"; then
      sed "s@</policy-list>@<uid-policy uid=\"$_nuid\" policy=\"$_pol\" />\n</policy-list>@" "$1" > "$2"
    elif grep -q '<policy-list' "$1"; then
      sed "s@\(<policy-list[^>]*>\)@\1\n<uid-policy uid=\"$_nuid\" policy=\"$_pol\" />@" "$1" > "$2"
    else return 1; fi
  }
  _npv() { grep -q "<uid-policy uid=\"$_nuid\" policy=\"$_pol\"" "$1"; }
  if xml_locked "$_f" _npe '<uid-policy ' _npv "$STATE/netpolicy_backups"; then
    audit "netpolicy restored $_p uid=$_nuid policy=$_pol backup=$XMLEDIT_BAK (applies after reboot)"
  else audit "netpolicy fallback skipped or failed, live untouched $_p"; fi
}

# enter the init mount namespace (correct view under Magisk)
# exec_ns (init mount-ns) and fw (framework tools: clean env + system-only PATH) come from common.sh.

# prefer bundled binaries, fall back to whatever the ROM provides
bin_or() { if [ -x "$BIN/$1" ]; then echo "$BIN/$1"; elif [ -x "$CLOUD/$1" ]; then echo "$CLOUD/$1"; else echo "$1"; fi; }
TAR="$(bin_or tar)"; ZSTD="$(bin_or zstd)"; JQ="$(bin_or jq)"
GZIP="$(bin_or gzip)"; RCLONE="$(bin_or rclone)"; RSYNC="$(bin_or rsync)"; RESTIC="$(bin_or restic)"
SQLITE="$(bin_or sqlite3)"; CURL="$(bin_or curl)"

# KeyStore/KeyMint backend signature. Apps keep secrets (logins) behind an Android KeyStore key;
# modules like TEESimulator, OhMyKeymint and TrickyStore (hack mode) REPLACE the KeyMint/Keystore
# HAL, i.e. the root that wraps those keys. Switching the active backend invalidates every key minted
# under the previous one (INVALID_KEY_BLOB), so a backup records this signature and restore warns if
# it changed. Best-effort: names + versions of the backends present ("stock" if none). The keystore2
# km_uuid does NOT reveal the switch (all present as the default KeyMint), so module presence is used.
keystore_backend() {
  _kb=""
  [ -d /data/adb/modules/teesim ] && [ ! -f /data/adb/modules/teesim/disable ] \
    && _kb="teesim:$(sed -n 's/^versionCode=//p' /data/adb/modules/teesim/module.prop 2>/dev/null)"
  { [ -d /data/adb/tricky_store ] || [ -d /data/adb/modules/tricky_store ]; } && _kb="${_kb:+$_kb+}trickystore"
  { [ -e /data/misc/keystore/omk/config.toml ] || [ -d /data/adb/modules/omk ]; } && _kb="${_kb:+$_kb+}omk"
  [ -n "$_kb" ] || _kb=stock
  printf '%s' "$_kb"
}
# Does an app uid own any Android KeyStore key? Catches native apps whose KeyStore-backed secrets
# leave no shared_prefs marker. Read-only (immutable) query of the keystore2 db; app uids only.
uid_has_keystore_keys() {   # <uid>
  case "$1" in ''|*[!0-9]*) return 1 ;; esac
  [ "$1" -ge 10000 ] 2>/dev/null || return 1
  [ -f /data/misc/keystore/persistent.sqlite ] && [ -x "$SQLITE" ] || return 1
  _ksn="$("$SQLITE" "file:/data/misc/keystore/persistent.sqlite?immutable=1" \
    "SELECT count(*) FROM keyentry WHERE domain=0 AND namespace=$1;" 2>/dev/null)"
  case "$_ksn" in ''|0) return 1 ;; *) return 0 ;; esac
}

# Android's /system/bin/sh (mksh) does 32-bit integer arithmetic in BOTH $(( ))
# and test's -gt/-lt, so byte values over ~2 GB overflow (free space, app sizes)
# and the space guards misfire. jq is 64-bit: use it for the KiB->byte multiply,
# the running sums, and the comparisons. nmul: KiB*1024. nsum: a+b. ngt: a>b.
nmul() { case "${1:-}" in ''|*[!0-9]*) echo 0; return ;; esac; "$JQ" -n "$1 * 1024"; }
nsum() { "$JQ" -n "${1:-0} + ${2:-0}" 2>/dev/null || echo 0; }
ngt()  { [ "$("$JQ" -n "(${1:-0}) > (${2:-0})" 2>/dev/null)" = true ]; }

# pick tar flags by implementation: GNU tar does xattr/acl/caps + selinux; toybox
# tar does modes/owner + --selinux (labels) but not per-file xattr/caps.
TARHELP="$("$TAR" --help 2>&1)"
if   echo "$TARHELP" | grep -q -- '--xattrs';  then TARC="--acls --xattrs --selinux -p"   # GNU tar (captures user.*/security.* + selinux)
elif echo "$TARHELP" | grep -q -- '--selinux'; then TARC="-p --selinux"; TOYTAR=1                            # toybox tar: without -p the umask would cut the restored modes
else TARC="-p"; fi
NAN=""
# GNU tar supports the incremental indices used by local and rclone full
# backups. Keep ordinary full backups working on tar builds without them.
SNAR_OK=0; echo "$TARHELP" | grep -q -- '--listed-incremental' && SNAR_OK=1
TARX="$TARC $NAN"

ARGS="$(secret_out "$ARGS_B64" | base64 -d 2>/dev/null)" || { EXIT_CODE=ERR_INVALID_ARGS; exit 1; }
unset ARGS_B64

# jstr/jget/cfg/valid_pkg come from common.sh (shared backend SSOT)
# progx: progress with optional rich fields (speed/ETA/N-of-M/current item) for the
# WebUI. The first five JSON fields (opid/percent/phase/item/done) are unchanged; rate/
# eta/n/of/cur are extra and optional (empty string / 0 = unknown).
# progx <percent> <phase> <item> <rate> <eta> <n> <of> <cur>
progx() {
  # in a batch the n/of/cur fields carry the app position (app i of N), overriding the
  # per-op extras, so the UI shows overall progress while one worker drives the whole list.
  if [ "${IN_BATCH:-0}" = 1 ]; then
    _pct="$1"
    if [ -n "${CLOUD_STEP:-}" ]; then
      # A pull and its restore share one slot. Snapshot restores use the
      # entire slot. Reserve 100% for the terminal result of the whole job.
      case "$CLOUD_STEP" in
        pull) _pct=$((_pct / 2)) ;;
        restore) [ "$_pct" -ge 5 ] || _pct=5; _pct=$((50 + _pct / 2)) ;;
      esac
      _pct=$(((100 * (BATCH_I - 1) + _pct) / BATCH_N))
      [ "$_pct" -ge 2 ] || _pct=2
      [ "$_pct" -lt 100 ] || _pct=99
    fi
    set -- "$_pct" "$2" "$3" "$4" "${BATCH_ETA:-}" "${BATCH_I:-0}" "${BATCH_N:-0}" "${BATCH_CUR:-}"
  fi
  _pxn="$6"; case "$_pxn" in ''|*[!0-9]*) _pxn=0 ;; esac
  _pxo="$7"; case "$_pxo" in ''|*[!0-9]*) _pxo=0 ;; esac
  printf '{"opid":"%s","percent":%s,"phase":"%s","item":"%s","done":false,"rate":"%s","eta":"%s","n":%s,"of":%s,"cur":"%s"}\n' \
    "$OPID" "$1" "$(jstr "$2")" "$(jstr "$3")" "$(jstr "$4")" "$(jstr "$5")" "$_pxn" "$_pxo" "$(jstr "$8")" > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"; }
prog() {  # prog <percent> <phase> <item> (back-compat: no rich extras)
  progx "$1" "$2" "$3" "" "" 0 0 ""; }
# Batch ETA: an EMA of per-app wall time x the apps left, formatted as a short duration for
# the eta field (only meaningful in a batch; local single ops leave eta empty). jq keeps the
# math 64-bit/float-safe on mksh, matching the nsum/ngt pattern.
_fmt_dur() { _s="${1:-}"; case "$_s" in ''|*[!0-9]*) echo ""; return ;; esac
  if [ "$_s" -ge 3600 ]; then echo "$((_s/3600))h$(((_s%3600)/60))m"
  elif [ "$_s" -ge 60 ]; then echo "$((_s/60))m$((_s%60))s"; else echo "${_s}s"; fi; }
_batch_eta() { _d="${1:-0}"; case "$_d" in ''|*[!0-9]*) _d=0 ;; esac
  _ema="$("$JQ" -n --argjson p "${_ema:-0}" --argjson x "$_d" 'if $p<=0 then $x else ((0.4*$x)+(0.6*$p)) end' 2>/dev/null)"; case "$_ema" in ''|null) _ema=0 ;; esac
  _rem=$(( ${BATCH_N:-0} - ${BATCH_I:-0} )); [ "$_rem" -ge 0 ] || _rem=0
  _es="$("$JQ" -n --argjson e "${_ema:-0}" --argjson r "$_rem" '($e*$r)|floor' 2>/dev/null)"; case "$_es" in ''|null|*[!0-9]*) _es=0 ;; esac
  BATCH_ETA="$(_fmt_dur "$_es")"; }
finish() { # finish <ok> <code>; inside a batch it records the per-app result instead of
  # writing the terminal state, so one app's end does not end the whole batch op.
  if [ "${IN_BATCH:-0}" = 1 ]; then LAST_OK="$1"; LAST_CODE="$2"; LAST_WARN="${3:-}"; return 0; fi
  # optional $3 = a non-fatal warning code the UI shows alongside a successful finish.
  if [ "$2" = ERR_BACKUP_APK ] && [ -n "$APK_ERROR" ]; then
    printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":false,"code":"%s",%s}\n' \
      "$OPID" "$2" "$APK_ERROR" > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
  elif [ -n "${3:-}" ]; then
    printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":%s,"code":"%s","warn":"%s"}\n' \
      "$OPID" "$1" "$2" "$3" > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
  else
    printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":%s,"code":"%s"}\n' \
      "$OPID" "$1" "$2" > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
  fi; }
audit() { audit_line "$(printf '"op":"%s","opid":"%s","detail":"%s"' "$VERB" "$OPID" "$(jstr "$1")")"; }   # VB wrapper over common.sh audit_line (stamps ts + appends)

# localized notification strings (21 languages); English is the fallback.
[ -f "$MODDIR/etc/notify.sh" ] && . "$MODDIR/etc/notify.sh"
[ -f "$MODDIR/etc/curl-ca.sh" ] && . "$MODDIR/etc/curl-ca.sh"

# Resolve a package name to its localized app label (dex helper, same call as
# do_backup); memoized per process so the start/done pair spawns app_process once.
# Empty when unresolved or the dex is absent, so the caller keeps the package name.
notify_label() {
  case "$_NOTIFY_LBL_PKG" in "$1") printf '%s' "$_NOTIFY_LBL_VAL"; return 0 ;; esac
  _nlv=""
  [ -f "$MODDIR/etc/vdbackup_helper.dex" ] && _nlv="$(LD_LIBRARY_PATH= app_process \
      -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" /system/bin \
      ru.vd171.vdbackup.Helper label "$1" "${U:-0}" 2>/dev/null | "$JQ" -r '.label // empty' 2>/dev/null)"
  _NOTIFY_LBL_PKG="$1"; _NOTIFY_LBL_VAL="$_nlv"; printf '%s' "$_nlv"
}

# Android notification from root (no companion). notify <key> <name>; key is one of
# backup_start|backup_done|verify_failed|restore_start|restore_done. Language from cfg .language.
# A package-like name (special/path/adb have no dot) is shown as its real app label.
notify() {
  _nl="$(cfg .language)"
  # "auto" follows the system language, like the WebUI
  case "$_nl" in ""|null|auto) _nl="$(getprop persist.sys.locale)"; [ -n "$_nl" ] || _nl="$(getprop ro.product.locale)"; _nl="${_nl%%[-_]*}" ;; esac
  _nn="$2"; case "$_nn" in *.*) _lbl="$(notify_label "$_nn")"; [ -n "$_lbl" ] && _nn="$_lbl" ;; esac
  if [ "$1" = verify_failed ]; then
    case "$_nl" in [a-z][a-z]) ;; *) _nl=en ;; esac
    _nm="$("$JQ" -r '.msg_err_verify // empty' "$MODDIR/webroot/lang/$_nl.json" 2>/dev/null)"
    _nm="${_nm:-Verification failed} (restic check, $_nn)"
  elif command -v vdb_notify_msg >/dev/null 2>&1; then _nm="$(vdb_notify_msg "$_nl" "$1" "$_nn")"; else _nm="$_nn"; fi
  fw cmd notification post -t "VDBackup" "vdbackup_$OPID" "$_nm" >/dev/null 2>&1 && return 0
  [ -f "$MODDIR/etc/vdbackup_helper.dex" ] && LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" \
      /system/bin ru.vd171.vdbackup.Helper notify "VDBackup" "$_nm" >/dev/null 2>&1; }


# net_guard: enforce the user's network_policy before a cloud transfer. On a
# violation it finishes the op with ERR_NET_POLICY and returns 1 (caller: || return).
net_guard() {
  _pol="$(cfg .network_policy)"
  # "off": the user disabled network transfers entirely, block every cloud op regardless of
  # the active transport. wifi/mobile gate by transport; anything else = unrestricted.
  case "$_pol" in
    off) audit "network policy OFF: cloud transfer blocked $PKG"; finish false ERR_NET_POLICY; return 1 ;;
    wifi|mobile) ;;
    *) return 0 ;;
  esac
  _tr="$(net_transport)"
  [ "$_tr" = "$_pol" ] && return 0
  audit "network policy block need=$_pol have=$_tr $PKG"
  finish false ERR_NET_POLICY
  return 1
}

# force-stop the target app for a consistent snapshot, but NEVER the Drive
# companion (could be mid-upload) or the framework itself.
freeze() {
  case "$1" in ru.vd171.vdbackup|android|system|"") return 0 ;; esac
  # Only quiesce an app that is actually running: a stopped app's data is already at rest.
  # ROBUSTNESS: a process wedged in uninterruptible (D) state anywhere on the device makes a
  # pidof (/proc cmdline scan) block for good, and a D-state read ignores signals, so `timeout`
  # is powerless. Run the running-check DETACHED and give up after ~8s: a hung check must never
  # hang the whole backup. On give-up, proceed as if the app could not be quiesced (back it up
  # live), exactly like the active-VPN path below. The abandoned pidof lingers until reboot;
  # harmless. On a healthy device the file appears at once, so there is no added latency.
  _frzf="$STATE/staging/.frz.$OPID.$1"; rm -f "$_frzf" "$_frzf.t"; mkdir -p "$STATE/staging" 2>/dev/null
  ( pidof "$1" > "$_frzf.t" 2>/dev/null; mv -f "$_frzf.t" "$_frzf" 2>/dev/null ) & _frzp=$!
  _frzw=0; while [ ! -f "$_frzf" ] && kill -0 "$_frzp" 2>/dev/null; do sleep 0.2; _frzw=$((_frzw + 1)); [ "$_frzw" -ge 40 ] && break; done
  if [ ! -f "$_frzf" ]; then kill -9 "$_frzp" 2>/dev/null; rm -f "$_frzf.t"; audit "quiesce: running-check timed out for $1 (wedged /proc?), backing up live"; return 0; fi
  _frzr="$(cat "$_frzf" 2>/dev/null)"; rm -f "$_frzf"
  [ -n "$_frzr" ] || return 0
  # Never kill the ACTIVE VPN: killing the process that owns a live tun tears down the device's
  # routing and can wedge networking for the rest of the batch. Only when a tun/ppp link is
  # actually UP (a VPN is routing) do we check whether THIS app is a VpnService; if so, back up
  # its (static) data live instead, no kill, no teardown. The `ip` check is cheap and local, so
  # the dumpsys only runs in the rare case a VPN is up.
  if ip -o link show 2>/dev/null | grep -E ': (tun|ppp)[0-9]' | grep -q 'UP'; then
    if fw dumpsys package "$1" 2>/dev/null | grep -q 'permission android.permission.BIND_VPN_SERVICE'; then
      audit "quiesce: not killing active-VPN app $1 (tun up), backing up live"; return 0
    fi
  fi
  # Quiesce by SIGKILLing the app's own processes directly, a kernel syscall, NOT
  # `am force-stop`. Every `am`/`cmd activity force-stop` is an ActivityManager binder
  # transaction, and ~100-120 of them in a bulk backup exhaust the binder/transaction buffer
  # ("Failure calling service activity: Failed transaction (2147483646)"), which failed the
  # rest of the batch and left the run hung. Limiting force-stop to running apps
  # only still moves the wall to ~120, the AMS call itself is the problem. kill makes
  # ZERO AMS calls, so it scales to any number of apps. Kill every process of the app's uid
  # (the main process AND its :sub-processes, which a `pidof` comm match alone would miss).
  # Only for an app uid: a system app can share uid 1000 with system_server, and killing that
  # whole uid soft-reboots the phone, so a system-range uid falls back to the pidof match (which
  # only hits the named app's processes). Android uid = userId*100000 + appId; appId >= 10000 is
  # a real app. Read the per-user data dir so the right user's app is measured.
  _THAW="$1"   # a running app is being quiesced; cleanup() relaunches it if the toggle is on
  _fu="$(stat -c %u "/data/user/${U:-0}/$1" 2>/dev/null)"
  case "$_fu" in ''|*[!0-9]*) _fu=0 ;; esac
  if [ $(( _fu % 100000 )) -lt 10000 ]; then kill -9 $(pidof "$1" 2>/dev/null) 2>/dev/null || true; return 0; fi
  for _fd in /proc/[0-9]*; do
    [ "$(stat -c %u "$_fd" 2>/dev/null)" = "$_fu" ] && kill -9 "${_fd##*/}" 2>/dev/null
  done
  return 0
}
PM_FLAGS=""
pm_install_flags() {
  if [ -z "$PM_FLAGS" ]; then
    PM_FLAGS="-r -t -d"
    fw pm install-create --help 2>&1 | grep -q 'bypass-low-target-sdk-block' \
      && PM_FLAGS="$PM_FLAGS --bypass-low-target-sdk-block"
  fi
  printf '%s' "$PM_FLAGS"
}
pm_installer() {   # <pkg> <user>; the installer as the package list tells it (Android 11 leaves it out of dumpsys package)
  _pie="$(printf '%s' "$1" | sed 's/\./\\./g')"
  _pi="$(fw pm list packages --user "$2" -i "$1" 2>/dev/null | sed -n "s/^package:$_pie  *installer=\([^ ]*\).*/\1/p" | head -1)"
  case "$_pi" in null) ;; *) printf '%s' "$_pi" ;; esac
}
# Install-source attribution for a (re)installed APK, applied AT INSTALL TIME via
# install-create -i (pm set-installer is rejected for uid 0, so it must be the session
# installer). Default spoofs the source to the Play Store, because most apps and
# attestation read installerPackageName and a restored app otherwise looks sideloaded.
# Toggle: per-op arg .spoof_installer overrides cfg .spoof_installer (default true).
# When spoofing is off, fall back to the captured installer ($1) for fidelity; when that
# is empty too, no -i (honest sideload). NOTE: initiatingPackageName (the session creator,
# always the shell here) and originatingPackageName are NOT forgeable through pm.
installer_flag() {   # <captured-installer>; echoes "-i <pkg>" or nothing
  _sp="$(jget "$ARGS" '.spoof_installer')"
  case "$_sp" in true|false) ;; *) _sp="$(cfg .spoof_installer)"; case "$_sp" in true|false) ;; *) _sp=true ;; esac ;; esac
  if [ "$_sp" = true ]; then
    _ip="$(cfg .spoof_installer_pkg)"; { [ -z "$_ip" ] || [ "$_ip" = null ]; } && _ip=com.android.vending
    valid_pkg "$_ip" && printf '%s' "-i $_ip"; return
  fi
  valid_pkg "$1" && printf '%s' "-i $1"
}
# After install (+ any spoof) read the LIVE install source back and record it, so the
# activity log shows what actually stuck, and warn if the spoof did not take (Swift
# Backup verifies getInstallSourceInfo the same way). Audit-only, never fails the restore.
verify_install_source() {
  _ivs="$(fw dumpsys package "$PKG" 2>/dev/null)"
  _inst="$(printf '%s' "$_ivs" | sed -n 's/.*installerPackageName=\([^ ,}]*\).*/\1/p' | head -1)"
  _init="$(printf '%s' "$_ivs" | sed -n 's/.*[iI]nitiatingPackageName=\([^ ,}]*\).*/\1/p' | head -1)"
  case "$_inst" in null|"") _inst="$(pm_installer "$PKG" "$U")" ;; esac
  audit "install-source $PKG: installer=${_inst:-none} initiating=${_init:-none}"
  _vsp="$(jget "$ARGS" '.spoof_installer')"; case "$_vsp" in true|false) ;; *) _vsp="$(cfg .spoof_installer)"; case "$_vsp" in true|false) ;; *) _vsp=true ;; esac ;; esac
  if [ "$_vsp" = true ]; then
    _vw="$(cfg .spoof_installer_pkg)"; { [ -z "$_vw" ] || [ "$_vw" = null ]; } && _vw=com.android.vending
    [ "$_inst" = "$_vw" ] || audit "install-source WARN $PKG: installer=${_inst:-none} expected=$_vw (spoof did not stick)"
  fi
}
# Set or clear an app's install source in /data/system/packages.xml for an app that is
# ALREADY installed (no reinstall, and pm set-installer is refused for uid 0). Reuses
# the ssaid/netpolicy xml_edit safety: decode (ABX) -> edit ONLY the target package's
# opening tag -> re-encode -> round-trip validate -> byte-exact backup (never
# auto-removed) -> atomic swap preserving owner/mode/context. Applies after the next
# reboot (PM caches packages.xml). Any failure leaves the live file untouched. Returns
# 0 only when the live file was actually swapped.
#   clear: look like a genuine system app. Preinstalled apps carry no installer,
#          installInitiator, installOriginator or installerUid, only packageSource="0";
#          a store installer on a system-mounted app is a stealth tell, so a system app
#          is cleared to match the real ones.
#   store: look store-installed: installer and installInitiator set to the store package,
#          packageSource="0". Strips any prior values first, so it works whether or not
#          the attributes were already present.
# Audits the old source and the new one and records the backup path for rollback.
install_source_set() {   # <pkg> <clear|store> [installer-pkg]
  _p="$1"; _ism="$2"; _iip="${3:-com.android.vending}"; _f=/data/system/packages.xml
  _pq="$(printf '%s' "$_p" | sed 's/[.]/\\./g')"   # package used as a grep/sed PATTERN: escape the dots so the name matches literally, not as a wildcard
  valid_pkg "$_iip" || _iip=com.android.vending   # a crafted installer value (&, /, ") must never reach the sed replacement
  [ -f "$_f" ] || { audit "install-source no packages.xml $_p"; return 1; }
  _isold=""
  _ise() {  # <in-xml> <out-xml>: capture the old source, then set or clear it
    grep -q "<package name=\"$_pq\" " "$1" || return 1
    _isold="$(grep -oE "<package name=\"$_pq\"[^>]*" "$1" | head -1 | grep -oE '(installer|installInitiator|installOriginator)="[^"]*"' | tr '\n' ' ')"
    # strip the source attributes, then insert the wanted ones fresh after the package
    # name, so the edit is correct whether or not the attribute was already present
    # (an absent packageSource must still become "0", not stay missing).
    if [ "$_ism" = clear ]; then
      sed "/<package name=\"$_pq\" /{s/ installer=\"[^\"]*\"//; s/ installInitiator=\"[^\"]*\"//; s/ installOriginator=\"[^\"]*\"//; s/ installerUid=\"[^\"]*\"//; s/ packageSource=\"[^\"]*\"//; s/<package name=\"$_pq\" /<package name=\"$_p\" packageSource=\"0\" /;}" "$1" > "$2" 2>/dev/null
    else
      sed "/<package name=\"$_pq\" /{s/ installer=\"[^\"]*\"//; s/ installInitiator=\"[^\"]*\"//; s/ installOriginator=\"[^\"]*\"//; s/ installerUid=\"[^\"]*\"//; s/ packageSource=\"[^\"]*\"//; s/<package name=\"$_pq\" /<package name=\"$_p\" installer=\"$_iip\" installInitiator=\"$_iip\" packageSource=\"0\" /;}" "$1" > "$2" 2>/dev/null
    fi
  }
  _isv() {  # <chk-xml>: the edit must survive the ABX round trip
    if [ "$_ism" = clear ]; then
      ! grep "<package name=\"$_pq\" " "$1" | grep -qE '(installer|installInitiator|installOriginator|installerUid)="'
    else
      grep "<package name=\"$_pq\" " "$1" | grep -q "installer=\"$_iip\"" \
        && grep "<package name=\"$_pq\" " "$1" | grep -q "installInitiator=\"$_iip\""
    fi
  }
  if xml_locked "$_f" _ise '<package name=' _isv "$STATE/pkgxml_backups"; then
    _isnew="$([ "$_ism" = clear ] && echo 'cleared (system-like)' || echo "installer=$_iip installInitiator=$_iip")"
    printf '{"ts":"%s","op":"install-source","opid":"%s","detail":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "${OPID:-cli}" \
      "$(jstr "$_p mode=$_ism old=[${_isold:-none}] new=$_isnew backup=$XMLEDIT_BAK (applies after reboot)")" >> "$LOGS/audit.jsonl"
    return 0
  fi
  audit "install-source $_ism failed, live untouched $_p"; return 1
}
# Restore path: make a restored app look store-installed. Thin wrapper over
# install_source_set store, which now also sets installerPackageName, so there is no
# residue when the installer applied at install time differs from the spoof target.
deep_spoof_installer() {   # <pkg> <installer-pkg>
  install_source_set "$1" store "$2"
}
# Leave global installer verification policy under Android control.
# wait for the freshly installed app's data dir to exist before chown (it may lag
# a moment after install-commit; without this the chown is silently skipped).
# Wait for the package manager to (re)create an app's data dir after install, so the live uid and
# SELinux context can be read before we chown the restored tree onto it. A large app on a slow
# device can take well over 5s; 15s avoids a race that left LIVEU=0 and the data root-owned and
# unreadable by the app. Returns 1 if the dir never appears, so callers can tell.
wait_datadir() { _w=0; while [ "$_w" -lt 75 ]; do [ -d "$1" ] && return 0; exec_ns sleep 0.2 2>/dev/null; _w=$((_w+1)); done; return 1; }
# Re-map ownership + SELinux label of a restored tree onto the freshly installed app.
# Uses LIVEU/LIVEG/LIVECTX captured from the fresh install by the caller.
#  - internal data (data/data_de): chown to the live uid/gid, then chcon the live context
#    so THIS install's per-app MCS categories land on every file. restorecon only applies
#    the base file_contexts label and does not recompute those categories on some ROMs, so
#    the backup's stale categories would persist and the app gets EACCES on its own data.
#  - external trees (external/obb/media on the emulated volume): the app reaches them via
#    FUSE, which enforces uid/gid, so the backup's OLD uid must be remapped or the app
#    cannot read its own files. Group differs per tree: Android/data=ext_data_rw(1078),
#    Android/obb=ext_obb_rw(1079), Android/media=media_rw(1023). Their context carries no
#    access-blocking category, so restorecon re-derives it portably.
remap_restored() {   # <type> <target>
  case "$1" in
    data|data_de)
      [ "${LIVEU:-0}" != 0 ] && exec_ns chown -hR "$LIVEU:$LIVEG" "$2" 2>/dev/null || return 1
      case "$LIVECTX" in
        *:object_r:*:c[0-9]*) exec_ns chcon -R "$LIVECTX" "$2" 2>/dev/null || exec_ns restorecon -R "$2" 2>/dev/null ;;
        *) exec_ns restorecon -R "$2" 2>/dev/null ;;
      esac ;;
    external|obb|media)
      case "$1" in external) _eg=1078 ;; obb) _eg=1079 ;; *) _eg=1023 ;; esac
      [ "${LIVEU:-0}" != 0 ] && exec_ns chown -hR "$LIVEU:$_eg" "$2" 2>/dev/null || return 1
      exec_ns restorecon -R "$2" 2>/dev/null ;;
    *) exec_ns restorecon -R "$2" 2>/dev/null ;;
  esac
}

# Capture the framework state a reinstall resets (runtime permissions, AppOps, Doze
# exemption, notification-listener + accessibility grants, disabled flag, installer) as
# a JSON object shaped like the manifest's .permissions + .package. The Full backup
# embeds the same fields inline in its manifest. Snapshot and Mirror write this to
# meta.json. Keep their informational fields in sync across the three formats.
fwstate_capture() {   # echoes JSON on stdout; uses $PKG $U
  _df="$STATE/staging/fwdump.$OPID"; fw dumpsys package "$PKG" > "$_df" 2>/dev/null
  _fperms="$(sed -n '/^Packages:/,/^[^ ]/p' "$_df" | sed -n "/^ *User $U:/,/^ *User [0-9]/p" | sed -n '/runtime permissions:/,/^$/p' | grep 'granted=' | while IFS= read -r ln; do
      nm="${ln%%:*}"; nm="$(printf '%s' "$nm" | tr -d ' \t')"
      case "$ln" in *granted=true*) g=true ;; *) g=false ;; esac
      [ -n "$nm" ] && printf '%s\t%s\n' "$nm" "$g"
    done)"
  _fpj="$(printf '%s\n' "$_fperms" | "$JQ" -R -s 'split("\n")|map(select(length>0)|split("\t")|{name:.[0],granted:(.[1]=="true")})')"; [ -n "$_fpj" ] || _fpj='[]'
  _faoj="$(fw cmd appops get --user "$U" "$PKG" 2>/dev/null | "$JQ" -R -s '
      split("\n")|map(select(test(": "))
        |{op:(.|sub("^ +";"")|split(":")[0]|sub("^MIUIOP\\((?<n>[0-9]+)\\)$";.n)), mode:(.|split(": ")[1]|split(";")[0])}
        |select(.op|test("^([A-Z][A-Z0-9_]*|[0-9]{5})$")))')"; [ -n "$_faoj" ] || _faoj='[]'
  # uid-mode AppOps (LineageOS and similar store a revoked permission as a UID-scoped
  # "ignore" here, which the package-scoped get above misreports).
  _fauid="$(stat -c %u "/data/user/$U/$PKG" 2>/dev/null)"; _fauoj='[]'
  case "$_fauid" in ''|*[!0-9]*) : ;; *)
    _fauoj="$(fw cmd appops get --uid "$_fauid" 2>/dev/null | "$JQ" -R -s '
      split("\n")|map(select(test("^[A-Z][A-Z0-9_]+: "))
        |{op:(.|split(": ")[0]), mode:(.|split(": ")[1]|split(";")[0]|sub(" .*";""))}
        |select(.mode|test("^(ignore|deny|foreground)$")))')"; [ -n "$_fauoj" ] || _fauoj='[]' ;;
  esac
  _fpe="$(printf '%s' "$PKG" | sed 's/\./\\./g')"
  _fdoze=false; fw dumpsys deviceidle whitelist 2>/dev/null | grep -qE "(^|,)$_fpe(,|\$)" && _fdoze=true
  _fnl="$(fw /system/bin/settings --user "$U" get secure enabled_notification_listeners 2>/dev/null | tr ':' '\n' | grep "^$PKG/" | "$JQ" -R -s 'split("\n")|map(select(length>0))')"; [ -n "$_fnl" ] || _fnl='[]'
  _facc="$(fw /system/bin/settings --user "$U" get secure enabled_accessibility_services 2>/dev/null | tr ':' '\n' | grep "^$PKG/" | "$JQ" -R -s 'split("\n")|map(select(length>0))')"; [ -n "$_facc" ] || _facc='[]'
  _fen="$(sed -n "/^ *User $U:/s/.*enabled=\([0-9]*\).*/\1/p" "$_df" | head -1)"; case "$_fen" in ''|*[!0-9]*) _fen=0 ;; esac
  _fins="$(sed -n 's/.*installerPackageName=\([^ ]*\).*/\1/p' "$_df" | head -1)"; case "$_fins" in null|"") _fins="$(pm_installer "$PKG" "$U")" ;; esac
  rm -f "$_df"
  "$JQ" -n --argjson perms "$_fpj" --argjson appops "$_faoj" --argjson appops_uid "$_fauoj" --argjson doze "$_fdoze" \
    --argjson nl "$_fnl" --argjson acc "$_facc" --argjson enabled "$_fen" --arg installer "$_fins" \
    '{permissions:{runtime:$perms, appops:$appops, appops_uid:$appops_uid, doze_whitelisted:$doze, notification_listeners:$nl, accessibility_services:$acc}, package:{enabled:$enabled, installer:$installer}}'
}

# Encryption: age with a scrypt passphrase ($PW), so a backup decrypts on any PC
# with just the passphrase (`age -d`), no device keyfile needed. age reads the
# passphrase from a controlling terminal, which a detached root process lacks, so it
# runs under a pty (util-linux `script`). The data goes via a staged file, never
# through the pty (a pty would corrupt binary). Produces standard scrypt-stanza files.
. "$MODDIR/scripts/crypto.sh"
# stored default passphrase for a backup, the app's own if set, else the global one; empty if
# neither. Root-only under SECRETS/creds (0600, CE), set write-only from the UI and never read back.
default_pass() {
  [ "$SECRETS_READY" = 1 ] || return 1
  case "$1" in
    special|path|adb) set -- "$SECRETS/creds/pass.global" ;;
    *) valid_pkg "$1" || return 1
       set -- "$SECRETS/creds/pass.app.$1" "$SECRETS/creds/pass.global" ;;
  esac
  for _pwfile do
    [ ! -L "$_pwfile" ] || return 1
    [ -e "$_pwfile" ] || continue
    [ -f "$_pwfile" ] && _value="$(cat "$_pwfile")" && secret_out "$_value"
    return $?
  done
  return 1
}

# --- metadata privacy: encrypt the metadata sidecars, keep the backup PORTABLE ---------------
# An encrypted backup must not leak metadata (permissions, app label, icon, sizes, SELinux context,
# the file listing) to an attacker who only has the backup FILES (a synced copy, a removed SD card).
# But two HARD rules constrain the fix: the WebUI must list FAST without the passphrase, AND a backup
# must stay PORTABLE (restore + list on any other device / PC with just the passphrase, nothing tied
# to this device). Those pull apart, so besides the passphrase-encrypted data + full manifest, an
# encrypted backup carries a tiny LISTING stub (package/label/icon/version/date/mode/types) in TWO
# encrypted copies:
#   - stub.dev.age  : encrypted to a DEVICE age keypair (public encrypts, private stays local in CE).
#                     THIS device lists fast with the local private key, no passphrase. Not portable
#                     (only this device's key opens it), a convenience, never the source of truth.
#   - stub.pass.age : encrypted to the PASSPHRASE (age scrypt), like the data. PORTABLE, any other
#                     device/PC lists it after one session unlock (enter the passphrase once). This is
#                     what keeps a moved backup identifiable. age forbids mixing scrypt + keypair in
#                     one file, hence two tiny copies.
# The dir name stays `<pkg>/<TS_VC>` (NOT hashed): a device-keyed hash would break cross-device transit
# (another device cannot map the hash back to the package), and a passphrase-keyed hash would need the
# passphrase just to list/prune. So the package name is the ONE accepted residual in the path; every
# sensitive field is encrypted. An attacker with the files reads neither stub (needs the device key OR
# the passphrase). Graceful: if the device key is wiped, listing falls back to the passphrase stub.
AGEKEYGEN="$(bin_or age-keygen)"
device_keys() {   # ensure the device age keypair exists (reuses the keygen keypair); return 1 on failure
  [ "$SECRETS_READY" = 1 ] || return 1
  if [ ! -f "$SECRETS/keys/age.pub" ] || [ ! -f "$SECRETS/keys/age.key" ]; then
    "$AGEKEYGEN" -o "$SECRETS/keys/age.key" 2>/dev/null \
      && sed -n 's/^# public key: //p' "$SECRETS/keys/age.key" | head -1 > "$SECRETS/keys/age.pub" || return 1
  fi
  chmod 600 "$SECRETS/keys/age.key" "$SECRETS/keys/age.pub" 2>/dev/null
  [ -s "$SECRETS/keys/age.pub" ]
}
seal_index() {   # <dest> <index-filename> ; encrypt a generated file index in place (<f> -> <f>.age), 0/1
  seal_file "$1/$2" "$1/$2.age" && rm -f "$1/$2"
}
reveal_mani() {   # <ref> <out> ; decrypt manifest.full.age with $PW to <out> + verify sha. 0=ok 1=wrong-pass 2=sha
  regular_input "$1/manifest.full.age" && dec_age "$1/manifest.full.age" > "$2" 2>/dev/null &&
    "$JQ" -se 'length==1 and (.[0]|type=="object")' "$2" >/dev/null ||
    { rm -f "$2"; return 1; }
  if [ -e "$1/manifest.full.age.sha256" ]; then
    regular_input "$1/manifest.full.age.sha256" &&
      [ "$(file_hash "$2")" = "$(cat "$1/manifest.full.age.sha256")" ] || { rm -f "$2"; return 2; }
  fi
  return 0
}

# compression (write): none | zstd[:N] | gzip | lz4. gzip is the universal
# "compatibility mode"; lz4 (via zstd) is offered too. reads stdin, writes stdout.
comp() { case "$1" in
  none) cat ;; gzip) "$GZIP" -c ;; lz4) "$ZSTD" -q -T0 --format=lz4 ;;
  zstd:*) "$ZSTD" -q -T0 "-${1#zstd:}" ;; *) "$ZSTD" -q -T0 -10 ;; esac; }   # -T0: compress the big data dirs on all cores
comp_ext() { case "$1" in none) echo tar ;; gzip) echo tar.gz ;; lz4) echo tar.lz4 ;; *) echo tar.zst ;; esac; }

# media_own [-R] <path>: create <path> and give it the ownership + SELinux context
# of /sdcard content, so backups written as root are visible to the user and the
# file managers under /storage/emulated/0/VDBackup.
media_own() {
  _r=""; [ "$1" = "-R" ] && { _r="-R"; shift; }
  _mo="$(exec_ns stat -c '%u:%g' "/data/media/${U:-0}" 2>/dev/null)"
  if [ ! -e "$1" ]; then exec_ns mkdir -p "$1" 2>/dev/null || return 1; fi
  case "$_mo" in *[0-9]:*[0-9]) exec_ns chown $_r "$_mo" "$1" 2>/dev/null ;; esac
  exec_ns restorecon $_r "$1" 2>/dev/null
  # a raw root copy can leave 0700 dirs that a file manager cannot open under
  # /sdcard; grant the media_rw group access (matches the rest of /sdcard/VDBackup).
  exec_ns chmod $_r ug+rwX "$1" 2>/dev/null
}

# Google Drive companion (optional, on-demand). The companion runs as its OWN app
# uid, which cannot reach /data/adb (root-only, SELinux). So the result file must
# live in the companion's own sandbox (/data/data/<pkg>/files): the app writes it
# there natively and root reads it back. Nothing here needs the network but the app.
# Never back up or restore the root manager itself: restoring its data desyncs the
# superuser database and can brick root. Covers Magisk (+ common forks), KernelSU (+ Next),
# APatch. Swift Backup skips its own root app for the same reason.
ROOT_MANAGERS="com.topjohnwu.magisk io.github.vvb2060.magisk io.github.huskydg.magisk io.github.a13e300.ksuwebui me.weishu.kernelsu com.rifsxd.ksunext me.bmax.apatch"
is_root_manager() { case " $ROOT_MANAGERS " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

COMPANION_PKG=ru.vd171.vdbackup
companion_installed() { fw pm path "$COMPANION_PKG" >/dev/null 2>&1; }
companion_ensure() {
  companion_installed && return 0
  [ -f "$MODDIR/etc/companion.apk" ] || return 1
  # system_server cannot read /data/adb (adb_data_file); stage the APK in a
  # location the installer can read, then install from there.
  _stage_new || return 1
  _cs="$STAGE_NEW"; _capk="$_cs/a.apk"
  cp "$MODDIR/etc/companion.apk" "$_capk" && chmod 644 "$_capk" && chmod 711 "$_cs" ||
    { _stage_free "$_cs"; return 1; }
  fw pm install -r "$_capk" >/dev/null 2>&1
  _stage_free "$_cs"
  companion_installed
}
companion_resdir() {                        # echo an app-writable result dir (its own sandbox)
  _d="/data/data/$COMPANION_PKG/files"
  _au="$(stat -c %u "/data/data/$COMPANION_PKG" 2>/dev/null)"
  exec_ns mkdir -p "$_d" 2>/dev/null
  case "$_au" in ''|*[!0-9]*) : ;; *) exec_ns chown "$_au:$_au" "$_d" 2>/dev/null; esac
  exec_ns restorecon "$_d" 2>/dev/null
  printf '%s' "$_d"
}
# Hand a root-created node inside the companion sandbox to the app uid: owner, a mode the app
# can use, and the app's LIVE SELinux context (its per-app MCS categories). A plain restorecon
# applies only the base app_data_file label, and a root-created node keeps root ownership plus an
# ambient-umask mode, so the untrusted_app companion cannot traverse or read it. Same
# chcon-to-live-context idea as remap_restored.
companion_own() {                           # <path> <mode>
  _co_au="$(stat -c %u "/data/data/$COMPANION_PKG" 2>/dev/null)"
  _co_ctx="$(exec_ns ls -Zd "/data/data/$COMPANION_PKG" 2>/dev/null | cut -d' ' -f1)"
  case "$_co_au" in ''|*[!0-9]*) : ;; *) exec_ns chown "$_co_au:$_co_au" "$1" 2>/dev/null ;; esac
  exec_ns chmod "$2" "$1" 2>/dev/null
  case "$_co_ctx" in
    *:object_r:*:c[0-9]*) exec_ns chcon "$_co_ctx" "$1" 2>/dev/null || exec_ns restorecon "$1" 2>/dev/null ;;
    *) exec_ns restorecon "$1" 2>/dev/null ;;
  esac
}
drive_cmd() {                               # drive_cmd <op> [extra -e args...] -> prints result JSON
  _op="$1"; shift
  _drv="$(companion_resdir)"; _res="$_drv/res.$OPID.$$"
  exec_ns rm -f "$_res" "$_res.done" 2>/dev/null
  fw /system/bin/am start-foreground-service -n "$COMPANION_PKG/.DriveCommandService" \
    -e op "$_op" "$@" -e result "$_res" >/dev/null 2>&1
  _i=0; while ! exec_ns test -f "$_res.done" && [ "$_i" -lt 600 ]; do sleep 1; _i=$((_i+1)); done
  if exec_ns test -f "$_res.done"; then exec_ns cat "$_res"; exec_ns rm -f "$_res" "$_res.done" 2>/dev/null
  else exec_ns rm -f "$_res" "$_res.done" 2>/dev/null; printf '{"ok":false,"code":"ERR_DRIVE_TIMEOUT"}\n'; fi
}
drive_ok() { printf '%s' "$1" | "$JQ" -e '.ok==true' >/dev/null 2>&1; }
drive_err() { printf '%s %s' "$(jget "$1" '.code // "?"')" "$(jget "$1" '.message // ""')"; }   # companion code+message, for the audit trail

# Telegram destination: the backup lands in a private Telegram channel via the bundled
# mtproto-store binary (static Go, runs as root). The session is a sensitive credential, so
# STATE points at CE ($SECRETS), never DE. TAG=VDB keeps the VDBackup channel separate from
# the generic store. The binary reads only $STATE/staging (root-visible) + the network.
TGBIN="$(bin_or mtproto-store)"
TG_STATE="$SECRETS/telegram"
# TG_LABEL (the app label, set before an upload) rides in the caption metadata as "label", so the
# Telegram list can show the app name; mtproto-store builds without it just ignore the variable.
tg_cmd() { MTPROTO_STORE_TAG=VDB MTPROTO_STORE_STATE="$TG_STATE" MTPROTO_STORE_LABEL="${TG_LABEL:-}" "$TGBIN" "$@" 2>/dev/null; }
tg_ok() { printf '%s' "$1" | "$JQ" -e '.ok==true' >/dev/null 2>&1; }
# check-auth returns ok:true even with no session, with a boolean .is_auth (and user/channel
# only once logged in). The real auth gate is .is_auth==true, not .ok. (Verified against the
# v1.0.0 binary on arm64; its CONTRACT.md's user/null shape does not match the shipped build.)
tg_authed() { tg_cmd check-auth | "$JQ" -e '.ok==true and .is_auth==true' >/dev/null 2>&1; }

# resolve the destination (from dests/<id>.json) into DTYPE/DREMOTE/DPATH/DREPO
resolve_dest() {
  DESTID="$(jget "$ARGS" '.dest')"; { [ -z "$DESTID" ] || [ "$DESTID" = null ]; } && DESTID=local
  DJSON="$STATE/dests/$DESTID.json"
  DTYPE=local; DREMOTE=""; DPATH=""; DREPO=""
  if [ -f "$DJSON" ]; then
    # An edit can replace the descriptor while a backup starts. Resolve the
    # remote and folder from the same version of the file.
    _dest_json="$(cat "$DJSON")"
    DTYPE="$(jget "$_dest_json" '.type // "local"')"
    DREMOTE="$(jget "$_dest_json" '.remote // empty')"
    DPATH="$(jget "$_dest_json" '.path // empty')"
  fi
}
# A removable-storage destination must actually be mounted (an unplugged card would leave root writing
# into the empty mount point, lost at reboot) and writable. Creates <dir>.
dest_ready() {  # <dir>
  case "$1" in
    /storage/emulated/*|/storage/self/*) : ;;
    /storage/*|/mnt/media_rw/*)
      _dv="${1#/storage/}"; _dv="${_dv#/mnt/media_rw/}"; _dv="${_dv%%/*}"
      grep -qE "^[^ ]+ /(storage|mnt/media_rw)/$_dv " /proc/mounts 2>/dev/null || return 1 ;;
  esac
  mkdir -p "$1" 2>/dev/null && [ -w "$1" ]
}
# free bytes available on the filesystem that holds <path> (0 when it cannot be read).
# df -kP (available KiB, field 4) is the primary source, it matches the WebUI overview
# (helper.sh) and reads the real data partition. toybox `stat -f` (f_bavail*f_frsize)
# under-reports badly on f2fs internal storage (reserved segments excluded,
# collapses under sustained write/GC load), tripping the space guards at a random app with a
# bogus ~28 MB reading on a device with tens of GB free, so stat -f is no longer used.
fs_free() {
  _p="$1"
  _df="$(df -kP "$_p" 2>/dev/null | tail -1)"
  set -- $_df
  case "${4:-}" in *[0-9]*) nmul "$4"; return ;; esac
  # df could not read it: toybox `stat -f` under-reports free space on f2fs
  # internal storage, so it is NOT a safe fallback, report 0
  # (unknown) and let the guards fail open instead of aborting on a bogus value.
  echo 0
}

# bytes used by <path>. toybox du has no GNU -B1 (it returns nothing, silently zeroing every
# space/quota check), so use -k (1 KiB blocks, universal) and scale. 0 when the path is unreadable.
du_bytes() { _dk="$(du -sk "$1" 2>/dev/null | cut -f1)"; case "$_dk" in ''|*[!0-9]*) _dk=0 ;; esac; nmul "$_dk"; }

# Offline edition omits the cloud transport binaries (rclone/restic/rsync/ssh/sftp)
# from bin/<abi>/. A cloud/remote destination needs one of them; abort clearly so the
# WebUI can tell the user to flash the full edition instead of failing obscurely.
need_cloud_bin() { # <tool>...; if any is missing: ERR_CLOUD_FETCHABLE when the lite addon
  for _t in "$@"; do                # manifest is present (UI offers the on-demand download), else ERR_NO_CLOUD
    if [ ! -x "$BIN/$_t" ] && [ ! -x "$CLOUD/$_t" ]; then
      if [ -f "$CLOUD_MANIFEST" ]; then audit "cloud bin missing (fetchable): $_t"; finish false ERR_CLOUD_FETCHABLE
      else audit "cloud bin missing: $_t"; finish false ERR_NO_CLOUD; fi
      return 1
    fi
  done
  return 0
}
# gate an operation by the transport its resolved destination needs (uses DTYPE/DREPO)
transport_guard() { # <mode>
  case "$1" in
    snapshot)
      need_cloud_bin restic || return 1
      restic_repo "$DJSON" "$DESTID" || { finish false ERR_NO_REPO; return 1; }
      DREPO="$RREPO"
      case "$DREPO" in rclone:*) need_cloud_bin rclone || return 1 ;; esac ;;
    mirror)   case "$DTYPE" in rclone) need_cloud_bin rclone || return 1 ;; local) need_cloud_bin rsync || return 1 ;; esac ;;
    *)        case "$DTYPE" in rclone) need_cloud_bin rclone || return 1 ;; esac ;;
  esac
  return 0
}

backup_destination() {
  resolve_dest
  if [ "$DESTID" != local ] && { ! dest_id_ok "$DESTID" || ! regular_input "$DJSON"; }; then
    finish false ERR_NO_DEST; return 1
  fi
  if [ "$DTYPE" = rclone ] && ! rclone_location_ok "$DREMOTE" "$DPATH"; then
    finish false ERR_DEST_CONFIG; return 1
  fi
  transport_guard "$1"
}

snapshot_net_guard() {
  case "$DREPO" in /*|./*|../*|local:*) return 0 ;; *) net_guard ;; esac
}

snapshot_wait_lock() { # repository key, wait override, optional retry limit
  _sw_waiting=0
  _sw_retries=0
  while :; do
    if snapshot_lock_acquire "$1"; then
      [ "$_sw_waiting" = 0 ] || snapshot_net_guard
      return "$?"
    else _sw_rc=$?; fi
    if [ "$_sw_rc" != 1 ]; then
      audit "snapshot repository mutex could not be acquired"
      finish false ERR_SNAPSHOT_MUTEX; return 1
    fi
    if [ "${2:-${SNAP_QUEUE:-0}}" != 1 ] ||
       { [ -n "${3:-}" ] && [ "$_sw_retries" -ge "$3" ]; }; then
      audit "snapshot repository is busy on this device"
      finish false ERR_SNAPSHOT_BUSY; return 1
    fi
    if [ "$_sw_waiting" = 0 ]; then
      audit "snapshot queued for repository on this device"
      prog 2 snapshot-wait "${PKG:-}"
      _sw_waiting=1
    fi
    sleep 2
    _sw_retries=$((_sw_retries + 1))
  done
}

snapshot_start() {
  backup_destination snapshot || return 1
  snapshot_net_guard || return 1
  prog 3 snapshot-init "${PKG:-}"
  snapshot_wait_lock "$DREPO" || return 1
  snapshot_prepare || { finish false ERR_BACKUP; return 1; }
  snapshot_identify || { finish false "$SNAP_OPEN_ERROR"; return 1; }
  _ss_existing="$SNAP_REPO_ID"
  if [ -z "$_ss_existing" ]; then
    # Different locators can point at the same empty repository. Serialize
    # the missing-config path until init has published an ID. Release the
    # initialization mutex before waiting on any existing repository's ID.
    # Bound this shared wait so an unavailable backend cannot stall other
    # first-time repository setups indefinitely.
    snapshot_wait_lock init:repositories 1 15 || return 1
    snapshot_identify || { finish false "$SNAP_OPEN_ERROR"; return 1; }
    _ss_existing="$SNAP_REPO_ID"
    if [ -z "$_ss_existing" ]; then
      prog 3 snapshot-init "${PKG:-}"
      snapshot_init || { finish false "$SNAP_OPEN_ERROR"; return 1; }
      _ss_existing="$SNAP_REPO_ID"
    fi
    [ -n "$_ss_existing" ] || { finish false ERR_RESTIC; return 1; }
    snapshot_lock_release_second
  fi
  snapshot_wait_lock "id:$_ss_existing" || return 1
  prog 3 snapshot-init "${PKG:-}"
  snapshot_open || { finish false "$SNAP_OPEN_ERROR"; return 1; }
  if [ "$_ss_existing" != "$SNAP_REPO_ID" ]; then
    audit "snapshot repository changed during preparation"
    finish false ERR_RESTIC; return 1
  fi
  SNAP_READY=1
}

snapshot_command_failed() {
  _sf_code="$3"
  if snapshot_is_lock_error "$1" "$2"; then _sf_code=ERR_RESTIC_LOCKED; fi
  restic_failure "$1" "$2" "$_sf_code"
  finish false "$_sf_code"
}

# live paths of the selected items (for snapshot/mirror which work on live data)
item_paths() {
  P=""
  echo " $ITEMS " | grep -q ' data '     && P="$P /data/user/$U/$PKG"
  echo " $ITEMS " | grep -q ' data_de '  && P="$P /data/user_de/$U/$PKG"
  echo " $ITEMS " | grep -q ' external ' && P="$P /data/media/$U/Android/data/$PKG"
  echo " $ITEMS " | grep -q ' obb '      && P="$P /data/media/$U/Android/obb/$PKG"
  echo " $ITEMS " | grep -q ' media '    && P="$P /data/media/$U/Android/media/$PKG"
  echo "$P"
}

# every backend namespaces its data under <path>/vdbackup so our files never
# collide with the user's other files at the chosen destination path.
remote_pfx() { repo_prefix "$DPATH"; }
# A local Mirror needs an absolute, allowed root: the default local destination has no path,
# which would make remote_pfx relative to the worker's cwd. Default it to a hidden dir in the
# user's backups dir, then apply the same storage allowlist as a full backup's local copy.
# A shared destination keeps one Mirror per Android user: the main one at the root, as always, the others apart,
# or the second would erase the first. The default local folder already belongs to one user.
MIR_OWN=0
mirror_dir() { if [ "$U" = 0 ] || [ "$MIR_OWN" = 1 ]; then printf '%s/%s' "$(remote_pfx)" "$PKG"; else printf '%s/.user%s/%s' "$(remote_pfx)" "$U" "$PKG"; fi; }
mirror_local_dest() {
  [ "$DTYPE" = local ] || return 0
  [ -n "$DPATH" ] || { DPATH="$(backups_dir "$U")/.mirror"; MIR_OWN=1; }
  safe_local_dest "$DPATH" || { audit "refused unsafe local dest $DPATH $PKG"; finish false ERR_DEST_UNSAFE; return 1; }
  dest_ready "$DPATH" || { audit "destination not available $DPATH $PKG"; finish false ERR_DEST_AUTH; return 1; }
}

# Live rclone transfer: run rclone with periodic one-line stats and feed progx so the
# WebUI shows percent / speed / ETA. A sentinel file carries rclone's real exit code
# past the pipe (pipefail is NOT assumed), so ERR_TRANSFER detection never regresses.
rclone_live() {   # <phase> <basepct> <rclone args...>; returns rclone's exit code
  _rlph="$1"; _rlbp="$2"; shift 2
  _rlrc="$STATE/staging/rclone-rc.$OPID"; rm -f "$_rlrc"
  { exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" \
       --stats 1s --stats-one-line --stats-log-level NOTICE \
       --contimeout 15s --timeout 60s --retries 2 --retries-sleep 5s --low-level-retries 3 "$@" 2>&1; echo $? > "$_rlrc"; } \
  | while IFS= read -r _rll; do
      case "$_rll" in *Transferred:*) ;; *) continue ;; esac
      _rlp="$(printf '%s' "$_rll" | sed -n 's/.*[, ]\([0-9][0-9]*\)%.*/\1/p')"
      case "$_rlp" in ''|*[!0-9]*) _rlp="$_rlbp" ;; esac
      _rlr="$(printf '%s' "$_rll" | sed -n 's#.*%,[ ]*\([0-9.]*[ ]*[KMGTPEi]*B/s\).*#\1#p')"
      _rle="$(printf '%s' "$_rll" | sed -n 's/.*ETA[ ]*\([0-9hdms][0-9hdms.]*\).*/\1/p')"
      progx "$_rlp" "$_rlph" "$PKG" "$_rlr" "$_rle" 0 0 ""
    done
  _rlx="$(cat "$_rlrc" 2>/dev/null)"; rm -f "$_rlrc"
  case "$_rlx" in ''|*[!0-9]*) return 1 ;; esac
  return "$_rlx"; }

# Quota guard (best-effort): if the remote reports free space and the backup would not
# fit, finish ERR_QUOTA before uploading. Backends without "about"/free info are skipped.
rclone_quota_guard() {   # <remote:> <neededbytes>; returns 1 (and finishes) on overflow
  _qab="$(exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" about --json "$1" 2>/dev/null)"
  [ -n "$_qab" ] || return 0
  _qfree="$(printf '%s' "$_qab" | "$JQ" -r '.free // empty' 2>/dev/null)"
  case "$_qfree" in ''|*[!0-9]*) return 0 ;; esac
  case "$2" in ''|*[!0-9]*) return 0 ;; esac
  if ngt "$2" "$_qfree"; then
    audit "quota exceeded need=$2 free=$_qfree $PKG"; finish false ERR_QUOTA; return 1; fi
  return 0; }

# Checksum seal (best-effort): confirm the remote copy matches the local source by hash.
# A backend with no common hash is skipped with an audit note (never a hard fail).
rclone_check_seal() {   # <localdir> <remote:path>; 0 = verified or skipped, 1 = mismatch
  _cso="$(exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" check "$1" "$2" 2>&1)"; _csr=$?
  case "$_cso" in
    *"no common hash"*|*"hash unsupported"*|*"Hash unsupported"*|*"not support hash"*|*"no hashes"*)
      audit "verify seal skipped (remote has no hashes) $PKG"; return 0 ;;
  esac
  return $_csr; }

# Full mode: ship the just-built local backup dir to a remote destination
# drop the remote folder this operation was writing. The manifest goes first, so a drop cut short never leaves a folder
# that still looks like a backup. What fails here is tried again by rclone_left_sweep.
rclone_drop() {
  case "$1" in *:*/"$PKG"/*) : ;; *) return 0 ;; esac
  exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" --contimeout 10s --retries 1 --low-level-retries 5 deletefile "$1/manifest.json" >/dev/null 2>&1
  exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" --contimeout 10s --retries 1 --low-level-retries 5 purge "$1" >/dev/null 2>&1 && rclone_left_done
  return 0
}
# Locate the full on the selected remote, even with local copies disabled.
# Download only its manifest and tar indices. Check the remote inventory
# against the manifest and bind each index to its digest before using it.
rclone_diff_base() {
  net_guard || return 1
  prog 3 fetching "$PKG"
  _db_remote="$DREMOTE:$(remote_pfx)/$PKG"
  _db_list="$BK_FAIL/remote.json"
  exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" lsjson -R --max-depth 2 \
    --files-only --no-modtime --no-mimetype "$_db_remote" > "$_db_list" 2>/dev/null
  case "$?" in
    0) ;;
    3) finish false ERR_NO_BASE; return 1 ;;
    *) finish false ERR_DEST_LIST; return 1 ;;
  esac
  "$JQ" -r 'map(.Path|split("/")|select(length==2)) | group_by(.[0]) | reverse[] |
    select(any(.[]; .[1]=="manifest.json") and any(.[]; .[1]|endswith(".snar"))) | .[0][0]' \
    "$_db_list" > "$BK_FAIL/candidates" || { finish false ERR_DEST_LIST; return 1; }
  _bm="$BK_FAIL/base.json"
  while IFS= read -r _db_ver; do
    repo_app_ref "$PKG/$_db_ver" || continue
    DIFF_BASE="$BK_FAIL/full/$_db_ver"
    rclone_live fetching 4 copy --max-depth 1 --include '/manifest.json' --include '/manifest.json.sha256' \
      --include '/*.snar' "$_db_remote/$_db_ver" "$DIFF_BASE" </dev/null ||
      { finish false ERR_DOWNLOAD; return 1; }
    regular_input "$DIFF_BASE/manifest.json.sha256" && copy_manifest "$DIFF_BASE" "$_bm" || break
    "$JQ" -e --arg u "$U" '(.user_id|tostring)==$u' "$_bm" >/dev/null || continue
    app_manifest_ok "$_bm" && app_version_ok "$_bm" "$_db_ver" &&
      "$JQ" -e --slurpfile files "$_db_list" --arg prefix "$_db_ver/" '
        ($files[0] | map(select(.Path|startswith($prefix)) |
          {key:(.Path|ltrimstr($prefix)), value:.Size}) | from_entries) as $sizes |
        ([.items[].archive, .package.apk.files[]?,
          (.items[] | select(.snapshot_sha256!=null) | .type+".snar"),
          "manifest.json", "manifest.json.sha256", "RECOVERY.md", ".pinned"]) as $allowed |
        .mode=="full" and .encrypted!=true and
        (($sizes|keys) - $allowed == []) and
        all(.items[]; (.type=="profiles" or .snapshot_sha256!=null) and
          .stored_bytes>0 and $sizes[.archive]==.stored_bytes) and
        all(.package.apk.payloads[]?; $sizes[.file]==.bytes)' "$_bm" >/dev/null &&
      verify_tar_indices "$DIFF_BASE" "$_bm" &&
      BASE_SHA="$(file_hash "$_bm")" || break
    if ! remote_only; then
      rclone_ensure_base "$_db_ver" "$BASE_SHA" || { finish false "$BASE_ERROR"; return 1; }
    fi
    return 0
  done < "$BK_FAIL/candidates"
  finish false ERR_NO_BASE; return 1
}

# Recheck the base under the same lock as rclone-delete. It could have
# disappeared while tar was packing the changes. Publish the manifest last.
rclone_upload() {
  if [ "$MODE" = differential ]; then
    exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" cat \
      "${_tdst%/*}/${DIFF_BASE##*/}/manifest.json" > "$BK_FAIL/base.check" 2>/dev/null &&
      [ "$(file_hash "$BK_FAIL/base.check")" = "$BASE_SHA" ] || return 2
  fi
  rclone_left_add "$_tdst" || return 1
  rclone_live transfer 95 copy --immutable --exclude /manifest.json "$DEST" "$_tdst" &&
    rclone_live transfer 98 copyto --immutable "$DEST/manifest.json" "$_tdst/manifest.json" || return 1
}

# Full and differential archives share the same manifest-last publication.
transfer_full() {
  case "$DTYPE" in rclone|gdrive|telegram) net_guard || return 1 ;; esac
  case "$DTYPE" in
    rclone) [ -n "$DREMOTE" ] || { audit "rclone dest without remote $PKG"; finish false ERR_NO_DEST; return 1; }
            _tneed="$(du_bytes "$DEST")"
            rclone_quota_guard "$DREMOTE:" "$_tneed" || return 1
            _tdst="$DREMOTE:$(remote_pfx)/$PKG/${TS}_${VC}"
            if [ "$MODE" = differential ]; then
              locked_operation "rclone.$PKG" rclone_upload
            else rclone_upload; fi
            case "$?" in
              0) ;;
              2) finish false ERR_NO_BASE; return 1 ;;
              *) audit "rclone transfer failed $PKG"; finish false ERR_TRANSFER; return 1 ;;
            esac
            if [ "$VERIFY" != false ]; then
              progx 99 verified "$PKG" "" "" 0 0 ""
              rclone_check_seal "$DEST" "$_tdst" \
                || { rclone_drop "$_tdst"; audit "rclone checksum seal failed $PKG"; finish false ERR_VERIFY; return 1; }
            fi
            rclone_left_done ;;
    gdrive) companion_ensure || { audit "gdrive companion missing $PKG"; finish false ERR_COMPANION; return 1; }
            drive_ok "$(drive_cmd check)" || { audit "gdrive no consent $PKG"; finish false ERR_DRIVE_CONSENT; return 1; }
            _pfx="$(remote_pfx)/$PKG/${TS}_${VC}"
            # the companion runs as its own app uid and cannot read /data/adb; stage
            # each archive into its sandbox (app-readable), upload, then remove it.
            _stg="$(companion_resdir)/up.$OPID"; exec_ns mkdir -p "$_stg"; companion_own "$_stg" 0700
            for _f in "$DEST"/* "$DEST/manifest.json"; do [ -f "$_f" ] || continue
              [ "$_f" != "$DEST/manifest.json" ] || { [ "${_marker_seen:-}" = "$DEST" ] || { _marker_seen="$DEST"; continue; }; }
              _b="$(basename "$_f")"; _sf="$_stg/$_b"
              exec_ns cp "$_f" "$_sf" || { exec_ns rm -rf "$_stg"; audit "gdrive stage failed $_b"; finish false ERR_DRIVE_UPLOAD; return 1; }
              companion_own "$_sf" 0644
              _dr="$(drive_cmd upload -e src "$_sf" -e name "$_pfx/$_b")"
              drive_ok "$_dr" \
                || { exec_ns rm -rf "$_stg"; audit "gdrive upload failed $_b: $(drive_err "$_dr")"; finish false ERR_DRIVE_UPLOAD; return 1; }
              exec_ns rm -f "$_sf"
            done
            exec_ns rm -rf "$_stg" ;;
    telegram) [ -x "$TGBIN" ] || { audit "telegram binary missing $PKG"; finish false ERR_TG_BIN; return 1; }
            tg_authed || { audit "telegram not authenticated $PKG"; finish false ERR_TG_AUTH; return 1; }
            # optional channel config (dest .path): a numeric value pins a specific channel by id
            # (--channel-id), text names the channel on first creation (--title). Empty = auto.
            if [ -z "$DPATH" ]; then tg_cmd init-storage >/dev/null 2>&1
            else case "$DPATH" in *[!0-9-]*) tg_cmd init-storage --title "$DPATH" >/dev/null 2>&1 ;;
                                   *) tg_cmd init-storage --channel-id "$DPATH" >/dev/null 2>&1 ;; esac; fi
            # Telegram stores by message-id, not path: stream the whole backup dir as ONE self-describing
            # archive (name encodes pkg/timestamp/versioncode) so list-remote alone identifies it. The tar
            # is piped straight into the uploader (which chunks it), so no full second copy is staged on
            # /data; the uploader buffers only one chunk at a time in its own state dir.
            TG_LABEL=""
            if ! use_data_age && [ -n "${LABEL:-}" ] && [ "$LABEL" != "$PKG" ]; then TG_LABEL="$LABEL"; fi
            _tgname="${PKG}__${TS}_${VC}.vdb.tar"
            # pipefail is NOT assumed here: a sentinel catches a tar failure (the command substitution
            # otherwise only sees the uploader's exit), so a short stream never passes as a good upload.
            _tgsent="$STATE/staging/tgsent.$OPID"; rm -f "$_tgsent"; mkdir -p "$STATE/staging"
            _tgout="$( { exec_ns "$TAR" -C "$DEST" -c . || : > "$_tgsent"; } | tg_cmd upload --stdin --name "$_tgname" --opid "$OPID" )"
            if [ -f "$_tgsent" ] || ! tg_ok "$_tgout"; then
              rm -f "$_tgsent"
              # a mid-stream tar failure can leave a truncated object; drop it if the uploader returned an id
              _tgmid="$(printf '%s' "$_tgout" | "$JQ" -r '.message_id // empty' 2>/dev/null)"
              [ -n "$_tgmid" ] && tg_cmd delete --ref "$_tgmid" >/dev/null 2>&1
              audit "telegram upload failed $PKG"; finish false ERR_TRANSFER; return 1
            fi
            rm -f "$_tgsent" ;;
    local)  if [ -n "$DPATH" ] && [ "$DPATH" != "$BACKUPS" ]; then
              safe_local_dest "$DPATH" || { audit "refused unsafe local dest $DPATH $PKG"; finish false ERR_DEST_UNSAFE; return 1; }
              _lsz="$(du_bytes "$DEST")"; _lfree="$(fs_free "$DPATH")"
              ngt "$_lfree" 0 && ngt "${_lsz:-0}" 0 && ngt "$(nsum "${_lsz:-0}" 10485760)" "$_lfree" \
                && { audit "no space at dest $DPATH $PKG"; finish false ERR_NO_SPACE; return 1; }
              dest_ready "$DPATH" || { audit "destination not available $DPATH $PKG"; finish false ERR_DEST_AUTH; return 1; }
              _vdst="$(remote_pfx)/$PKG"
              case "$_vdst" in /sdcard/*) _vdst="/data/media/0/${_vdst#/sdcard/}" ;; esac
              version_mkdir "$_vdst" && version_copy "$DEST" "$_vdst" \
                || { audit "local transfer failed $PKG"; finish false ERR_TRANSFER; return 1; }
              media_own "${_vdst%/*}"; media_own "$_vdst"; media_own -R "$_vdst/${DEST##*/}"
            fi ;;
    *)      audit "destination type '$DTYPE' is not valid for a full backup $PKG (needs snapshot mode)"; finish false ERR_DEST_INCOMPAT; return 1 ;;
  esac
}

backup_verify_setting() {
  VERIFY="$(jget "$ARGS" '.verify')"; { [ -z "$VERIFY" ] || [ "$VERIFY" = null ]; } && VERIFY="$("$JQ" -r '.verify' "$CONFIG" 2>/dev/null)"
  case "$VERIFY" in true|false) ;; *) VERIFY=true ;; esac
}

snapshot_check() {
  restic_run check --read-data-subset=5% || {
    snapshot_command_failed check "$?" ERR_VERIFY
    return 1
  }
}

snapshot_batch_check() {
  # This watchdog child checks the repository, never the last app.
  BATCH_I=0; PKG=""
  snapshot_net_guard || return
  snapshot_check || return
  finish true ERR_NONE
}

# Batch stat calls and output only lengths so file names need no parsing.
snapshot_logical_size() {
  set -- $TRANSPORT_PATHS
  [ "$#" = 0 ] || {
    if [ -n "$_snap_excludes" ]; then
      set -- "$@" \( -path "/data/user/$U/$PKG/cache" -o -path "/data/user/$U/$PKG/code_cache" \
        -o -path "/data/user_de/$U/$PKG/cache" -o -path "/data/user_de/$U/$PKG/code_cache" \
        -o -path "/data/media/$U/Android/data/$PKG/cache" \) -prune -o
    fi
    exec_ns find "$@" -type f -exec stat -c %s {} + || return 1
  }
}

# Snapshot mode: restic repo (incremental + dedup + encrypted; restore via restic)
do_snapshot() {
  snapshot_net_guard || return
  prog 5 freezing "$PKG"; notify backup_start "$PKG"
  freeze "$PKG"
  transport_inventory snapshot || { finish false "$INVENTORY_ERROR"; return; }
  # Different repositories can back up the same app and Android user in
  # parallel. Same-repository workers share a mutex and an incremental path.
  SNAPMETA="$STATE/snapmeta/$SNAP_REPO_ID/$U/$PKG.json"
  _snap_excludes=""
  [ "$(cfg .include_cache)" = true ] || _snap_excludes=1
  # Save the apparent byte count before adding this metadata file.
  # Measurement failure leaves the backup size unknown.
  _snap_size=""
  if snapshot_logical_size >"$SNAP_TMP/size.out" 2>"$SNAP_TMP/size.err" &&
     [ ! -s "$SNAP_TMP/size.err" ]; then
    _snap_size="$("$JQ" -nRe --argjson payloads "$PAYLOADS" '
      reduce inputs as $line (($payloads | map(.bytes) | add // 0);
        if .!=null and ($line | test("^(0|[1-9][0-9]*)$")) then . + ($line | tonumber) else null end)
      | select(type=="number" and .>=0 and .<=9007199254740991)' "$SNAP_TMP/size.out" 2>/dev/null)" || _snap_size=""
  fi
  mkdir -p "${SNAPMETA%/*}" &&
    transport_metadata > "$STAGING/meta.$OPID" &&
    { [ -z "$_snap_size" ] ||
      { "$JQ" -e --argjson size "$_snap_size" '. + {logical_size_bytes:$size}' "$STAGING/meta.$OPID" > "$SNAP_TMP/meta.json" &&
        mv -f "$SNAP_TMP/meta.json" "$STAGING/meta.$OPID"; }; } &&
    mv -f "$STAGING/meta.$OPID" "$SNAPMETA" ||
    { finish false ERR_BACKUP; return; }
  set -- "$SNAPMETA"
  for _p in $TRANSPORT_PATHS; do set -- "$@" "$_p"; done
  if [ "$APK_COUNT" -gt 0 ]; then
    while IFS= read -r _ap; do set -- "$@" "$_ap"; done < "$APK_LIST"
  fi
  [ "$#" -gt 1 ] || { finish false ERR_BACKUP_INCOMPLETE; return; }
  # Only exclude Android's cache roots. Nested files/cache and directories
  # under Android/media or obb may contain persistent user data.
  set -- -- "$@"
  if [ -n "$_snap_excludes" ]; then
    for _tree in "/data/user/$U/$PKG" "/data/user_de/$U/$PKG"; do
      set -- --exclude "$_tree/cache" --exclude "$_tree/code_cache" "$@"
    done
    set -- --exclude "/data/media/$U/Android/data/$PKG/cache" "$@"
  fi
  prog 45 snapshot "$PKG"
  # Even a saved snapshot (rc 3) is incomplete when a selected source was
  # unreadable. A successful repository check cannot establish completeness.
  [ -z "$_snap_size" ] || set -- --tag "vdsize:$_snap_size" "$@"
  restic_run backup --tag "vdbackup,$PKG" "$@" ||
    { snapshot_command_failed backup "$?" ERR_RESTIC; return; }
  if [ "${IN_BATCH:-0}" = 1 ] && [ "$_bdefer" = true ]; then
    audit "snapshot written $PKG -> $DESTID, pending batch verification"
    finish true ERR_NONE "$SNAPSHOT_APK_WARN"
    return
  fi
  if [ "$VERIFY" != false ]; then
    prog 98 verify "$PKG"
    snapshot_check || return 0  # finish already published the single-app failure
  fi
  audit "snapshot $PKG -> $DESTID"; notify backup_done "$PKG"; finish true ERR_NONE "$SNAPSHOT_APK_WARN"
}

# Mirror mode: 1:1 live sync to the destination (rclone sync / rsync --delete)
do_mirror() {
  [ -n "$DREMOTE" ] || [ "$DTYPE" = local ] || { finish false ERR_NO_DEST; return; }
  [ "$DTYPE" = local ] || net_guard || return
  mirror_local_dest || return
  prog 5 freezing "$PKG"; notify backup_start "$PKG"
  freeze "$PKG"
  _bfail=0
  # Verify fidelity (parity with Full/Snapshot, gated by .verify, default on): compare by content
  # hash, not just size+mtime, so a destination file that silently rotted or was truncated is
  # detected and re-synced. rclone --checksum uses the backend's stored hash (no re-download);
  # rsync -c checksums the local mirror. Off => the fast size+mtime sync (rclone still hash-verifies
  # each file it does transfer, so correctness never regresses, only drift detection).
  _mv="$(jget "$ARGS" '.verify')"; { [ -z "$_mv" ] || [ "$_mv" = null ]; } && _mv="$(cfg .verify)"
  case "$_mv" in false) _rck=""; _rsk="-a" ;; *) _rck="--checksum"; _rsk="-ac" ;; esac
  sync_one() { # <label> <src> <basepct>
    [ -e "$2" ] || return 0
    case "$DTYPE" in
      rclone) rclone_live "mirror $1" "$3" sync $_rck "$2" "$DREMOTE:$(mirror_dir)/$1" || { _bfail=1; audit "mirror sync failed $PKG ($1)"; } ;;
      local)  { mkdir -p "$(mirror_dir)/$1" && exec_ns "$RSYNC" $_rsk --delete "$2/" "$(mirror_dir)/$1/" >/dev/null 2>&1; } || { _bfail=1; audit "mirror sync failed $PKG ($1)"; } ;;
    esac
  }
  transport_inventory mirror || { finish false "$INVENTORY_ERROR"; return; }
  if [ "$APK_COUNT" -gt 0 ]; then
    prog 18 mirror apk
    apkdir="$(mktemp -d "$STAGING/mapk.$OPID.XXXXXXXX" 2>/dev/null)" ||
      { apk_fail apk_staging mkdir_failed "$?"; finish false ERR_BACKUP_APK; return; }
    save_apks "$apkdir" || { finish false ERR_BACKUP_APK; return; }
    sync_one apk "$apkdir" 18
    rm -rf "$apkdir"
  fi
  prog 30 mirror data;     echo " $ITEMS " | grep -q ' data '     && sync_one data     "/data/user/$U/$PKG" 30
  prog 50 mirror data_de;  echo " $ITEMS " | grep -q ' data_de '  && sync_one data_de  "/data/user_de/$U/$PKG" 50
  prog 65 mirror external; echo " $ITEMS " | grep -q ' external ' && sync_one external "/data/media/$U/Android/data/$PKG" 65
  prog 78 mirror obb;      echo " $ITEMS " | grep -q ' obb '      && sync_one obb      "/data/media/$U/Android/obb/$PKG" 78
  prog 88 mirror media;    echo " $ITEMS " | grep -q ' media '    && sync_one media    "/data/media/$U/Android/media/$PKG" 88
  # Metadata is the inventory for this sync. Never publish it on partial failure.
  [ "$_bfail" = 0 ] || { finish false ERR_TRANSFER; return; }
  _mlb=""; _mic=""
  if [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
    _mlb="$(LD_LIBRARY_PATH='' app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" \
        /system/bin ru.vd171.vdbackup.Helper label "$PKG" "$U" 2>/dev/null | "$JQ" -r '.label // empty' 2>/dev/null)"
    _mip="$STATE/staging/mic.$OPID.png"
    LD_LIBRARY_PATH='' app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" /system/bin \
      ru.vd171.vdbackup.Helper icon "$PKG" "$_mip" "$U" >/dev/null 2>&1
    [ -s "$_mip" ] && _mic="$(base64 < "$_mip" | tr -d '\n')"
    rm -f "$_mip"
  fi
  _mmeta="$STATE/staging/mmeta.$OPID.json"
  transport_metadata "$_mlb" "$_mic" > "$_mmeta" || { finish false ERR_BACKUP; return; }
  case "$DTYPE" in
    local)  mkdir -p "$(mirror_dir)" && cp "$_mmeta" "$(mirror_dir)/meta.json" 2>/dev/null || { finish false ERR_TRANSFER; return; }
            # the folders only: the files below keep the app's own owner and modes, a restore needs them
            media_own "$(remote_pfx)"; media_own "$(dirname "$(mirror_dir)")"; media_own "$(mirror_dir)" ;;
    rclone) exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" copyto "$_mmeta" "$DREMOTE:$(mirror_dir)/meta.json" >/dev/null 2>&1 ;;
  esac || { finish false ERR_TRANSFER; return; }
  rm -f "$_mmeta"
  prog 98 verify "$PKG"
  audit "mirror $PKG -> ${DREMOTE:-$DPATH}"; notify backup_done "$PKG"; finish true ERR_NONE
}

# ----------------------------------------------------------------------
backup_mode_ok() {
  # A mirror syncs the live tree and meta.json in plaintext. Check config as
  # well as explicit arguments so a stale queued job cannot override an opt-in.
  [ "$(jget "$ARGS" '.mode')" = mirror ] || return 0
  secret_out "$ARGS" | "$JQ" -e --slurpfile cfg "$CONFIG" '
    def clear: (.encrypt_data == null or .encrypt_data == false)
      and (.encrypt_apk == null or .encrypt_apk == false);
    ($cfg | length == 1) and ($cfg[0] | type == "object" and clear)
    and clear and ((.password // "") == "")' >/dev/null 2>&1
}

backup() {
  APK_ERROR=""
  backup_mode_ok || { finish false ERR_MIRROR_ENC; return; }
  PKG="$(jget "$ARGS" '.package')"
  valid_pkg "$PKG" || { finish false ERR_NO_PACKAGE; return; }
  is_root_manager "$PKG" && { audit "refused root manager backup: $PKG"; finish false ERR_ROOT_MANAGER; return; }
  U="$(jget "$ARGS" '.user // 0')"
  repo_user "$U" || { finish false ERR_BAD_REF; return; }
  BACKUPS="$(backups_dir "$U")"
  if ! fw pm path --user "$U" "$PKG" >/dev/null 2>&1 \
     && [ ! -d "/data/user/$U/$PKG" ] && [ ! -d "/data/user_de/$U/$PKG" ]; then
    audit "backup package not installed: $PKG (user $U)"; finish false ERR_PKG_NOT_FOUND; return
  fi
  COMP="$(jget "$ARGS" '.compression')"; { [ -z "$COMP" ] || [ "$COMP" = "null" ]; } && COMP="$(cfg .compression)"; [ -n "$COMP" ] || COMP="zstd:10"
  ENCDATA="$(jget "$ARGS" '.encrypt_data')"; [ "$ENCDATA" = "null" ] && ENCDATA="$(cfg .encrypt_data)"
  ENCAPK="$(jget "$ARGS" '.encrypt_apk')";  [ "$ENCAPK"  = "null" ] && ENCAPK="$(cfg .encrypt_apk)"
  MODE="$(jget "$ARGS" '.mode')"; { [ -z "$MODE" ] || [ "$MODE" = null ]; } && MODE=full
  # Snapshots are always encrypted by restic with the repository password.
  # The per-app/global age passphrase is only for tar and APK archives.
  if [ "$MODE" = snapshot ]; then ENCDATA=false; ENCAPK=false; fi
  PW="$(jget "$ARGS" '.password // empty')"
  # no per-backup passphrase + encryption on -> fall back to the app's stored passphrase, else
  # the global default, so a master password need not be retyped every backup.
  if [ "$MODE" = mirror ] && { [ "$ENCDATA" = true ] || [ "$ENCAPK" = true ]; }; then
    finish false ERR_MIRROR_ENC; return
  fi
  if [ -z "$PW" ] && { [ "$ENCDATA" = true ] || [ "$ENCAPK" = true ]; }; then PW="$(default_pass "$PKG")"; fi
  # encryption requested but no passphrase would silently yield a PLAINTEXT backup;
  # refuse instead so the user never thinks data is encrypted when it is not.
  if { [ "$ENCDATA" = true ] || [ "$ENCAPK" = true ]; } && [ -z "$PW" ]; then
    finish false ERR_CRYPTO_PASS; return; fi
  # refuse clearly if encryption was asked for but this install cannot run it
  if { [ "$ENCDATA" = true ] || [ "$ENCAPK" = true ]; } && ! crypto_available; then
    finish false "$CRYPTO_CODE"; return; fi
  ITEMS="$(jget "$ARGS" '.items | join(" ")')"; { [ -z "$ITEMS" ] || [ "$ITEMS" = "null" ]; } && ITEMS="apk data data_de obb external media"
  # Per-app item-set override (action-mark): a marked app backs up its chosen set of
  # items in bulk, auto and scheduled runs, so those paths honor the app's intent without
  # per-app deselection. A single interactive backup sends manual:true and keeps whatever
  # the user ticked in the modal. The marks live in config.app_items (package -> items).
  if [ "$(jget "$ARGS" '.manual')" != "true" ] && [ -n "$PKG" ]; then
    _ovr="$("$JQ" -r --arg p "$PKG" '(.app_items[$p] // []) | join(" ")' "$STATE/config.json" 2>/dev/null)"
    [ -n "$_ovr" ] && ITEMS="$_ovr"
  fi
  APKLEVEL=10
  use_data_age() { [ "$ENCDATA" = "true" ] && [ -n "$PW" ]; }
  use_apk_age()  { [ "$ENCAPK"  = "true" ] && [ -n "$PW" ]; }
  # A snapshot batch resolves its verification setting once before the loop.
  if [ "$MODE" != snapshot ] || [ "${IN_BATCH:-0}" != 1 ]; then backup_verify_setting; fi

  # dry-run: compute the plan (item types + on-disk sizes) and report it. Writes and
  # modifies nothing (no force-stop, no archives), returns ok with a plan object.
  DRY="$(jget "$ARGS" '.dry_run')"
  if [ "$DRY" = true ]; then
    # in a batch the per-app plan is not shown; count it as a no-op success and move on
    # (writing the plan here would be the batch op's terminal state and end it after app 1).
    if [ "${IN_BATCH:-0}" = 1 ]; then LAST_OK=true; return; fi
    prog 10 planning "$PKG"; audit "dry-run $PKG"
    PLAN='[]'
    add_plan() { [ -e "$2" ] || return 0
      sz="$(du_bytes "$2")"
      PLAN="$(printf '%s' "$PLAN" | "$JQ" --arg t "$1" --arg p "$2" --argjson b "$sz" '. + [{type:$t,path:$p,bytes:$b}]')"; }
    if echo " $ITEMS " | grep -q ' apk '; then
      apk_sources || { finish false ERR_BACKUP_APK; return; }
      asz="$APK_SIZE"
      PLAN="$(printf '%s' "$PLAN" | "$JQ" --argjson b "$asz" '. + [{type:"apk",path:"(installed base + splits)",bytes:$b}]')"
    fi
    echo " $ITEMS " | grep -q ' data '     && add_plan data     "/data/user/$U/$PKG"
    echo " $ITEMS " | grep -q ' data_de '  && add_plan data_de  "/data/user_de/$U/$PKG"
    echo " $ITEMS " | grep -q ' external ' && add_plan external "/data/media/$U/Android/data/$PKG"
    echo " $ITEMS " | grep -q ' obb '      && add_plan obb      "/data/media/$U/Android/obb/$PKG"
    echo " $ITEMS " | grep -q ' media '    && add_plan media    "/data/media/$U/Android/media/$PKG"
    TOTAL="$(printf '%s' "$PLAN" | "$JQ" '[.[].bytes] | add // 0')"
    "$JQ" -n --arg opid "$OPID" --arg pkg "$PKG" --argjson plan "$PLAN" --argjson total "$TOTAL" \
      '{opid:$opid,percent:100,phase:"finished",done:true,ok:true,code:"ERR_NONE",dry_run:true,
        plan:{package:$pkg,items:$plan,total_bytes:$total}}' > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
    return
  fi

  case " $ITEMS " in *" data "*) [ -d "/data/user/$U/$PKG" ] || { audit "backup: no data folder for $PKG (user $U)"; finish false ERR_BACKUP; return; } ;; esac
  if [ "$MODE" = snapshot ]; then
    [ "${SNAP_READY:-0}" = 1 ] || snapshot_start || return
    do_snapshot
    return
  fi
  backup_destination "$MODE" || return
  [ "$MODE" = mirror ]   && { do_mirror;   return; }
  # Full and differential use per-item GNU tar indices. A cloud-only full
  # keeps its indices with the archives on the same rclone destination.
  MK_SNAR=0; DIFF_BASE=""; BASE_SHA=""
  if [ "$MODE" = differential ]; then
    { [ "$DTYPE" = rclone ] || { [ "$DTYPE" = local ] && [ -z "$DPATH" ]; }; } ||
      { finish false ERR_DIFF_LOCAL; return; }
    use_data_age && { finish false ERR_DIFF_ENC; return; }
    [ "${SNAR_OK:-0}" = 1 ] || { finish false ERR_DIFF_UNSUPPORTED; return; }
  fi
  if [ "$MODE" = differential ] && [ "$DTYPE" = local ]; then
    for _bd in "$BACKUPS/$PKG"/*; do
      repo_app_ref "$PKG/${_bd##*/}" || continue
      _bm="$_bd/manifest.json"; regular_input "$_bm" || continue
      [ "$("$JQ" -r '.mode // "full"' "$_bm" 2>/dev/null)" = full ] || continue
      ls "$_bd"/*.snar >/dev/null 2>&1 || continue
      DIFF_BASE="$_bd"
    done
    _bm="$STAGING/base.$OPID.json"
    [ -n "$DIFF_BASE" ] && copy_manifest "$DIFF_BASE" "$_bm" &&
      app_version_ok "$_bm" "${DIFF_BASE##*/}" &&
      verify_payloads "$DIFF_BASE" "$_bm" && BASE_SHA="$(file_hash "$_bm")" ||
      { finish false ERR_NO_BASE; return; }
  elif [ "$MODE" = full ] && ! use_data_age && [ "${SNAR_OK:-0}" = 1 ] &&
       { [ "$DTYPE" = rclone ] || { [ "$DTYPE" = local ] && [ -z "$DPATH" ]; }; }; then
    MK_SNAR=1
  fi

  prog 2 preparing "$PKG"; audit "backup start $PKG"; notify backup_start "$PKG"

  # metadata (shell)
  # dumpsys output is huge; write to a file and parse the file (mksh has no printf
  # builtin, so `printf '%s' "$HUGE"` would hit the external printf's ARG_MAX limit).
  DUMPF="$STATE/staging/dump.$OPID"; fw dumpsys package "$PKG" > "$DUMPF" 2>/dev/null
  VN="$(sed -n 's/.*versionName=\([^ ]*\).*/\1/p' "$DUMPF" | head -1)"
  VC="$(sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' "$DUMPF" | head -1)"; VC="${VC:-0}"
  ISSYS=false; grep -q 'pkgFlags=\[.*SYSTEM' "$DUMPF" && ISSYS=true
  # Record the original privileged status for display only.
  ISPRIV=false; grep -qE 'privateFlags=\[[^]]*PRIVILEGED|pkgFlags=\[[^]]*PRIVILEGED|codePath=/[^ ]*priv-app' "$DUMPF" && ISPRIV=true
  # install-source and enabled-state fidelity (both Neo-Backup and DataBackup keep these):
  # installerPackageName so a restored app keeps its store attribution; the per-user
  # enabled value so an app disabled before backup is disabled again on restore.
  INSTALLER="$(sed -n 's/.*installerPackageName=\([^ ]*\).*/\1/p' "$DUMPF" | head -1)"
  case "$INSTALLER" in null|"") INSTALLER="$(pm_installer "$PKG" "$U")" ;; esac
  ENABLED="$(sed -n "/^ *User $U:/s/.*enabled=\([0-9]*\).*/\1/p" "$DUMPF" | head -1)"
  case "$ENABLED" in ''|*[!0-9]*) ENABLED=0 ;; esac
  # app label (localized), stored in the manifest so the UI can show the real name
  # even after the app is uninstalled; falls back to the package name.
  LABEL=""
  [ -f "$MODDIR/etc/vdbackup_helper.dex" ] && LABEL="$(LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" \
      /system/bin ru.vd171.vdbackup.Helper label "$PKG" "$U" 2>/dev/null | "$JQ" -r '.label // empty' 2>/dev/null)"
  [ -n "$LABEL" ] || LABEL="$PKG"
  # app icon (base64 PNG) stored in the manifest too, so the Backups list shows the
  # icon even when the app is no longer installed.
  ICON_B64=""
  if [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
    _ic="$STATE/staging/ic.$OPID.png"
    LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" /system/bin \
      ru.vd171.vdbackup.Helper icon "$PKG" "$_ic" "$U" >/dev/null 2>&1
    [ -s "$_ic" ] && ICON_B64="$(base64 < "$_ic" | tr -d '\n')"
    rm -f "$_ic"
  fi

  # a custom local destination must be in user storage, never a system/pre-BFU path
  if [ "$DTYPE" = local ] && [ -n "$DPATH" ] && ! safe_local_dest "$DPATH"; then
    audit "refused unsafe local dest $DPATH $PKG"; finish false ERR_DEST_UNSAFE; return
  fi
  if [ "$DTYPE" = local ] && [ -n "$DPATH" ] && ! dest_ready "$DPATH"; then
    audit "destination not available $DPATH $PKG"; finish false ERR_DEST_AUTH; return
  fi
  # free-space guard: the live footprint is an upper bound (the backup is compressed), so
  # if it fits uncompressed it surely fits. Refuse up front instead of filling the disk.
  _spneed=0
  for _sp in $(item_paths); do [ -e "$_sp" ] && { _spneed="$(nsum "$_spneed" "$(du_bytes "$_sp")")"; }; done
  if echo " $ITEMS " | grep -q ' apk '; then
    apk_sources || { finish false ERR_BACKUP_APK; return; }
    _spneed="$(nsum "$_spneed" "$APK_SIZE")"
  else
    SIGNERS=""
    if [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
      apk_read_info installed "$PKG" || { finish false ERR_BACKUP_APK; return; }
      APK_INFO="$APK_RESULT"
      SIGNERS="$(jget "$APK_INFO" .signers)"
      VC="$(jget "$APK_INFO" .versionCode)"
    fi
  fi
  _spfree="$(fs_free "$BACKUPS")"
  if ngt "$_spfree" 0 && ngt "$_spneed" 0 && ngt "$(nsum "$_spneed" 10485760)" "$_spfree"; then
    audit "insufficient space need=$_spneed free=$_spfree $PKG"; finish false ERR_NO_SPACE; return
  fi

  version_timestamp || { finish false ERR_BACKUP; return; }
  version_begin "$BACKUPS" "$PKG" "${TS}_${VC}" || { finish false ERR_BACKUP; return; }
  # The worker's EXIT trap removes an unfinished backup. A batch item runs
  # in its own subshell and must clean up without ending the whole batch.
  if [ "${IN_BATCH:-0}" = 1 ]; then
    trap 'rm -rf "$BK_FAIL" "$STATE/staging/dump.$OPID" 2>/dev/null; _stage_free_all' EXIT
  fi
  if [ "$MODE" = differential ] && [ "$DTYPE" = rclone ]; then
    rclone_diff_base || return
  fi
  IFILE="$DEST/.items.jsonl"; printf '' > "$IFILE" || { finish false ERR_BACKUP; return; }
  _KS_SECRETS=0   # set when the app keeps KeyStore-wrapped secrets (see archive_dir)

  emit_item() { # type archive comp enc orig stored sha ctx uid gid
    "$JQ" -n --arg type "$1" --arg archive "$2" --arg compression "$3" --arg encryption "$4" \
      --argjson orig "${5:-0}" --argjson stored "${6:-0}" --arg sha "$7" --arg ctx "$8" \
      --argjson uid "${9:-0}" --argjson gid "${10:-0}" --arg snapshot "${11:-}" \
      '{type:$type,archive:$archive,compression:$compression,encryption:$encryption,orig_bytes:$orig,stored_bytes:$stored,sha256:$sha,root_context:$ctx,owner_uid:$uid,owner_gid:$gid}
       + (if $snapshot!="" then {snapshot_sha256:$snapshot} else {} end)' >> "$IFILE"; }

  archive_dir() { # type srcpath
    typ="$1"; src="$2"; [ -e "$src" ] || return 0
    parent="$(dirname "$src")"; base="$(basename "$src")"
    ctx="$(ls -Zd "$src" 2>/dev/null | cut -d' ' -f1)"
    uid="$(stat -c %u "$src" 2>/dev/null || echo 0)"; gid="$(stat -c %g "$src" 2>/dev/null || echo 0)"
    orig="$(du_bytes "$src")"
    # AndroidX Security EncryptedSharedPreferences / flutter_secure_storage wrap their secrets
    # (logins, tokens) with a hardware Android KeyStore key that lives OUTSIDE the app data dir and
    # is non-exportable, so it is never in any backup. Worse, that key dies not only on reinstall but
    # whenever the KeyMint backend changes (e.g. switching a keystore-spoofing module), which quietly
    # invalidates every key minted under the old backend. Flag the backup so restore can warn those
    # secrets may not survive (an Android limitation, not a backup failure). Two robust, app-agnostic
    # signals in the CE shared_prefs: the AndroidX keyset marker (a library constant), and the
    # flutter_secure_storage prefs files (its RSA/OAEP mode has no keyset marker, so match the names).
    if [ "$typ" = data ]; then
      if [ -d "$src/shared_prefs" ] && { ls "$src/shared_prefs/"FlutterSecure*.xml >/dev/null 2>&1 \
         || grep -lqE 'androidx_security_crypto_encrypted_[a-z_]*keyset__' "$src/shared_prefs/"*.xml 2>/dev/null; }; then
        _KS_SECRETS=1
      fi
      # native apps hold their KeyStore-backed secrets with no shared_prefs marker: ask keystore2
      # whether this app's uid owns any key (the data dir is owned by the app uid).
      [ "$_KS_SECRETS" = 0 ] && uid_has_keystore_keys "$uid" && _KS_SECRETS=1
    fi
    ext="$(comp_ext "$COMP")"; out="$DEST/${typ}.${ext}"; enc=none
    # internal app data holds regenerable/unsafe dirs: cache & code_cache are
    # throwaway, no_backup is the app's "do not back this up" marker, and lib is a
    # symlink to the APK-extracted native libs (restoring it can break the app).
    # Exclude them from data/data_de unless the user opts to keep cache.
    EXCL=""
    case "$typ" in
      data|data_de)
        EXCL="--exclude=$base/lib --exclude=$base/no_backup"
        [ "$(cfg .include_cache)" = true ] || EXCL="$EXCL --exclude=$base/cache --exclude=$base/code_cache" ;;
    esac
    # Full leaves a GNU-tar snapshot per item so a later Differential can diff
    # against it. The archive stays a normal tar (plain extract restores it fully; the snapshot only
    # matters when a differential is later applied), so this never changes how a Full restores.
    # The snapshot is written by tar under exec_ns (init's mount namespace); the backup dir lives on
    # /data/media (sdcard), which has a DIFFERENT view inside that namespace, so a snapshot written
    # straight to $DEST fails. Write it to the ns-stable staging path (/data/adb) instead and let the
    # shell move it into the backup dir afterwards.
    _snaropt=""; _snarw=""
    if [ "$MODE" = differential ]; then
      _snarw="$STATE/staging/snar.$OPID.$typ"
      regular_input "$DIFF_BASE/${typ}.snar" &&
        "$JQ" -e --arg t "$typ" 'any(.items[]; .type==$t)' "$_bm" >/dev/null ||
        { finish false ERR_NO_BASE; return 1; }
      cp "$DIFF_BASE/${typ}.snar" "$_snarw" || { finish false ERR_BACKUP; return 1; }
      # Old full backups have no snapshot digest. For new ones, bind tar's
      # incremental state to the same manifest as the full archive.
      _snarhash="$("$JQ" -r --arg t "$typ" '.items[]|select(.type==$t)|.snapshot_sha256 // empty' "$_bm")" &&
        { [ -z "$_snarhash" ] || [ "$_snarhash" = "$(file_hash "$_snarw")" ]; } ||
        { finish false ERR_NO_BASE; return 1; }
      _snaropt="--listed-incremental=$_snarw"
    elif [ "${MK_SNAR:-0}" = 1 ]; then
      _snarw="$STATE/staging/snar.$OPID.$typ"; _snaropt="--listed-incremental=$_snarw"
    fi
    # toybox tar crashes at random when it gets exclusions and --selinux together. App data does without the
    # stored labels: a restore takes them from the installed app.
    _tarc="$TARC"; [ "${TOYTAR:-0}" = 1 ] && [ -n "$EXCL" ] && _tarc="-p"
    if use_data_age; then out="$out.age"; enc=age; fi
    pack_checked "$out" "$COMP" - $_tarc $EXCL $_snaropt -C "$parent" -c -- "$base" ||
      { audit "backup archive failed $typ $PKG"; finish false ERR_BACKUP_TAR; return 1; }
    stored="$(stat -c %s "$out" 2>/dev/null || echo 0)"
    sha="$(sha256sum "$out" 2>/dev/null | cut -d' ' -f1)"
    # a Full keeps its snapshot in the backup dir (future differentials base on it); the shell moves it
    # off the ns-stable staging path. A Differential's working copy was seeded from the base and is not
    # a base itself, so it is just dropped (the diff is always taken against the Full).
    _snarhash=""
    if [ "$MODE" = full ] && [ "${MK_SNAR:-0}" = 1 ]; then
      [ -s "$_snarw" ] && cp "$_snarw" "$DEST/${typ}.snar" &&
        _snarhash="$(file_hash "$DEST/${typ}.snar")" || { finish false ERR_BACKUP; return 1; }
    fi
    [ -n "$sha" ] && emit_item "$typ" "$(basename "$out")" "$COMP" "$enc" "$orig" "$stored" "$sha" "${ctx:-}" "$uid" "$gid" "$_snarhash" \
      || { finish false ERR_BACKUP; return 1; }
    if [ -n "$_snarw" ]; then rm -f "$_snarw"; fi
    return 0
  }

  # ART dexopt profiles: the app's compilation profiles (ref/<pkg> + cur/<u>/<pkg>) so a
  # restored app keeps its warm/optimized state instead of recompiling cold. Optional and
  # omitted when absent, checked like data when present.
  archive_profiles() {
    _pr="/data/misc/profiles"; _mem=""
    [ -e "$_pr/ref/$PKG" ]     && _mem="$_mem ref/$PKG"
    [ -e "$_pr/cur/$U/$PKG" ]  && _mem="$_mem cur/$U/$PKG"
    [ -n "$_mem" ] || return 0
    ext="$(comp_ext "$COMP")"; out="$DEST/profiles.${ext}"; enc=none
    if use_data_age; then out="$out.age"; enc=age; fi
    pack_checked "$out" "$COMP" - $TARC -C "$_pr" -c -- $_mem || return 1
    stored="$(stat -c %s "$out" 2>/dev/null || echo 0)"; sha="$(sha256sum "$out" 2>/dev/null | cut -d' ' -f1)"
    emit_item profiles "$(basename "$out")" "$COMP" "$enc" 0 "$stored" "$sha" "" 0 0
  }

  # count selected items for "N of M" progress (apk + the five data trees)
  ITEMN=0; ITEMOF=0
  for _cit in apk data data_de obb external media; do
    echo " $ITEMS " | grep -q " $_cit " && ITEMOF=$(( ITEMOF + 1 ))
  done

  # APK: always compressed, never raw; crypto only if encrypt_apk
  APKS='[]'; PAYLOADS='[]'
  if echo " $ITEMS " | grep -q ' apk '; then
    ITEMN=$(( ITEMN + 1 )); progx 15 apk "$PKG" "" "" "$ITEMN" "$ITEMOF" apk
    save_apks "$DEST" || { finish false ERR_BACKUP_APK; return; }
  fi

  # freeze app, then archive each data item
  prog 30 freezing "$PKG"; freeze "$PKG"
  echo " $ITEMS " | grep -q ' data '     && { ITEMN=$(( ITEMN + 1 )); progx 40 data     "$PKG" "" "" "$ITEMN" "$ITEMOF" data;     archive_dir data     "/data/user/$U/$PKG" || return; }
  echo " $ITEMS " | grep -q ' data_de '  && { ITEMN=$(( ITEMN + 1 )); progx 55 data_de  "$PKG" "" "" "$ITEMN" "$ITEMOF" data_de;  archive_dir data_de  "/data/user_de/$U/$PKG" || return; }
  echo " $ITEMS " | grep -q ' external ' && { ITEMN=$(( ITEMN + 1 )); progx 65 external "$PKG" "" "" "$ITEMN" "$ITEMOF" external; archive_dir external "/data/media/$U/Android/data/$PKG" || return; }
  echo " $ITEMS " | grep -q ' obb '      && { ITEMN=$(( ITEMN + 1 )); progx 72 obb      "$PKG" "" "" "$ITEMN" "$ITEMOF" obb;      archive_dir obb      "/data/media/$U/Android/obb/$PKG" || return; }
  echo " $ITEMS " | grep -q ' media '    && { ITEMN=$(( ITEMN + 1 )); progx 80 media    "$PKG" "" "" "$ITEMN" "$ITEMOF" media;    archive_dir media    "/data/media/$U/Android/media/$PKG" || return; }
  if echo " $ITEMS " | grep -q ' data '; then archive_profiles || { finish false ERR_BACKUP_TAR; return; }; fi

  # framework state (shell)
  prog 86 framework "$PKG"
  # runtime permissions (no awk: toybox lacks it). Slice the runtime section with
  # sed, keep granted= lines, emit "<perm>\t<true|false>", then build JSON via jq.
  # scope to this user's block under "Packages:" first (dumpsys lists runtime permissions
  # per "User N:"; the earlier "Domain verification status:" section has "User N:" lines too)
  PERMS_TSV="$(sed -n '/^Packages:/,/^[^ ]/p' "$DUMPF" | sed -n "/^ *User $U:/,/^ *User [0-9]/p" | sed -n '/runtime permissions:/,/^$/p' | grep 'granted=' | while IFS= read -r ln; do
      nm="${ln%%:*}"; nm="$(printf '%s' "$nm" | tr -d ' \t')"
      case "$ln" in *granted=true*) g=true ;; *) g=false ;; esac
      [ -n "$nm" ] && printf '%s\t%s\n' "$nm" "$g"
    done)"
  PERMS_JSON="$(printf '%s\n' "$PERMS_TSV" | "$JQ" -R -s 'split("\n")|map(select(length>0)|split("\t")|{name:.[0],granted:(.[1]=="true")})')"
  [ -n "$PERMS_JSON" ] || PERMS_JSON='[]'
  # app ops (per user)
  APPOPS_JSON="$(fw cmd appops get --user "$U" "$PKG" 2>/dev/null | "$JQ" -R -s '
      split("\n")|map(select(test(": "))
        |{op:(.|sub("^ +";"")|split(":")[0]|sub("^MIUIOP\\((?<n>[0-9]+)\\)$";.n)), mode:(.|split(": ")[1]|split(";")[0])}
        |select(.op|test("^([A-Z][A-Z0-9_]*|[0-9]{5})$")))')"
  [ -n "$APPOPS_JSON" ] || APPOPS_JSON='[]'
  # Record uid-mode AppOps separately. See fwstate_capture for the shared shape.
  AUID="$(stat -c %u "/data/user/$U/$PKG" 2>/dev/null)"; APPOPS_UID_JSON='[]'
  case "$AUID" in ''|*[!0-9]*) : ;; *)
    APPOPS_UID_JSON="$(fw cmd appops get --uid "$AUID" 2>/dev/null | "$JQ" -R -s '
      split("\n")|map(select(test("^[A-Z][A-Z0-9_]+: "))
        |{op:(.|split(": ")[0]), mode:(.|split(": ")[1]|split(";")[0]|sub(" .*";""))}
        |select(.mode|test("^(ignore|deny|foreground)$")))')"; [ -n "$APPOPS_UID_JSON" ] || APPOPS_UID_JSON='[]' ;;
  esac
  # Record these grants for reference. Only the user can re-enable them.
  #   - Doze battery-exemption (deviceidle whitelist)
  #   - notification-listener components this app has enabled
  #   - accessibility-service components this app has enabled
  _pe="$(printf '%s' "$PKG" | sed 's/\./\\./g')"
  DOZE=false; fw dumpsys deviceidle whitelist 2>/dev/null | grep -qE "(^|,)$_pe(,|\$)" && DOZE=true
  NLJSON="$(fw /system/bin/settings --user "$U" get secure enabled_notification_listeners 2>/dev/null | tr ':' '\n' | grep "^$PKG/" | "$JQ" -R -s 'split("\n")|map(select(length>0))')"; [ -n "$NLJSON" ] || NLJSON='[]'
  ACCJSON="$(fw /system/bin/settings --user "$U" get secure enabled_accessibility_services 2>/dev/null | tr ':' '\n' | grep "^$PKG/" | "$JQ" -R -s 'split("\n")|map(select(length>0))')"; [ -n "$ACCJSON" ] || ACCJSON='[]'
  # ssaid: OPT-IN only (.ssaid arg). The device ANDROID_ID is sensitive and its
  # restore rewrites a system file, so we never capture it unless asked.
  SSAID=""; SSF="/data/system/users/$U/settings_ssaid.xml"
  if [ "$(jget "$ARGS" '.ssaid')" = true ] && [ -f "$SSF" ]; then
    if is_abx "$SSF"; then SSTMP="$STATE/staging/ssaid-cap.$OPID.xml"; abx_to_xml "$SSF" "$SSTMP"; SSX="$(cat "$SSTMP" 2>/dev/null)"; rm -f "$SSTMP"
    else SSX="$(cat "$SSF" 2>/dev/null)"; fi
    SSAID="$(printf '%s' "$SSX" | tr '>' '\n' | grep "package=\"$PKG\"" | grep -o 'value="[0-9a-fA-F]*"' | head -1 | sed 's/value="//;s/"//')"
  fi
  # per-app network policy: OPT-IN only (.netpolicy arg). ROM-specific (LineageOS et al.)
  # <uid-policy> in /data/system/netpolicy.xml; its restore rewrites a system file, so it
  # is captured only when asked. Store the policy integer for the app's current uid.
  NETPOL=""
  if [ "$(jget "$ARGS" '.netpolicy')" = true ]; then
    _npau="$(stat -c %u "/data/user/$U/$PKG" 2>/dev/null)"; case "$_npau" in ''|*[!0-9]*) _npau="" ;; esac
    # Framework-first capture: read the LIVE policy via getUidPolicy. The running NPMS keeps the
    # policy in memory and can lag netpolicy.xml, so a UID with an active REJECT_ALL may have no
    # <uid-policy> entry on disk yet, the file capture then records nothing and the restore has
    # nothing to apply (policy active in memory but absent from the file on disk).
    if [ -n "$_npau" ] && [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
      _ngr="$(LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" \
          /system/bin ru.vd171.vdbackup.Helper netpolicy-get "$_npau" 2>/dev/null)"
      _ngp="$(printf '%s' "$_ngr" | sed -n 's/.*"policy":\(-\{0,1\}[0-9]\{1,\}\).*/\1/p')"
      case "$_ngp" in ''|-*|0) : ;; *) NETPOL="$_ngp" ;; esac
    fi
    # Fallback: parse netpolicy.xml, only when the framework read gave nothing (ROM without the call).
    if [ -z "$NETPOL" ] && [ -n "$_npau" ] && [ -f /data/system/netpolicy.xml ]; then
      _npx="$STATE/staging/npcap.$OPID.xml"
      if is_abx /data/system/netpolicy.xml; then abx_to_xml /data/system/netpolicy.xml "$_npx" 2>/dev/null; else cp /data/system/netpolicy.xml "$_npx"; fi
      # attribute-order-independent: the ABX->XML decode can emit uid/policy in either order
      # (varies by ROM/version), so match the <uid-policy> element by uid, then pull policy.
      NETPOL="$(grep -oE "<uid-policy [^>]*>" "$_npx" 2>/dev/null | grep "uid=\"$_npau\"" | grep -oE 'policy="[0-9]+"' | grep -oE '[0-9]+' | head -1)"
      rm -f "$_npx"
    fi
  fi

  # manifest
  prog 90 manifest "$PKG"
  FP="$(getprop ro.build.fingerprint)"; SDK="$(getprop ro.build.version.sdk)"
  SEL="$(getenforce 2>/dev/null | tr 'A-Z' 'a-z')"
  ROOTSOL=unknown
  if   [ -d /data/adb/ap ]; then ROOTSOL=APatch
  elif [ -e /data/adb/ksud ] || [ -d /data/adb/ksu ]; then ROOTSOL=KernelSU
  elif [ -d /data/adb/magisk ]; then ROOTSOL=Magisk
  fi
  # manifest: APPEND-ONLY and forever restorable (see ARCHITECTURE.md). format_version
  # gates any change; fields may be added but never removed/renamed/repurposed, and
  # restore reads every field defensively so old backups never stop restoring.
  "$JQ" -n \
    --arg producer "VDBackup $(sed -n 's/^version=//p' "$MODDIR/module.prop")" \
    --arg root "$ROOTSOL" \
    --arg created "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson epoch "$(date +%s)" \
    --arg fp "$FP" --argjson sdk "${SDK:-0}" --arg abi "$abi" --arg sel "${SEL:-unknown}" \
    --argjson user "$U" --arg pkg "$PKG" --arg app_label "$LABEL" --arg icon "$ICON_B64" --arg vn "${VN:-}" --argjson vc "${VC:-0}" \
    --argjson issys "$ISSYS" --argjson ispriv "$ISPRIV" --argjson apks "$APKS" --argjson payloads "$PAYLOADS" --arg signers "$SIGNERS" --slurpfile items "$IFILE" \
    --argjson perms "$PERMS_JSON" --argjson appops "$APPOPS_JSON" --argjson appops_uid "$APPOPS_UID_JSON" --arg ssaid "$SSAID" --arg netpolicy "$NETPOL" \
    --argjson doze "$DOZE" --argjson nl "$NLJSON" --argjson acc "$ACCJSON" \
    --arg installer "$INSTALLER" --argjson enabled "$ENABLED" \
    --argjson cache "$([ "$(cfg .include_cache)" = true ] && echo true || echo false)" \
    --argjson kssec "$([ "${_KS_SECRETS:-0}" = 1 ] && echo true || echo false)" \
    --arg ksbk "$([ "${_KS_SECRETS:-0}" = 1 ] && keystore_backend || true)" \
    --arg mode "$MODE" --arg version "${DEST##*/}" --arg base "${DIFF_BASE##*/}" --arg base_sha "$BASE_SHA" \
    '{format_version:1, producer:$producer, created_at:$created, created_epoch:$epoch, mode:$mode, version:$version,
      base:(if $base=="" then null else $base end), base_sha256:(if $base=="" then null else $base_sha end),
      device:{fingerprint:$fp, sdk:$sdk, abi:$abi, selinux:$sel, root:$root},
      user_id:$user,
      package:{name:$pkg, label:$app_label, icon:$icon, versionName:$vn, versionCode:$vc, isSystem:$issys, isPriv:$ispriv,
               installer:$installer, enabled:$enabled, signers:$signers, apk:{files:$apks,payloads:$payloads}},
      preserve:{selinux:true, uid_gid:true, xattr:true, caps:true, modes:true},
      permissions:{runtime:$perms, appops:$appops, appops_uid:$appops_uid, ssaid:$ssaid, netpolicy:$netpolicy,
                   doze_whitelisted:$doze, notification_listeners:$nl, accessibility_services:$acc},
      summary:{items:($items|length),
               orig_bytes:(([$items[].orig_bytes//0]|add)//0),
               stored_bytes:(([$items[].stored_bytes//0]|add)//0),
               de_data_bytes:(([$items[]|select(.type=="data_de").orig_bytes//0]|add)//0),
               encrypted:([$items[].encryption//"none"]|any(.!="none")),
               cache_included:$cache,
               keystore_secrets:$kssec,
               keystore_backend:(if $ksbk=="" then null else $ksbk end),
               types:[$items[].type]},
      items:$items}' > "$DEST/manifest.json" || { finish false ERR_BACKUP; return; }
  rm -f "$IFILE" && manifest_ready "$DEST/manifest.json" && app_manifest_ok "$DEST/manifest.json" || { finish false ERR_BACKUP; return; }
  rm -f "$DUMPF"

  # real verify: re-read each written archive from disk and re-hash it, comparing to
  # the sha256 the manifest recorded at write time (catches truncation / full disk /
  # silent corruption). Gated by .verify arg or cfg .verify, default on for Full.
  if [ "$VERIFY" = true ]; then
    prog 92 verify "$PKG"
    verify_payloads "$DEST" "$DEST/manifest.json" || { audit "verify FAILED $PKG"; finish false ERR_VERIFY; return; }
    audit "verify ok $PKG"
  fi

  # ship the PC recovery guide inside every encrypted backup (openability)
  if use_data_age || use_apk_age; then cp "$MODDIR/etc/RECOVERY.md" "$DEST/RECOVERY.md" 2>/dev/null; fi

  # metadata privacy: an encrypted-data backup must not leak its metadata (permissions,
  # app label/icon, file sizes, SELinux context, the item list) to whoever only holds the files.
  # Keep the full manifest, but encrypted: move it into manifest.full.age (passphrase), leave a
  # NON-SENSITIVE marker in manifest.json so every "a finished backup lives here" loop still finds
  # it, and drop a tiny LISTING stub in two forms, device-key (fast local listing, no passphrase)
  # and passphrase (portable: a moved backup stays identifiable with the passphrase). The package
  # name is the dir name either way (the one accepted residual); every other field is encrypted.
  # Gated on use_data_age only: an APK-only encrypted backup has plaintext data, so hiding its
  # metadata would buy nothing. Runs AFTER verify (which needs the plaintext manifest).
  if use_data_age; then
    # stub = only what the Backups list shows; the package name is already the dir name.
    seal_meta "$DEST" '{format_version, created_at, mode, encrypted:true,
               package:{name:.package.name, label:.package.label, icon:.package.icon,
                        versionName:.package.versionName, versionCode:.package.versionCode},
               keystore_secrets:(.summary.keystore_secrets // false),
               keystore_backend:(.summary.keystore_backend // null),
               has_apk:((.package.apk.files|length)>0), types:(.summary.types // [])}' || { finish false ERR_META_ENC; return; }
  fi

  # transfer the built backup to a remote destination when configured.
  # transfer_full already calls finish false + returns non-zero on failure;
  # do not overwrite that with success.
  # Publish before transfer when a local copy was requested. BK_FAIL only
  # owns private staging, including the differential base recheck files.
  if ! remote_only; then
    version_publish || { finish false ERR_BACKUP; return; }
  fi
  prog 95 transfer "$PKG"; transfer_full || return
  audit "backup done $PKG -> $DEST"; notify backup_done "$PKG"
  # opt-in: apply "keep last N" to a manual (non-batch) backup too, so repeated manual backups of one
  # app do not pile up (the batch/auto path already prunes via its own .keep). Uses the tested prune
  # verb: keeps the newest N real backups, never a pinned one, so it can never leave a stale backup.
  if [ "${IN_BATCH:-0}" != 1 ] && [ "$(cfg .manual_keep)" = true ]; then
    _mk="$(cfg .auto_backup_keep)"; case "$_mk" in ''|*[!0-9]*) _mk=5 ;; esac
    [ "$_mk" -ge 1 ] && "$MODDIR/scripts/helper.sh" prune "$("$JQ" -nc --arg p "$PKG" --argjson u "$U" --argjson k "$_mk" '{package:$p,user:$u,keep:$k}' | base64 | tr -d '\n')" >/dev/null 2>&1
  fi
  finish true ERR_NONE
}

# Decode and validate every selected tree and APK before stopping the app.
do_restore_snapshot() {
  transport_start snapshot || return
  SNAP="$(jget "$ARGS" '.snapshot // "latest"')"
  case "$SNAP" in latest) ;; ''|*[!a-f0-9]*) finish false ERR_BAD_REF; return ;; esac
  [ -n "$DREPO" ] || { finish false ERR_NO_REPO; return; }
  case "$DREPO" in /*) : ;; *) net_guard || return ;; esac
  snapshot_prepare || { finish false ERR_RESTORE; return; }
  prog 5 fetching "$PKG"; audit "restore-snapshot start $PKG"; notify restore_start "$PKG"
  ST="$RESTORE_TMP/snapshot"
  mkdir -m 700 "$ST" || { finish false ERR_RESTORE; return; }
  restic_run restore "$SNAP" --tag "vdbackup,$PKG" --target "$ST" \
      --include "/data/user/$U/$PKG" --include "/data/user_de/$U/$PKG" \
      --include "/data/media/$U/Android/data/$PKG" --include "/data/media/$U/Android/obb/$PKG" \
      --include "/data/media/$U/Android/media/$PKG" --include "/data/app" --include "/system" \
      --include "/product" --include "/vendor" --include "/system_ext" --include "/odm" \
      --include "$STATE/snapmeta/*/$U/$PKG.json" \
      --include "$STATE/snapmeta/$U/$PKG.json" --include "$STATE/snapmeta/$PKG.json" ||
    { restic_failure restore "$?" ERR_RESTORE; finish false ERR_RESTORE; return; }
  SNAPMETA=""
  # Use the ID saved in the snapshot. Restic can copy a snapshot to a repo
  # with a different ID. Still accept both older metadata paths.
  for _meta in "$ST$STATE/snapmeta/"*/"$U/$PKG.json"; do
    [ -e "$_meta" ] || [ -L "$_meta" ] || continue
    _id="${_meta%/"$U/$PKG.json"}"; _id="${_id##*/}"
    case "$_id" in *[!0-9a-f]*) continue ;; esac
    [ "${#_id}" = 64 ] || continue
    [ -z "$SNAPMETA" ] || { finish false ERR_BAD_REF; return; }
    SNAPMETA="$_meta"
  done
  [ -n "$SNAPMETA" ] || SNAPMETA="$ST$STATE/snapmeta/$U/$PKG.json"
  [ -e "$SNAPMETA" ] || [ -L "$SNAPMETA" ] || SNAPMETA="$ST$STATE/snapmeta/$PKG.json"
  transport_info "$SNAPMETA" || { finish false ERR_BAD_REF; return; }
  # A degraded snapshot has no backup-time signer to match to a live app.
  # The data remains available for manual extraction with restic.
  if [ "$("$JQ" -r '.backup_warning // empty' "$RESTORE_TMP/meta.json")" = WARN_SNAPSHOT_APK ]; then
    finish false ERR_SNAPSHOT_IDENTITY; return
  fi
  if want_item apk; then snapshot_apks "$ST" || { finish false ERR_INSTALL; return; }; fi
  stage_transport_trees snapshot "$ST" || { finish false ERR_UNSAFE_ARCHIVE; return; }
  restore_staged_app "$TRANSPORT_VC"
}

do_restore_mirror() {
  transport_start mirror || return
  [ "$DTYPE" = local ] || net_guard || return
  mirror_local_dest || return
  prog 5 fetching "$PKG"; audit "restore-mirror start $PKG"; notify restore_start "$PKG"
  if [ "$DTYPE" = local ]; then
    SRC="$(mirror_dir)"
    case "$SRC" in /sdcard/*) SRC="/data/media/0/${SRC#/sdcard/}" ;; esac
  else
    SRC="$RESTORE_TMP/mirror"
    mkdir -m 700 "$SRC" &&
      exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" copy "$DREMOTE:$(mirror_dir)" "$SRC" >/dev/null 2>&1 ||
      { finish false ERR_TRANSFER; return; }
  fi
  transport_info "$SRC/meta.json" || { finish false ERR_BAD_REF; return; }
  if want_item apk; then mirror_apks "$SRC" || { finish false ERR_INSTALL; return; }; fi
  stage_transport_trees mirror "$SRC" || { finish false ERR_UNSAFE_ARCHIVE; return; }
  restore_staged_app "$TRANSPORT_VC"
}

# ----------------------------------------------------------------------
restore() {
  [ "$(jget "$ARGS" '.mode')" = snapshot ] && { do_restore_snapshot; return; }
  [ "$(jget "$ARGS" '.mode')" = mirror ]   && { do_restore_mirror;   return; }
  REF="$(jget "$ARGS" '.ref')"
  ASSYS="$(jget "$ARGS" '.as_system')"; DATAONLY="$(jget "$ARGS" '.data_only')"
  app_reference && repo_user "$U" && restore_tmp || { finish false ERR_BAD_REF; return; }
  M="$RESTORE_TMP/manifest.json"
  copy_manifest "$REF" "$M" || { finish false ERR_MANIFEST_SHA; return; }
  PW="$(jget "$ARGS" '.password // empty')"
  restore_selection || { finish false ERR_BAD_REF; return; }
  is_root_manager "$PKG" && { audit "refused root manager restore: $PKG"; finish false ERR_ROOT_MANAGER; return; }
  # Check the entire decrypted manifest, including the decryption status,
  # before opening any archive named in it. A batch may supply a fallback.
  _bpw="$(jget "$ARGS" '.batch_password // empty')"
  if [ -f "$REF/manifest.full.age" ]; then
    [ -n "$PW" ] || PW="$(default_pass "$PKG")"
    [ -n "$PW" ] || PW="$_bpw"
    [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }
    crypto_available || { finish false "$CRYPTO_CODE"; return; }
    M="$RESTORE_TMP/full.json"
    reveal_mani "$REF" "$M"; _rc=$?
    if [ "$_rc" = 1 ] && [ -n "$_bpw" ] && [ "$PW" != "$_bpw" ]; then
      PW="$_bpw"; reveal_mani "$REF" "$M"; _rc=$?
    fi
    [ "$_rc" != 2 ] || { finish false ERR_MANIFEST_SHA; return; }
    [ "$_rc" = 0 ] || { finish false ERR_CRYPTO_PASS; return; }
  fi
  app_manifest_ok "$M" && app_version_ok "$M" "${REF##*/}" ||
    { finish false ERR_BAD_REF; return; }
  if [ ! -f "$REF/manifest.full.age" ]; then
    restore_password "$_bpw" || return
  fi
  # A boot-time data restore must still refer to the manifest selected
  # before reboot, including all archive hashes and the differential base.
  _approved="$(jget "$ARGS" '.approved_sha256 // empty')"
  [ -z "$_approved" ] || [ "$(file_hash "$M")" = "$_approved" ] ||
    { finish false ERR_MANIFEST_SHA; return; }

  # Perform the same preflight for test and live restore, before install or freeze.
  prog 5 testing "$PKG"
  stage_items || { finish false ERR_UNSAFE_ARCHIVE; return; }
  stage_apks || { finish false ERR_INSTALL; return; }
  if [ "$DATAONLY" = true ] && [ -n "$_approved" ]; then
    EXPECTED_SIGNERS="$(jget "$ARGS" '.signers // empty')"
    [ -n "$EXPECTED_SIGNERS" ] || { finish false ERR_INSTALL; return; }
  fi
  [ "$TTOTAL" -gt 0 ] || { finish false ERR_NO_BACKUP; return; }
  plan_fits || { finish false ERR_NO_SPACE; return; }
  _testing="$(jget "$ARGS" '.test')"
  if [ -z "$APK_DIR" ]; then
    [ "$ASSYS" != true ] || { finish false ERR_INSTALL; return; }
    # A legacy integrity test has no signer to compare. Modern data-only
    # tests must enforce the same live identity check as an actual restore.
    if [ "$_testing" != true ] || [ -n "$EXPECTED_SIGNERS" ]; then
      live_app || { finish false ERR_INSTALL; return; }
    fi
  fi
  if [ "$_testing" = true ]; then
    if [ "${IN_BATCH:-0}" = 1 ]; then finish true ERR_NONE; return; fi
    "$JQ" -n --arg opid "$OPID" --arg pkg "$PKG" --argjson total "$TTOTAL" \
      '{opid:$opid,percent:100,phase:"finished",done:true,ok:true,code:"ERR_NONE",
        restore_test:true,package:$pkg,archives:$total,failed:0,errors:[]}' > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
    return
  fi

  prog 3 fetching "$PKG"; audit "restore start $PKG"; notify restore_start "$PKG"

  freeze "$PKG"

  # restore as a system app: mount the backed-up APK(s) in /system (no pm-install, so PMS
  # scans it as a real system app at next boot) and defer the data restore to that boot,
  # when the app finally has a uid and data dir. Encrypted data is not deferred (the
  # passphrase is not persisted): mount only, the user restores that data after the reboot.
  if [ "$ASSYS" = true ]; then
    prog 25 installing "$PKG"
    _as="$APK_DIR"; _asbase="$_as/base.apk"; _assplits=""
    [ -f "$_asbase" ] || { finish false ERR_INSTALL; return; }
    for af in "$_as"/*.apk; do
      [ "$af" = "$_asbase" ] || _assplits="$_assplits $af"
    done
    _spj="$(for s in $_assplits; do printf '%s\n' "$s"; done | "$JQ" -R -s 'split("\n")|map(select(length>0))')"
    # The user approved a system app. Privileged mounting requires its own
    # explicit sysmount action and must never be selected by the manifest.
    _margs="$(printf '{"apk":"%s","splits":%s,"priv":false,"package":"%s"}' "$_asbase" "$_spj" "$PKG" | base64 | tr -d '\n')"
    _mres="$("$MODDIR/scripts/helper.sh" sysmount-apk "$_margs" 2>/dev/null)"
    if ! printf '%s' "$_mres" | grep -q '"ok":true'; then
      _mc="$(printf '%s' "$_mres" | "$JQ" -r '.code // "ERR_SYSMOUNT"' 2>/dev/null)"
      audit "restore-as-system mount failed $PKG: ${_mc:-ERR_SYSMOUNT}"; finish false "${_mc:-ERR_SYSMOUNT}"; return
    fi
    _pd=false
    if [ "$TTOTAL" -gt "$(jget "$EXPECTED" .count)" ] &&
       [ "$M" = "$RESTORE_TMP/manifest.json" ] &&
       "$JQ" -e 'all(.items[]; .archive | endswith(".age") | not)' "$M" >/dev/null; then
      _pending="$STATE/pending_sysrestore/$PKG.json"
      mkdir -p "$STATE/pending_sysrestore" && _approved="$(file_hash "$M")" &&
        "$JQ" -ce --arg ref "$REF" --argjson user "$U" --arg pkg "$PKG" --arg selected "$RITEMS" \
          --arg approval "$_approved" --arg signers "$EXPECTED_SIGNERS" '
          [.items[] | select($selected=="" or (.type as $t | $selected|split(" ")|index($t)!=null)) | .type] as $types |
          select(($types|length)>0) |
          {ref:$ref,user:$user,package:$pkg,items:$types,approved_sha256:$approval,signers:$signers}' "$M" > "$_pending.$OPID" &&
        mv -f "$_pending.$OPID" "$_pending" ||
        { rm -f "$_pending.$OPID"; finish false ERR_RESTORE; return; }
      _pd=true
    fi
    audit "restore-as-system mounted $PKG pending_data=$_pd"
    "$JQ" -nc --arg opid "$OPID" --arg pkg "$PKG" --argjson pd "$_pd" \
      '{opid:$opid,percent:100,phase:"finished",done:true,ok:true,code:"ERR_NONE",as_system:true,reboot_needed:true,pending_data:$pd,package:$pkg}' > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
    return
  fi

  if [ -n "$APK_DIR" ]; then
    prog 25 installing "$PKG"
    install_apks "$("$JQ" -r '.package.installer // empty' "$M")" && live_app \
      || { finish false ERR_INSTALL; return; }
  fi

  # restore each data item + remap ownership/context
  prog 55 extracting "$PKG"
  apply_items || { finish false ERR_RESTORE; return; }

  # Never grant permissions, change AppOps, or enable services from a
  # backup. Only explicit per-operation requests below may alter settings.
  prog 90 framework "$PKG"
  # deep install-source spoof (OPT-IN per-op): also forge initiatingPackageName +
  # packageSource in packages.xml so the app looks fully Play-installed. Reboot required.
  if [ -n "$APK_DIR" ] && [ "$(jget "$ARGS" '.deep_spoof')" = true ]; then
    DSP="$(cfg .spoof_installer_pkg)"; { [ -z "$DSP" ] || [ "$DSP" = null ]; } && DSP=com.android.vending
    deep_spoof_installer "$PKG" "$DSP" || true
  fi
  [ -n "$APK_DIR" ] && verify_install_source   # record/verify the live install source post-install
  # ssaid: OPT-IN only (.ssaid arg). Rewrites the device ANDROID_ID file; applies
  # after the next reboot (the settings provider caches it). Edit is validated by a
  # decode round-trip before the live file is overwritten; any failure leaves it untouched.
  SS="$("$JQ" -r '.permissions.ssaid // empty' "$M" 2>/dev/null)"
  # A single restore passes .ssaid=true (whole op); a batch restore passes .ssaid_pkgs, the apps
  # the user ticked for SSAID, so the device ID is applied per-app, not broadly.
  _want_ssaid=false
  [ "$(jget "$ARGS" '.ssaid')" = true ] && _want_ssaid=true
  [ "$_want_ssaid" = true ] || { jget "$ARGS" '.ssaid_pkgs[]?' 2>/dev/null | grep -qxF "$PKG" && _want_ssaid=true; }
  if [ "$_want_ssaid" = true ]; then
    case "$SS" in ''|null|*[!0-9a-fA-F]*) : ;; *) ssaid_restore "$PKG" "$U" "$SS" ;; esac
  elif [ -n "$SS" ] && [ "$SS" != null ]; then
    audit "ssaid present in backup but not opted in $PKG"
  fi
  # per-app network policy: OPT-IN only (.netpolicy). Applied live via NetworkPolicyManager
  # for the new uid, falling back to rewriting /data/system/netpolicy.xml. ROM-specific.
  NP="$("$JQ" -r '.permissions.netpolicy // empty' "$M" 2>/dev/null)"
  if [ "$(jget "$ARGS" '.netpolicy')" = true ]; then
    case "$NP" in ''|null|0|*[!0-9]*) : ;; *) netpolicy_restore "$PKG" "$U" "$NP" ;; esac
  elif [ -n "$NP" ] && [ "$NP" != null ] && [ "$NP" != 0 ]; then
    audit "netpolicy present in backup but not opted in $PKG"
  fi
  prog 97 framework "$PKG"
  # This app kept secrets (logins/tokens) behind an Android KeyStore key that no backup can carry.
  # The data was restored, but those secrets may not decrypt here, so warn (not an error). If the
  # KeyStore/KeyMint backend changed since the backup (e.g. TrickyStore -> teesim), the old keys are
  # definitely dead: say so with the sharper, backend-aware warning.
  _rwarn=""
  if [ "$("$JQ" -r '.summary.keystore_secrets // false' "$M" 2>/dev/null)" = true ]; then
    _bkbk="$("$JQ" -r '.summary.keystore_backend // empty' "$M" 2>/dev/null)"; _curbk="$(keystore_backend)"
    if [ -n "$_bkbk" ] && [ "$_bkbk" != "$_curbk" ]; then
      _rwarn=WARN_KEYSTORE_BACKEND_CHANGED; audit "restored KeyStore app; backend changed ($_bkbk -> $_curbk), secrets will not decrypt $PKG"
    else
      _rwarn=WARN_KEYSTORE_SECRETS; audit "restored KeyStore-backed secrets app; login may need redoing $PKG"
    fi
  fi
  audit "restore done $PKG"; notify restore_done "$PKG"
  finish true ERR_NONE "$_rwarn"
}

. "$MODDIR/scripts/import.sh"

# ----------------------------------------------------------------------
# Special (system-wide) backups: messages (SMS/MMS), contacts + call log, Wi-Fi,
# Bluetooth. Raw mode archives the owning data/misc paths faithfully (SELinux/xattr
# via $TARC). Restore is same-device/same-ROM faithful. A portable content:// export
# sidecar is produced separately by the dex helper. Restore is reboot-required and
# gated behind heavy UI friction (it overwrites live system state).
special_candidates() {   # <category>; echoes every path the category owns, one per line
  case "$1" in
    messages)  set -- "/data/user/${U:-0}/com.android.providers.telephony" "/data/user_de/${U:-0}/com.android.providers.telephony" ;;
    rcs)       set -- "/data/user/${U:-0}/com.google.android.apps.messaging" "/data/user_de/${U:-0}/com.google.android.apps.messaging" ;;   # RCS lives in Google Messages' own data (bugle_db), not the telephony provider
    contacts)  set -- "/data/user/${U:-0}/com.android.providers.contacts"  "/data/user_de/${U:-0}/com.android.providers.contacts" ;;
    wifi)      set -- /data/misc/wifi /data/misc/apexdata/com.android.wifi ;;          # device-level, not per-user
    bluetooth) set -- /data/misc/bluedroid /data/misc/bluetooth "/data/user/${U:-0}/com.android.bluetooth" ;;
    calendar)  set -- "/data/user/${U:-0}/com.android.providers.calendar" "/data/user_de/${U:-0}/com.android.providers.calendar" ;;
    wallpaper) set -- "/data/system/users/${U:-0}/wallpaper" "/data/system/users/${U:-0}/wallpaper_lock" "/data/system/users/${U:-0}/wallpaper_info.xml" ;;
    *) return 1 ;;
  esac
  printf '%s\n' "$@"
}
special_paths() {   # <category>; echoes each existing owned path, one per line
  special_candidates "$1" | while IFS= read -r _p; do [ -e "$_p" ] && printf '%s\n' "$_p"; done
}

# Portable export sidecar for special backups: read the provider SQLite dbs with the
# bundled sqlite3 (-json, robust against commas/newlines in message bodies, unlike the
# `content` CLI, and no ActivityThread which hangs on A16) and write openable JSON next
# to the raw archives. Reads a COPY of each db so the live one is never locked. The raw
# archive stays the source of truth; this is the cross-device/openable layer.
special_export() {   # <category> <dest-dir>
  _cat="$1"; _ed="$2"
  command -v "$SQLITE" >/dev/null 2>&1 || { audit "portable export: no sqlite3"; return 0; }
  _stg="$(mktemp -d "$STAGING/sqx.$OPID.XXXXXXXX")" || { finish false ERR_BACKUP; exit 1; }
  _copy() { exec_ns cp "$1" "$_stg/" 2>/dev/null; }   # copy db (rollback-journal mode: .db alone is consistent)
  _jexport() {  # <db> <sql> <outfile>
    [ -f "$1" ] || return 0
    "$SQLITE" -readonly -json "$1" "$2" > "$3" 2>/dev/null ||
      "$SQLITE" -json "$1" "$2" > "$3" 2>/dev/null || { rm -f "$3"; return 0; }
    [ -s "$3" ] || { rm -f "$3"; return 0; }
    # sidecars hold plaintext message bodies/contacts: encrypt them too when the
    # backup is encrypted, so the portable copy never leaks what the archive protects.
    # If encryption fails, DROP the plaintext (never leak) rather than leave it behind.
    if use_special_age; then
      seal_file "$3" "$3.age" && rm -f "$3" || { finish false ERR_META_ENC; exit 1; }
    fi
  }
  case "$_cat" in
    messages)
      _db="/data/user/$U/com.android.providers.telephony/databases/mmssms.db"
      exec_ns test -f "$_db" && { _copy "$_db"; _jexport "$_stg/mmssms.db" \
        "SELECT _id,thread_id,address,person,date,date_sent,protocol,read,status,type,subject,body,service_center FROM sms ORDER BY date;" \
        "$_ed/sms.json"; } ;;
    rcs)
      # Google Messages (Bugle): bugle_db holds RCS + the app's SMS/MMS, told apart by message_protocol.
      # WAL mode -> copy the -wal/-shm too so recent messages are included. Timestamps are Bugle epoch
      # (microseconds). Body text lives in `parts`, sender in `participants`.
      _db="/data/user/$U/com.google.android.apps.messaging/databases/bugle_db"
      exec_ns test -f "$_db" && { _copy "$_db"; _copy "$_db-wal"; _copy "$_db-shm"; _jexport "$_stg/bugle_db" \
        "SELECT m._id,m.conversation_id,m.message_protocol,CASE m.message_protocol WHEN 3 THEN 'RCS' WHEN 0 THEN 'SMS/MMS' ELSE 'other('||m.message_protocol||')' END AS kind,m.sent_timestamp,m.received_timestamp,m.read,(SELECT send_destination FROM participants WHERE _id=m.sender_id) AS sender,(SELECT group_concat(text,char(10)) FROM parts WHERE message_id=m._id AND text IS NOT NULL AND text<>'') AS text FROM messages m ORDER BY COALESCE(NULLIF(m.received_timestamp,0),m.sent_timestamp);" \
        "$_ed/rcs.json"; } ;;
    contacts)
      _cl="/data/user/$U/com.android.providers.contacts/databases/calllog.db"
      exec_ns test -f "$_cl" && { _copy "$_cl"; _jexport "$_stg/calllog.db" \
        "SELECT _id,number,date,duration,type,name,countryiso,geocoded_location FROM calls ORDER BY date;" \
        "$_ed/calls.json"; }
      _cc="/data/user/$U/com.android.providers.contacts/databases/contacts2.db"
      exec_ns test -f "$_cc" && { _copy "$_cc"; _jexport "$_stg/contacts2.db" \
        "SELECT rc._id AS contact_id, (SELECT d1.data1 FROM data d1 WHERE d1.raw_contact_id=rc._id AND d1.mimetype_id=(SELECT _id FROM mimetypes WHERE mimetype='vnd.android.cursor.item/name') LIMIT 1) AS name, (SELECT group_concat(d2.data1,';') FROM data d2 WHERE d2.raw_contact_id=rc._id AND d2.mimetype_id=(SELECT _id FROM mimetypes WHERE mimetype='vnd.android.cursor.item/phone_v2')) AS phones, (SELECT group_concat(d3.data1,';') FROM data d3 WHERE d3.raw_contact_id=rc._id AND d3.mimetype_id=(SELECT _id FROM mimetypes WHERE mimetype='vnd.android.cursor.item/email_v2')) AS emails FROM raw_contacts rc WHERE rc.deleted=0;" \
        "$_ed/contacts.json"; } ;;
    calendar)
      _cdb="/data/user/$U/com.android.providers.calendar/databases/calendar.db"
      exec_ns test -f "$_cdb" && { _copy "$_cdb"; _jexport "$_stg/calendar.db" \
        "SELECT _id,calendar_id,title,eventLocation,description,dtstart,dtend,eventTimezone,allDay,rrule,duration FROM Events ORDER BY dtstart;" \
        "$_ed/calendar.json"; } ;;
  esac
  exec_ns rm -rf "$_stg" 2>/dev/null
}

# Settings-based special categories (dns, system_settings) are NOT path-based: they
# are read and re-applied through the framework `settings` tool (an app_process
# wrapper, so clear LD_LIBRARY_PATH or the bundled Termux libs shadow ART's libs,
# same hazard as abx2xml). `settings put` is idempotent (overwrite), so a re-restore
# never duplicates anything. DEST/IFILE/use_special_age/emit_special_settings come
# from do_special_backup; REF from do_special_restore.
sget() { fw /system/bin/settings "$@"; }
# encrypt a settings sidecar in place when the backup is encrypted; drop the
# plaintext (never leak) if encryption fails. Mirrors special_export's _jexport.
enc_sidecar() {   # <plaintext-file>
  use_special_age || return 0
  seal_file "$1" "$1.age" && rm -f "$1"
}
special_dns_export() {   # private DNS (mode + specifier) -> dns.json, no raw archive
  _m="$(sget get global private_dns_mode 2>/dev/null)" || return 1; case "$_m" in null) _m="" ;; esac
  _s="$(sget get global private_dns_specifier 2>/dev/null)" || return 1; case "$_s" in null) _s="" ;; esac
  "$JQ" -n --arg mode "$_m" --arg specifier "$_s" '{mode:$mode,specifier:$specifier}' > "$DEST/dns.json" || return 1
  enc_sidecar "$DEST/dns.json" || return 1
  emit_special_settings dns '["dns.json"]'
}
special_sys_export() {   # full system/global/secure settings dump (opt-in, sensitive)
  _files='[]'
  for _ns in system global secure; do
    sget list "$_ns" > "$DEST/settings_$_ns.txt" 2>/dev/null || return 1
    if [ -s "$DEST/settings_$_ns.txt" ]; then
      enc_sidecar "$DEST/settings_$_ns.txt" || return 1
      _files="$(printf '%s' "$_files" | "$JQ" --arg f "settings_$_ns.txt" '. + [$f]')" || return 1
    else rm -f "$DEST/settings_$_ns.txt"; fi
  done
  [ "$_files" != "[]" ] && emit_special_settings system_settings "$_files"
}
# Decode all requested settings before any live change. Keep the list of
# names fixed, never interpret a path supplied by a manifest as a command.
stage_settings() (
  item="$1"; dir="$2"
  mkdir -m 700 "$dir" &&
    "$JQ" -er --argjson i "$item" '.items[$i] | .category as $c |
      .files | select(type=="array" and length>0 and (unique|length)==length) |
      select(if $c=="dns" then .==["dns.json"]
        elif $c=="system_settings" then all(.[]; IN("settings_system.txt","settings_global.txt","settings_secure.txt"))
        else false end) | .[]' "$M" > "$dir/list" || exit 1
  while IFS= read -r name; do
    case "$3" in
      age-scrypt) regular_input "$REF/$name.age" && dec_age "$REF/$name.age" > "$dir/$name" || exit 1 ;;
      none) regular_input "$REF/$name" && cp "$REF/$name" "$dir/$name" || exit 1 ;;
      *) exit 1 ;;
    esac
    [ -s "$dir/$name" ] || exit 1
    if [ "$name" = dns.json ]; then
      "$JQ" -se 'length==1 and (.[0]|(.mode|type=="string") and (.specifier|type=="string"))' "$dir/$name" >/dev/null || exit 1
    fi
  done < "$dir/list"
)

apply_settings() (
  while IFS= read -r name; do
    if [ "$name" = dns.json ]; then
      for key in mode specifier; do
        value="$("$JQ" -r ".$key" "$1/$name")" || exit 1
        case "$value" in ""|null) continue ;; esac
        sget put global "private_dns_$key" "$value" >/dev/null 2>&1 || exit 1
      done
    else
      ns="${name#settings_}"; ns="${ns%.txt}"
      while IFS= read -r line; do
        case "$line" in =*) continue ;; *=*) ;; *) continue ;; esac
        sget put "$ns" "${line%%=*}" "${line#*=}" >/dev/null 2>&1 || exit 1
      done < "$1/$name"
    fi
  done < "$1/list"
  audit "settings restored"
)

do_special_backup() {
  U="$(jget "$ARGS" '.user // 0')"
  repo_user "$U" || { finish false ERR_BAD_REF; return; }
  CATS="$(jget "$ARGS" '.categories | join(" ")')"; { [ -z "$CATS" ] || [ "$CATS" = null ]; } && { finish false ERR_NO_CATEGORY; return; }
  COMP="$(jget "$ARGS" '.compression')"; { [ -z "$COMP" ] || [ "$COMP" = null ]; } && COMP="$(cfg .compression)"; [ -n "$COMP" ] || COMP="zstd:10"
  PW="$(jget "$ARGS" '.password // empty')"
  PORTABLE="$(jget "$ARGS" '.portable')"   # also emit openable JSON sidecars (default on)
  # system_settings is opt-in + sensitive (it overwrites device settings on restore),
  # gated by an explicit .system_settings flag exactly like ssaid; default OFF.
  SYSSET="$(jget "$ARGS" '.system_settings')"
  ENCDATA="$(jget "$ARGS" '.encrypt_data')"; [ "$ENCDATA" = null ] && ENCDATA="$(cfg .encrypt_data)"
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then PW="$(default_pass special)"; fi
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then finish false ERR_CRYPTO_PASS; return; fi   # never fall back to plaintext
  use_special_age() { [ -n "$PW" ]; }
  if use_special_age && ! crypto_available; then finish false "$CRYPTO_CODE"; return; fi
  prog 2 preparing "special"; audit "special-backup start $CATS"; notify backup_start "special"
  BACKUPS="$(local_store "$(jget "$ARGS" '.dest // empty')" "$(backups_dir "$U")")" && dest_ready "$BACKUPS" ||
    { finish false ERR_DEST_AUTH; return; }
  version_timestamp && version_begin "$BACKUPS" ".special" "$TS" || { finish false ERR_BACKUP; return; }
  IFILE="$DEST/.items.jsonl"; : > "$IFILE" || { finish false ERR_BACKUP; return; }
  emit_special() {  # <cat> <archive> <srcpath> <ctx> <sha>
    "$JQ" -n --arg category "$1" --arg archive "$2" --arg path "$3" --arg ctx "$4" --arg sha "$5" \
      --arg enc "$(use_special_age && echo age-scrypt || echo none)" --arg comp "$COMP" \
      '{category:$category,kind:"path",archive:$archive,source_path:$path,root_context:$ctx,sha256:$sha,encryption:$enc,compression:$comp}' >> "$IFILE"; }
  emit_special_settings() {  # <cat> <files-json-array>
    "$JQ" -n --arg category "$1" --argjson files "$2" \
      --arg enc "$(use_special_age && echo age-scrypt || echo none)" \
      '{category:$category,kind:"settings",files:$files,encryption:$enc}' >> "$IFILE"; }
  pct=10; nc=0; for _c in $CATS; do nc=$((nc+1)); done; [ "$nc" -gt 0 ] || nc=1
  done_c=0
  for cat in $CATS; do
    case "$cat" in
      dns)             special_dns_export || { finish false ERR_META_ENC; return; } ;;
      system_settings) if [ "$SYSSET" = true ]; then special_sys_export || { finish false ERR_META_ENC; return; }
                       else audit "special-backup skip system_settings (not opted in)"; fi ;;
      *)
        idx=0
        special_paths "$cat" | while IFS= read -r src; do
          [ -e "$src" ] || continue
          idx=$((idx+1))
          parent="$(dirname "$src")"; base="$(basename "$src")"
          ctx="$(ls -Zd "$src" 2>/dev/null | cut -d' ' -f1)"
          ext="$(comp_ext "$COMP")"; arc="$cat.$idx.$ext"; use_special_age && arc="$arc.age"
          pack_checked "$DEST/$arc" "$COMP" - $TARC -C "$parent" -c -- "$base" &&
            sha="$(file_hash "$DEST/$arc")" &&
            emit_special "$cat" "$arc" "$src" "$ctx" "$sha" || exit 1
        done || { finish false ERR_BACKUP_TAR; return; }
        [ "$PORTABLE" != false ] && special_export "$cat" "$DEST" ;;
    esac
    # a selected category that produced nothing (no provider path on this device, or every
    # archive failed) is a failed backup, not an empty success.
    if [ "$cat" != system_settings ] || [ "$SYSSET" = true ]; then
      "$JQ" -se --arg c "$cat" 'any(.[]; .category == $c)' "$IFILE" >/dev/null 2>&1 || { finish false ERR_BACKUP; return; }
    fi
    done_c=$((done_c+1)); prog $(( 10 + done_c * 80 / nc )) archiving "$cat"
  done
  prog 92 manifest "special"
  FP="$(getprop ro.build.fingerprint)"; SDK="$(getprop ro.build.version.sdk)"; SEL="$(getenforce 2>/dev/null | tr 'A-Z' 'a-z')"
  "$JQ" -n --arg producer "VDBackup $(sed -n 's/^version=//p' "$MODDIR/module.prop")" \
    --arg created "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson epoch "$(date +%s)" \
    --arg fp "$FP" --argjson sdk "${SDK:-0}" --arg abi "$abi" --arg sel "${SEL:-unknown}" \
    --argjson user "$U" --arg cats "$CATS" --slurpfile items "$IFILE" \
    '{format_version:1, kind:"special", user_id:$user, producer:$producer, created_at:$created, created_epoch:$epoch,
      device:{fingerprint:$fp, sdk:$sdk, abi:$abi, selinux:$sel},
      categories:($cats|split(" ")), items:$items}' > "$DEST/manifest.json" || { finish false ERR_BACKUP; return; }
  rm -f "$IFILE" || { finish false ERR_BACKUP; return; }
  manifest_ready "$DEST/manifest.json" || { finish false ERR_BACKUP_INCOMPLETE; return; }
  # seal the metadata when encrypted, like the Full app backup, the list shows the categories
  # from the device-key stub; an attacker with the files reads neither manifest nor stub.
  if use_special_age; then
    seal_meta "$DEST" '{format_version, created_at, encrypted:true, kind, categories:(.categories // [])}' || { finish false ERR_META_ENC; return; }
    cp "$MODDIR/etc/RECOVERY.md" "$DEST/RECOVERY.md" 2>/dev/null
  fi
  version_publish || { finish false ERR_BACKUP; return; }
  audit "special-backup done $CATS -> $DEST"; notify backup_done "special"
  finish true ERR_NONE
}

special_selection() {
  REF="$(jget "$ARGS" '.ref')"
  U="$(jget "$ARGS" '.user')"
  typed_ref .special && restore_tmp || { finish false ERR_BAD_REF; return 1; }
  WANTC="$(jget "$ARGS" '.categories |
    if type=="array" and length>0 and all(.[]; IN("messages","rcs","contacts","calls","wifi","bluetooth","calendar","wallpaper","dns","system_settings"))
    then unique | join(" ") else error("invalid selection") end')" ||
    { finish false ERR_NO_CATEGORY; return 1; }
}

do_special_restore() {
  special_selection || return
  M="$RESTORE_TMP/manifest.json"
  copy_manifest "$REF" "$M" || { finish false ERR_MANIFEST_SHA; return; }
  [ "$(jget "$ARGS" '.confirm')" = true ] || { finish false ERR_CONFIRM; return; }   # heavy-friction gate
  PW="$(jget "$ARGS" '.password // empty')"
  # encrypted-manifest -> decrypt the real manifest with the passphrase before reading its fields
  if [ -f "$REF/manifest.full.age" ]; then
    [ -n "$PW" ] || PW="$(default_pass special)"
    [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }
    crypto_available || { finish false "$CRYPTO_CODE"; return; }
    _pm="$RESTORE_TMP/full"; reveal_mani "$REF" "$_pm"; _rr=$?
    [ "$_rr" = 1 ] && { finish false ERR_CRYPTO_PASS; return; }
    [ "$_rr" = 2 ] && { finish false ERR_MANIFEST_SHA; return; }
    M="$_pm"
  fi
  if "$JQ" -e '[.items[]?|select(.encryption=="age-scrypt")]|length>0' "$M" >/dev/null 2>&1 && [ -z "$PW" ]; then
    finish false ERR_CRYPTO_PASS; return; fi
  if "$JQ" -e '[.items[]?|select(.encryption=="age-scrypt")]|length>0' "$M" >/dev/null 2>&1 && ! crypto_available; then
    finish false "$CRYPTO_CODE"; return; fi
  want_cat() { case " $WANTC " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
  SYSSET="$(jget "$ARGS" '.system_settings')"
  prog 5 preparing "special"; audit "special-restore start $REF"; notify restore_start "special"
  "$JQ" -e --arg u "$U" --arg want "$WANTC" --arg sys "$SYSSET" '
    .kind=="special" and ((.user_id // .user // $u)|tostring)==$u and (.items|type=="array" and length>0) and
    ((($want|split(" ")) - [.items[].category])|length)==0 and
    ($sys=="true" or ($want|split(" ")|index("system_settings"))==null) and
    all(.items[]; (.category|test("^[a-z_]+\\z")) and
    (.kind=="settings" or ((.archive|test("^[a-z_]+[.][0-9]+[.]tar([.](gz|zst|lz4))?([.]age)?\\z")) and
      (.sha256|test("^[a-f0-9]{64}\\z")) and
      (.source_path|test("[[:cntrl:]]")|not))))' "$M" >/dev/null || { finish false ERR_BAD_REF; return; }
  _appl=0
  for _phase in check apply; do
  n="$("$JQ" '.items | length' "$M")"; i=0
  while [ "$i" -lt "${n:-0}" ]; do
    cat="$("$JQ" -r ".items[$i].category // empty" "$M")"
    kind="$("$JQ" -r ".items[$i].kind // \"path\"" "$M")"
    arc="$("$JQ" -r ".items[$i].archive // empty" "$M")"
    src="$("$JQ" -r ".items[$i].source_path // empty" "$M")"
    enc="$("$JQ" -r ".items[$i].encryption // \"none\"" "$M")"
    i=$((i+1))
    want_cat "$cat" || continue
    if [ "$kind" = settings ]; then
      if [ "$cat" = system_settings ] && [ "$SYSSET" != true ]; then continue; fi
      _out="$RESTORE_TMP/settings.$i"
      if [ "$_phase" = check ]; then
        stage_settings "$((i-1))" "$_out" "$enc" || { finish false ERR_VERIFY; return; }
      else
        prog $(( 10 + i * 80 / n )) applying "$cat"
        apply_settings "$_out" || { finish false ERR_RESTORE; return; }
        _appl=$((_appl+1))
      fi
      continue
    fi
    special_candidates "$cat" | grep -qxF -- "$src" || { finish false ERR_BAD_PATH; return; }
    base="${src##*/}"; _out="$RESTORE_TMP/special.$i"
    if [ "$_phase" = check ]; then
      want="$("$JQ" -r ".items[$((i-1))].sha256 // empty" "$M")"
      archive_decode "$REF/$arc" "$want" "$RESTORE_TMP/item.tar" "$enc" &&
        unpack_checked "$RESTORE_TMP/item.tar" "$_out" "$base" &&
        canonical_existing "$src" &&
        _owner="$(exec_ns stat -c %u:%g "$src")" &&
        exec_ns chown -R "$_owner" "$_out/$base" || { finish false ERR_UNSAFE_ARCHIVE; return; }
    else
      prog $(( 10 + i * 80 / n )) extracting "$cat"
      replace_leaf "$_out/$base" "$src" || { finish false ERR_RESTORE; return; }
      exec_ns restorecon -R "$src" 2>/dev/null
      _appl=$((_appl+1))
    fi
  done
  done
  [ "$_appl" -gt 0 ] || { audit "special-restore: nothing applied from $REF"; finish false ERR_RESTORE; return; }
  prog 97 framework "special"; audit "special-restore done $REF (reboot required)"; notify restore_done "special"
  finish true ERR_NONE
}

# Cross-device IMPORT of the portable sidecars (sms/calls/calendar). special-restore does a raw DB
# replace (same-device/same-ROM); this MERGES the exported rows into the live providers through the
# framework `content insert`, so a backup from one device/ROM can be carried to another. It is ADDITIVE
# (never wipes), so re-running duplicates: the WebUI warns about that. Each field is passed
# base64-per-field (jq @base64 -> shell decode) so arbitrary body text (colons, quotes, newlines) is
# inserted verbatim with no delimiter or injection hazard. Contacts (a contact is a raw_contact plus N
# data rows and content insert returns no id to chain them) and RCS (Google Messages exposes no insert
# API) cannot be imported this way; they are reported back so the UI can say so.
do_special_import() {
  rm -f "$STATE/import_result.json"
  _ins() { _io="$(fw content insert --user "$U" "$@" 2>&1 </dev/null)" || return 1; case "$_io" in *[Ee]rror*|*Exception*) return 1 ;; esac; return 0; }
  special_selection || return
  PW="$(jget "$ARGS" '.password // empty')"
  _wic() { case " $WANTC " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
  _st="$RESTORE_TMP"
  _impj=""; _ifirst=1
  _rec() { [ "$_ifirst" = 1 ] || _impj="$_impj,"; _ifirst=0
    _impj="$_impj{\"category\":\"$(jstr "$1")\",\"status\":\"$(jstr "$2")\",\"count\":${3:-0},\"skipped\":${4:-0}}"; }
  _NL="$(printf '\nx')"; _NL="${_NL%x}"   # a bare newline var (command substitution strips a trailing \n,
                         # so protect it with x then drop the x). content insert --bind cannot carry a
                         # newline (it prints usage and drops the row), so a row whose text has a line
                         # break is skipped and counted, never silently lost.
  # One row = its fields in base64, space separated. An empty field is sent as "-": read would drop an empty one and
  # shift every field after it into the wrong column.
  _B64ROW='map(@base64 | if . == "" then "-" else . end) | join(" ")'
  _d64() { case "$1" in -|'') : ;; *) printf %s "$1" | base64 -d 2>/dev/null ;; esac; }
  _cnt() { wc -l < "$1" 2>/dev/null | tr -d ' '; }   # the while-loop runs in a pipe subshell; count via disk
  _side() {   # <name> ; echoes a plaintext path (rc0), rc1 = present-but-locked, rc2 = absent
    if [ ! -e "$REF/manifest.full.age" ] && [ -f "$REF/$1" ]; then
      regular_input "$REF/$1" && cp "$REF/$1" "$_st/$1" && printf '%s' "$_st/$1" || return 1
      return 0
    fi
    if [ -f "$REF/$1.age" ]; then [ -n "$PW" ] && crypto_available || return 1
      regular_input "$REF/$1.age" && dec_age "$REF/$1.age" > "$_st/$1" 2>/dev/null && [ -s "$_st/$1" ] && { printf '%s' "$_st/$1"; return 0; }; return 1; fi
    return 2; }
  prog 5 preparing import; audit "special-import start $REF"

  if _wic contacts || _wic calls; then
    _f="$(_side calls.json)"; _s=$?
    if [ "$_s" = 0 ]; then
      : > "$_st/ok"; : > "$_st/sk"
      "$JQ" -r '.[]? | [ (.number//""),(.date//0|tostring),(.duration//0|tostring),(.type//1|tostring) ] | '"$_B64ROW" "$_f" 2>/dev/null | while IFS=' ' read -r a b c d; do
        n="$(_d64 "$a")"; dt="$(_d64 "$b")"; du="$(_d64 "$c")"; ty="$(_d64 "$d")"
        case "$dt$du$ty" in ''|*[!0-9]*) echo x >> "$_st/sk"; continue ;; esac
        case "$n" in *"$_NL"*) echo x >> "$_st/sk"; continue ;; esac
        if _ins --uri content://call_log/calls --bind "number:s:$n" --bind "date:l:$dt" --bind "duration:l:$du" --bind "type:i:$ty"; then echo x >> "$_st/ok"; else echo x >> "$_st/sk"; fi
      done
      _rec calls imported "$(_cnt "$_st/ok")" "$(_cnt "$_st/sk")"
    elif [ "$_s" = 1 ]; then _rec calls locked 0 0; fi
  fi

  if _wic messages; then
    _f="$(_side sms.json)"; _s=$?
    if [ "$_s" = 0 ]; then
      prog 40 importing messages; : > "$_st/ok"; : > "$_st/sk"
      "$JQ" -r '.[]? | [ (.address//""),(.date//0|tostring),(.body//""),(.type//1|tostring),(.read//1|tostring) ] | '"$_B64ROW" "$_f" 2>/dev/null | while IFS=' ' read -r a b c d e; do
        ad="$(_d64 "$a")"; dt="$(_d64 "$b")"; bo="$(_d64 "$c")"; ty="$(_d64 "$d")"; rd="$(_d64 "$e")"
        case "$dt$ty$rd" in ''|*[!0-9]*) echo x >> "$_st/sk"; continue ;; esac
        case "$ad$bo" in *"$_NL"*) echo x >> "$_st/sk"; continue ;; esac
        if _ins --uri content://sms --bind "address:s:$ad" --bind "date:l:$dt" --bind "body:s:$bo" --bind "type:i:$ty" --bind "read:i:$rd"; then echo x >> "$_st/ok"; else echo x >> "$_st/sk"; fi
      done
      _rec messages imported "$(_cnt "$_st/ok")" "$(_cnt "$_st/sk")"
    elif [ "$_s" = 1 ]; then _rec messages locked 0 0; fi
  fi

  if _wic calendar; then
    _f="$(_side calendar.json)"; _s=$?
    if [ "$_s" = 0 ]; then
      _cal="$(fw content query --user "$U" --uri content://com.android.calendar/calendars --projection _id 2>/dev/null | sed -n 's/.*_id=\([0-9][0-9]*\).*/\1/p' | head -1)"
      if [ -n "$_cal" ]; then
        prog 70 importing calendar; : > "$_st/ok"; : > "$_st/sk"
        "$JQ" -r '.[]? | [ (.title//""),(.dtstart//0|tostring),(.dtend//0|tostring),(.eventTimezone//"UTC"),(.eventLocation//""),(.description//""),(.allDay//0|tostring) ] | '"$_B64ROW" "$_f" 2>/dev/null | while IFS=' ' read -r a b c d e f g; do
          ti="$(_d64 "$a")"; ds="$(_d64 "$b")"; de="$(_d64 "$c")"; tz="$(_d64 "$d")"; lo="$(_d64 "$e")"; dc="$(_d64 "$f")"; ad="$(_d64 "$g")"
          case "$ds" in ''|*[!0-9]*) echo x >> "$_st/sk"; continue ;; esac
          case "$ti$lo$dc" in *"$_NL"*) echo x >> "$_st/sk"; continue ;; esac
          case "$de" in ''|*[!0-9]*) de="$ds" ;; esac; case "$ad" in ''|*[!0-9]*) ad=0 ;; esac
          if _ins --uri content://com.android.calendar/events --bind "calendar_id:i:$_cal" --bind "title:s:$ti" --bind "dtstart:l:$ds" --bind "dtend:l:$de" --bind "eventTimezone:s:${tz:-UTC}" --bind "eventLocation:s:$lo" --bind "description:s:$dc" --bind "allDay:i:$ad"; then echo x >> "$_st/ok"; else echo x >> "$_st/sk"; fi
        done
        _rec calendar imported "$(_cnt "$_st/ok")" "$(_cnt "$_st/sk")"
      else _rec calendar no_calendar 0 0; fi
    elif [ "$_s" = 1 ]; then _rec calendar locked 0 0; fi
  fi

  { [ -f "$REF/contacts.json" ] || [ -f "$REF/contacts.json.age" ]; } && { _wic contacts && _rec contacts unsupported 0; }
  { [ -f "$REF/rcs.json" ] || [ -f "$REF/rcs.json.age" ]; } && { _wic rcs && _rec rcs unsupported 0; }

  printf '{"imported":[%s]}\n' "$_impj" > "$STATE/import_result.json.tmp" && mv -f "$STATE/import_result.json.tmp" "$STATE/import_result.json"
  rm -rf "$_st"
  prog 100 finished import; audit "special-import done $REF"
  finish true ERR_NONE
}

# on-demand fetch of the large cloud binaries (rclone + restic) for the lite edition.
# Downloads the per-ABI addon named in etc/cloud_addons.json, verifies it against the
# sha256 baked into the module (mandatory, the binary runs as root), then extracts it
# into $CLOUD. Nothing else is ever downloaded; the full editions ship these embedded.
do_cloud_fetch() {
  prog 2 preparing "cloud"
  [ -f "$CLOUD_MANIFEST" ] || { finish false ERR_NO_CLOUD; return; }
  url="$("$JQ" -r --arg a "$BINABI" '.[$a].url // empty' "$CLOUD_MANIFEST" 2>/dev/null)"
  sha="$("$JQ" -r --arg a "$BINABI" '.[$a].sha256 // empty' "$CLOUD_MANIFEST" 2>/dev/null)"
  case "$url" in https://*) : ;; *) audit "cloud-fetch: bad url"; finish false ERR_FETCH; return ;; esac
  case "$sha" in [0-9a-f][0-9a-f]*) : ;; *) audit "cloud-fetch: no sha256"; finish false ERR_FETCH; return ;; esac
  [ -x "$CURL" ] || [ "$CURL" = curl ] || { finish false ERR_FETCH; return; }
  _total="$("$JQ" -r --arg a "$BINABI" '.[$a].size // 0' "$CLOUD_MANIFEST" 2>/dev/null)"
  case "$_total" in ''|*[!0-9]*) _total=0 ;; esac
  mkdir -p "$STATE/staging" "$CLOUD"
  _tmp="$STATE/staging/cloud-$BINABI.tar.zst"; rm -f "$_tmp"
  prog 10 downloading "cloud"
  # download in the background and drive the progress bar off bytes-so-far vs the known
  # total, so the UI shows real download progress (mapped into the 10-80% band).
  "$CURL" -fsSL --retry 2 -o "$_tmp" "$url" 2>/dev/null & _cpid=$!
  while kill -0 "$_cpid" 2>/dev/null; do
    if [ "$_total" -gt 0 ] && [ -f "$_tmp" ]; then
      _sz="$(stat -c%s "$_tmp" 2>/dev/null || echo 0)"
      # jq (64-bit) not mksh $(( )): a lite cloud addon is ~60 MB and 70*_sz overflows 32-bit
      _pct="$("$JQ" -n "(10 + 70 * ${_sz:-0} / $_total)|floor" 2>/dev/null)"
      case "$_pct" in ''|*[!0-9]*) _pct=10 ;; *) [ "$_pct" -gt 80 ] && _pct=80 ;; esac
      prog "$_pct" downloading "cloud"
    fi
    sleep 1
  done
  wait "$_cpid" 2>/dev/null || { audit "cloud-fetch: download failed"; rm -f "$_tmp"; finish false ERR_FETCH; return; }
  [ -s "$_tmp" ] || { audit "cloud-fetch: empty download"; rm -f "$_tmp"; finish false ERR_FETCH; return; }
  prog 80 verifying "cloud"
  _got="$(sha256sum "$_tmp" 2>/dev/null | cut -d' ' -f1)"
  [ "$_got" = "$sha" ] || { audit "cloud-fetch: sha256 mismatch want=$sha got=$_got"; rm -f "$_tmp"; finish false ERR_FETCH_VERIFY; return; }
  prog 90 installing "cloud"
  "$ZSTD" -dc "$_tmp" 2>/dev/null | "$TAR" -x -C "$CLOUD" -f - 2>/dev/null \
    || { audit "cloud-fetch: extract failed"; rm -f "$_tmp"; finish false ERR_FETCH; return; }
  chmod 0755 "$CLOUD/rclone" "$CLOUD/restic" 2>/dev/null
  rm -f "$_tmp"
  if [ -x "$CLOUD/rclone" ] && [ -x "$CLOUD/restic" ]; then audit "cloud-fetch ok ($BINABI)"; finish true ERR_NONE
  else audit "cloud-fetch: missing binary after extract"; finish false ERR_FETCH; fi
}

# ----------------------------------------------------------------------
# Standalone folder/file backup (not per-app): tar.zst any absolute path under
# shared storage or /data into .paths/<sanitized>_<ts>/ with its own manifest, and
# ship it to the resolved destination via the same transfer path as a full backup.
do_path_backup() {
  U="$(jget "$ARGS" '.user // 0')"; case "$U" in ""|*[!0-9]*) U=0 ;; esac
  SRCP="$(jget "$ARGS" '.path')"
  case "$SRCP" in ''|null) finish false ERR_BAD_PATH; return ;; /*) : ;; *) finish false ERR_BAD_PATH; return ;; esac
  case "$SRCP" in *..*) finish false ERR_BAD_PATH; return ;; esac   # never allow traversal in the source
  # shared storage, or any /data path (root can read all); reject anything else.
  case "$SRCP" in /storage/*|/mnt/media_rw/*|/data/media/*|/data/*|/sdcard/*) : ;; *) finish false ERR_BAD_PATH; return ;; esac
  exec_ns test -e "$SRCP" || { finish false ERR_NO_PATH; return; }
  COMP="$(jget "$ARGS" '.compression')"; { [ -z "$COMP" ] || [ "$COMP" = null ]; } && COMP="$(cfg .compression)"; [ -n "$COMP" ] || COMP="zstd:10"
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  ENCDATA="$(jget "$ARGS" '.encrypt_data')"
  if [ "$ENCDATA" = null ]; then [ -n "$PW" ] && ENCDATA=true || ENCDATA="$(cfg .encrypt_data)"; fi   # a passphrase on its own asks for encryption
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then PW="$(default_pass path)"; fi
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then finish false ERR_CRYPTO_PASS; return; fi
  if [ "$ENCDATA" = true ] && ! crypto_available; then finish false "$CRYPTO_CODE"; return; fi
  use_data_age() { [ "$ENCDATA" = true ] && [ -n "$PW" ]; }
  resolve_dest
  # Telegram stores one archive per app backup and telegram-pull restores only those, so a
  # folder backup there could never come back: refuse it up front, before any work.
  [ "$DTYPE" = telegram ] && { finish false ERR_TG_KIND; return; }
  transport_guard full || return
  prog 2 preparing "path"; audit "path-backup start"; notify backup_start "path"
  SAFE="$(printf '%s' "$SRCP" | sed -e 's#^/##' -e 's#[^A-Za-z0-9._-]#_#g')"; [ -n "$SAFE" ] || SAFE=path
  BACKUPS="$(backups_dir "$U")"
  if use_data_age; then SAFE=path; fi
  version_timestamp && version_begin "$BACKUPS" ".paths" "${SAFE}_${TS}" || { finish false ERR_BACKUP; return; }
  parent="$(dirname "$SRCP")"; base="$(basename "$SRCP")"
  ctx="$(ls -Zd "$SRCP" 2>/dev/null | cut -d' ' -f1)"
  uid="$(stat -c %u "$SRCP" 2>/dev/null || echo 0)"; gid="$(stat -c %g "$SRCP" 2>/dev/null || echo 0)"
  ext="$(comp_ext "$COMP")"; enc=none; arc="data.$ext"
  prog 20 archiving "path"
  if use_data_age; then enc=age; arc="$arc.age"; fi
  case "$base" in ''|.|..|-*|*[[:cntrl:]]*) finish false ERR_BAD_PATH; return ;; esac
  pack_checked "$DEST/$arc" "$COMP" - $TARC -C "$parent" -c -- "$base" &&
    sha="$(file_hash "$DEST/$arc")" || { finish false ERR_BACKUP_TAR; return; }
  prog 90 manifest "path"
  FP="$(getprop ro.build.fingerprint)"; SDK="$(getprop ro.build.version.sdk)"; SEL="$(getenforce 2>/dev/null | tr 'A-Z' 'a-z')"
  "$JQ" -n --arg producer "VDBackup $(sed -n 's/^version=//p' "$MODDIR/module.prop")" \
    --arg created "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson epoch "$(date +%s)" \
    --arg fp "$FP" --argjson sdk "${SDK:-0}" --arg abi "$abi" --arg sel "${SEL:-unknown}" \
    --arg src "$SRCP" --arg archive "$arc" --arg comp "$COMP" --arg enc "$enc" \
    --arg ctx "${ctx:-}" --argjson uid "${uid:-0}" --argjson gid "${gid:-0}" --argjson user "$U" --arg sha "$sha" \
    '{format_version:1, kind:"path", producer:$producer, created_at:$created, created_epoch:$epoch,
      device:{fingerprint:$fp, sdk:$sdk, abi:$abi, selinux:$sel}, user_id:$user,
      source:$src, archive:$archive, compression:$comp, encryption:$enc,
      root_context:$ctx, owner_uid:$uid, owner_gid:$gid, sha256:$sha}' > "$DEST/manifest.json" || { finish false ERR_BACKUP; return; }
  manifest_ready "$DEST/manifest.json" || { finish false ERR_BACKUP_INCOMPLETE; return; }
  use_data_age && cp "$MODDIR/etc/RECOVERY.md" "$DEST/RECOVERY.md" 2>/dev/null
  # seal the metadata when encrypted. The listing shows the source from the device-key stub.
  if use_data_age; then
    seal_meta "$DEST" '{format_version, created_at, encrypted:true, kind, source:(.source // "")}' || { finish false ERR_META_ENC; return; }
  fi
  # reuse the full-backup transfer path (namespaced under .paths/<sanitized>)
  PKG=".paths/$SAFE"; VC="$TS"
  version_publish || { finish false ERR_BACKUP; return; }
  prog 95 transfer "path"; transfer_full || return
  audit "path-backup done -> $DEST"; notify backup_done "path"
  finish true ERR_NONE
}

do_path_restore() {
  U="$(jget "$ARGS" '.user')"; REF="$(jget "$ARGS" '.ref')"
  [ "$(jget "$ARGS" '.confirm')" = true ] || { finish false ERR_CONFIRM; return; }
  typed_ref .paths && path_manifest && restore_tmp || { finish false ERR_BAD_REF; return; }
  _approved="$(jget "$ARGS" '.manifest_hash')"
  _copy="$RESTORE_TMP/approved"
  [ "$_approved" = "$PATH_HASH" ] && cp "$PATH_MANIFEST" "$_copy" &&
    [ "$(file_hash "$_copy")" = "$_approved" ] || { finish false ERR_MANIFEST_SHA; return; }
  M="$_copy"
  PW="$(jget "$ARGS" '.password // empty')"
  if [ "$PATH_MANIFEST" = "$REF/manifest.full.age" ]; then
    [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }
    crypto_available || { finish false "$CRYPTO_CODE"; return; }
    M="$RESTORE_TMP/path.json"
    dec_age "$_copy" > "$M" && [ -s "$M" ] || { finish false ERR_CRYPTO_PASS; return; }
  fi
  SRCP="$(jget "$ARGS" '.source // empty')"
  "$JQ" -se --arg src "$SRCP" --arg u "$U" 'length==1 and (.[0] |
    .kind=="path" and .source==$src and (.user_id|tostring)==$u and
    (.sha256|test("^[a-f0-9]{64}\\z")) and
    (.archive|test("^data[.]tar([.](gz|zst|lz4))?([.]age)?\\z")))' "$M" >/dev/null &&
    path_restore_ok "$SRCP" || { finish false ERR_BAD_PATH; return; }
  arc="$("$JQ" -r .archive "$M")"; enc="$("$JQ" -r '.encryption // "none"' "$M")"
  want="$("$JQ" -r .sha256 "$M")"
  prog 40 extracting path
  archive_decode "$REF/$arc" "$want" "$RESTORE_TMP/path.tar" "$enc" &&
    unpack_checked "$RESTORE_TMP/path.tar" "$RESTORE_TMP/tree" "${PATH_TARGET##*/}" ||
    { finish false ERR_UNSAFE_ARCHIVE; return; }
  _leaf="$RESTORE_TMP/tree/${PATH_TARGET##*/}"
  # Derive permissions from the live media root. Never apply owner or
  # SELinux labels supplied by a shared manifest.
  _owner="$(exec_ns stat -c %u:%g "/data/media/$U")" &&
    exec_ns chown -R "$_owner" "$_leaf" && path_restore_ok "$SRCP" &&
    replace_leaf "$_leaf" "$PATH_TARGET" || { finish false ERR_RESTORE; return; }
  exec_ns restorecon -R "$PATH_TARGET" 2>/dev/null
  prog 97 finalizing path; audit "path-restore done"; notify restore_done path
  finish true ERR_NONE
}

# Back up a selection of the /data/adb tree (total, or chosen sub-paths). Unlike do_path_backup
# this relies on tar's PER-FILE SELinux/xattr/owner preservation (TARC), a single blanket
# chcon -R on restore would flatten the heterogeneous contexts across modules and break root,
# so no root_context is stored; the contexts live inside the archive. A verbose file index is
# kept (also the completeness check) so a restore can be selective. Self-reference: the module's
# own in-progress staging, and the destination if it sits under /data/adb, are excluded, so a
# backup never contains itself or a prior backup. The user controls everything else.
do_adb_backup() {
  COMP="$(jget "$ARGS" '.compression')"; { [ -z "$COMP" ] || [ "$COMP" = null ]; } && COMP="$(cfg .compression)"; [ -n "$COMP" ] || COMP="zstd:10"
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  ENCDATA="$(jget "$ARGS" '.encrypt_data')"
  if [ "$ENCDATA" = null ]; then [ -n "$PW" ] && ENCDATA=true || ENCDATA="$(cfg .encrypt_data)"; fi   # a passphrase on its own asks for encryption
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then PW="$(default_pass adb)"; fi
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then finish false ERR_CRYPTO_PASS; return; fi
  if [ "$ENCDATA" = true ] && ! crypto_available; then finish false "$CRYPTO_CODE"; return; fi
  use_data_age() { [ "$ENCDATA" = true ] && [ -n "$PW" ]; }
  U=0   # /data/adb is system-wide, not per-user
  resolve_dest
  [ "$DTYPE" = telegram ] && { finish false ERR_TG_KIND; return; }   # app backups only (see do_path_backup)
  transport_guard full || return
  prog 2 preparing "adb"; audit "adb-backup start"; notify backup_start "adb"
  BACKUPS="$(backups_dir "$U")"
  version_timestamp && version_begin "$BACKUPS" ".adb" "$TS" || { finish false ERR_BACKUP; return; }
  _lst="$STAGING/adb.$OPID.list"; _exl="$STAGING/adb.$OPID.excl"
  adb_selection "$_lst" backup || { finish false ERR_BAD_PATH; return; }
  if [ -s "$_lst" ]; then _mode=selective
  else echo . > "$_lst" || { finish false ERR_BACKUP; return; }; _mode=total; fi
  adb_excludes > "$_exl" || { finish false ERR_BACKUP; return; }
  ext="$(comp_ext "$COMP")"; enc=none; arc="data.$ext"
  if use_data_age; then enc=age; arc="$arc.age"; fi
  prog 20 archiving "adb"
  pack_checked "$DEST/$arc" "$COMP" "$DEST/index.txt" $TARC -C /data/adb --exclude-from="$_exl" -c --verbatim-files-from -T "$_lst" &&
    [ -s "$DEST/index.txt" ] && "$GZIP" -f "$DEST/index.txt" &&
    sha="$(file_hash "$DEST/$arc")" || { finish false ERR_BACKUP_TAR; return; }
  prog 80 manifest "adb"
  _paths="$("$JQ" -R -s -c 'split("\n")|map(select(length>0))' < "$_lst")" || { finish false ERR_BACKUP; return; }
  FP="$(getprop ro.build.fingerprint)"; SDK="$(getprop ro.build.version.sdk)"; SEL="$(getenforce 2>/dev/null | tr 'A-Z' 'a-z')"
  "$JQ" -n --arg producer "VDBackup $(sed -n 's/^version=//p' "$MODDIR/module.prop")" \
    --arg created "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson epoch "$(date +%s)" \
    --arg fp "$FP" --argjson sdk "${SDK:-0}" --arg abi "$abi" --arg sel "${SEL:-unknown}" \
    --argjson paths "$_paths" --arg mode "$_mode" --arg archive "$arc" --arg comp "$COMP" --arg enc "$enc" --arg sha "$sha" \
    '{format_version:1, kind:"adb", producer:$producer, created_at:$created, created_epoch:$epoch,
      device:{fingerprint:$fp, sdk:$sdk, abi:$abi, selinux:$sel}, root:"/data/adb", mode:$mode,
      paths:$paths, archive:$archive, index:"index.txt.gz", compression:$comp, encryption:$enc, sha256:$sha}' > "$DEST/manifest.json" || { finish false ERR_BACKUP; return; }
  manifest_ready "$DEST/manifest.json" || { finish false ERR_BACKUP_INCOMPLETE; return; }
  use_data_age && cp "$MODDIR/etc/RECOVERY.md" "$DEST/RECOVERY.md" 2>/dev/null
  rm -f "$_lst" "$_exl"
  # seal the metadata AND the file index, the listing of every /data/adb path (modules, configs)
  # is the biggest leak; it must not sit in clear beside an encrypted archive.
  if use_data_age; then
    seal_index "$DEST" index.txt.gz || { finish false ERR_META_ENC; return; }
    seal_meta "$DEST" '{format_version, created_at, encrypted:true, kind, mode:(.mode // ""), paths:(.paths // [])}' || { finish false ERR_META_ENC; return; }
  fi
  PKG=".adb/$TS"; VC="$TS"
  version_publish || { finish false ERR_BACKUP; return; }
  prog 95 transfer "adb"; transfer_full || return
  audit "adb-backup done -> $DEST ($_mode)"; notify backup_done "adb"
  finish true ERR_NONE
}

. "$MODDIR/scripts/rollback.sh"

. "$MODDIR/scripts/adb.sh"

# --- KeyStore vault (advanced): device KeyStore key material + the active backend's crypto ----------
# Apps keep secrets (logins) behind Android KeyStore keys whose wrapping root lives in the KeyMint
# backend, NOT in the app data dir, so no app backup carries them. On a SOFTWARE backend (TEESimulator,
# OhMyKeymint, TrickyStore hack mode) that root is on disk, so the key blobs (/data/misc/keystore) plus
# the backend's own crypto can be snapshotted and restored AS A UNIT, onto the SAME backend, to survive
# a wipe/ROM change. Device-global and sensitive, so: the archive is ALWAYS passphrase-encrypted (raw
# key material), the restore REFUSES a changed backend, takes a rollback snapshot first, verifies the
# staged db opens, and applies the swap at EARLY BOOT (post-fs-data, before keystore2 opens the db);
# overwriting the live db in place would corrupt it. Backend crypto dirs are archived for completeness;
# the boot swap touches only /data/misc/keystore.
ksvault_srcs() {   # echo the source roots present (relative to /), newline-separated
  for _ksp in data/misc/keystore data/adb/teesim data/adb/tricky_store; do
    if exec_ns test -e "/$_ksp"; then printf '%s\n' "$_ksp" || return 1; fi
  done
}
# Verify and arm a private, fully decoded tar. The live tree stays untouched.
_ks_stage_arm() {
  _ksdec="$1"; _kssrcbk="$2"; _kslbl="$3"
  _curbk="$(keystore_backend)"
  if [ -n "$_kssrcbk" ] && [ "$_kssrcbk" != "$_curbk" ]; then
    audit "$_kslbl: backend changed ($_kssrcbk -> $_curbk), refusing"; finish false ERR_KS_BACKEND_MISMATCH; return 1; fi
  _rbl="$STAGING/ksrb.$OPID"
  ksvault_srcs > "$_rbl" && grep -Fxq data/misc/keystore "$_rbl" &&
    rollback_snapshot keystore "$OPID" / "$_rbl" ||
    { audit "$_kslbl: rollback verification failed"; finish false ERR_RESTORE; return 1; }
  rm -f "$_rbl"
  audit "$_kslbl: encrypted rollback verified"
  prog 40 extracting "keystore"
  locked_operation vault vault_prepare "$_ksdec" ||
    { audit "$_kslbl: staging failed, pending preserved"; finish false ERR_RESTORE; return 1; }
  return 0
}
do_keystore_backup() {
  PW="$(jget "$ARGS" '.password // empty')"
  [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }      # raw key material: never plaintext
  crypto_available || { finish false "$CRYPTO_CODE"; return; }
  COMP="$(cfg .compression)"; { [ -n "$COMP" ] && [ "$COMP" != null ]; } || COMP="zstd:10"
  U=0   # the keystore is system-wide, not per-user
  prog 2 preparing "keystore"; audit "keystore-backup start"; notify backup_start "keystore"
  BACKUPS="$(backups_dir "$U")"
  version_timestamp && version_begin "$BACKUPS" ".keystore" "$TS" || { finish false ERR_BACKUP; return; }
  _lst="$STAGING/ksb.$OPID.list"
  ksvault_srcs > "$_lst" && grep -Fxq data/misc/keystore "$_lst" || { rm -f "$_lst"; audit "keystore-backup: nothing to back up"; finish false ERR_NO_BACKUP; return; }
  _bk="$(keystore_backend)"
  ext="$(comp_ext "$COMP")"; arc="data.$ext.age"
  prog 20 archiving "keystore"
  pack_checked "$DEST/$arc" "$COMP" - $TARC -C / -c --verbatim-files-from -T "$_lst" &&
    sha="$(file_hash "$DEST/$arc")" || { finish false ERR_BACKUP_TAR; return; }
  prog 80 manifest "keystore"
  _roots="$("$JQ" -R -s -c 'split("\n")|map(select(length>0))' < "$_lst")"
  FP="$(getprop ro.build.fingerprint)"; SDK="$(getprop ro.build.version.sdk)"; SEL="$(getenforce 2>/dev/null | tr 'A-Z' 'a-z')"
  "$JQ" -n --arg producer "VDBackup $(sed -n 's/^version=//p' "$MODDIR/module.prop")" \
    --arg created "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson epoch "$(date +%s)" \
    --arg fp "$FP" --argjson sdk "${SDK:-0}" --arg abi "$abi" --arg sel "${SEL:-unknown}" \
    --arg backend "$_bk" --argjson roots "$_roots" --arg archive "$arc" --arg comp "$COMP" --arg sha "$sha" \
    '{format_version:1, kind:"keystore", producer:$producer, created_at:$created, created_epoch:$epoch,
      device:{fingerprint:$fp, sdk:$sdk, abi:$abi, selinux:$sel}, keystore_backend:$backend,
      roots:$roots, archive:$archive, index:null, compression:$comp, encryption:"age", sha256:$sha}' > "$DEST/manifest.json" || { finish false ERR_BACKUP; return; }
  manifest_ready "$DEST/manifest.json" || { finish false ERR_BACKUP_INCOMPLETE; return; }
  cp "$MODDIR/etc/RECOVERY.md" "$DEST/RECOVERY.md" 2>/dev/null
  rm -f "$_lst"
  version_publish || { finish false ERR_BACKUP; return; }
  audit "keystore-backup done -> $DEST (backend $_bk)"; notify backup_done "keystore"
  finish true ERR_NONE
}
# Restore the KeyStore vault. Refuses a changed backend (the keys would not decrypt anyway), snapshots
# the current keystore for rollback, verifies the staged db opens, and arms a post-fs-data swap (applied
# before keystore2 reads the db on the next boot). Reboot required; nothing is overwritten live.
do_keystore_restore() {
  REF="$(jget "$ARGS" '.ref')"
  U=0
  typed_ref .keystore && restore_tmp && copy_manifest "$REF" "$RESTORE_TMP/manifest.json" ||
    { finish false ERR_BAD_REF; return; }
  M="$RESTORE_TMP/manifest.json"
  [ "$(jget "$ARGS" '.confirm')" = true ] || { finish false ERR_CONFIRM; return; }
  PW="$(jget "$ARGS" '.password // empty')"
  [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }
  crypto_available || { finish false "$CRYPTO_CODE"; return; }
  "$JQ" -e '.kind=="keystore" and .encryption=="age" and
    (.archive|test("^data[.]tar([.](gz|zst|lz4))?[.]age\\z"))' "$M" >/dev/null ||
    { finish false ERR_BAD_REF; return; }
  arc="$("$JQ" -r .archive "$M")"; _bbk="$("$JQ" -r '.keystore_backend // empty' "$M")"
  want="$("$JQ" -r '.sha256 // empty' "$M")"
  prog 5 preparing "keystore"; notify restore_start "keystore"
  archive_decode "$REF/$arc" "$want" "$RESTORE_TMP/vault.tar" age ||
    { finish false ERR_VERIFY; return; }
  _ks_stage_arm "$RESTORE_TMP/vault.tar" "$_bbk" "keystore-restore" || return
  prog 97 finalizing "keystore"; audit "keystore-restore staged; applies on next boot"; notify restore_done "keystore"
  finish true ERR_NONE WARN_KS_REBOOT
}
# Restore a proactive safeguard snapshot (local, plaintext, root-only; see helper keystore-safeguard).
# Same safety as the vault restore: backend-match gate, rollback snapshot, staged swap at boot.
do_keystore_safeguard_restore() {
  REF="$(jget "$ARGS" '.ref')"
  case "$REF" in "$STATE/keystore_safeguards/"*.tar.zst) : ;; *) finish false ERR_BAD_REF; return ;; esac
  case "$REF" in *..*) finish false ERR_BAD_REF; return ;; esac
  [ -f "$REF" ] || { finish false ERR_NO_BACKUP; return; }
  [ "$(jget "$ARGS" '.confirm')" = true ] || { finish false ERR_CONFIRM; return; }
  _sgbk="$(cat "${REF%.tar.zst}.backend" 2>/dev/null)"
  prog 5 preparing "keystore"; audit "keystore-safeguard-restore start $REF"; notify restore_start "keystore"
  restore_tmp && archive_decode "$REF" - "$RESTORE_TMP/vault.tar" none external ||
    { finish false ERR_VERIFY; return; }
  _ks_stage_arm "$RESTORE_TMP/vault.tar" "$_sgbk" "keystore-safeguard-restore" || return
  prog 97 finalizing "keystore"; audit "keystore-safeguard-restore staged; applies on next boot"; notify restore_done "keystore"
  finish true ERR_NONE WARN_KS_REBOOT
}

# --- batch backup / restore -------------------------------------------------------------
# One detached worker drives the WHOLE list, so closing the WebUI or the root manager never
# stops it. The WebUI used to chain per-app in JavaScript (trackOp.onDone -> next), which
# died with the webview and left a bulk backup half-done. Each app reuses the
# single-app backup()/restore() unchanged; finish() records the per-app result (IN_BATCH)
# instead of ending the op, and progx reports the app position (n of N).
#
# Each item runs in a WATCHDOG'd background subshell so one app that hangs, a VPN whose kill
# wedges the networking stack, a stuck mount, an unkillable archive, can never freeze the whole
# batch (separate from the disk-full cause). Past the per-app budget the subshell AND its
# whole process tree (tar/zstd/...) are killed and the app is recorded ERR_TIMEOUT, then the
# batch moves on. Budget via config .batch_app_timeout (default 1800s, generous for a big app);
# 0 disables the watchdog.
_killtree() {   # <pid>: kill a pid and every descendant, children first (/proc-walked; no awk/pgrep -P)
  for _ktp in /proc/[0-9]*; do
    [ -r "$_ktp/status" ] || continue
    [ "$(grep -E '^PPid:' "$_ktp/status" 2>/dev/null | cut -f2)" = "$1" ] && _killtree "${_ktp##*/}"
  done
  kill -9 "$1" 2>/dev/null
}
_run_item() {   # <fn> <rcf> <label>: run an item or batch check under the watchdog
  : > "$2"
  ( LAST_OK=false; LAST_CODE=ERR_UNKNOWN; LAST_WARN=""; "$1"; printf '%s %s %s\n' "$LAST_OK" "$LAST_CODE" "$LAST_WARN" > "$2" ) &
  _rip=$!; _rit=0
  while kill -0 "$_rip" 2>/dev/null; do
    [ "${_BTO:-0}" -gt 0 ] && [ "$_rit" -ge "$_BTO" ] && {
      audit "batch: $3 exceeded ${_BTO}s, killing its process tree and skipping"
      _killtree "$_rip"; printf 'false ERR_TIMEOUT' > "$2"; break; }
    # Avoid a five-second minimum per selection for short transfers and tests.
    sleep 1; _rit=$((_rit + 1))
  done
  wait "$_rip" 2>/dev/null
}
# Thermal governor: between batch items, cool the device down if the SoC is near its own
# critical trip, so a long unattended run cannot cook it (scheduled ops have a pre-flight gate,
# but nothing adapted mid-run and interactive runs had no thermal awareness at all). Reads only
# sysfs, no binder. Echoes "" (fine) | warm (>=90% of a zone's critical trip) | hot (>=100%);
# per-zone fallback critical = 85C, same zone-walk as the scheduler's sched_too_hot.
thermal_level() {
  _tl_worst=0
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
    [ "$_tzc" -gt 0 ] || continue
    _tlr=$(( _tzv * 100 / _tzc )); [ "$_tlr" -gt "$_tl_worst" ] && _tl_worst="$_tlr"
  done
  if [ "$_tl_worst" -ge 100 ]; then echo hot
  elif [ "$_tl_worst" -ge 90 ]; then echo warm; fi
}
# Pace the batch by temperature: a short breather when warm, pause-until-cool when hot, capped
# at ~10min so a device that never cools (charging, hot ambient) still finishes. The pause emits
# a `cooling` progress so the UI shows an intentional wait, never a frozen bar (would look like
# a hang). Toggle cfg .thermal_throttle (default on); off/false/0 disables.
thermal_pace() {
  case "$(cfg .thermal_throttle)" in off|false|0) return 0 ;; esac
  _tpl="$(thermal_level)"; [ -n "$_tpl" ] || return 0
  [ "$_tpl" = warm ] && { sleep 5; return 0; }
  audit "thermal: HOT, pausing batch to cool before ${BATCH_CUR:-next}"
  _tpw=0
  while [ "$(thermal_level)" = hot ]; do
    [ "$_tpw" -ge 600 ] && { audit "thermal: still hot after ${_tpw}s, proceeding anyway"; break; }
    _tpct=0; [ "${BATCH_N:-0}" -gt 0 ] && _tpct=$(( ${BATCH_I:-0} * 100 / BATCH_N ))
    progx "$_tpct" cooling "${BATCH_CUR:-}" "" "" 0 0 ""
    sleep 20; _tpw=$(( _tpw + 20 ))
  done
}
# One retry is worth it for a transient resource/IO failure (a write truncated under memory
# pressure, a killed sha, a flaky remote); a deterministic refusal or a hang never clears.
_transient_code() {
  case "$1" in
    ERR_VERIFY|ERR_BACKUP|ERR_BACKUP_TAR|ERR_BACKUP_INCOMPLETE|ERR_BACKUP_APK|ERR_TRANSFER|ERR_WORKER_DIED|ERR_UNKNOWN) return 0 ;;
    *) return 1 ;;
  esac
}
# A refusal or not-applicable outcome is a SKIP, not a failure: the app was never going to be
# backed up (it is the root manager, or is not installed), so no retry or free space fixes it.
# ERR_NO_PACKAGE (a malformed package name) is deliberately NOT a skip: in a backup it is a bad
# entry and in a restore it means a corrupt/tampered manifest, both of which must surface as a
# failure rather than be silently counted as skipped.
_skip_code() {
  case "$1" in ERR_ROOT_MANAGER|ERR_PKG_NOT_FOUND) return 0 ;; *) return 1 ;; esac
}
# Read an item's result into _lok/_lcode/_lwarn. An EMPTY rc file means the subshell was killed before it
# could report (LMK / signal); that is ERR_WORKER_DIED, distinct from a non-empty "false
# ERR_UNKNOWN" (a real in-app gap), so no outcome is ever a blind ERR_UNKNOWN again.
_read_rc() {
  _lok=false; _lcode=""; _lwarn=""; read -r _lok _lcode _lwarn < "$1" 2>/dev/null
  [ "$_lok" = true ] || _lok=false
  [ -n "$_lcode" ] || { [ -s "$1" ] && _lcode=ERR_UNKNOWN || _lcode=ERR_WORKER_DIED; }
}
batch_finish() {  # successes, total, failures, counts, free, failed, skipped, stop code, unprocessed, stop stage, degraded
  # The 1-based failure index links each app to the operation diagnostics.
  # A repository failure before app 1 leaves all apps unprocessed.
  _batch_code="${8:-}"
  if [ -z "$_batch_code" ]; then
    if [ "$3" -eq 0 ]; then _batch_code=ERR_NONE; else _batch_code=ERR_BATCH_PARTIAL; fi
  fi
  _batch_ok=false; [ "$_batch_code" = ERR_NONE ] && _batch_ok=true
  _batch_stage=""
  [ "${10:-}" != check ] || _batch_stage=',"stage":"check"'
  if [ "${11:-0}" -gt 0 ]; then
    _batch_stage="$_batch_stage,\"degraded\":${11},\"warn\":\"WARN_SNAPSHOT_APK\""
  fi
  printf '{"opid":"%s","operation":"%s","percent":100,"phase":"finished","done":true,"ok":%s,"code":"%s","n":%s,"of":%s,"skipped":%s,"fails":%s,"failed":%s,"free":%s,"unprocessed":%s%s}\n' \
    "$OPID" "$VERB" "$_batch_ok" "$_batch_code" "$1" "$2" "${7:-0}" "$4" "${6:-[]}" "$5" "${9:-0}" "$_batch_stage" > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
}
batch_prune() {
  "$MODDIR/scripts/helper.sh" prune \
    "$("$JQ" -nc --arg p "$1" --argjson u "$_bu" --argjson k "$_bkeep" '{package:$p,user:$u,keep:$k}' | base64 | tr -d '\n')" >/dev/null 2>&1
}
backup_batch() {
  backup_mode_ok || { finish false ERR_MIRROR_ENC; return; }
  _lst="$STATE/staging/batch.$OPID"; _rcf="$STATE/staging/batchrc.$OPID"; mkdir -p "$STATE/staging"
  jget "$ARGS" '.packages[]?' > "$_lst"
  BATCH_N="$(grep -c . "$_lst" 2>/dev/null)"; case "$BATCH_N" in ''|*[!0-9]*) BATCH_N=0 ;; esac
  [ "$BATCH_N" -gt 0 ] || { rm -f "$_lst"; finish false ERR_NO_PACKAGE; return; }
  audit "batch backup start: $BATCH_N apps"
  _base="$ARGS"; IN_BATCH=1; BATCH_I=0; _bok=0; _bfail=0; _bskip=0; _bcodes=""; _bff="$STATE/staging/batchfail.$OPID"; rm -f "$_bff"
  _bu="$(jget "$_base" '.user // 0')"
  _bdry="$(jget "$_base" .dry_run)"
  _bmode="$(jget "$_base" .mode)"; _bstop=""; _bstage=""; _bdefer=false; _bprune=""; _bdegraded=0
  if [ "$_bmode" = snapshot ]; then
    U="$_bu"
    if ! repo_user "$U"; then
      _bstop=ERR_BAD_REF
    elif [ "$_bdry" != true ]; then
      backup_verify_setting
      _bdefer="$VERIFY"
      if [ "$(jget "$_base" '.sched == true or .auto == true')" = true ]; then SNAP_QUEUE=1; fi
      LAST_CODE=ERR_BACKUP
      snapshot_start || _bstop="$LAST_CODE"
    fi
    if [ -n "$_bstop" ]; then
      rm -f "$_lst" "$_rcf"
      audit "batch backup stopped before apps: $_bstop ($BATCH_N unprocessed)"
      batch_finish 0 "$BATCH_N" 0 '{}' 0 '[]' 0 "$_bstop" "$BATCH_N"
      return
    fi
  else
    case "$_bu" in ''|*[!0-9]*) _bu=0 ;; esac
  fi
  _BTO="$(cfg .batch_app_timeout)"; case "$_BTO" in ''|null|*[!0-9]*) _BTO=1800 ;; esac
  # scheduled/auto batches carry .keep: prune each app to <keep> finished backups (helper.sh
  # prune) only after ITS backup succeeded, so a failed run never costs an older good backup.
  _bkeep="$(jget "$_base" '.keep // empty')"; case "$_bkeep" in *[!0-9]*) _bkeep="" ;; esac
  # A successful preview never creates a replacement in any backup mode.
  [ "$_bdry" != true ] || _bkeep=""
  # Pre-run space check: a batch to LOCAL storage keeps every app's archive, so a big
  # run can fill the disk partway and end with a bare partial deep in. For a local destination,
  # sum the uncompressed app data (data + data_de, the always-present core footprint) up front;
  # if that alone already exceeds the destination's free space it cannot fit even before
  # compression, so stop here with a clear message instead of failing app-by-app. The message
  # points at streaming destinations and the toggle, since compression may still fit a borderline
  # case (the per-app guard still refuses apps that truly do not fit). Toggle .space_preflight
  # (default on). Skipped for streaming remotes (each app is sent out, one app's temp space only).
  [ "$_bmode" = snapshot ] || resolve_dest
  if [ "$_bmode" != snapshot ] && [ "$DTYPE" = local ] && [ "$(cfg .space_preflight)" != false ]; then
    _pfneed=0
    while IFS= read -r _pfp; do
      [ -n "$_pfp" ] || continue
      for _pfd in "/data/user/$_bu/$_pfp" "/data/user_de/$_bu/$_pfp"; do
        [ -d "$_pfd" ] && { _pfneed="$(nsum "$_pfneed" "$(du_bytes "$_pfd")")"; }
      done
    done < "$_lst"
    _pfdir="$DPATH"; [ -n "$_pfdir" ] || _pfdir="$(backups_dir "$_bu")"
    _pffree="$(fs_free "$_pfdir")"
    if ngt "$_pffree" 0 && ngt "$_pfneed" "$_pffree"; then
      rm -f "$_lst" "$_rcf"
      audit "space preflight abort: estimate=$_pfneed free=$_pffree at $_pfdir (batch of $BATCH_N)"
      printf '{"opid":"%s","percent":0,"phase":"finished","done":true,"ok":false,"code":"ERR_NO_SPACE","n":0,"of":%s,"fails":{},"failed":[],"free":%s,"need":%s}\n' \
        "$OPID" "$BATCH_N" "$_pffree" "$_pfneed" > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
      return
    fi
  fi
  # read the list on FD 3: backup() (am/pm/app_process) must not consume the loop's stdin,
  # which would swallow the remaining packages and stop the batch after the first app.
  # Each app runs in a SUBSHELL so its fds / shell state are reclaimed per app (the batch
  # stays robust for ANY app count), and its result (ok + the failure code) comes back through
  # a tiny status file. The failure codes are tallied so the finished result NAMES why apps
  # failed instead of a blind partial.
  _ema=0; BATCH_ETA=""
  while IFS= read -r _p <&3; do
    [ -n "$_p" ] || continue
    BATCH_I=$((BATCH_I + 1)); BATCH_CUR="$_p"; _t0="$(date +%s)"
    ARGS="$(secret_out "$_base" | "$JQ" -c --arg p "$_p" '. + {package:$p} | del(.packages)')"
    thermal_pace
    _run_item backup "$_rcf" "$_p"; _read_rc "$_rcf"
    if [ "$_lok" != true ] && _transient_code "$_lcode"; then
      audit "batch: $_p failed $_lcode, retrying once"
      _run_item backup "$_rcf" "$_p"; _read_rc "$_rcf"
    fi
    _batch_eta "$(( $(date +%s) - _t0 ))"
    if [ "$_lok" = true ]; then _bok=$((_bok + 1))
    elif _skip_code "$_lcode"; then _bskip=$((_bskip + 1))
    else
      _bfail=$((_bfail + 1)); _bcodes="$_bcodes $_lcode"
      printf '%s %s %s\n' "$BATCH_I" "$_lcode" "$_p" >> "$_bff"
      if [ "$_lcode" = ERR_RESTIC_LOCKED ]; then _bstop="$_lcode"; break; fi
    fi
    if [ "$_lok" = true ] && [ "$_lwarn" = WARN_SNAPSHOT_APK ]; then
      _bdegraded=$((_bdegraded + 1))
    elif [ "$_lok" = true ] && [ -n "$_bkeep" ]; then
      # Successful package names passed valid_pkg, so they contain no spaces or globs.
      if [ "$_bdefer" = true ]; then _bprune="$_bprune $_p"; else batch_prune "$_p"; fi
    fi
  done 3< "$_lst"
  ARGS="$_base"
  # Keep both repository mutexes through the check. Never retry an entire
  # backup for a repository-wide failure or check again after a lock stop.
  if [ "$_bdefer" = true ] && [ "$_bok" -gt 0 ] && [ -z "$_bstop" ]; then
    BATCH_CUR=""; BATCH_ETA=""
    prog 98 verify ""
    _run_item snapshot_batch_check "$_rcf" 'restic check'; _read_rc "$_rcf"
    if [ "$_lok" = true ]; then
      for _p in $_bprune; do batch_prune "$_p"; done
      notify backup_done "$_bok/$BATCH_N"
    else
      _bstop="$_lcode"; _bstage=check
      notify verify_failed "$_bstop"
    fi
  fi
  rm -f "$_lst" "$_rcf"; IN_BATCH=0
  _bfails="$(printf '%s\n' $_bcodes | "$JQ" -R -s -c 'split("\n")|map(select(length>0))|group_by(.)|map({key:.[0],value:length})|from_entries' 2>/dev/null)"
  case "$_bfails" in ''|null) _bfails='{}' ;; esac
  _bfailed="$("$JQ" -R -s -c 'split("\n")|map(select(length>0)|split(" ")|{index:(.[0]|tonumber),code:.[1],pkg:(.[2:]|join(" "))})' "$_bff" 2>/dev/null)"
  case "$_bfailed" in ''|null) _bfailed='[]' ;; esac
  rm -f "$_bff"
  _bfree="$(fs_free "$(backups_dir "$_bu")" 2>/dev/null)"; case "$_bfree" in ''|*[!0-9]*) _bfree=0 ;; esac
  if [ -n "$_bstop" ]; then
    audit "batch backup stopped: $_bstop stage=${_bstage:-backup} ($_bok written, $_bfail failed, $((BATCH_N - BATCH_I)) unprocessed)"
  else
    audit "batch backup done: $_bok ok, $_bdegraded degraded, $_bfail failed, fails=$_bfails failed=$_bfailed free=$_bfree"
  fi
  batch_finish "$_bok" "$BATCH_N" "$_bfail" "$_bfails" "$_bfree" "$_bfailed" "$_bskip" "$_bstop" "$((BATCH_N - BATCH_I))" "$_bstage" "$_bdegraded"; }
restore_batch() {
  _lst="$STAGING/batch.$OPID"; _rcf="$STAGING/batchrc.$OPID"; _bff="$STAGING/batchfail.$OPID"
  _bu="$(jget "$ARGS" '.user // 0')"
  _fn=restore
  if [ "$(jget "$ARGS" 'has("cloud")')" = true ]; then
    [ "$(jget "$ARGS" '.confirm == true')" = true ] || { finish false ERR_CONFIRM; return; }
    _bu="$(jget "$ARGS" .user)"
    repo_user "$_bu" && cloud_selection > "$_lst" || { finish false ERR_INVALID_REF; return; }
    _fn=cloud_restore_item
  else
    repo_user "$_bu" && secret_out "$ARGS" | "$JQ" -c '
      .refs[] | if type=="string" and length>0 and (test("[[:cntrl:]]")|not)
      then {ref:.} else error("invalid reference") end' > "$_lst" || { finish false ERR_BAD_REF; return; }
  fi
  BATCH_N="$(wc -l < "$_lst" | tr -d '[:space:]')"
  [ "$BATCH_N" -gt 0 ] || { finish false ERR_NO_REF; return; }
  # Never copy the password into the on-disk queue. Only shared options from
  # the top-level request may be applied to all the selected versions.
  _base="$(secret_out "$ARGS" | "$JQ" -ce '
    {user:(.user//0),items,test,ssaid_pkgs,ssaid,netpolicy,spoof_installer,deep_spoof,batch_password,password}')" &&
    : > "$_bff" || { finish false ERR_RESTORE; return; }
  audit "batch restore start: $BATCH_N backups"
  IN_BATCH=1; BATCH_I=0; _bok=0; _bfail=0; _bskip=0
  _BTO="$(cfg .batch_app_timeout)"; case "$_BTO" in ''|null|*[!0-9]*) _BTO=1800 ;; esac
  _ema=0; BATCH_ETA=""
  while IFS= read -r _row <&3; do
    BATCH_I=$((BATCH_I + 1)); _t0="$(date +%s)"
    BATCH_CUR="$(jget "$_row" '.package // (.ref|split("/")|.[-2])')"
    if ARGS="$(secret_out "$_base" | "$JQ" -ce --argjson row "$_row" '. + $row')"; then
      thermal_pace
      _run_item "$_fn" "$_rcf" "$BATCH_CUR"; _read_rc "$_rcf"
      if [ "$_lok" != true ] && _transient_code "$_lcode"; then
        audit "batch: $BATCH_CUR failed $_lcode, retrying once"
        _run_item "$_fn" "$_rcf" "$BATCH_CUR"; _read_rc "$_rcf"
      fi
    else _lok=false; _lcode=ERR_BAD_REF; fi
    _batch_eta "$(( $(date +%s) - _t0 ))"
    if [ "$_lok" = true ]; then _bok=$((_bok + 1))
    elif _skip_code "$_lcode"; then _bskip=$((_bskip + 1))
    else
      _bfail=$((_bfail + 1))
      "$JQ" -nc --arg pkg "$BATCH_CUR" --arg code "$_lcode" --argjson index "$BATCH_I" \
        '{pkg:$pkg,code:$code,index:$index}' >> "$_bff" || break
    fi
  done 3< "$_lst"
  IN_BATCH=0
  [ "$BATCH_I" = "$BATCH_N" ] &&
    _bfailed="$("$JQ" -ecs --argjson n "$_bfail" 'select(length==$n)' "$_bff")" &&
    _bfails="$("$JQ" -cs 'group_by(.code)|map({key:.[0].code,value:length})|from_entries' "$_bff")" ||
    { finish false ERR_RESTORE; return; }
  _bfree="$(fs_free "$(backups_dir "$_bu")" 2>/dev/null)"; case "$_bfree" in ''|*[!0-9]*) _bfree=0 ;; esac
  audit "batch restore done: $_bok ok, $_bfail failed, fails=$_bfails"
  batch_finish "$_bok" "$BATCH_N" "$_bfail" "$_bfails" "$_bfree" "$_bfailed" "$_bskip"
}

# --- portable config export / import ----------------------------------------------------
# Carry the module's own state (config + jobs + destinations + credentials + keys) to a new
# device. Encrypted with a passphrase because it holds credentials; the same portable age
# format as backups, so it also opens on a PC.
. "$MODDIR/scripts/config-transfer.sh"

# Detached-engine survival: move this worker, and so every child it forks,
# out of the manager app's cgroup into the root cgroup, where root daemons run. Android's
# cached-app freezer (cgroup.freeze on /apps/uid_<app>) and the phantom-process killer act
# per app cgroup, so a worker left there is paused or killed when the WebUI/manager app is
# backgrounded or closed, the backup then stalls until it is reopened and never finishes
# unattended. Done here, before any heavy child is forked. Best-effort: a kernel that
# refuses the move leaves the worker where it was, no worse than before.
echo $$ > /sys/fs/cgroup/cgroup.procs 2>/dev/null || true

# mark the operation live immediately, before any (possibly slow) validation, so the
# UI never sits on a stale "starting" while the first guard/dumpsys runs.
. "$MODDIR/scripts/pull.sh"

# Set or clear an app's install source (packages.xml). Standalone, applies after reboot.
do_install_source() {
  _isp="$(jget "$ARGS" '.package')"
  _ismd="$(jget "$ARGS" '.mode')"; case "$_ismd" in clear|store) ;; *) _ismd=clear ;; esac
  _isin="$(jget "$ARGS" '.installer')"; { [ -z "$_isin" ] || [ "$_isin" = null ]; } && _isin=com.android.vending
  valid_pkg "$_isp" || { finish false ERR_BAD_PKG; return; }
  if install_source_set "$_isp" "$_ismd" "$_isin"; then finish true ERR_NONE; else finish false ERR_INSTALL_SOURCE; fi
}

# Check one backup folder; sets _bad to the first problem found, empty when it is sound.
sweep_check() {   # <backup dir>
  _bad=""; _m="$1/manifest.json"
  if [ -f "$_m.sha256" ]; then
    _mw="$(cut -d' ' -f1 < "$_m.sha256" 2>/dev/null)"; _mg="$(sha256sum "$_m" 2>/dev/null | cut -d' ' -f1)"
    [ "$_mw" = "$_mg" ] || { _bad=manifest.json; return; }
  fi
  for _a in "$1"/*.tar "$1"/*.tar.zst "$1"/*.tar.gz "$1"/*.tar.lz4 "$1"/*.age; do
    [ -e "$_a" ] || continue; [ -s "$_a" ] || { _bad="empty:$(basename "$_a")"; return; }
  done
  if [ -f "$1/manifest.full.age" ]; then
    # sealed: contents cannot be hashed without the passphrase, but the device stub names what must be there
    for _t in $("$AGE" -d -i "$SECRETS/keys/age.key" "$1/stub.dev.age" 2>/dev/null | "$JQ" -r '.types[]? // empty' 2>/dev/null); do
      ls "$1/$_t".* >/dev/null 2>&1 || { _bad="missing:$_t"; return; }
    done
    return
  fi
  # <archive> TAB <sha256>, from the item list or from the single-archive manifests
  _swi="$RESTORE_TMP/sweep-items"
  "$JQ" -r '((.items // [])[], (if .archive then . else empty end)) | select((.archive // "") != "" and (.sha256 // "") != "") | "\(.sha256) \(.archive)"' "$_m" > "$_swi" 2>/dev/null || { _bad=manifest; return; }
  while read -r _vw _va <&4; do
    case "$_va" in */*|.*|'') _bad=archive; break ;; esac
    _vg="$(sha256sum "$1/$_va" 2>/dev/null | cut -d' ' -f1)"; [ -n "$_vg" ] || _vg="$(sha256sum "$1/$_va" 2>/dev/null | cut -d' ' -f1)"
    [ "$_vg" = "$_vw" ] || { _bad="$_va"; break; }
  done 4< "$_swi"
  rm -f "$_swi"; [ -z "$_bad" ] || return
  # the APKs have no recorded hash: zstd carries its own content checksum
  for _va in $("$JQ" -r '.package.apk.files[]? // empty' "$_m" 2>/dev/null); do
    case "$_va" in */*|.*) _bad=apk; return ;; esac
    case "$_va" in *.age) [ -s "$1/$_va" ] ;; *) "$ZSTD" -tq "$1/$_va" >/dev/null 2>&1 ;; esac || { _bad="$_va"; return; }
  done
}
# Use the backup verifier for both archives and APKs. A ciphertext
# inventory can attest to stored bytes only. Report legacy payloads
# without digests and password-less checks separately in the UI.
do_integrity_sweep() {
  U="$(jget "$ARGS" '.user // 0')"; case "$U" in ''|*[!0-9]*) U=0 ;; esac
  _res="$STATE/sweep_result.json"; rm -f "$_res"
  # Keep each path as one argument across both passes. Resolve public
  # storage aliases exactly as the backup listing does.
  set -- "$(backups_dir "$U")"
  while IFS= read -r _root; do
    [ -n "$_root" ] || continue
    _raw="$(direct_root "$_root")" || continue
    for _known do [ "$_known" != "$_raw" ] || continue 2; done
    set -- "$@" "$_raw"
  done <<EOF
$(local_dest_roots)
EOF
  _tot=0
  for _r do [ -d "$_r" ] || continue
    for _pd in "$_r"/* "$_r"/.special "$_r"/.paths "$_r"/.adb "$_r"/.keystore; do [ -d "$_pd" ] || continue
      for _bd in "$_pd"/*; do [ -f "$_bd/manifest.json" ] && _tot=$((_tot+1)); done
    done
  done
  _chk=0; _okc=0; _limited=0; _failj=""; _ffirst=1
  restore_tmp || { finish false ERR_VERIFY; return; }
  for _r do [ -d "$_r" ] || continue
    for _pd in "$_r"/* "$_r"/.special "$_r"/.paths "$_r"/.adb "$_r"/.keystore; do [ -d "$_pd" ] || continue
      _pkg="$(basename "$_pd")"
      for _bd in "$_pd"/*; do
        _m="$_bd/manifest.json"; [ -f "$_m" ] || continue
        _chk=$((_chk+1))
        [ "${_tot:-0}" -gt 0 ] && prog "$(( 5 + _chk * 90 / _tot ))" verify "$_pkg"
        _bad=""; PKG="$_pkg"
        _m="$RESTORE_TMP/manifest.json"
        if [ "${PKG#.}" != "$PKG" ]; then
          _kind="${PKG#.}"; [ "$_kind" != paths ] || _kind=path
          if ! copy_manifest "$_bd" "$_m" || ! "$JQ" -e --arg k "$_kind" '.kind==$k' "$_m" >/dev/null; then _bad=manifest
          elif "$JQ" -e 'has("payloads") and .encrypted==true' "$_m" >/dev/null; then
            _limited=$((_limited+1)); verify_sealed "$_bd" || _bad=ciphertext
          else sweep_check "$_bd"; fi
        elif ! valid_pkg "$PKG" || ! copy_manifest "$_bd" "$_m"; then
          _bad=manifest
        elif "$JQ" -e '.encrypted==true' "$_m" >/dev/null; then
          _limited=$((_limited+1))
          if "$JQ" -e 'has("payloads")' "$_m" >/dev/null; then
            verify_sealed "$_bd" || _bad=ciphertext
          else
            regular_input "$_bd/manifest.full.age" || _bad=manifest.full.age
            _found=0
            for _a in "$_bd"/*.tar*.age "$_bd"/*.apk.zst*; do
              [ -e "$_a" ] || continue
              regular_input "$_a" || _bad=payload
              _found=1
            done
            [ "$_found" = 1 ] || _bad=payload
          fi
        elif ! app_version_ok "$_m" "${_bd##*/}" || ! verify_payloads "$_bd" "$_m"; then
          _bad=payload
        elif "$JQ" -e '(.package.apk.files|length)>0 and
          (.package.apk.payloads==null or any(.package.apk.files[];endswith(".age")))' "$_m" >/dev/null; then
          _limited=$((_limited+1))
        fi
        if [ -n "$_bad" ]; then
          [ "$_ffirst" = 1 ] || _failj="$_failj,"; _ffirst=0
          _failj="$_failj{\"package\":\"$(jstr "$_pkg")\",\"backup\":\"$(jstr "$(basename "$_bd")")\",\"problem\":\"$(jstr "$_bad")\"}"
          audit "integrity FAIL $_pkg/$(basename "$_bd"): $_bad"
        else _okc=$((_okc+1)); fi
      done
    done
  done
  printf '{"checked":%s,"ok":%s,"limited":%s,"failed":[%s]}\n' "$_chk" "$_okc" "$_limited" "$_failj" > "$_res.$OPID.tmp" &&
    mv -f "$_res.$OPID.tmp" "$_res" || { finish false ERR_VERIFY; return; }
  audit "integrity sweep: checked=$_chk ok=$_okc"
  finish true ERR_NONE
}
case "$VERB" in backup|backup-batch|restore|restore-batch|import|special-backup|special-restore|cloud-fetch|path-backup|path-restore|config-export|config-import|telegram-pull|rclone-pull|gdrive-pull) prog 2 preparing "" ;; esac
case "$VERB" in
  backup)          backup ;;
  backup-batch)    backup_batch ;;
  restore)         restore ;;
  restore-batch)   restore_batch ;;
  config-export)   config_export ;;
  config-import)   config_import ;;
  import)          do_import ;;
  special-backup)  do_special_backup ;;
  special-restore) do_special_restore ;;
  special-import)  do_special_import ;;
  cloud-fetch)     do_cloud_fetch ;;
  path-backup)     do_path_backup ;;
  path-restore)    do_path_restore ;;
  adb-backup)      do_adb_backup ;;
  adb-restore)     do_adb_restore ;;
  keystore-backup)  do_keystore_backup ;;
  keystore-restore) do_keystore_restore ;;
  keystore-safeguard-restore) do_keystore_safeguard_restore ;;
  telegram-pull)   do_telegram_pull ;;
  rclone-pull)     do_rclone_pull ;;
  gdrive-pull)     do_gdrive_pull ;;
  install-source)  do_install_source ;;
  integrity-sweep) do_integrity_sweep ;;
  *)               finish false ERR_UNKNOWN_VERB ;;
esac
