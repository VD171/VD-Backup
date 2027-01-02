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
#  Modes: Full (tar.zst), Snapshot (restic), Mirror (rclone/rsync). Items:
#  apk + data + data_de + obb + external + media, with SELinux/uid-gid/xattr/
#  mode preservation. Encryption via age. Destinations: local, rclone, restic,
#  Google Drive companion. Runtime permissions, AppOps and (opt-in) SSAID are
#  restored; verify, dry-run and restore-test are supported.

d="${0%/*}"; [ "$d" = "$0" ] && d="."; MODDIR="$(cd "$d/.." 2>/dev/null && pwd || echo "${d%/*}")"
. "$MODDIR/scripts/common.sh"   # shared backend SSOT (STATE/BIN/PATH/JQ, jstr/ok/err/jget/cfg/valid_pkg, wrappers, sysmount + staging + ABX + audit_line)
. "$MODDIR/scripts/login.sh"    # KeyStore keys and accounts of an app, and the check before the whole KeyStore is replaced
# Secrets (remote credentials, the age keypair, the rclone config) live on CREDENTIAL-
# ENCRYPTED storage, locked until first unlock (BFU), NOT in /data/adb (device-encrypted,
# readable before first unlock). secrets_init MOVES any legacy secrets out of the DE tree
# permanently (historical installs kept them in /data/adb). See docs/SECURITY.md.
SECRETS=/data/misc_ce/0/vdbackup
ce_ready() { [ "$(getprop sys.user.0.ce_available)" = true ]; }
secrets_init 2>/dev/null
# restic shells out to rclone for rclone: repos; point it at the module config.
export RCLONE_CONFIG="$SECRETS/rclone.conf"
APPLY_BUSY="$STATE/apply.busy"   # VDLU apply-busy marker: present while any op runs (detach creates, cleanup drops)
# Backups live on credential-encrypted, user-visible storage (/sdcard/VDBackup,
# per Android user), NOT in /data/adb (device-encrypted, readable before first
# unlock). BACKUPS is resolved per operation from the target user $U (see backup()).
backups_dir() { printf '/data/media/%s/VDBackup' "${1:-0}"; }
# The remote-only build staging root: one random dir per op (cached, so every call in the op returns
# the same path); cleanup() frees it, boot-sweep reaps it after a -9. The staging primitives
# (_stage_new/_stage_free/STAGEREG) come from common.sh; _stage_new sets STAGE_NEW (never echoes).
staging_root() {   # sets _STAGEROOT; call in the CURRENT shell (never via $(...)), or cleanup() cannot free it
  [ -n "${_STAGEROOT:-}" ] || { _stage_new && _STAGEROOT="$STAGE_NEW"; }
  [ -n "${_STAGEROOT:-}" ]
}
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

# ssaid_restore comes from common.sh too: the boot step uses it.
want_ssaid() { [ "$(jget "$ARGS" '.ssaid')" = true ] || jget "$ARGS" '.ssaid_pkgs[]?' 2>/dev/null | grep -qxF "$PKG"; }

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
TAR="$(bin_or tar)"; ZSTD="$(bin_or zstd)"; LZ4="$(bin_or lz4)"; AGE="$(bin_or age)"; JQ="$(bin_or jq)"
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
# Extraction hardening (restore runs as root). The real guard is archive_safe/
# scan_members (a tar -t pre-scan that refuses absolute or '..' members before any
# write); GNU tar also strips leading '/' by default. --no-absolute-names is only an
# extra belt-and-suspenders and is NOT accepted by every build (GNU tar 1.35 rejects
# it), so use it only when this tar actually lists it; empty otherwise. TARX =
# preserve + (optional) hardening; NAN = just the optional hardening for staging.
if echo "$TARHELP" | grep -q -- '--no-absolute-names'; then NAN="--no-absolute-names"; else NAN=""; fi
# incremental snapshots (differential + the full-local .snar) need GNU tar; toybox tar lacks it, so
# probe once and never pass --listed-incremental when unsupported (it would fail every full-local backup).
echo "$TARHELP" | grep -q -- '--totals' && TARTOT=--totals || TARTOT=""
SNAR_OK=0; echo "$TARHELP" | grep -q -- '--listed-incremental' && SNAR_OK=1
TARX="$TARC $NAN"

VERB="$1"; OPID="$2"; ARGS_B64="$3"
PROG="$LOGS/progress-$OPID.json"
ARGS="$(printf '%s' "$ARGS_B64" | base64 -d 2>/dev/null)"

# Survive Android's low-memory killer. A bulk backup backgrounds the root manager and the
# user opens other apps (camera, etc.); without this the LMK kills this detached worker
# mid-op (seen on MIUI: op frozen at "preparing", pid alive, no output). Root can lower its
# own oom score; children inherit it. Best-effort wakelock keeps the CPU alive with the
# screen off. Both are released/harmless on exit.
echo -1000 > /proc/$$/oom_score_adj 2>/dev/null || true
echo "vdbackup_$OPID" > /sys/power/wake_lock 2>/dev/null || true
_release_wakelock() { echo "vdbackup_$OPID" > /sys/power/wake_unlock 2>/dev/null || true; }
# Release the wakelock + restore state on EVERY exit path. The clean-exit path and the
# termination signals all run through the single EXIT trap (cleanup). SIGKILL cannot be
# trapped, but the oom_score_adj above makes the LMK pick something else first.
# A second trap on a signal REPLACES the first, so a standalone `trap _release_wakelock EXIT`
# here would be silently overridden by the `trap cleanup EXIT` that follows, leaving a
# cleanly-finished worker's wakelock held and the device awake. The release is folded into
# cleanup, and the signals are routed into the same trap.
# also reap this op's staging transients (dump/xe/ic/batch/restore/...): a kill anywhere,
# even during preparing (before the per-op DEST trap in do_backup arms), leaves no scratch.
# optionally bring back an app that freeze() quiesced for a consistent snapshot (it was running
# when the op started). Best-effort launcher nudge, only when the user turned on "relaunch after
# backup". Runs from cleanup(), which a batch skips per item (the parent cleans up), so batch runs
# do not flip each app to the foreground; it is the single manual/one-app op that gets its app back.
relaunch_thawed() {
  [ -n "${_THAW:-}" ] || return 0
  [ "$(cfg .relaunch_apps)" = true ] && fw monkey -p "$_THAW" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  _THAW=""
}
# Every op must end in a terminal state: the WebUI polls the progress file, so a worker that exits
# without finish() (cancelled, or an unexpected path) would leave the card frozen at its last percent.
ensure_terminal() {
  [ -f "$PROG" ] || return 0
  grep -q '"done": *true' "$PROG" 2>/dev/null && return 0
  _tc=ERR_WORKER_DIED; [ -n "${_SIG:-}" ] && _tc=ERR_CANCELLED
  printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":false,"code":"%s"}\n' "$OPID" "$_tc" > "$PROG.tmp" 2>/dev/null && mv -f "$PROG.tmp" "$PROG"
  audit "ended without a result: $_tc"
}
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
      case "$_ld" in *..*) rm -f "$_ln"; continue ;; *:*vdbackup/?*/?*|gdrive!*vdbackup/?*/?*) : ;; *) rm -f "$_ln"; continue ;; esac
      [ "$_lo" != "$OPID" ] && op_alive "$_lo" && continue
      case "$_ld" in gdrive!*)
        exec_ns rm -rf "/data/data/$COMPANION_PKG/files/up.$_lo" 2>/dev/null; DRIVE_WAIT=60
        if drive_left_drop "${_ld#gdrive!}" || [ -n "$(find "$_ln" -mtime +30 2>/dev/null)" ]; then rm -f "$_ln"; fi; continue ;; esac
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
  trap '' TERM INT HUP   # a second signal must not cut this short: it puts the verifier back and writes the result
  scan_run
  ensure_terminal   # before the pid file goes: no pid and no result reads as a dead worker
  while IFS= read -r _tsc; do rmdir "$STATE/staging/$_tsc" 2>/dev/null; done 2>/dev/null < "$STATE/staging/claims.$OPID"
  _release_wakelock; _lock_free "$VFDIR.lock"; verifier_restore; relaunch_thawed   # our own lock first: restoring takes it
  rm -f "$LOGS/$OPID.pid" "$LOGS/$OPID.start"; [ -n "$OPID" ] && rm -rf "$STATE/staging/"*"$OPID"* 2>/dev/null
  # a swap cut in the middle: the local copy goes back before the leftover goes away
  [ -n "${BK_PART:-}" ] && { [ -d "$BK_PART.old" ] && [ ! -e "${_ddir:-/}" ] && mv "$BK_PART.old" "$_ddir"; rm -rf "$BK_PART"; }
  _xml_unlock; case "$VERB" in backup*) rm -f "$HMA_SIDE"; [ -z "${SNAPLOGIN:-}" ] || rm -rf "$SNAPLOGIN"; find "$STATE/snapmeta" -maxdepth 1 -name '*.login' -mmin +120 -exec rm -rf {} + 2>/dev/null ;; esac
  rclone_left_sweep
  _stage_free_all   # free every staging root registered this op (remote-only build + per-item APK staging)
  # VDLU apply-busy: our pid file is gone now; drop the marker only if no OTHER op is still live, so a
  # concurrent/auto backup keeps the updater deferred until the last one ends (a dead op's pid self-heals).
  _ab=0
  for _pf in "$LOGS"/*.pid; do
    [ -e "$_pf" ] || continue
    case "$_pf" in */scheduler.loop.pid) continue ;; esac
    _pp=$(cat "$_pf" 2>/dev/null); [ -n "$_pp" ] || continue
    kill -0 "$_pp" 2>/dev/null || continue
    # guard against PID reuse: only treat the op as live if the live pid is really its worker
    # (launched with the opid in argv), not an unrelated process that recycled the pid.
    _oid="$(basename "$_pf" .pid)"
    # a sibling wedged in D-state makes reading its /proc/cmdline block forever (same hang
    # class the freeze() running-check guards); read it detached and give up after ~3s. On
    # give-up, treat the sibling as live (keep apply.busy deferred), never hang cleanup().
    _abf="$STATE/.abchk.$OPID.$_pp"; rm -f "$_abf" "$_abf.t"
    ( { if tr '\0' ' ' < "/proc/$_pp/cmdline" 2>/dev/null | grep -qF "$_oid"; then echo 1; else echo 0; fi; } > "$_abf.t" && mv -f "$_abf.t" "$_abf" 2>/dev/null ) & _abp=$!
    _abw=0; while [ ! -f "$_abf" ] && kill -0 "$_abp" 2>/dev/null; do sleep 0.2; _abw=$((_abw + 1)); [ "$_abw" -ge 15 ] && break; done
    if [ ! -f "$_abf" ]; then kill -9 "$_abp" 2>/dev/null; rm -f "$_abf" "$_abf.t"; _ab=1; break; fi
    _abr="$(cat "$_abf" 2>/dev/null)"; rm -f "$_abf"
    [ "$_abr" = 1 ] && { _ab=1; break; }
  done
  [ "$_ab" = 0 ] && rm -f "$APPLY_BUSY"
}
trap cleanup EXIT
trap '_SIG=1; exit 143' TERM
trap '_SIG=1; exit 130' INT
trap '_SIG=1; exit 129' HUP
# who this operation is, for progress, cancel and the other operations (see op_alive). The birth goes first and
# whole: a pid with a wrong or missing birth would read as somebody else's.
if [ -n "$OPID" ]; then
  _pid_start "$$" > "$LOGS/$OPID.start.tmp" 2>/dev/null && mv -f "$LOGS/$OPID.start.tmp" "$LOGS/$OPID.start" || rm -f "$LOGS/$OPID.start.tmp"
  echo "$$" > "$LOGS/$OPID.pid"
fi

# jstr/jget/cfg/valid_pkg come from common.sh (shared backend SSOT)
# progx: progress with optional rich fields (speed/ETA/N-of-M/current item) for the
# WebUI. The first five JSON fields (opid/percent/phase/item/done) are unchanged; rate/
# eta/n/of/cur are extra and optional (empty string / 0 = unknown).
# progx <percent> <phase> <item> <rate> <eta> <n> <of> <cur>
progx() {
  # in a batch the n/of/cur fields carry the app position (app i of N), overriding the
  # per-op extras, so the UI shows overall progress while one worker drives the whole list.
  if [ "${IN_BATCH:-0}" = 1 ]; then set -- "$1" "$2" "$3" "$4" "${BATCH_ETA:-}" "${BATCH_I:-0}" "${BATCH_N:-0}" "${BATCH_CUR:-}"; fi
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
# Automatic backup looks for apps installed or updated since its last look, and a restore is not one. The mark is empty while
# the install runs and then holds the version it left, for the scan to skip that version.
auto_own() { [ "$(cfg .auto_backup)" = true ] && mkdir -p "$STATE/auto_own" && : > "$STATE/auto_own/$U.$PKG"; return 0; }
auto_own_end() {   # <ok>
  _aof="$STATE/auto_own/${U:-0}.${PKG:-}"; [ -f "$_aof" ] && [ ! -s "$_aof" ] || return 0
  _aov=""; [ "$1" = true ] && _aov="$(fw dumpsys package "$PKG" 2>/dev/null | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1)"
  if [ -n "$_aov" ]; then printf '%s\n' "$_aov" > "$_aof"; else rm -f "$_aof"; fi; }
# A warning that a successful end shows, also for an app inside a batch.
warn_mark() { grep -qxF "$1" "$STATE/staging/warn.$OPID" 2>/dev/null || printf '%s\n' "$1" >> "$STATE/staging/warn.$OPID"; }
warn_marks() { [ -s "$STATE/staging/warn.$OPID" ] && tr '\n' ' ' < "$STATE/staging/warn.$OPID" | sed 's/ $//'; return 0; }
finish() { # finish <ok> <code>; inside a batch it records the per-app result instead of
  # writing the terminal state, so one app's end does not end the whole batch op.
  auto_own_end "$1"
  if [ "${IN_BATCH:-0}" = 1 ]; then LAST_OK="$1"; LAST_CODE="$2"; return 0; fi
  # optional $3 = a non-fatal warning code the UI shows alongside a successful finish.
  [ "$1" = true ] && [ -z "${3:-}" ] && [ "${ACCESS_WARN:-0}" = 1 ] && set -- "$1" "$2" WARN_ACCESS_NOT_RESTORED
  if [ "$1" = true ]; then _fw="$(warn_marks)"; [ -z "$_fw" ] || set -- "$1" "$2" "${3:+$3 }$_fw"; fi   # several are separated by a space
  if [ -n "${3:-}" ]; then
    printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":%s,"code":"%s","warn":"%s"}\n' \
      "$OPID" "$1" "$2" "$3" > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
  else
    printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":%s,"code":"%s"}\n' \
      "$OPID" "$1" "$2" > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
  fi; }
# A result is written aside and renamed: the WebUI reads this file while it is being written.
put_prog() { cat > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"; }
# A backup folder that is dropped when the operation ends before it is whole (cleared with BK_FAIL="" on success).
# The folder of a new backup, created by this operation alone. Two operations in the same second get the same name:
# the second one must not write into, nor later drop, the backup of the first.
new_dest() { mkdir -p "${1%/*}" 2>/dev/null; mkdir "$1" 2>/dev/null && return 0; audit "backup folder already there: $1"; finish false ERR_BACKUP; return 1; }
fail_drops() { BK_FAIL="$1"; trap 'trap "" TERM INT HUP; [ -n "$BK_FAIL" ] && rm -rf "$BK_FAIL" 2>/dev/null; cleanup' EXIT; }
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
# backup_start|backup_done|restore_start|restore_done. Language from cfg .language, the system one when it is "auto".
# A package-like name (special/path/adb have no dot) is shown as its real app label.
notify() {
  _nl="$(cfg .language)"
  # "auto" follows the system language, like the WebUI
  case "$_nl" in ""|null|auto) _nl="$(getprop persist.sys.locale)"; [ -n "$_nl" ] || _nl="$(getprop ro.product.locale)"; _nl="${_nl%%[-_]*}" ;; esac
  _nn="$2"; case "$_nn" in *.*) _lbl="$(notify_label "$_nn")"; [ -n "$_lbl" ] && _nn="$_lbl" ;; esac
  if command -v vdb_notify_msg >/dev/null 2>&1; then _nm="$(vdb_notify_msg "$_nl" "$1" "$_nn")"; else _nm="$_nn"; fi
  # as the shell user: one posted by root is accepted and never shown. The busybox of the root manager changes the user.
  for _nb in /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox /data/adb/magisk/busybox; do [ -x "$_nb" ] || continue
    fw timeout 15 "$_nb" setuidgid 2000:2000 /system/bin/cmd notification post -t "VDBackup" "vdbackup_$OPID" "$_nm" >/dev/null 2>&1 </dev/null && return 0; done
  fw cmd notification post -t "VDBackup" "vdbackup_$OPID" "$_nm" >/dev/null 2>&1 && return 0
  [ -f "$MODDIR/etc/vdbackup_helper.dex" ] && LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" \
      /system/bin ru.vd171.vdbackup.Helper notify "VDBackup" "$_nm" >/dev/null 2>&1; }


# active network transport: wifi | mobile | other | unknown
net_transport() {
  fw dumpsys connectivity 2>/dev/null | net_kind
}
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

# pm install-create flags: -r replace, -t allow test, -d allow downgrade,
# --bypass-low-target-sdk-block where the platform supports it (so an older or old-targetSdk
# build restores), and -g to grant the requested runtime permissions at install. Without -g a
# FRESH install (restore after uninstall) comes up with perms revoked and restricted ones (SMS,
# CALL_LOG, CONTACTS) not whitelisted, so fwstate_apply's plain `pm grant` silently fails on
# them; -g gives the same baseline an over-install keeps, then fwstate_apply refines grant/revoke
# to match the backup exactly.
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
    PM_FLAGS="-r -t -d -g"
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
    printf '%s' "-i $_ip"; return   # never a format starting with a dash: toybox 0.8.3 (Android 11) prints only "--"
  fi
  case "$1" in ''|null) ;; *) printf '%s' "-i $1" ;; esac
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
    # in a file: a batch restores each app in a subshell, where a variable would be lost
    [ "$VERB" = keep-source ] || printf '%s %s %s\n' "$_p" "$_ism" "$_iip" >> "$STATE/staging/pxkeep.$OPID"
    printf '{"ts":"%s","op":"install-source","opid":"%s","detail":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "${OPID:-cli}" \
      "$(jstr "$_p mode=$_ism old=[${_isold:-none}] new=$_isnew backup=$XMLEDIT_BAK (applies after reboot)")" >> "$LOGS/audit.jsonl"
    return 0
  fi
  audit "install-source $_ism failed, live untouched $_p"; return 1
}
# Android keeps the package list in memory and writes the whole file again up to 10 s after an install, over the edit
# above. So a separate process looks three more times and repeats what was lost. Its id is its own: cleanup removes what carries the operation's.
keep_source_start() {
  _kpf="$STATE/staging/pxkeep.$OPID"; [ -s "$_kpf" ] || return 0
  PXKEEP="$(cat "$_kpf")"; rm -f "$_kpf"
  setsid sh "$MODDIR/scripts/worker.sh" keep-source "ks-$$-$(date +%s)" "$(printf '%s' "$PXKEEP" | "$JQ" -Rsc '{list:.}' | base64 | tr -d '\n')" >/dev/null 2>&1 </dev/null &
}
do_keep_source() {
  _ksl="$STATE/staging/ks.$OPID.list"; _ksx="$STATE/staging/ks.$OPID.xml"; jget "$ARGS" '.list' > "$_ksl"; _ksn=0
  while [ "$_ksn" -lt 3 ]; do
    sleep 12; _ksn=$((_ksn+1))
    if is_abx /data/system/packages.xml; then abx_to_xml /data/system/packages.xml "$_ksx" || continue
    else cp /data/system/packages.xml "$_ksx" || continue; fi
    while read -r _ksp _ksm _ksi <&4; do
      valid_pkg "$_ksp" || continue
      _kst="$(grep -oE "<package name=\"$(printf '%s' "$_ksp" | sed 's/[.]/\\./g')\" [^>]*" "$_ksx" | head -1)"; [ -n "$_kst" ] || continue
      case "$_ksm:$_kst" in clear:*' installer="'*|clear:*' installInitiator="'*) : ;; clear:*|store:*" installInitiator=\"$_ksi\""*) continue ;; esac
      install_source_set "$_ksp" "$_ksm" "$_ksi" && audit "install-source written again for $_ksp: Android had rewritten the file"
    done 4< "$_ksl"
  done
  rm -f "$_ksl" "$_ksx"   # nobody follows this one: it leaves no result
}
# Restore path: make a restored app look store-installed. Thin wrapper over
# install_source_set store, which now also sets installerPackageName, so there is no
# residue when the installer applied at install time differs from the spoof target.
deep_spoof_installer() {   # <pkg> <installer-pkg>
  install_source_set "$1" store "$2"
}
# the APK install verifier can hang or prompt on pm install-commit; disable it for
# the restore and put the previous value back afterwards (both upstreams do this).
# The state lives in common.sh and is shared with the other tools that install apps. cleanup() calls
# verifier_restore for every op, including ones that never touched the verifier: no snapshot, nothing to do.
# Framework calls here discard stdout: a detached worker's stdout is a log file under /data/adb, and
# system_server may not use that descriptor under SELinux, so the whole call would fail.
verifier_off() { verifier_hold "vdb-${OPID:-$$}" || audit "app verification left as it is: its settings could not be saved first"; }
verifier_restore() {   # most ops never held it, or are not the last one: only a value that failed to go back is worth a line
  verifier_release "vdb-${OPID:-$$}" && return 0
  [ -s "$VFDIR/snap" ] && ! _vf_held && audit "app verification not put back yet, the next operation or boot tries again"
  return 0
}
# wait for the freshly installed app's data dir to exist before chown (it may lag
# a moment after install-commit; without this the chown is silently skipped).
# Wait for the package manager to (re)create an app's data dir after install, so the live uid and
# SELinux context can be read before we chown the restored tree onto it. A large app on a slow
# device can take well over 5s; 15s avoids a race that left LIVEU=0 and the data root-owned and
# unreadable by the app. Returns 1 if the dir never appears, so callers can tell.
wait_datadir() { _w=0; while [ "$_w" -lt 75 ]; do [ -d "$1" ] && return 0; exec_ns sleep 0.2 2>/dev/null; _w=$((_w+1)); done; return 1; }
# install_ok <op>: after a restore's APK-install step, the package must actually be installed for
# $U, otherwise we would chown/restore data into a package that is not there. Fail ERR_INSTALL
# instead (restore() already does this inline; snapshot/mirror/import did not).
# What pm said about the last install. Read through cat: Android itself holds the other end while it works, and if it
# hangs there a shell reading directly cannot be cancelled, while cat ends with the signal and lets the shell clean up.
CMT=""
apk_refused() { case "$CMT" in *Success*|'') return 1 ;; *Failure*|*[Ee]rror*|*xception*|*"no session"*) return 0 ;; esac; return 1; }
# The archives were checked before, so an APK that cannot be unpacked now ran out of room: one split less is not the app.
apk_unstaged() {   # <staging folder>
  [ -n "${SESSION:-}" ] && fw pm install-abandon "$SESSION" >/dev/null 2>&1
  _stage_free "$1"; audit "no room to unpack the apk of $PKG"; finish false ERR_RESTORE_SPACE; }
# Owner of the app's data. With the folder gone (a restore cut short) the package manager still knows it.
live_owner() {   # sets LIVEU and LIVEG
  LIVEU="$(stat -c %u "/data/user/$U/$PKG" 2>/dev/null || echo 0)"; LIVEG="$(stat -c %g "/data/user/$U/$PKG" 2>/dev/null || echo 0)"
  [ "$LIVEU" = 0 ] || return 0
  _lo="$(fw pm list packages -U --user "$U" "$PKG" 2>/dev/null | grep -F "package:$PKG " | sed -n 's/.*uid:\([0-9][0-9]*\).*/\1/p' | head -1)"
  [ -n "$_lo" ] && { LIVEU=$(( U * 100000 + _lo % 100000 )); LIVEG="$LIVEU"; }; return 0; }
install_ok() {
  if apk_refused; then audit "$1: APK refused for $PKG: $(printf '%s' "$CMT" | tr '\n' ' ' | cut -c1-200)"; finish false ERR_INSTALL; return 1; fi
  fw pm path --user "$U" "$PKG" >/dev/null 2>&1 && return 0
  audit "$1: APK install failed for $PKG"; finish false ERR_INSTALL; return 1
}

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
      if [ -n "$LIB_LINK" ] && { ns_test -L "$2/lib" || ! ns_test -e "$2/lib"; }; then exec_ns ln -sfn "$LIB_LINK" "$2/lib" 2>/dev/null; fi; LIB_LINK=""
      if [ "${LIVEU:-0}" != 0 ]; then exec_ns chown -hR "$LIVEU:$LIVEG" "$2" 2>/dev/null
      else audit "remap: live uid unresolved for $PKG ($1); data left root-owned, app may not read it"; fi
      case "$LIVECTX" in
        *:object_r:*:c[0-9]*) exec_ns chcon -R "$LIVECTX" "$2" 2>/dev/null || exec_ns restorecon -R "$2" 2>/dev/null ;;
        *) exec_ns restorecon -R "$2" 2>/dev/null ;;
      esac ;;
    external|obb|media)
      case "$1" in external) _eg=1078 ;; obb) _eg=1079 ;; *) _eg=1023 ;; esac
      [ "${LIVEU:-0}" != 0 ] && exec_ns chown -hR "$LIVEU:$_eg" "$2" 2>/dev/null; [ "$1" != media ] || scan_mark
      exec_ns restorecon -R "$2" 2>/dev/null ;;
    *) exec_ns restorecon -R "$2" 2>/dev/null ;;
  esac
}

# Capture the framework state a reinstall resets (runtime permissions, AppOps, Doze
# exemption, notification-listener + accessibility grants, disabled flag, installer) as
# a JSON object shaped like the manifest's .permissions + .package. The Full backup
# embeds the same fields inline in its manifest; Snapshot and Mirror write this to a
# meta.json so restore has permission/appops parity regardless of mode. Keep
# the shape in sync with the manifest block and with fwstate_apply.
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
  # "ignore" here, which the package-scoped get above misreports; capture it cleanly and
  # restore it at uid scope so those revocations survive a restore.
  _fauid="$(stat -c %u "/data/user/$U/$PKG" 2>/dev/null)"; _fauoj='[]'
  case "$_fauid" in ''|*[!0-9]*) : ;; *)
    _fauoj="$(fw cmd appops get --uid "$_fauid" 2>/dev/null | "$JQ" -R -s '
      split("\n")|map(sub("^Uid mode: ";"")|select(test("^[A-Z][A-Z0-9_]+: "))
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

# MIUI keeps its own switches (autostart, background pop-ups) as app-ops with a five-digit number, and a reset
# clears them too. When the backup has none, the ones the app has now are put back.
appops_reset() {   # <json-file>; uses $PKG $U
  _miui=""; "$JQ" -e '[.. | objects | select(.op? != null) | .op | tostring] | any(test("^[0-9]{5}$"))' "$1" >/dev/null 2>&1 || \
    _miui="$(fw cmd appops get --user "$U" "$PKG" 2>/dev/null | sed -n 's/^ *MIUIOP(\([0-9]*\)): \([a-z]*\).*/\1 \2/p')"
  fw cmd appops reset --user "$U" "$PKG" >/dev/null 2>&1
  [ -n "$_miui" ] || return 0
  printf '%s\n' "$_miui" | while read -r op mode; do
    fw cmd appops set --user "$U" "$PKG" "$op" "$mode" </dev/null >/dev/null 2>&1
  done
}

# Apply the framework state a reinstall resets, from a manifest or a snapshot/mirror
# meta.json (same shape): runtime permissions, AppOps, Doze exemption, notification-
# listener + accessibility grants, and the disabled flag. Shared by all three restore
# engines so permission/appops fidelity does not depend on the backup mode.
# HMA-OSS keeps its settings with its system service, outside the app's data: they travel as a file inside it. The service
# reads its file again as soon as it is written, so no reboot is needed.
HMA_PKG=org.frknkrc44.hma_oss; HMA_SIDE="/data/user/0/$HMA_PKG/files/.vdbackup_service.json"
hma_conf() { for _hd in /data/misc/hide_my_applist*; do [ -d "$_hd" ] && { echo "$_hd/config.json"; return; }; done; }
hma_take() {
  [ "$PKG" = "$HMA_PKG" ] && [ "$U" = 0 ] && echo " $ITEMS " | grep -q ' data ' || return 0
  _hc="$(hma_conf)"; [ -s "$_hc" ] && [ -d "${HMA_SIDE%/files/*}" ] || return 0
  _ho="$(stat -c %u:%g "${HMA_SIDE%/files/*}")"; [ -d "${HMA_SIDE%/*}" ] || { mkdir "${HMA_SIDE%/*}"; chown "$_ho" "${HMA_SIDE%/*}"; }
  ( umask 077; cat "$_hc" > "$HMA_SIDE" ) && chown "$_ho" "$HMA_SIDE" || { rm -f "$HMA_SIDE"; audit "HMA-OSS service settings not read"; }
}
hma_put() {
  [ "$PKG" = "$HMA_PKG" ] && [ "$U" = 0 ] && [ -s "$HMA_SIDE" ] || return 0
  _hc="$(hma_conf)"
  if [ -z "$_hc" ]; then warn_mark WARN_HMA_SERVICE; audit "HMA-OSS service not active, its settings were not restored"
  elif ! "$JQ" -e 'type=="object" and has("scope")' "$HMA_SIDE" >/dev/null 2>&1; then audit "HMA-OSS service settings damaged in the backup, live untouched"
  else
    mkdir -p "$STATE/hma_backups"; chmod 700 "$STATE/hma_backups"
    [ ! -s "$_hc" ] || cp "$_hc" "$STATE/hma_backups/config.$(date -u +%Y%m%dT%H%M%SZ).json"
    ls -1t "$STATE/hma_backups" | tail -n +4 | while IFS= read -r _ho; do rm -f "$STATE/hma_backups/${_ho:?}"; done
    [ -e "$_hc" ] || { : > "$_hc"; chown 1000:1000 "$_hc"; chmod 600 "$_hc"; restorecon "$_hc" 2>/dev/null; }
    if cat "$HMA_SIDE" > "$_hc"; then audit "HMA-OSS service settings restored"; else warn_mark WARN_HMA_SERVICE; audit "HMA-OSS service settings could not be written"; fi
  fi
  rm -f "$HMA_SIDE"
}
fwstate_apply() {   # <json-file>; uses $PKG $U
  hma_put
  _mf="$1"; [ -f "$_mf" ] || return 0
  "$JQ" -c '.permissions.runtime[]?' "$_mf" 2>/dev/null | while IFS= read -r row; do
    name="$(printf '%s' "$row" | "$JQ" -r '.name')"; g="$(printf '%s' "$row" | "$JQ" -r '.granted')"
    [ -n "$name" ] && [ "$name" != null ] || continue
    if [ "$g" = "true" ]; then fw pm grant  --user "$U" "$PKG" "$name" >/dev/null 2>&1
    else                        fw pm revoke --user "$U" "$PKG" "$name" >/dev/null 2>&1; fi
  done
  appops_reset "$_mf"
  "$JQ" -c '.permissions.appops[]?' "$_mf" 2>/dev/null | while IFS= read -r row; do
    op="$(printf '%s' "$row" | "$JQ" -r '.op')"; mode="$(printf '%s' "$row" | "$JQ" -r '.mode')"
    [ -n "$op" ] && [ "$op" != null ] && [ -n "$mode" ] || continue
    fw cmd appops set --user "$U" "$PKG" "$op" "$mode" >/dev/null 2>&1
  done
  # uid-mode AppOps restored at the freshly installed uid (differs per device/reinstall);
  # this is where LineageOS-style permission revocations live, so they survive.
  _nuid="$(stat -c %u "/data/user/$U/$PKG" 2>/dev/null)"
  case "$_nuid" in ''|*[!0-9]*) : ;; *)
    "$JQ" -c '.permissions.appops_uid[]?' "$_mf" 2>/dev/null | while IFS= read -r row; do
      op="$(printf '%s' "$row" | "$JQ" -r '.op')"; mode="$(printf '%s' "$row" | "$JQ" -r '.mode')"
      [ -n "$op" ] && [ "$op" != null ] && [ -n "$mode" ] || continue
      fw cmd appops set --uid "$_nuid" "$op" "$mode" >/dev/null 2>&1
    done ;;
  esac
  [ "$("$JQ" -r '.permissions.doze_whitelisted // false' "$_mf" 2>/dev/null)" = true ] && \
    fw dumpsys deviceidle whitelist "+$PKG" >/dev/null 2>&1
  # Notification and accessibility access. Each grant is read back: one that did not take is audited and
  # reported with the result, because the app would otherwise look restored and quietly not work.
  _fw_has() {   # <secure-key> <component>
    case ":$(fw /system/bin/settings --user "$U" get secure "$1" 2>/dev/null):" in *":$2:"*) return 0 ;; esac; return 1; }
  _fw_took() {   # same arguments: the system reflects a grant a moment later, so give it up to 5 s
    _ft=0; until _fw_has "$1" "$2"; do _ft=$((_ft + 1)); [ "$_ft" -ge 25 ] && return 1; sleep 0.2; done; return 0; }
  _fw_secure_append() {   # <secure-key> <component>
    _cur="$(fw /system/bin/settings --user "$U" get secure "$1" 2>/dev/null)"
    case "$_cur" in null|"") _cur="" ;; esac
    fw /system/bin/settings --user "$U" put secure "$1" "${_cur:+$_cur:}$2" >/dev/null 2>&1
  }
  _accf="$STATE/staging/accfail.$OPID"; rm -f "$_accf"
  "$JQ" -r '.permissions.notification_listeners[]?' "$_mf" 2>/dev/null | while IFS= read -r _c; do
    [ -n "$_c" ] || continue
    _fw_has enabled_notification_listeners "$_c" && continue
    # The notification service owns this list. On current Android the setting is only its mirror: writing it
    # looks granted and grants nothing, so ask the service and keep the write for the releases without it.
    if [ "$(getprop ro.build.version.sdk)" -ge 27 ] 2>/dev/null; then fw cmd notification allow_listener "$_c" "$U" >/dev/null 2>&1
    else _fw_secure_append enabled_notification_listeners "$_c"; fi
    _fw_took enabled_notification_listeners "$_c" || { audit "notification access not restored: $_c"; : > "$_accf"; }
  done
  "$JQ" -r '.permissions.accessibility_services[]?' "$_mf" 2>/dev/null | while IFS= read -r _c; do
    [ -n "$_c" ] || continue
    _fw_has enabled_accessibility_services "$_c" || _fw_secure_append enabled_accessibility_services "$_c"
    fw /system/bin/settings --user "$U" put secure accessibility_enabled 1 >/dev/null 2>&1
    _fw_took enabled_accessibility_services "$_c" || { audit "accessibility access not restored: $_c"; : > "$_accf"; }
  done
  [ -f "$_accf" ] && { rm -f "$_accf"; ACCESS_WARN=1; }
  _fren="$("$JQ" -r '.package.enabled // 0' "$_mf" 2>/dev/null)"
  case "$_fren" in 2|3) fw pm disable-user --user "$U" "$PKG" >/dev/null 2>&1 ;; esac
}

# Encryption: age with a scrypt passphrase ($PW), so a backup decrypts on any PC
# with just the passphrase (`age -d`), no device keyfile needed. age reads the
# passphrase from a controlling terminal, which a detached root process lacks, so it
# runs under a pty (util-linux `script`). The data goes via a staged file, never
# through the pty (a pty would corrupt binary). Produces standard scrypt-stanza files.
SCRIPT="$(bin_or script)"
# script(1) runs its command through $SHELL and otherwise falls back to a path compiled in for another
# environment, absent on most devices. Root shells started by a manager or a boot script often have no
# SHELL, so pin the system one: without it every passphrase encrypt/decrypt fails.
export SHELL=/system/bin/sh
# A pipe only reports its last command, so a compressor that dies would leave a short stream that still
# encrypts cleanly and passes for a good backup. It leaves this mark before its end of the pipe closes, and
# enc_age, which always reads to the end first, refuses the stream.
PIPE_FAIL="$STATE/staging/pipefail.$OPID"
pipe_failed() { : > "$PIPE_FAIL"; }
enc_age() { # <outfile> ; reads plaintext on stdin, writes an age scrypt file
  # transient plaintext buffer (age -p reads a file, not a pipe): root-only under /data/adb, rm'd below, boot-swept
  _ep="$STATE/staging/enc.$OPID.$$"; cat > "$_ep" || { rm -f "$_ep"; return 1; }
  [ -f "$PIPE_FAIL" ] && { rm -f "$_ep" "$PIPE_FAIL"; return 1; }
  # paths go through the environment, never spliced into the -c string: a path with a
  # double-quote would otherwise break out and run as root inside `script`.
  printf '%s\n%s\n' "$PW" "$PW" | AGE_BIN="$AGE" AGE_IN="$_ep" AGE_OUT="$1" "$SCRIPT" -qec 'exec "$AGE_BIN" -p -o "$AGE_OUT" "$AGE_IN"' /dev/null >/dev/null 2>&1
  _er=$?; rm -f "$_ep"; return $_er
}
dec_age() { # <infile> ; writes the decrypted plaintext of an age scrypt file to stdout
  _dp="$STATE/staging/dec.$OPID.$$"
  printf '%s\n' "$PW" | AGE_BIN="$AGE" AGE_IN="$1" AGE_OUT="$_dp" "$SCRIPT" -qec 'exec "$AGE_BIN" -d -o "$AGE_OUT" "$AGE_IN"' /dev/null >/dev/null 2>&1
  _dr=$?; cat "$_dp" 2>/dev/null; rm -f "$_dp"; return $_dr
}
# Passphrase encryption needs the bundled `age` AND a pty provider (`script`): age reads
# the passphrase from a controlling terminal, so enc_age/dec_age run it under `script`. An
# install whose bundled binaries are incomplete (e.g. a stale/partial module missing
# `script`) would otherwise fail every encrypt/decrypt with a generic ERR_TRANSFER; this
# smoke-tests both so callers report ERR_CRYPTO_UNAVAIL up front, with an actionable message.
crypto_available() {
  # record WHICH half failed: the user-facing message covers both
  { [ -x "$AGE" ] || command -v age >/dev/null 2>&1; } || { audit "crypto unavailable: age binary not found or not executable"; return 1; }
  timeout 20 "$SCRIPT" -qec true /dev/null </dev/null >/dev/null 2>&1; _cr=$?
  [ "$_cr" -eq 0 ] || { audit "crypto unavailable: script could not run a command on a pty (rc $_cr)"; return 1; }
}
# stored default passphrase for a backup, the app's own if set, else the global one; empty if
# neither. Root-only under SECRETS/creds (0600, CE), set write-only from the UI and never read back.
default_pass() {
  [ -f "$SECRETS/creds/pass.app.$1" ] && { cat "$SECRETS/creds/pass.app.$1"; return; }
  [ -f "$SECRETS/creds/pass.global" ] && cat "$SECRETS/creds/pass.global"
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
  mkdir -p "$SECRETS/keys" 2>/dev/null; chmod 700 "$SECRETS/keys" 2>/dev/null
  if [ ! -f "$SECRETS/keys/age.pub" ] || [ ! -f "$SECRETS/keys/age.key" ]; then
    "$AGEKEYGEN" -o "$SECRETS/keys/age.key" 2>/dev/null \
      && sed -n 's/^# public key: //p' "$SECRETS/keys/age.key" | head -1 > "$SECRETS/keys/age.pub" || return 1
  fi
  chmod 600 "$SECRETS/keys/age.key" "$SECRETS/keys/age.pub" 2>/dev/null
  [ -s "$SECRETS/keys/age.pub" ]
}
enc_stub_dev() {   # <outfile> ; reads stub JSON on stdin, encrypts to the device PUBLIC key (X25519, fast)
  _sp="$STATE/staging/stub.$OPID.$$"; cat > "$_sp"
  AGE_BIN="$AGE" AGE_PUB="$SECRETS/keys/age.pub" AGE_IN="$_sp" AGE_OUT="$1" sh -c 'exec "$AGE_BIN" -R "$AGE_PUB" -o "$AGE_OUT" "$AGE_IN"' >/dev/null 2>&1
  _sr=$?; rm -f "$_sp"; return $_sr
}
dec_stub_dev() {   # <infile> ; decrypts a device-key stub with the local PRIVATE key to stdout (no passphrase)
  AGE_BIN="$AGE" AGE_KEY="$SECRETS/keys/age.key" AGE_IN="$1" sh -c 'exec "$AGE_BIN" -d -i "$AGE_KEY" "$AGE_IN"' 2>/dev/null
}
# the same metadata-privacy treatment for the Full app backup AND the special / path / adb backups.
# seal_meta turns a plaintext manifest.json into manifest.full.age (passphrase) + a thin non-sensitive
# marker + a dual listing stub (device-key for fast local listing, passphrase for a portable one).
# The marker is kind-aware, so the app marker (which has `mode`, no `kind`) stays byte-identical while
# a special/path/adb marker carries `kind`. The caller passes the jq filter for ITS listing stub and
# gates on its own use_*_age. seal_index encrypts a generated plaintext file index (the biggest leak
# for path/adb). All reuse the app's enc_age/enc_stub_dev/device_keys.
seal_meta() {   # <dest> <jq-stub-filter> ; 0 on success, 1 on failure (caller does finish false ERR_META_ENC)
  _sm="$1"; _smm="$_sm/manifest.json"
  "$JQ" -c "$2" "$_smm" > "$_sm/.stub.$OPID" 2>/dev/null
  [ -s "$_sm/.stub.$OPID" ] || { rm -f "$_sm/.stub.$OPID"; return 1; }
  enc_age "$_sm/stub.pass.age" < "$_sm/.stub.$OPID" || { rm -f "$_sm/.stub.$OPID"; return 1; }
  device_keys && enc_stub_dev "$_sm/stub.dev.age" < "$_sm/.stub.$OPID"
  rm -f "$_sm/.stub.$OPID"
  enc_age "$_sm/manifest.full.age" < "$_smm" || return 1
  sha256sum "$_smm" | cut -d' ' -f1 > "$_sm/manifest.full.age.sha256"
  "$JQ" -c '{format_version, created_at, created_epoch, mode, encrypted:true} + (if .user_id != null then {user_id} else {} end) + (if .kind then {kind:.kind} else {} end)' "$_smm" > "$_sm/.m.$OPID" \
    && [ -s "$_sm/.m.$OPID" ] && mv -f "$_sm/.m.$OPID" "$_smm" \
    || { rm -f "$_sm/.m.$OPID"; return 1; }   # the full manifest must never stay in the clear beside its sealed copy
  sha256sum "$_smm" | cut -d' ' -f1 > "$_smm.sha256"
  return 0
}
seal_index() {   # <dest> <index-filename> ; encrypt a generated file index in place (<f> -> <f>.age), 0/1
  [ -f "$1/$2" ] || return 0
  enc_age "$1/$2.age" < "$1/$2" && rm -f "$1/$2" || { rm -f "$1/$2.age"; return 1; }
}
reveal_mani() {   # <ref> <out> ; decrypt manifest.full.age with $PW to <out> + verify sha. 0=ok 1=wrong-pass 2=sha
  dec_age "$1/manifest.full.age" > "$2" 2>/dev/null
  [ -s "$2" ] || { rm -f "$2"; return 1; }
  if [ -f "$1/manifest.full.age.sha256" ] && [ "$(sha256sum "$2" | cut -d' ' -f1)" != "$(cat "$1/manifest.full.age.sha256")" ]; then rm -f "$2"; return 2; fi
  return 0
}

# compression (write): none | zstd[:N] | gzip | lz4. gzip is the universal
# "compatibility mode"; lz4 is the fastest. reads stdin, writes stdout.
comp() { case "$1" in
  none) cat ;; gzip) "$GZIP" -c ;; lz4) "$LZ4" -q -T0 -c ;;
  zstd:*) "$ZSTD" -q -T0 "-${1#zstd:}" ;; *) "$ZSTD" -q -T0 -10 ;; esac || { pipe_failed; return 1; }; }   # -T0: compress the big data dirs on all cores
comp_ext() { case "$1" in none) echo tar ;; gzip) echo tar.gz ;; lz4) echo tar.lz4 ;; *) echo tar.zst ;; esac; }
# decompress by filename (lz4 also serves DataBackup imports).
# package names are [A-Za-z0-9._] and never start with a dot, so "." / ".." or a
# slash can't turn "/data/user/$U/$PKG" or "$BACKUPS/$PKG" into a parent path.
# valid_pkg comes from common.sh (shared backend SSOT)
decomp() { case "$1" in
  *.tar.gz*) "$GZIP" -dc "$1" ;; *.tar.lz4*) "$LZ4" -dqc "$1" ;;
  *.tar.zst*) "$ZSTD" -dqc "$1" ;; *.tar*) cat "$1" ;; *) "$ZSTD" -dqc "$1" ;; esac; }

# Anti-path-traversal guard. Restore extracts tar archives AS ROOT, so a tampered
# backup/import/special archive must never escape its target dir. scan_members reads
# a tar listing on stdin and returns non-zero if any member is an absolute path or
# holds a ".." component; archive_safe lists an archive (decrypting/decompressing by
# encryption flag + filename) and returns 0 only when every member is contained.
# Callers run this BEFORE the destructive wipe + extraction and abort on failure.
# With names given, every member must also sit under one of them: a restore writes into a folder shared by every app, so
# an archive may only touch the one it is for.
scan_members() {   # [top folder...]
  # an EMPTY listing is NOT safe: a wrong age passphrase (or a corrupt/truncated archive)
  # decrypts to nothing and tar -t lists nothing; returning 0 here would let the caller wipe
  # the live target before an extract that restores nothing (data loss). Require >=1 member.
  _seen=0
  while IFS= read -r _m; do
    case "$_m" in /*|..|../*|*/../*|*/..) _seen=2; break ;; esac
    [ $# -gt 0 ] || { _seen=1; continue; }
    _m="${_m#./}"; [ -n "$_m" ] || continue
    for _t in "$@"; do case "$_m" in "$_t"|"$_t"/*) _seen=1; continue 2 ;; esac; done
    _seen=2; break
  done
  cat >/dev/null   # read to the end: a listing cut here would look like a broken archive
  [ "$_seen" = 1 ]
}
# A listing that stops early (truncated download, bad sector) is not safe either: the members read so far look fine,
# and the extraction would fail only after the wipe. ARC_ERR holds the code to report.
# ARC_BYTES holds the unpacked size (0 = this tar cannot tell).
ARC_ERR=ERR_UNSAFE_ARCHIVE; ARC_BYTES=0
archive_safe() {   # <archive> <enc:none|age|age-scrypt> [top folder...]; 0 = whole and contained, 1 = refuse with $ARC_ERR
  _asf="$STATE/staging/arcbad.$OPID"; mkdir -p "$STATE/staging"; rm -f "$_asf" "$_asf.n"; ARC_BYTES=0
  _asa="$1"; _ase="$2"; shift 2
  { { case "$_ase" in
        age|age-scrypt) { dec_age "$_asa" || : > "$_asf"; } | case "$_asa" in
            *.tar.gz*) "$GZIP" -dc ;; *.tar.lz4*) "$LZ4" -dqc ;;
            *.tar.zst*) "$ZSTD" -dqc ;; *) cat ;; esac ;;
        *) decomp "$_asa" ;;
      esac || : > "$_asf"; } 2>/dev/null \
    | { exec_ns "$TAR" -t $TARTOT 2>"$_asf.n" || : > "$_asf"; cat >/dev/null; }; } | scan_members "$@"
  _asr=$?
  ARC_BYTES="$(sed -n 's/^[^:]*: \([0-9][0-9]*\) (.*/\1/p' "$_asf.n" 2>/dev/null | tail -1)"; ARC_BYTES="${ARC_BYTES:-0}"; rm -f "$_asf.n"
  if [ -f "$_asf" ]; then rm -f "$_asf"; ARC_ERR=ERR_VERIFY; return 1; fi
  ARC_ERR=ERR_UNSAFE_ARCHIVE; return $_asr
}

# How tar lists a top folder with this name: it escapes accents and blanks, so the name is run through tar itself.
tar_name() {   # <folder name>
  case "$1" in *[!A-Za-z0-9._-]*) : ;; *) printf '%s' "$1"; return ;; esac
  _tn="$STATE/staging/tarname.$OPID"; rm -rf "$_tn"; mkdir -p "$_tn/$1"
  "$TAR" -C "$_tn" -c -- "$1" 2>/dev/null | "$TAR" -t 2>/dev/null | head -1 | sed 's#/$##'; rm -rf "$_tn"; }

# Room for a restore, checked BEFORE anything is removed: what the archives unpack to must fit in the free space plus
# what the folders being replaced give back. An unknown size or free space never blocks.
ROOM_NEED=0; ROOM_BACK=0
room_reset() { ROOM_NEED=0; ROOM_BACK=0; }
room_add() {   # <bytes> [folder it replaces]
  ROOM_NEED="$(nsum "$ROOM_NEED" "${1:-0}")"
  [ -n "${2:-}" ] && [ -e "$2" ] && ROOM_BACK="$(nsum "$ROOM_BACK" "$(du_bytes "$2")")"; return 0; }
room_ok() {   # <folder on the target storage>
  _rof="$(fs_free "$1")"; ngt "$_rof" 0 && ngt "$ROOM_NEED" 0 || return 0
  ngt "$ROOM_NEED" "$(nsum "$_rof" "$ROOM_BACK")" || return 0
  audit "restore: no room for ${PKG:-$1}: needs $ROOM_NEED, free $_rof, gives back $ROOM_BACK"; finish false ERR_RESTORE_SPACE; return 1; }

# Empty a folder about to be restored. A 32-bit app's `lib` link is made by the installer and is never in a backup, so
# where it points is kept for remap_restored to put back.
LIB_LINK=""
wipe_target() {   # <folder>
  LIB_LINK="$(exec_ns readlink "$1/lib" 2>/dev/null)"
  exec_ns rm -rf "$1" 2>/dev/null; }

# media_own [-R] <path>: create <path> and give it the ownership + SELinux context
# of /sdcard content, so backups written as root are visible to the user and the
# file managers under /storage/emulated/0/VDBackup.
media_own() {
  _r=""; [ "$1" = "-R" ] && { _r="-R"; shift; }
  _mo="$(exec_ns stat -c '%u:%g' "/data/media/${U:-0}" 2>/dev/null)"
  exec_ns mkdir -p "$1" 2>/dev/null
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
  companion_installed || rm -f "$STATE/companion.sum"
  companion_sync fw pm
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
  _i=0; while ! ns_test -f "$_res.done" && [ "$_i" -lt "${DRIVE_WAIT:-600}" ]; do
    sleep 1; _i=$((_i+1))
    # a download that keeps growing is not stuck, however long it takes
    [ -z "${DRIVE_GROW:-}" ] || { _dgn="$(exec_ns stat -c %s "$DRIVE_GROW" 2>/dev/null)"; [ "$_dgn" = "${_dgo:-}" ] || { _dgo="$_dgn"; _i=0; }; }
  done
  if ns_test -f "$_res.done"; then exec_ns cat "$_res"; exec_ns rm -f "$_res" "$_res.done" 2>/dev/null
  else exec_ns rm -f "$_res" "$_res.done" 2>/dev/null; printf '{"ok":false,"code":"ERR_DRIVE_TIMEOUT"}\n'; fi
}
drive_wait() { DRIVE_WAIT=$(( 600 + ${1:-0} / 100000 )); }   # <bytes>; a big file on a slow link takes more than the 10 minutes of a short command
# An upload that was cut leaves a folder with no manifest, which would be listed as a backup. 0 = nothing left to do there.
drive_left_drop() {   # <vdbackup folder>/<package>/<version>
  _ddl="$(drive_cmd backups -e name "${1%/*/*}")"; drive_ok "$_ddl" || return 1
  _ddi="$(printf '%s' "$_ddl" | "$JQ" -r --arg r "${1#"${1%/*/*}"/}" '.data.backups[]? | select(.package + "/" + .tsvc == $r) | .folder' 2>/dev/null | head -1)"
  case "$_ddi" in ''|*[!A-Za-z0-9_-]*) return 0 ;; esac
  _ddl="$(drive_cmd list-folder -e id "$_ddi")"; drive_ok "$_ddl" || return 1
  printf '%s' "$_ddl" | "$JQ" -e '[.data.files[]?.name] | index("manifest.json") != null' >/dev/null 2>&1 && return 0   # whole: it is a backup
  drive_ok "$(drive_cmd delete -e id "$_ddi")" || return 1
  audit "removed an unfinished cloud upload: $1"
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

# resolve the destination (from dests/<id>.json) into DTYPE/DREMOTE/DPATH/DREPO
resolve_dest() {
  DESTID="$(jget "$ARGS" '.dest')"; { [ -z "$DESTID" ] || [ "$DESTID" = null ]; } && DESTID=local
  DJSON="$STATE/dests/$DESTID.json"
  DTYPE=local; DREMOTE=""; DPATH=""; DREPO=""
  if [ -f "$DJSON" ]; then
    DTYPE="$("$JQ" -r '.type // "local"' "$DJSON")"
    DREMOTE="$("$JQ" -r '.remote // empty' "$DJSON")"
    DPATH="$("$JQ" -r '.path // empty'   "$DJSON")"
    DREPO="$("$JQ" -r '.repo // empty'   "$DJSON")"
  fi
  if [ -n "$DREPO" ]; then restic_repo "$DREPO"; DREPO="$RREPO"; fi
}

# A local backup destination MUST live in user storage. Backups must never be written to
# /data/adb, /data/system and the like: those are device-encrypted / system paths, readable
# before first unlock (BFU), so a backup there leaks app data at rest. Allow only internal
# (/data/media = /sdcard) and external removable storage (/storage, /mnt/media_rw).
# A backup must land where it stays encrypted at rest before first unlock (BFU). Android FBE
# keeps credential-encrypted (CE) user storage locked until the user unlocks once; everything
# else, the device-encrypted (DE) and system trees (/data/adb, /data/system, /data/misc,
# /data/user_de, /data/local, /metadata, /cache, /persist, ...), is readable in the BFU state
# and would leak app data at rest. So this is an allowlist (deny by default): only CE internal
# storage (/sdcard, /data/media) and removable media (/storage, /mnt/media_rw) are permitted;
# every other path is refused, no blocklist to keep in sync. `..` is rejected first so a
# traversal like /data/media/../adb can never escape the allowlist into a pre-BFU tree.
safe_local_dest() {  # <path>; 0 = allowed, 1 = refuse
  case "$1" in *..*) return 1 ;; esac
  case "$1" in
    /data/media/*|/storage/*|/mnt/media_rw/*|/sdcard/*|/sdcard) return 0 ;;
    *) return 1 ;;
  esac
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
    snapshot) need_cloud_bin restic || return 1 ;;
    mirror)   case "$DTYPE" in rclone) need_cloud_bin rclone || return 1 ;; local) need_cloud_bin rsync || return 1 ;; esac ;;
    *)        case "$DTYPE" in rclone) need_cloud_bin rclone || return 1 ;; esac ;;
  esac
  return 0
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
remote_pfx() { printf '%s' "${DPATH:+$DPATH/}vdbackup"; }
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
keep_wanted() {   # a schedule brings its own number, by hand it is the one in the settings, when it applies to those too
  _kwn="$(jget "$ARGS" '.keep // empty')"; [ -n "$_kwn" ] || [ "$(cfg .manual_keep)" != true ] || { _kwn="$(cfg .auto_backup_keep)"; case "$_kwn" in ''|*[!0-9]*) _kwn=5 ;; esac; }
  printf '%s' "$_kwn"; }
# Retention in a cloud (off unless asked for). Only what this device sent and noted here is ever counted or deleted: a
# destination may be shared with another device, or hold what the user put there. One line: destination, user, what, when, id.
CLOUDLOG="$STATE/cloudlog"
cloud_log() {   # <id in the destination>
  [ -n "$1" ] || return 0; case "$PKG" in .adb/*) _clg=.adb ;; *) _clg="$PKG" ;; esac
  printf '%s\t%s\t%s\t%s\t%s\n' "$DESTID" "${U:-0}" "$_clg" "${TS:-}" "$1" >> "$CLOUDLOG"; chmod 600 "$CLOUDLOG"
  printf '%s\t%s\n' "${U:-0}" "$_clg" >> "$STATE/staging/sent.$OPID"; }
cloud_keep() {   # <keep>; after everything was sent, once per operation
  [ -s "$STATE/staging/sent.$OPID" ] && [ "$(cfg .cloud_keep)" = true ] || return 0
  case "$1" in ''|0|*[!0-9]*) return 0 ;; esac
  _ckv="$DTYPE"; [ "$DTYPE" != restic ] || _ckv=snapshot; case "$_ckv" in rclone|gdrive|telegram|snapshot) : ;; *) return 0 ;; esac
  prog 98 finalizing "$DESTID"; _ckh() { sh "$MODDIR/scripts/helper.sh" "$1" "$(printf '%s' "$2" | base64 | tr -d '\n')" </dev/null 2>/dev/null; }
  _ckj="$STATE/staging/cloud.$OPID"; _ckh "$_ckv-list" "$("$JQ" -nc --arg d "$DESTID" '{dest:$d,timeout:60}')" > "$_ckj"
  "$JQ" -e '.ok != false and (.backups | type == "array")' "$_ckj" >/dev/null 2>&1 || { warn_mark WARN_CLOUD_KEEP; audit "retention: could not list $DESTID"; return 0; }
  # what is no longer there is forgotten, and the newest <keep> of each stay
  _ckx="$("$JQ" -Rrn --arg d "$DESTID" --argjson k "$1" --slurpfile l "$_ckj" --rawfile s "$STATE/staging/sent.$OPID" '
    ($l[0].backups | map({key:((.sid // .message_id // .rref)|tostring), value:(.folder // "")}) | from_entries) as $have
    | ($s | split("\n") | map(select(length>0))) as $now
    | [inputs | split("\t") | select(length==5 and .[0]==$d)] | unique_by(.[4])
    | (map(select($have[.[4]] == null) | ["gone", .[4], ""])) +
      (map(select($have[.[4]] != null)) | group_by([.[1],.[2]]) | map(select((.[0][1]+"\t"+.[0][2]) as $g | $now | index($g)) | sort_by(.[3]) | reverse | .[$k:][] | ["old", .[4], $have[.[4]]]))
    | .[] | join("\t")' "$CLOUDLOG" 2>/dev/null)"
  _ckf=0; _cks=""; _ckg="$STATE/staging/cloudgone.$OPID"; : > "$_ckg"
  while IFS="$(printf '\t')" read -r _ckw _cki _ckd; do
    [ -n "$_cki" ] || continue
    if [ "$_ckw" = gone ]; then printf '%s\n' "$_cki" >> "$_ckg"; continue; fi
    case "$_cki" in .paths/*) _ckp="$(backups_dir 0)/.paths/$(basename "${_cki%/*}")_${_cki##*_}" ;; *) _ckp="$(backups_dir "${U:-0}")/$_cki" ;; esac
    [ ! -f "$_ckp/.pinned" ] || continue
    case "$DTYPE" in
      restic) _cks="$_cks $_cki"; continue ;;
      rclone) _cka="$("$JQ" -nc --arg d "$DESTID" --arg r "$_cki" '{dest:$d,rref:$r}')" ;;
      gdrive) _cka="$("$JQ" -nc --arg d "$DESTID" --arg f "$_ckd" '{dest:$d,folder:$f}')" ;;
      telegram) _cka="$("$JQ" -nc --arg m "$_cki" '{message_id:$m}')" ;; esac
    if _ckh "$_ckv-delete" "$_cka" | grep -q '"ok": *true'; then printf '%s\n' "$_cki" >> "$_ckg"; audit "retention: deleted $_cki in $DESTID"; else _ckf=1; fi
  done <<EOF
$_ckx
EOF
  if [ -n "$_cks" ]; then
    exec_ns "$RESTIC" -r "$DREPO" unlock >/dev/null 2>&1
    # shellcheck disable=SC2086
    if restic_run forget $_cks; then printf '%s\n' $_cks >> "$_ckg"; audit "retention: forgot$_cks in $DESTID"; restic_run prune || _ckf=1; else _ckf=1; fi
  fi
  if [ -s "$_ckg" ]; then
    "$JQ" -Rrn --arg d "$DESTID" --rawfile g "$_ckg" '($g|split("\n")) as $x | inputs | select(split("\t") | (.[0]==$d and (.[4] as $i | $x | index($i))) | not)' "$CLOUDLOG" > "$CLOUDLOG.new" \
      && chmod 600 "$CLOUDLOG.new" && mv -f "$CLOUDLOG.new" "$CLOUDLOG"; fi
  [ "$_ckf" = 0 ] || { warn_mark WARN_CLOUD_KEEP; audit "retention: something in $DESTID was not deleted"; }
  return 0; }
transfer_full() {
  case "$DTYPE" in rclone|gdrive|telegram) net_guard || return 1 ;; esac
  case "$DTYPE" in
    rclone) [ -n "$DREMOTE" ] || { audit "rclone dest without remote $PKG"; finish false ERR_NO_DEST; return 1; }
            _tneed="$(du_bytes "$DEST")"
            rclone_quota_guard "$DREMOTE:" "$_tneed" || return 1
            _tdst="$DREMOTE:$(remote_pfx)/$PKG/${TS}_${VC}"
            rclone_left_add "$_tdst"
            # the manifest goes last: it is what makes a backup exist, so a transfer cut short is never listed
            { rclone_live transfer 95 copy --exclude /manifest.json "$DEST" "$_tdst" \
              && exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" copyto "$DEST/manifest.json" "$_tdst/manifest.json" >/dev/null 2>&1; } \
              || { rclone_drop "$_tdst"; audit "rclone transfer failed $PKG"; finish false ERR_TRANSFER; return 1; }
            if [ "$VERIFY" != false ]; then
              progx 99 verified "$PKG" "" "" 0 0 ""
              rclone_check_seal "$DEST" "$_tdst" \
                || { rclone_drop "$_tdst"; audit "rclone checksum seal failed $PKG"; finish false ERR_VERIFY; return 1; }
            fi
            rclone_left_done; cloud_log "$PKG/${TS}_${VC}" ;;
    gdrive) companion_ensure || { audit "gdrive companion missing $PKG"; finish false ERR_COMPANION; return 1; }
            drive_ok "$(drive_cmd check)" || { audit "gdrive no consent $PKG"; finish false ERR_DRIVE_CONSENT; return 1; }
            _pfx="$(remote_pfx)/$PKG/${TS}_${VC}"; rclone_left_add "gdrive!$_pfx"
            # the companion runs as its own app uid and cannot read /data/adb; stage
            # each archive into its sandbox (app-readable), upload, then remove it.
            _stg="$(companion_resdir)/up.$OPID"; exec_ns mkdir -p "$_stg"; companion_own "$_stg" 0700
            for _f in $(ls "$DEST" | grep -vx manifest.json) manifest.json; do _f="$DEST/$_f"; [ -f "$_f" ] || continue   # manifest last, as above
              _b="$(basename "$_f")"; _sf="$_stg/$_b"
              exec_ns cp "$_f" "$_sf" || { exec_ns rm -rf "$_stg"; audit "gdrive stage failed $_b"; finish false ERR_DRIVE_UPLOAD; return 1; }
              companion_own "$_sf" 0644
              drive_wait "$(stat -c %s "$_f" 2>/dev/null)"
              _dr="$(drive_cmd upload -e src "$_sf" -e name "$_pfx/$_b")"
              DRIVE_WAIT=""; drive_ok "$_dr" \
                || { exec_ns rm -rf "$_stg"; audit "gdrive upload failed $_b: $(drive_err "$_dr")"; finish false ERR_DRIVE_UPLOAD; return 1; }
              exec_ns rm -f "$_sf"
            done
            exec_ns rm -rf "$_stg"; rclone_left_done; cloud_log "$PKG/${TS}_${VC}" ;;
    telegram) [ -x "$TGBIN" ] || { audit "telegram binary missing $PKG"; finish false ERR_TG_BIN; return 1; }
            tg_authed || { audit "telegram not authenticated $PKG"; finish false ERR_TG_AUTH; return 1; }
            # optional channel config (dest .path): a numeric value pins a specific channel by id
            # (--channel-id), text names the channel on first creation (--title). Empty = auto.
            if [ -z "$DPATH" ]; then _tgi="$(tg_cmd init-storage)"
            else case "$DPATH" in *[!0-9-]*) _tgi="$(tg_cmd init-storage --title "$DPATH")" ;;
                                   *) _tgi="$(tg_cmd init-storage --channel-id "$DPATH")" ;; esac; fi
            # without its channel the upload would land in whichever one was used before
            tg_ok "$_tgi" || { audit "telegram: channel not available ${DPATH:-(default)} $PKG"; finish false ERR_DEST_UNREACH; return 1; }
            # Telegram stores by message-id, not path: stream the whole backup dir as ONE self-describing
            # archive (name encodes pkg/timestamp/versioncode) so list-remote alone identifies it. The tar
            # is piped straight into the uploader (which chunks it), so no full second copy is staged on
            # /data; the uploader buffers only one chunk at a time in its own state dir.
            TG_LABEL=""; [ -n "${LABEL:-}" ] && [ "$LABEL" != "$PKG" ] && TG_LABEL="$LABEL"
            case "$PKG" in
              .paths/*) _tgname="$(printf '%s' "${PKG#.paths/}" | tail -c 100)__$TS.vdbf.tar"; TG_LABEL="${SRCP:-}" ;;
              .adb/*) _tgname="adb__$TS.vdba.tar" ;;
              *) _tgname="${PKG}__${TS}_${VC}.vdb.tar" ;; esac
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
            rm -f "$_tgsent"; cloud_log "$(printf '%s' "$_tgout" | "$JQ" -r '.message_id // empty' 2>/dev/null)" ;;
    local)  if [ -n "$DPATH" ] && [ "$DPATH" != "$BACKUPS" ]; then
              safe_local_dest "$DPATH" || { audit "refused unsafe local dest $DPATH $PKG"; finish false ERR_DEST_UNSAFE; return 1; }
              _lsz="$(du_bytes "$DEST")"; _lfree="$(fs_free "$DPATH")"
              ngt "$_lfree" 0 && ngt "${_lsz:-0}" 0 && ngt "$(nsum "${_lsz:-0}" 10485760)" "$_lfree" \
                && { audit "no space at dest $DPATH $PKG"; finish false ERR_NO_SPACE; return 1; }
              dest_ready "$DPATH" || { audit "destination not available $DPATH $PKG"; finish false ERR_DEST_AUTH; return 1; }
              # Copied under a hidden name and renamed when whole, so a copy cut short is never listed as a backup
              # nor counted by retention. BK_PART is dropped by the exit traps, leftovers of a killed op here.
              _ldir="$(remote_pfx)/$PKG"; mkdir -p "$_ldir"
              for _op in "$_ldir"/.part.*; do
                [ -d "$_op" ] && ! op_alive "${_op##*/.part.}" && rm -rf "$_op"; done
              BK_PART="$_ldir/.part.$OPID"
              { cp -a "$DEST" "$BK_PART" && mv "$BK_PART" "$_ldir/$(basename "$DEST")"; } \
                || { rm -rf "$BK_PART"; BK_PART=""; audit "local transfer failed $PKG"; finish false ERR_TRANSFER; return 1; }
              BK_PART=""
              # in shared storage the user must be able to open and delete it from a file manager
              media_own "$(remote_pfx)"; media_own "$_ldir"; media_own -R "$_ldir/$(basename "$DEST")"; fi ;;
    *)      audit "destination type '$DTYPE' is not valid for a full backup $PKG (needs snapshot mode)"; finish false ERR_DEST_INCOMPAT; return 1 ;;
  esac
}

# One call to restic. A repository busy with another client is waited for. What restic said is kept in the log, one line
# and without any login, instead of being thrown away.
restic_run() {   # <args...>
  _rre="$STATE/staging/restic.$OPID"; mkdir -p "$STATE/staging"
  exec_ns "$RESTIC" -r "$DREPO" --retry-lock 5m "$@" >"${restic_out:-/dev/null}" 2>"$_rre"; _rrc=$?
  [ "$_rrc" = 0 ] || audit "restic $1: exit $_rrc: $(grep . "$_rre" 2>/dev/null | tail -3 | tr '\n' ' ' | sed -E 's#//[^/@ ]*@#//#g' | cut -c1-300)"
  rm -f "$_rre"; return "$_rrc"
}
# integrity check of the repository: its structure and a sample of the data
restic_check() { restic_run check --read-data-subset=5%; }
# Snapshot mode: restic repo (incremental + dedup + encrypted; restore via restic)
do_snapshot() {
  [ -n "$DREPO" ] || { finish false ERR_NO_REPO; return; }
  case "$DREPO" in /*) : ;; *) net_guard || return ;; esac   # remote restic repo
  prog 5 freezing "$PKG"; notify backup_start "$PKG"
  freeze "$PKG"; hma_take
  PATHS="$(item_paths)"
  for a in $(fw pm path --user "$U" "$PKG" 2>/dev/null | sed 's/^package://'); do PATHS="$PATHS $a"; done
  # framework state (perms/appops/grants/enabled) so Snapshot restore matches Full's
  # permission fidelity. Stable path, backed up with the data; restore reads
  # it back from the restored tree.
  SNAPMETA="$STATE/snapmeta/$PKG.json"; mkdir -p "$STATE/snapmeta"; fwstate_capture > "$SNAPMETA" 2>/dev/null
  PATHS="$PATHS $SNAPMETA"
  # the repository is always encrypted, so the keys and accounts of the app can go too
  SNAPLOGIN="$STATE/snapmeta/$PKG.login"; rm -rf "$SNAPLOGIN"
  if echo " $ITEMS " | grep -q ' data '; then login_take "$PKG" "$U" "$SNAPLOGIN" && PATHS="$PATHS $SNAPLOGIN"; fi
  # restic exits 3 ("incomplete snapshot") when a listed source path does not exist, even though the
  # snapshot is still saved. Apps without an Android/data, obb or media dir hit this on every run and
  # were wrongly reported as ERR_RESTIC. Back up only the paths that actually exist (SNAPMETA and the
  # apk paths always exist, so PATHS is never emptied).
  _EP=""; for _p in $PATHS; do ns_test -e "$_p" && _EP="$_EP $_p"; done; PATHS="$_EP"
  prog 20 snapshot-init "$PKG"
  export RESTIC_PASSWORD_FILE="$SECRETS/creds/$DESTID.pass"
  mkdir -p "$STATE/cache"; export XDG_CACHE_HOME="$STATE/cache"   # restic cache: / is read-only
  # initialize the repo on first use
  exec_ns "$RESTIC" -r "$DREPO" snapshots --no-lock >/dev/null 2>&1 || restic_run init
  # A run killed half way leaves its lock behind, and with it every later check fails. This removes only the locks whose
  # process is gone, never one in use.
  exec_ns "$RESTIC" -r "$DREPO" unlock >/dev/null 2>&1
  prog 45 snapshot "$PKG"
  # the same folders a Full leaves out
  _SX=""; for _sxd in "/data/user/$U/$PKG" "/data/user_de/$U/$PKG"; do _SX="$_SX --exclude=$_sxd/lib --exclude=$_sxd/no_backup"
    [ "$(cfg .include_cache)" = true ] || _SX="$_SX --exclude=$_sxd/cache --exclude=$_sxd/code_cache"; done
  _sjs="$STATE/staging/snapid.$OPID"; restic_out="$_sjs"; restic_run backup --json --tag "vdbackup,$PKG" $_SX $PATHS
  rc=$?; restic_out=""; rm -rf "$SNAPLOGIN"
  prog 98 verify "$PKG"
  # integrity check of the repo (structure + a sample of the data), unless turned off
  VERIFY="$(jget "$ARGS" '.verify')"; { [ -z "$VERIFY" ] || [ "$VERIFY" = null ]; } && VERIFY="$(cfg .verify)"
  # restic rc 3 = incomplete snapshot: a valid snapshot WAS created, some files just could not be read
  # (the pre-filter above drops MISSING paths; this covers UNREADABLE ones too, a locked/denied subfile).
  # Data read is saved + restorable, so rc 3 is success-with-warning, not ERR_RESTIC (which would wrongly
  # tell the user nothing was backed up).
  # a batch checks the repository once, at its end: it is the same repository for every app
  if { [ $rc -eq 0 ] || [ $rc -eq 3 ]; } && [ "$VERIFY" != false ] && [ "${IN_BATCH:-0}" != 1 ]; then
    restic_check || { finish false ERR_VERIFY; return; }
  fi
  if [ $rc -eq 0 ] || [ $rc -eq 3 ]; then
    _w=""; [ $rc -eq 3 ] && _w=WARN_SNAPSHOT_PARTIAL
    TS="$(date -u +%Y%m%dT%H%M%SZ)"; cloud_log "$(grep '"snapshot_id"' "$_sjs" 2>/dev/null | tail -1 | "$JQ" -r '.snapshot_id // empty' 2>/dev/null)"; rm -f "$_sjs"
    [ "${IN_BATCH:-0}" = 1 ] || cloud_keep "$(keep_wanted)"
    audit "snapshot $PKG -> $DREPO${_w:+ (some files could not be read)}"; notify backup_done "$PKG"; finish true ERR_NONE "$_w"
  else finish false ERR_RESTIC; fi
}

# Mirror mode: 1:1 live sync to the destination (rclone sync / rsync --delete)
do_mirror() {
  [ -n "$DREMOTE" ] || [ "$DTYPE" = local ] || { finish false ERR_NO_DEST; return; }
  [ "$DTYPE" = local ] || net_guard || return
  mirror_local_dest || return
  prog 5 freezing "$PKG"; notify backup_start "$PKG"
  freeze "$PKG"; hma_take
  _bfail=0
  # Verify fidelity (parity with Full/Snapshot, gated by .verify, default on): compare by content
  # hash, not just size+mtime, so a destination file that silently rotted or was truncated is
  # detected and re-synced. rclone --checksum uses the backend's stored hash (no re-download);
  # rsync -c checksums the local mirror. Off => the fast size+mtime sync (rclone still hash-verifies
  # each file it does transfer, so correctness never regresses, only drift detection).
  _mv="$(jget "$ARGS" '.verify')"; { [ -z "$_mv" ] || [ "$_mv" = null ]; } && _mv="$(cfg .verify)"
  case "$_mv" in false) _rck=""; _rsk="-a" ;; *) _rck="--checksum"; _rsk="-ac" ;; esac
  # APK: always compressed, never raw (even in a mirror)
  if echo " $ITEMS " | grep -q ' apk '; then
    prog 18 mirror apk
    apkdir="$STATE/staging/mapk.$OPID"; rm -rf "$apkdir"; mkdir -p "$apkdir"
    for p in $(fw pm path --user "$U" "$PKG" 2>/dev/null | sed 's/^package://'); do
      "$ZSTD" -q -T0 -10 -c "$p" > "$apkdir/$(basename "$p").zst" || { rm -rf "$apkdir"; break; }; done
    # never sync an empty or partial set: that would delete the good APK the mirror already holds
    if ! ls "$apkdir"/*.zst >/dev/null 2>&1; then _bfail=1; audit "mirror: apk not available $PKG"
    else case "$DTYPE" in
      local)  mkdir -p "$(mirror_dir)/apk" && exec_ns "$RSYNC" $_rsk --delete "$apkdir/" "$(mirror_dir)/apk/" >/dev/null 2>&1 ;;
      rclone) rclone_live "mirror apk" 18 sync $_rck "$apkdir" "$DREMOTE:$(mirror_dir)/apk" ;;
    esac || { _bfail=1; audit "mirror sync failed $PKG (apk)"; }; fi
    rm -rf "$apkdir"
  fi
  # A cloud keeps only file contents. What a restore also needs (modes, links, empty folders) goes in two small files.
  _mtree="$STATE/staging/mtree.$OPID"; rm -rf "$_mtree"; mkdir -p "$_mtree"
  tree_save() {   # <label> <src>
    exec_ns sh -c 'cd "$1" && find . ! -type f -print0' sh "$2" 2>/dev/null | exec_ns "$TAR" -C "$2" --null --no-recursion -c -T - 2>/dev/null | "$ZSTD" -q -c > "$_mtree/$1.dirs.tar.zst"
    exec_ns sh -c 'cd "$1" && find . -type f -exec stat -c "%a %n" {} +' sh "$2" 2>/dev/null | "$ZSTD" -q -c > "$_mtree/$1.modes.zst"; }
  sync_one() { # <label> <src> <basepct>
    [ -e "$2" ] || { [ "$1" != data ] || { _bfail=1; audit "mirror: the data of $PKG is gone"; }; return 0; }   # removed meanwhile
    [ "$DTYPE" = rclone ] && tree_save "$1" "$2"
    case "$DTYPE" in
      rclone) rclone_live "mirror $1" "${3:-50}" sync $_rck "$2" "$DREMOTE:$(mirror_dir)/$1" || { _bfail=1; audit "mirror sync failed $PKG ($1)"; } ;;
      local)  { mkdir -p "$(mirror_dir)/$1" && exec_ns "$RSYNC" $_rsk --delete "$2/" "$(mirror_dir)/$1/" >/dev/null 2>&1; } || { _bfail=1; audit "mirror sync failed $PKG ($1)"; } ;;
    esac
  }
  prog 30 mirror data;     echo " $ITEMS " | grep -q ' data '     && sync_one data     "/data/user/$U/$PKG" 30
  prog 50 mirror data_de;  echo " $ITEMS " | grep -q ' data_de '  && sync_one data_de  "/data/user_de/$U/$PKG" 50
  prog 65 mirror external; echo " $ITEMS " | grep -q ' external ' && sync_one external "/data/media/$U/Android/data/$PKG" 65
  prog 78 mirror obb;      echo " $ITEMS " | grep -q ' obb '      && sync_one obb      "/data/media/$U/Android/obb/$PKG" 78
  prog 88 mirror media;    echo " $ITEMS " | grep -q ' media '    && sync_one media    "/data/media/$U/Android/media/$PKG" 88
  # framework state (perms/appops/grants/enabled) so Mirror restore matches Full's
  # permission fidelity; a small meta.json beside the mirrored trees.
  # plus the app name and icon, so the Backups list can show them (a mirror has no manifest)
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
  fwstate_capture 2>/dev/null | "$JQ" --arg n "$PKG" --arg l "${_mlb:-$PKG}" --arg i "$_mic" --argjson u "$U" \
    '.user = $u | .package += {name:$n, label:$l, icon:$i}' > "$_mmeta" 2>/dev/null
  case "$DTYPE" in
    local)  mkdir -p "$(mirror_dir)" && cp "$_mmeta" "$(mirror_dir)/meta.json" 2>/dev/null
            # the folders only: the files below keep the app's own owner and modes, a restore needs them
            media_own "$(remote_pfx)"; media_own "$(dirname "$(mirror_dir)")"; media_own "$(mirror_dir)" ;;
    rclone) { exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" sync "$_mtree" "$DREMOTE:$(mirror_dir)/.tree" \
              && exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" copyto "$_mmeta" "$DREMOTE:$(mirror_dir)/meta.json"; } >/dev/null 2>&1 \
              || { _bfail=1; audit "mirror sync failed $PKG (state)"; } ;;
  esac
  rm -rf "$_mmeta" "$_mtree"
  prog 98 verify "$PKG"
  [ "$_bfail" = 0 ] || { audit "mirror $PKG completed with sync errors"; finish false ERR_TRANSFER; return; }
  audit "mirror $PKG -> ${DREMOTE:-$DPATH}"; notify backup_done "$PKG"; finish true ERR_NONE
}

# ----------------------------------------------------------------------
backup() {
  PKG="$(jget "$ARGS" '.package')"
  valid_pkg "$PKG" || { finish false ERR_NO_PACKAGE; return; }
  is_root_manager "$PKG" && { audit "refused root manager backup: $PKG"; finish false ERR_ROOT_MANAGER; return; }
  U="$(jget "$ARGS" '.user // 0')"; case "$U" in ""|*[!0-9]*) U=0 ;; esac
  BACKUPS="$(backups_dir "$U")"
  if ! fw pm path --user "$U" "$PKG" >/dev/null 2>&1 \
     && [ ! -d "/data/user/$U/$PKG" ] && [ ! -d "/data/user_de/$U/$PKG" ]; then
    audit "backup package not installed: $PKG (user $U)"; finish false ERR_PKG_NOT_FOUND; return
  fi
  COMP="$(jget "$ARGS" '.compression')"; { [ -z "$COMP" ] || [ "$COMP" = "null" ]; } && COMP="$(cfg .compression)"; [ -n "$COMP" ] || COMP="zstd:10"
  ENCDATA="$(jget "$ARGS" '.encrypt_data')"; [ "$ENCDATA" = "null" ] && ENCDATA="$(cfg .encrypt_data)"
  ENCAPK="$(jget "$ARGS" '.encrypt_apk')";  [ "$ENCAPK"  = "null" ] && ENCAPK="$(cfg .encrypt_apk)"
  # before any passphrase is asked for: a Mirror is plain files
  [ "$(jget "$ARGS" '.mode')" = mirror ] && { [ "$ENCDATA" = true ] || [ "$ENCAPK" = true ]; } && { finish false ERR_MIRROR_ENC; return; }
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  # no per-backup passphrase + encryption on -> fall back to the app's stored passphrase, else
  # the global default, so a master password need not be retyped every backup.
  if [ -z "$PW" ] && { [ "$ENCDATA" = true ] || [ "$ENCAPK" = true ]; }; then PW="$(default_pass "$PKG")"; fi
  # encryption requested but no passphrase would silently yield a PLAINTEXT backup;
  # refuse instead so the user never thinks data is encrypted when it is not.
  if { [ "$ENCDATA" = true ] || [ "$ENCAPK" = true ]; } && [ -z "$PW" ]; then
    finish false ERR_CRYPTO_PASS; return; fi
  # refuse clearly if encryption was asked for but this install cannot run it
  if { [ "$ENCDATA" = true ] || [ "$ENCAPK" = true ]; } && ! crypto_available; then
    finish false ERR_CRYPTO_UNAVAIL; return; fi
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
  VERIFY="$(jget "$ARGS" '.verify')"; { [ -z "$VERIFY" ] || [ "$VERIFY" = null ]; } && VERIFY="$(cfg .verify)"
  case "$VERIFY" in true|false) ;; *) VERIFY=true ;; esac

  # dry-run: compute the plan (item types + on-disk sizes) and report it. Writes and
  # modifies nothing (no force-stop, no archives), returns ok with a plan object.
  DRY="$(jget "$ARGS" '.dry_run')"
  if [ "$DRY" = true ]; then
    # in a batch only the size is kept: the plan of one app would be the terminal state of the whole operation
    _inb="${IN_BATCH:-0}"; [ "$_inb" = 1 ] || prog 10 planning "$PKG"; audit "dry-run $PKG"
    PLAN='[]'
    add_plan() { [ -e "$2" ] || return 0
      sz="$(du_bytes "$2")"
      PLAN="$(printf '%s' "$PLAN" | "$JQ" --arg t "$1" --arg p "$2" --argjson b "$sz" '. + [{type:$t,path:$p,bytes:$b}]')"; }
    if echo " $ITEMS " | grep -q ' apk '; then
      asz=0; for p in $(fw pm path --user "$U" "$PKG" 2>/dev/null | sed 's/^package://'); do
        s="$(stat -c %s "$p" 2>/dev/null || echo 0)"; asz="$(nsum "$asz" "$s")"; done
      PLAN="$(printf '%s' "$PLAN" | "$JQ" --argjson b "$asz" '. + [{type:"apk",path:"(installed base + splits)",bytes:$b}]')"
    fi
    echo " $ITEMS " | grep -q ' data '     && add_plan data     "/data/user/$U/$PKG"
    echo " $ITEMS " | grep -q ' data_de '  && add_plan data_de  "/data/user_de/$U/$PKG"
    echo " $ITEMS " | grep -q ' external ' && add_plan external "/data/media/$U/Android/data/$PKG"
    echo " $ITEMS " | grep -q ' obb '      && add_plan obb      "/data/media/$U/Android/obb/$PKG"
    echo " $ITEMS " | grep -q ' media '    && add_plan media    "/data/media/$U/Android/media/$PKG"
    TOTAL="$(printf '%s' "$PLAN" | "$JQ" '[.[].bytes] | add // 0')"
    if [ "$_inb" = 1 ]; then echo "$TOTAL" >> "$STATE/staging/batchdry.$OPID"; LAST_OK=true; return; fi
    "$JQ" -n --arg opid "$OPID" --arg pkg "$PKG" --argjson plan "$PLAN" --argjson total "$TOTAL" \
      '{opid:$opid,percent:100,phase:"finished",done:true,ok:true,code:"ERR_NONE",dry_run:true,
        plan:{package:$pkg,items:$plan,total_bytes:$total}}' | put_prog
    return
  fi

  MODE="$(jget "$ARGS" '.mode')"; { [ -z "$MODE" ] || [ "$MODE" = null ]; } && MODE=full
  resolve_dest
  transport_guard "$MODE" || return
  # every installed app has a data folder: missing means not installed for this user, or storage still locked
  case " $ITEMS " in *" data "*) [ -d "/data/user/$U/$PKG" ] || { audit "backup: no data folder for $PKG (user $U)"; finish false ERR_BACKUP; return; } ;; esac
  [ "$MODE" = snapshot ] && { do_snapshot; return; }
  [ "$MODE" = mirror ]   && { do_mirror;   return; }
  # Full/Differential share this tar engine. A Full to the local store (unencrypted) leaves a per-item
  # GNU-tar snapshot (.snar) so a later Differential can record only what changed since it; the archive
  # stays a plain tar so a Full always restores the same way. A Differential needs that base present
  # locally and reads the snapshot in the clear, so it is limited to the internal store, unencrypted.
  MK_SNAR=0; DIFF_BASE=""
  if [ "$MODE" = differential ]; then
    { [ "$DTYPE" = local ] && [ -z "$DPATH" ] && ! remote_only; } || { finish false ERR_DIFF_LOCAL; return; }
    use_data_age && { finish false ERR_DIFF_ENC; return; }
    for _bd in $(ls -1 "$BACKUPS/$PKG" 2>/dev/null | sort -r); do
      _bm="$BACKUPS/$PKG/$_bd/manifest.json"; [ -f "$_bm" ] || continue
      [ "$("$JQ" -r '.mode // "full"' "$_bm" 2>/dev/null)" = full ] || continue
      ls "$BACKUPS/$PKG/$_bd"/*.snar >/dev/null 2>&1 || continue
      DIFF_BASE="$BACKUPS/$PKG/$_bd"; break
    done
    [ -n "$DIFF_BASE" ] || { finish false ERR_NO_BASE; return; }
  elif [ "$MODE" = full ] && [ "$DTYPE" = local ] && [ -z "$DPATH" ] && ! remote_only && ! use_data_age && [ "${SNAR_OK:-0}" = 1 ]; then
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
  # privileged (priv-app): restore-as-system mounts it under /system/priv-app, not /system/app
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
    for _sp in $(fw pm path --user "$U" "$PKG" 2>/dev/null | sed 's/^package://'); do _spz="$(stat -c %s "$_sp" 2>/dev/null || echo 0)"; _spneed="$(nsum "$_spneed" "$_spz")"; done
  fi
  _spfree="$(fs_free "$BACKUPS")"
  if ngt "$_spfree" 0 && ngt "$_spneed" 0 && ngt "$(nsum "$_spneed" 10485760)" "$_spfree"; then
    audit "insufficient space need=$_spneed free=$_spfree $PKG"; finish false ERR_NO_SPACE; return
  fi

  # Two users, or two jobs, may back the same app up in the same second and to the same place: the second one waits for
  # its own second, or both would write to one folder.
  find "$STATE/staging" -maxdepth 1 -name 'ts.*' -mmin +2 -exec rmdir {} + 2>/dev/null
  TS="$(date -u +%Y%m%dT%H%M%SZ)"; _nd=0
  until mkdir "$STATE/staging/ts.$PKG.$TS" 2>/dev/null; do
    _nd=$((_nd+1)); [ "$_nd" -le 30 ] || { audit "backup: no free name for $PKG"; finish false ERR_BACKUP; return; }
    sleep 1; TS="$(date -u +%Y%m%dT%H%M%SZ)"; done
  printf '%s\n' "ts.$PKG.$TS" >> "$STATE/staging/claims.$OPID"   # freed when the whole operation ends; a file, for a batch runs each app in a subshell
  # Build root: a remote-only backup (no local copy kept, see remote_only) is assembled in a
  # root-only staging dir and cleaned on exit (stealth); otherwise it builds in BACKUPS, where it
  # lives and is listed.
  if remote_only; then
    staging_root || { finish false ERR_BACKUP; return; }
    DEST="$_STAGEROOT/$PKG/${TS}_${VC}"
  else
    DEST="$BACKUPS/$PKG/${TS}_${VC}"; media_own "$BACKUPS"; media_own "$BACKUPS/$PKG"
  fi
  mkdir -p "${DEST%/*}"; mkdir "$DEST" 2>/dev/null || { audit "backup folder already there: $DEST"; finish false ERR_BACKUP; return; }
  # a failed/cancelled backup left a partial DEST (and dump scratch) piling up under
  # /data, keep-local had no cleanup, remote_only cleaned only its staging. One EXIT trap drops
  # both and still runs cleanup (a batch subshell leaves cleanup to the parent); cleared on success.
  BK_FAIL="$DEST"; rm -f "$PIPE_FAIL"
  trap 'trap "" TERM INT HUP; rm -rf "$BK_FAIL" "$BK_PART" "$STATE/staging/dump.$OPID" 2>/dev/null; _stage_free_all; _xml_unlock; [ "${IN_BATCH:-0}" = 1 ] || cleanup' EXIT
  IFILE="$DEST/.items.jsonl"; : > "$IFILE"
  _KS_SECRETS=0   # set when the app keeps KeyStore-wrapped secrets (see archive_dir)

  emit_item() { # type archive comp enc orig stored sha ctx uid gid
    "$JQ" -n --arg type "$1" --arg archive "$2" --arg compression "$3" --arg encryption "$4" \
      --argjson orig "${5:-0}" --argjson stored "${6:-0}" --arg sha "$7" --arg ctx "$8" \
      --argjson uid "${9:-0}" --argjson gid "${10:-0}" \
      '{type:$type,archive:$archive,compression:$compression,encryption:$encryption,orig_bytes:$orig,stored_bytes:$stored,sha256:$sha,root_context:$ctx,owner_uid:$uid,owner_gid:$gid}' >> "$IFILE"; }

  archive_dir() { # type srcpath
    typ="$1"; src="$2"
    if [ ! -e "$src" ]; then   # every installed app has a data folder: gone now means the app was removed meanwhile
      [ "$typ" = data ] || return 0
      audit "backup: the data of $PKG is gone"; finish false ERR_BACKUP; return 1
    fi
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
    # A FATAL tar exit (>1, e.g. an unreadable node) yields a valid-but-short archive that the
    # readback below would pass. A sentinel captures it; a benign exit 1 (live file changed) is
    # ignored. Pairs with the readback, which catches a truncated write.
    rm -f "$DEST/.trc"
    # Full to the local store leaves a GNU-tar snapshot per item so a later Differential can diff
    # against it. The archive stays a normal tar (plain extract restores it fully; the snapshot only
    # matters when a differential is later applied), so this never changes how a Full restores.
    # The snapshot is written by tar under exec_ns (init's mount namespace); the backup dir lives on
    # /data/media (sdcard), which has a DIFFERENT view inside that namespace, so a snapshot written
    # straight to $DEST fails. Write it to the ns-stable staging path (/data/adb) instead and let the
    # shell move it into the backup dir afterwards.
    _snaropt=""; _snarw=""
    if [ "$MODE" = differential ] && [ -n "$DIFF_BASE" ] && [ -f "$DIFF_BASE/${typ}.snar" ]; then
      _snarw="$STATE/staging/snar.$OPID.$typ"; cp "$DIFF_BASE/${typ}.snar" "$_snarw" 2>/dev/null && _snaropt="--listed-incremental=$_snarw"
    elif [ "${MK_SNAR:-0}" = 1 ]; then
      _snarw="$STATE/staging/snar.$OPID.$typ"; rm -f "$_snarw"; _snaropt="--listed-incremental=$_snarw"   # one left by a failed try would make this a list of folders with no files
    fi
    # toybox tar crashes at random when it gets exclusions and --selinux together. App data does without the
    # stored labels: a restore takes them from the installed app.
    _tarc="$TARC"; [ "${TOYTAR:-0}" = 1 ] && [ -n "$EXCL" ] && _tarc="-p"
    if use_data_age; then out="$out.age"; enc=age
      { exec_ns "$TAR" $_tarc $EXCL -C "$parent" -c "$base" 2>/dev/null || { _tc=$?; [ "$_tc" -gt 1 ] && echo "$_tc" > "$DEST/.trc"; }; } | comp "$COMP" | enc_age "$out"
    else
      { exec_ns "$TAR" $_tarc $EXCL $_snaropt -C "$parent" -c "$base" 2>/dev/null || { _tc=$?; [ "$_tc" -gt 1 ] && echo "$_tc" > "$DEST/.trc"; }; } | comp "$COMP" > "$out"
    fi
    [ -f "$DEST/.trc" ] && { audit "backup tar aborted (exit $(cat "$DEST/.trc" 2>/dev/null)) $typ $PKG"; rm -f "$DEST/.trc"; finish false ERR_BACKUP_TAR; return 1; }
    # completeness check: GNU tar may exit 1 on live data (file changed) which is
    # fine, so we cannot trust the pipeline rc; instead confirm the written archive
    # reads back as a complete tar (catches a truncated write: disk full, interrupt).
    if [ "$enc" = age ]; then
      dec_age "$out" 2>/dev/null | { case "$COMP" in gzip) "$GZIP" -dc ;; lz4) "$LZ4" -dqc ;; none) cat ;; *) "$ZSTD" -dqc ;; esac; } | exec_ns "$TAR" -t >/dev/null 2>&1 \
        || { audit "backup archive incomplete $typ $PKG"; finish false ERR_BACKUP_INCOMPLETE; return 1; }
    else
      decomp "$out" | exec_ns "$TAR" -t >/dev/null 2>&1 \
        || { audit "backup archive incomplete $typ $PKG"; finish false ERR_BACKUP_INCOMPLETE; return 1; }
    fi
    stored="$(stat -c %s "$out" 2>/dev/null || echo 0)"
    sha="$(sha256sum "$out" 2>/dev/null | cut -d' ' -f1)"
    emit_item "$typ" "$(basename "$out")" "$COMP" "$enc" "$orig" "$stored" "$sha" "${ctx:-}" "$uid" "$gid"
    # a Full keeps its snapshot in the backup dir (future differentials base on it); the shell moves it
    # off the ns-stable staging path. A Differential's working copy was seeded from the base and is not
    # a base itself, so it is just dropped (the diff is always taken against the Full).
    if [ "$MODE" = full ] && [ "${MK_SNAR:-0}" = 1 ] && [ -f "$_snarw" ]; then cp "$_snarw" "$DEST/${typ}.snar" 2>/dev/null; fi
    [ -n "$_snarw" ] && rm -f "$_snarw"
    return 0   # explicit: with no snapshot (encrypted, or a non-default destination) the test above is false, and callers do "|| return"
  }

  # ART dexopt profiles: the app's compilation profiles (ref/<pkg> + cur/<u>/<pkg>) so a
  # restored app keeps its warm/optimized state instead of recompiling cold. Optional and
  # best-effort: a failure here never fails the backup (ART regenerates profiles anyway).
  archive_profiles() {
    _pr="/data/misc/profiles"; _mem=""
    [ -e "$_pr/ref/$PKG" ]     && _mem="$_mem ref/$PKG"
    [ -e "$_pr/cur/$U/$PKG" ]  && _mem="$_mem cur/$U/$PKG"
    [ -n "$_mem" ] || return 0
    ext="$(comp_ext "$COMP")"; out="$DEST/profiles.${ext}"; enc=none
    if use_data_age; then out="$out.age"; enc=age
      exec_ns "$TAR" $TARC -C "$_pr" -c $_mem 2>/dev/null | comp "$COMP" | enc_age "$out"
    else
      exec_ns "$TAR" $TARC -C "$_pr" -c $_mem 2>/dev/null | comp "$COMP" > "$out"
    fi
    if [ "$enc" = age ]; then
      dec_age "$out" 2>/dev/null | { case "$COMP" in gzip) "$GZIP" -dc ;; lz4) "$LZ4" -dqc ;; none) cat ;; *) "$ZSTD" -dqc ;; esac; } | exec_ns "$TAR" -t >/dev/null 2>&1 || { rm -f "$out"; return 0; }
    else
      decomp "$out" | exec_ns "$TAR" -t >/dev/null 2>&1 || { rm -f "$out"; return 0; }
    fi
    stored="$(stat -c %s "$out" 2>/dev/null || echo 0)"; sha="$(sha256sum "$out" 2>/dev/null | cut -d' ' -f1)"
    emit_item profiles "$(basename "$out")" "$COMP" "$enc" 0 "$stored" "$sha" "" 0 0
  }

  # The app's KeyStore keys and accounts, only in an encrypted backup. Best-effort: without them the app asks to sign in.
  archive_login() {
    use_data_age || return 0
    _lgd="$STATE/staging/login.$OPID/$PKG"
    if login_take "$PKG" "$U" "$_lgd"; then
      ext="$(comp_ext "$COMP")"; out="$DEST/login.$ext.age"
      exec_ns "$TAR" -C "${_lgd%/*}" -c "$PKG" 2>/dev/null | comp "$COMP" | enc_age "$out"
      if dec_age "$out" 2>/dev/null | { case "$COMP" in gzip) "$GZIP" -dc ;; lz4) "$LZ4" -dqc ;; none) cat ;; *) "$ZSTD" -dqc ;; esac; } | exec_ns "$TAR" -t >/dev/null 2>&1
      then emit_item login "$(basename "$out")" "$COMP" age 0 "$(stat -c %s "$out" 2>/dev/null || echo 0)" "$(sha256sum "$out" 2>/dev/null | cut -d' ' -f1)" "" 0 0
      else rm -f "$out"; audit "keys and accounts of $PKG not saved"; fi
    fi
    rm -rf "${_lgd%/*}"; }

  # count selected items for "N of M" progress (apk + the five data trees)
  ITEMN=0; ITEMOF=0
  for _cit in apk data data_de obb external media; do
    echo " $ITEMS " | grep -q " $_cit " && ITEMOF=$(( ITEMOF + 1 ))
  done

  # APK: always compressed, never raw; crypto only if encrypt_apk
  APKS='[]'
  if echo " $ITEMS " | grep -q ' apk '; then
    ITEMN=$(( ITEMN + 1 )); progx 15 apk "$PKG" "" "" "$ITEMN" "$ITEMOF" apk
    for p in $(fw pm path --user "$U" "$PKG" 2>/dev/null | sed 's/^package://'); do
      name="$(basename "$p")"
      if use_apk_age; then
        { "$ZSTD" -q -T0 "-$APKLEVEL" -c "$p" || pipe_failed; } | enc_age "$DEST/${name}.zst.age" \
          || { audit "backup apk write failed $PKG ($name)"; finish false ERR_BACKUP_APK; return; }
        an="${name}.zst.age"
      else
        "$ZSTD" -q -T0 "-$APKLEVEL" -c "$p" > "$DEST/${name}.zst" \
          || { audit "backup apk write failed $PKG ($name)"; finish false ERR_BACKUP_APK; return; }
        an="${name}.zst"
      fi
      APKS="$(printf '%s' "$APKS" | "$JQ" --arg a "$an" '. + [$a]')"
    done
    # the package manager gave no path: the APK was asked for, so a backup without it is not a success
    [ "$APKS" != '[]' ] || { audit "backup: no apk path for $PKG"; finish false ERR_BACKUP_APK; return; }
  fi

  # freeze app, then archive each data item
  prog 30 freezing "$PKG"; freeze "$PKG"; hma_take
  echo " $ITEMS " | grep -q ' data '     && { ITEMN=$(( ITEMN + 1 )); progx 40 data     "$PKG" "" "" "$ITEMN" "$ITEMOF" data;     archive_dir data     "/data/user/$U/$PKG" || return; }
  echo " $ITEMS " | grep -q ' data_de '  && { ITEMN=$(( ITEMN + 1 )); progx 55 data_de  "$PKG" "" "" "$ITEMN" "$ITEMOF" data_de;  archive_dir data_de  "/data/user_de/$U/$PKG" || return; }
  echo " $ITEMS " | grep -q ' external ' && { ITEMN=$(( ITEMN + 1 )); progx 65 external "$PKG" "" "" "$ITEMN" "$ITEMOF" external; archive_dir external "/data/media/$U/Android/data/$PKG" || return; }
  echo " $ITEMS " | grep -q ' obb '      && { ITEMN=$(( ITEMN + 1 )); progx 72 obb      "$PKG" "" "" "$ITEMN" "$ITEMOF" obb;      archive_dir obb      "/data/media/$U/Android/obb/$PKG" || return; }
  echo " $ITEMS " | grep -q ' media '    && { ITEMN=$(( ITEMN + 1 )); progx 80 media    "$PKG" "" "" "$ITEMN" "$ITEMOF" media;    archive_dir media    "/data/media/$U/Android/media/$PKG" || return; }
  echo " $ITEMS " | grep -q ' data '     && { archive_profiles; archive_login; }   # ride along with app data (best-effort)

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
  # uid-mode AppOps (where LineageOS-style permission revocations live); captured cleanly
  # per uid and restored at uid scope. See fwstate_capture for the shared shape.
  AUID="$(stat -c %u "/data/user/$U/$PKG" 2>/dev/null)"; APPOPS_UID_JSON='[]'
  case "$AUID" in ''|*[!0-9]*) : ;; *)
    APPOPS_UID_JSON="$(fw cmd appops get --uid "$AUID" 2>/dev/null | "$JQ" -R -s '
      split("\n")|map(sub("^Uid mode: ";"")|select(test("^[A-Z][A-Z0-9_]+: "))
        |{op:(.|split(": ")[0]), mode:(.|split(": ")[1]|split(";")[0]|sub(" .*";""))}
        |select(.mode|test("^(ignore|deny|foreground)$")))')"; [ -n "$APPOPS_UID_JSON" ] || APPOPS_UID_JSON='[]' ;;
  esac
  # Extra grants that reset on reinstall (captured as state, restored like appops so an
  # automation/accessibility app works again right after restore; Swift Backup does this):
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
    --argjson user "$U" --arg pkg "$PKG" --arg label "$LABEL" --arg icon "$ICON_B64" --arg vn "${VN:-}" --argjson vc "${VC:-0}" \
    --argjson issys "$ISSYS" --argjson ispriv "$ISPRIV" --argjson apks "$APKS" --slurpfile items "$IFILE" \
    --argjson perms "$PERMS_JSON" --argjson appops "$APPOPS_JSON" --argjson appops_uid "$APPOPS_UID_JSON" --arg ssaid "$SSAID" --arg netpolicy "$NETPOL" \
    --argjson doze "$DOZE" --argjson nl "$NLJSON" --argjson acc "$ACCJSON" \
    --arg installer "$INSTALLER" --argjson enabled "$ENABLED" \
    --argjson cache "$([ "$(cfg .include_cache)" = true ] && echo true || echo false)" \
    --argjson kssec "$([ "${_KS_SECRETS:-0}" = 1 ] && echo true || echo false)" \
    --arg ksbk "$([ "${_KS_SECRETS:-0}" = 1 ] && keystore_backend || true)" \
    --arg mode "$MODE" --arg base "$([ "$MODE" = differential ] && basename "$DIFF_BASE" || true)" \
    '{format_version:1, producer:$producer, created_at:$created, created_epoch:$epoch, mode:$mode,
      base:(if $base=="" then null else $base end),
      device:{fingerprint:$fp, sdk:$sdk, abi:$abi, selinux:$sel, root:$root},
      user_id:$user,
      package:{name:$pkg, label:$label, icon:$icon, versionName:$vn, versionCode:$vc, isSystem:$issys, isPriv:$ispriv,
               installer:$installer, enabled:$enabled, apk:{files:$apks}},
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
      items:$items}' > "$DEST/manifest.json"
  rm -f "$IFILE"
  # read back: on a disk that filled up right here, a backup without its manifest must not count, nor push a good one out
  [ "$("$JQ" -r '.package.name // empty' "$DEST/manifest.json" 2>/dev/null)" = "$PKG" ] || { audit "backup: manifest not written $PKG"; finish false ERR_BACKUP_INCOMPLETE; return; }
  sha256sum "$DEST/manifest.json" | cut -d' ' -f1 > "$DEST/manifest.json.sha256"
  media_own -R "$DEST"   # make the finished backup visible under /sdcard/VDBackup

  rm -f "$DUMPF"

  # real verify: re-read each written archive from disk and re-hash it, comparing to
  # the sha256 the manifest recorded at write time (catches truncation / full disk /
  # silent corruption). Gated by .verify arg or cfg .verify, default on for Full.
  if [ "$VERIFY" = true ]; then
    prog 92 verify "$PKG"
    vn="$("$JQ" '.items | length' "$DEST/manifest.json")"; vi=0; VERR=""
    while [ "$vi" -lt "${vn:-0}" ]; do
      varc="$("$JQ" -r ".items[$vi].archive // empty" "$DEST/manifest.json")"
      vwant="$("$JQ" -r ".items[$vi].sha256 // empty" "$DEST/manifest.json")"
      vi=$((vi+1))
      { [ -z "$varc" ] || [ -z "$vwant" ]; } && continue
      vgot="$(sha256sum "$DEST/$varc" 2>/dev/null | cut -d' ' -f1)"
      # a killed/short sha read yields an empty hash; re-read once from disk before calling it a
      # mismatch, so transient resource pressure never fakes a corruption.
      [ -n "$vgot" ] || vgot="$(sha256sum "$DEST/$varc" 2>/dev/null | cut -d' ' -f1)"
      [ "$vgot" = "$vwant" ] || VERR="$VERR $varc"
    done
    if [ -n "$VERR" ]; then audit "verify FAILED $PKG:$VERR"; finish false ERR_VERIFY; return; fi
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
               types:(.summary.types // [])}' || { finish false ERR_META_ENC; return; }
    media_own -R "$DEST"
  fi

  # transfer the built backup to a remote destination when configured.
  # transfer_full already calls finish false + returns non-zero on failure;
  # do not overwrite that with success.
  remote_only || BK_FAIL=""   # the local copy is whole and is meant to stay: an upload that fails keeps it
  prog 95 transfer "$PKG"; transfer_full || return
  # destination-authoritative: an APP backup lives at the dest only, so drop the internal copy.
  # local: list/restore/delete/info are dest-aware
  # via backup_roots. telegram: the channel is the index (list-remote), restore pulls by message-id,
  # delete removes the message, so the internal copy is pure duplication (and double-lists). rclone
  # and gdrive have no remote list/pull yet, so remote_only() excludes them (they keep the internal
  # copy). Done HERE, not in transfer_full: path/special backups share transfer_full but their
  # list/restore are internal-only.
  if remote_only; then rm -rf "$DEST"; else : > "$STATE/staging/kept.$OPID"; fi   # the batch prunes only a store that just grew
  audit "backup done $PKG -> $DEST"; notify backup_done "$PKG"
  BK_FAIL=""   # success: keep the completed backup (the EXIT trap's rm -rf "" is a no-op)
  # opt-in: apply "keep last N" to a manual (non-batch) backup too, so repeated manual backups of one
  # app do not pile up (the batch/auto path already prunes via its own .keep). Uses the tested prune
  # verb: keeps the newest N real backups, never a pinned one, so it can never leave a stale backup.
  if [ "${IN_BATCH:-0}" != 1 ] && [ "$(cfg .manual_keep)" = true ] && ! remote_only; then
    _mk="$(cfg .auto_backup_keep)"; case "$_mk" in ''|*[!0-9]*) _mk=5 ;; esac
    [ "$_mk" -ge 1 ] && sh "$MODDIR/scripts/helper.sh" prune "$("$JQ" -nc --arg p "$PKG" --argjson u "$U" --argjson k "$_mk" '{package:$p,user:$u,keep:$k}' | base64 | tr -d '\n')" >/dev/null 2>&1
  fi
  [ "${IN_BATCH:-0}" = 1 ] || cloud_keep "$(keep_wanted)"
  finish true ERR_NONE
}

# Restore from a restic snapshot: restic restore -> staging, pm install the APKs,
# move the data dirs into place and remap ownership/context.
do_restore_snapshot() {
  DESTID="$(jget "$ARGS" '.dest')"; SNAP="$(jget "$ARGS" '.snapshot')"
  PKG="$(jget "$ARGS" '.package')"; U="$(jget "$ARGS" '.user // 0')"; case "$U" in ""|*[!0-9]*) U=0 ;; esac
  valid_pkg "$PKG" || { finish false ERR_NO_PACKAGE; return; }   # same guard as backup()/restore(): a package with a slash feeds rm -rf "/data/user/$U/$PKG"
  is_root_manager "$PKG" && { audit "refused root manager restore: $PKG"; finish false ERR_ROOT_MANAGER; return; }
  { [ -z "$SNAP" ] || [ "$SNAP" = null ]; } && SNAP=latest
  test_refused snapshot && return
  restore_items || return
  resolve_dest
  [ -n "$DREPO" ] || { finish false ERR_NO_REPO; return; }
  transport_guard snapshot || return
  case "$DREPO" in /*) : ;; *) net_guard || return ;; esac   # remote restic repo
  export RESTIC_PASSWORD_FILE="$SECRETS/creds/$DESTID.pass"
  mkdir -p "$STATE/cache"; export XDG_CACHE_HOME="$STATE/cache"   # restic cache: / is read-only
  prog 5 fetching "$PKG"; audit "restore-snapshot start $PKG"; notify restore_start "$PKG"
  freeze "$PKG"
  ST="$STATE/staging/restore.$OPID"; rm -rf "$ST"; mkdir -p "$ST"
  prog 30 restoring "$PKG"
  # --tag pins `latest` to THIS package's snapshots: a shared restic repo dedups across
  # apps, so a bare `latest` is whatever app was backed up last, not this one.
  exec_ns "$RESTIC" -r "$DREPO" restore "$SNAP" --tag "vdbackup,$PKG" --target "$ST" \
    --include "/data/user/$U/$PKG" --include "/data/user_de/$U/$PKG" \
    --include "/data/media/$U/Android/data/$PKG" --include "/data/media/$U/Android/obb/$PKG" \
    --include "/data/media/$U/Android/media/$PKG" --include "/data/app" \
    --include "$STATE/snapmeta/$PKG.json" --include "$STATE/snapmeta/$PKG.login" >/dev/null 2>&1 \
    || { audit "restore-snapshot restic failed $PKG"; finish false ERR_RESTORE; return; }
  _shave=""; room_reset; [ -n "$(find "$ST/data/app" -name '*.apk' 2>/dev/null | head -1)" ] && _shave=apk
  _snd=0; for rel in "data/user/$U/$PKG" "data/user_de/$U/$PKG" "data/media/$U/Android/data/$PKG" "data/media/$U/Android/obb/$PKG" "data/media/$U/Android/media/$PKG"; do
    [ -d "$ST/$rel" ] || continue; _snd=1; _rt="$(rel_item "$rel")"; _shave="$_shave $_rt"
    want_item "$_rt" && room_add "$(du_bytes "$ST/$rel")" "/$rel"; done
  [ "$_snd" = 1 ] || { rm -rf "$ST"; audit "restore-snapshot: no data of $PKG for user $U in this snapshot"; finish false ERR_NO_BACKUP; return; }
  apk_forced
  { items_hit "$_shave" && room_ok "/data/user/$U"; } || { rm -rf "$ST"; return; }
  # install APKs found in the restored tree
  prog 55 installing "$PKG"
  # A system app without an update has its APK in the ROM, so the snapshot holds none: open no session (an empty one is
  # refused) and let install_ok check that the app is there.
  SESSION=""; _snapk=""; want_item apk && _snapk="$(find "$ST/data/app" -name '*.apk' 2>/dev/null | head -1)"
  if [ -n "$_snapk" ]; then
    verifier_off
    auto_own; SESSION="$(fw pm install-create $(pm_install_flags) $(installer_flag "") --user "$U" 2>/dev/null | sed -n 's/.*\[\([0-9]*\)\].*/\1/p')"
  fi
  if [ -n "$SESSION" ]; then
    # pm (system_server) cannot read the restic staging under /data/adb (adb_data_file) under
    # strict SELinux; copy each APK to /data/local/tmp (shell_data_file), install-write, clean up.
    _stage_new || { finish false ERR_RESTORE; return; }; _atmp="$STAGE_NEW"
    find "$ST/data/app" -name '*.apk' 2>/dev/null | while IFS= read -r apk; do
      _a="$_atmp/$(basename "$apk")"; { cp "$apk" "$_a" 2>/dev/null || { : > "$_atmp/.short"; false; }; } \
        && fw pm install-write "$SESSION" "$(basename "$apk" .apk)" "$_a" >/dev/null 2>&1
    done
    [ -f "$_atmp/.short" ] && { rm -rf "$ST"; apk_unstaged "$_atmp"; return; }
    exec_ns restorecon -R "$_atmp" 2>/dev/null
    CMT="$(fw pm install-commit "$SESSION" 2>&1 | cat)"
    _stage_free "$_atmp"
  elif [ -n "$_snapk" ]; then CMT="no session"; fi
  install_ok restore-snapshot || { rm -rf "$ST"; return; }
  wait_datadir "/data/user/$U/$PKG"
  [ -n "$SESSION" ] && freeze "$PKG"   # the install may have started it again
  live_owner
  LIVECTX="$(exec_ns ls -Zd "/data/user/$U/$PKG" 2>/dev/null | cut -d' ' -f1)"
  prog 75 extracting "$PKG"
  for rel in "data/user/$U/$PKG" "data/user_de/$U/$PKG" "data/media/$U/Android/data/$PKG" \
             "data/media/$U/Android/obb/$PKG" "data/media/$U/Android/media/$PKG"; do
    src="$ST/$rel"; dst="/$rel"; [ -d "$src" ] || continue
    _rt="$(rel_item "$rel")"; want_item "$_rt" || continue
    wipe_target "$dst"; mkdir -p "$(dirname "$dst")"
    cp -a "$src" "$dst" || { audit "restore-snapshot copy failed $PKG ($rel)"; finish false ERR_RESTORE; return; }
    remap_restored "$_rt" "$dst"
  done
  prog 90 framework "$PKG"; fwstate_apply "$ST$STATE/snapmeta/$PKG.json"
  _rwarn=""; _lgd="$ST$STATE/snapmeta/$PKG.login"
  if want_item data && login_wanted "$PKG"; then
    if [ -d "$_lgd" ]; then login_put "$PKG" "$U" "$_lgd" || _rwarn=WARN_KEYSTORE_SECRETS
    elif uid_has_keystore_keys "$(stat -c %u "/data/user/$U/$PKG" 2>/dev/null)"; then _rwarn=WARN_KEYSTORE_SECRETS; fi
  fi
  rm -rf "$ST"
  prog 97 framework "$PKG"; want_ssaid && warn_mark WARN_SSAID_MISSING; audit "restore-snapshot done $PKG"; notify restore_done "$PKG"
  finish true ERR_NONE "$_rwarn"
}

# Restore from a Mirror: pm install the mirrored APKs, rsync the data dirs back, remap.
do_restore_mirror() {
  DESTID="$(jget "$ARGS" '.dest')"; PKG="$(jget "$ARGS" '.package')"; U="$(jget "$ARGS" '.user // 0')"; case "$U" in ""|*[!0-9]*) U=0 ;; esac
  valid_pkg "$PKG" || { finish false ERR_NO_PACKAGE; return; }   # same guard as backup()/restore(): a package with a slash feeds rm -rf / rsync --delete on "/data/user/$U/$PKG"
  is_root_manager "$PKG" && { audit "refused root manager restore: $PKG"; finish false ERR_ROOT_MANAGER; return; }
  test_refused mirror && return
  restore_items || return
  resolve_dest
  transport_guard mirror || return
  [ "$DTYPE" = local ] || net_guard || return
  mirror_local_dest || return
  prog 5 fetching "$PKG"; audit "restore-mirror start $PKG"; notify restore_start "$PKG"
  # a Mirror made before users were kept apart sits at the root
  if [ "$DTYPE" = local ]; then SRC="$(mirror_dir)"; [ -d "$SRC" ] || SRC="$(remote_pfx)/$PKG"
  else SRC="$STATE/staging/mrestore.$OPID"; rm -rf "$SRC"; mkdir -p "$SRC"
       # a partial/failed download must abort BEFORE the rsync --delete below, or --delete
       # against an incomplete source wipes live files that the full backup still holds.
       exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" copy "$DREMOTE:$(mirror_dir)" "$SRC" >/dev/null 2>&1; _mfr=$?
       [ "$_mfr" = 3 ] && [ "$U" != 0 ] && { exec_ns "$RCLONE" --config "$SECRETS/rclone.conf" copy "$DREMOTE:$(remote_pfx)/$PKG" "$SRC" >/dev/null 2>&1; _mfr=$?; }
       [ "$_mfr" = 0 ] || { audit "restore-mirror fetch failed $PKG"; finish false ERR_TRANSFER; return; }
       # modes first, while the tree holds only plain files: a link in it could lead a chmod somewhere else
       for _mtf in "$SRC"/.tree/*.dirs.tar.zst; do
         [ -f "$_mtf" ] || continue; _mtl="${_mtf##*/}"; _mtl="${_mtl%.dirs.tar.zst}"
         case "$_mtl" in data|data_de|external|obb|media) : ;; *) continue ;; esac
         archive_safe "$_mtf" none || { audit "restore-mirror: unusable state file $_mtl $PKG"; rm -rf "$SRC"; finish false "$ARC_ERR"; return; }
         mkdir -p "$SRC/$_mtl"; _mtm="$STATE/staging/mmodes.$OPID"
         "$ZSTD" -dqc "$SRC/.tree/$_mtl.modes.zst" 2>/dev/null | grep -E '^[0-7]{1,4} \./' | grep -vE '(^|/| )\.\.(/|$)' > "$_mtm"
         for _mtv in $(cut -d' ' -f1 "$_mtm" | sort -u); do
           sed -n "s/^$_mtv //p" "$_mtm" | tr '\n' '\0' | ( cd "$SRC/$_mtl" && xargs -0 chmod "$_mtv" 2>/dev/null ); done
         rm -f "$_mtm"; "$ZSTD" -dqc "$_mtf" | "$TAR" -x -p -C "$SRC/$_mtl" 2>/dev/null
       done; fi
  [ -d "$SRC" ] || { finish false ERR_NO_BACKUP; return; }
  _mus="$("$JQ" -r '.user // empty' "$SRC/meta.json" 2>/dev/null)"
  if [ -n "$_mus" ] && [ "$_mus" != "$U" ]; then
    audit "restore-mirror: this Mirror of $PKG belongs to user $_mus, not $U"; [ "$DTYPE" = local ] || rm -rf "$SRC"; finish false ERR_NO_BACKUP; return; fi
  _mhave=""; ls "$SRC"/apk/*.zst >/dev/null 2>&1 && _mhave=apk
  for _rt in data data_de external obb media; do [ -d "$SRC/$_rt" ] && _mhave="$_mhave $_rt"; done
  apk_forced
  items_hit "$_mhave" || { [ "$DTYPE" = local ] || rm -rf "$SRC"; return; }
  if want_item apk; then for _maf in "$SRC"/apk/*.zst; do
    [ -e "$_maf" ] || continue
    "$ZSTD" -tq "$_maf" >/dev/null 2>&1 || { audit "restore-mirror: damaged apk ${_maf##*/} $PKG"; [ "$DTYPE" = local ] || rm -rf "$SRC"; finish false ERR_VERIFY; return; }
  done; fi
  freeze "$PKG"
  prog 35 installing "$PKG"
  SESSION=""
  _mapk=0; want_item apk && ls "$SRC"/apk/*.zst >/dev/null 2>&1 && _mapk=1
  if [ "$_mapk" = 1 ]; then
    verifier_off
    auto_own; SESSION="$(fw pm install-create $(pm_install_flags) $(installer_flag "") --user "$U" 2>/dev/null | sed -n 's/.*\[\([0-9]*\)\].*/\1/p')"
  fi
  if [ -n "$SESSION" ]; then
    _stage_new || { finish false ERR_RESTORE; return; }; TMP="$STAGE_NEW"   # /data/local/tmp (shell_data_file): pm (system_server) cannot read /data/adb (adb_data_file) under strict SELinux
    for af in "$SRC"/apk/*.zst; do [ -e "$af" ] || continue
      bn="$(basename "$af" .zst)"; "$ZSTD" -dqc "$af" > "$TMP/$bn" || { apk_unstaged "$TMP"; return; }
      fw pm install-write "$SESSION" "${bn%.apk}" "$TMP/$bn" >/dev/null 2>&1; done
    exec_ns restorecon -R "$TMP" 2>/dev/null
    CMT="$(fw pm install-commit "$SESSION" 2>&1 | cat)"; _stage_free "$TMP"
  elif [ "$_mapk" = 1 ]; then CMT="no session"; fi
  install_ok restore-mirror || { [ "$DTYPE" = local ] || rm -rf "$SRC"; return; }
  wait_datadir "/data/user/$U/$PKG"
  [ -n "$SESSION" ] && freeze "$PKG"   # the install may have started it again
  live_owner
  LIVECTX="$(exec_ns ls -Zd "/data/user/$U/$PKG" 2>/dev/null | cut -d' ' -f1)"
  prog 70 extracting "$PKG"
  _mfail=0
  restore_one() { # <label> <dst>
    # Gate ONLY on the component dir's presence, never on it being non-empty. A present-but-empty
    # component is legitimate (the live source was empty at backup time, and a failed mirror backup
    # finishes false instead of being kept), so Mirror must still run rsync --delete to empty the
    # live dir and keep its 1:1 contract. An ABSENT component (source did not exist at backup) is
    # skipped. Do NOT add a non-empty guard here: it silently retains stale live data.
    [ -d "$SRC/$1" ] || return 0
    want_item "$1" || return 0
    mkdir -p "$2"
    # the `lib` link of a 32-bit app points into this install: keep the live one
    _mxl=""; case "$1" in data|data_de) ns_test -L "$2/lib" && _mxl="--exclude=/lib" ;; esac
    # a cloud Mirror from before those files existed: the live modes are better than the ones a download gets
    [ "$DTYPE" = local ] || [ -f "$SRC/.tree/$1.modes.zst" ] || _mxl="$_mxl --no-perms"
    exec_ns "$RSYNC" -a --delete $_mxl "$SRC/$1/" "$2/" >/dev/null 2>&1 || { _mfail=1; audit "restore-mirror rsync failed $PKG ($1)"; }
    remap_restored "$1" "$2"
  }
  restore_one data     "/data/user/$U/$PKG"
  restore_one data_de  "/data/user_de/$U/$PKG"
  restore_one external "/data/media/$U/Android/data/$PKG"
  restore_one obb      "/data/media/$U/Android/obb/$PKG"
  restore_one media    "/data/media/$U/Android/media/$PKG"
  prog 90 framework "$PKG"; [ -f "$SRC/meta.json" ] && fwstate_apply "$SRC/meta.json"
  [ "$DTYPE" = local ] || rm -rf "$SRC"
  prog 97 framework "$PKG"
  [ "$_mfail" = 0 ] || { audit "restore-mirror completed with rsync errors $PKG"; finish false ERR_RESTORE; return; }
  want_ssaid && warn_mark WARN_SSAID_MISSING; audit "restore-mirror done $PKG"; notify restore_done "$PKG"
  finish true ERR_NONE
}

# ----------------------------------------------------------------------
# Selective restore: .items limits what is restored. Absent = everything. An explicitly empty list means
# nothing was picked, so it is refused: reading it as "everything" would overwrite the app.
restore_items() {
  [ "$(jget "$ARGS" '(.items | type) == "array" and (.items | length) == 0')" = true ] && {
    audit "restore refused: empty item list"; finish false ERR_RESTORE; return 1; }
  RITEMS="$(jget "$ARGS" '.items // [] | join(" ")')"; [ "$RITEMS" = null ] && RITEMS=""
  return 0
}
want_item() { [ -z "$RITEMS" ] && return 0; case " $RITEMS " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
items_hit() {   # <what the backup has>; none of the items asked for is there: that is not a restore, never a success
  [ -n "$RITEMS" ] || return 0
  for _it in $RITEMS; do case " $1 " in *" $_it "*) return 0 ;; esac; done
  audit "restore: none of [$RITEMS] in the backup of $PKG (has: $1)"; finish false ERR_NO_ITEMS; return 1; }
# An app that is not installed has nowhere to put its data: its APK comes along even when it was not picked.
apk_forced() {
  [ -n "$RITEMS" ] && ! fw pm path --user "$U" "$PKG" >/dev/null 2>&1 || return 0
  case " $RITEMS " in *" apk "*) : ;; *) RITEMS="apk $RITEMS" ;; esac; }
rel_item() { case "$1" in data/user/*) echo data ;; data/user_de/*) echo data_de ;; */Android/data/*) echo external ;; */Android/obb/*) echo obb ;; */Android/media/*) echo media ;; *) echo other ;; esac; }
# A test must never touch the app. Only a Full or Differential backup has one.
test_refused() {   # <mode>
  [ "$(jget "$ARGS" '.test')" = true ] || return 1
  audit "restore-test is not available for a $1"; finish false ERR_INVALID_ARGS; return 0; }
# Every APK the backup says it has must be there and decompress to the end: one split short, or cut, is another app.
apks_whole() {   # <backup dir> <manifest>; sets APK_BAD
  APK_BAD=""
  for _aw in $("$JQ" -r '.package.apk.files[]? // empty' "$2" 2>/dev/null); do
    case "$_aw" in */*) APK_BAD="$_aw"; return 1 ;; esac
    [ -s "$1/$_aw" ] || { APK_BAD="$_aw"; return 1; }
    case "$_aw" in
      *.age) dec_age "$1/$_aw" 2>/dev/null | "$ZSTD" -tq >/dev/null 2>&1 ;;
      *) "$ZSTD" -tq "$1/$_aw" >/dev/null 2>&1 ;; esac || { APK_BAD="$_aw"; return 1; }
  done; return 0; }
arc_tops() { [ "$1" = profiles ] && printf '%s %s' "ref/$PKG" "cur/$U/$PKG" || printf '%s' "$PKG"; }   # <item>; the folders its archive may hold
diff_base() {   # sets RMODE and RBASE; 1 = the Full it needs is gone
  RMODE="$("$JQ" -r '.mode // "full"' "$M")"; RBASE=""; [ "$RMODE" = differential ] || return 0
  _bn="$("$JQ" -r '.base // empty' "$M")"
  [ -n "$_bn" ] && [ -z "$(printf '%s' "$_bn" | tr -d 'A-Za-z0-9._-')" ] && RBASE="$(dirname "$REF")/$_bn"
  [ -n "$RBASE" ] && [ -f "$RBASE/manifest.json" ]; }
base_item_ok() {   # <item>; 0 = whole, or never in the base; 1 = $ARC_ERR
  ARC_BYTES=0
  _bw="$("$JQ" -r --arg t "$1" '.items[]|select(.type==$t)|.sha256 // empty' "$RBASE/manifest.json" 2>/dev/null | head -1)"
  _ba="$(ls "$RBASE/$1".tar* 2>/dev/null | grep -v '\.age$' | head -1)"
  if [ -z "$_ba" ] || [ ! -s "$_ba" ]; then [ -n "$_bw" ] || return 0; ARC_ERR=ERR_VERIFY; return 1; fi
  if [ -n "$_bw" ] && [ "$_bw" != "$(sha256sum "$_ba" 2>/dev/null | cut -d' ' -f1)" ]; then ARC_ERR=ERR_VERIFY; return 1; fi
  archive_safe "$_ba" none "$PKG"; }
# Everything a restore is about to read is checked BEFORE the first change (install, wipe), so a missing, damaged or
# unsafe archive never costs the live data. Uses REF, M, PW; sets RMODE and RBASE. A Differential stores only what
# changed since its Full base, so the base is checked too.
restore_preflight() {
  diff_base || { audit "restore: differential base missing for $PKG"; finish false ERR_NO_BASE; return 1; }
  if want_item apk; then apks_whole "$REF" "$M" || { audit "restore: apk missing or damaged $APK_BAD $PKG"; finish false ERR_VERIFY; return 1; }; fi
  room_reset
  n="$("$JQ" '.items | length' "$M")"; i=0
  while [ "$i" -lt "${n:-0}" ]; do
    typ="$("$JQ" -r ".items[$i].type" "$M")"; arc="$("$JQ" -r ".items[$i].archive // empty" "$M")"; want="$("$JQ" -r ".items[$i].sha256 // empty" "$M")"
    i=$((i+1))
    case "$typ" in data|data_de|external|obb|media|profiles) _wit="$typ" ;; login) _wit=data ;; *) continue ;; esac
    want_item "$_wit" && [ -n "$arc" ] || continue
    af="$REF/$arc"
    if [ ! -s "$af" ]; then
      [ "$typ" = profiles ] && continue   # optional: the system rebuilds them
      audit "restore: archive missing $arc $PKG"; finish false ERR_VERIFY; return 1
    fi
    if [ -n "$want" ] && [ "$want" != "$(sha256sum "$af" 2>/dev/null | cut -d' ' -f1)" ]; then
      audit "restore sha mismatch $arc"; finish false ERR_VERIFY; return 1; fi
    _renc=none; case "$arc" in *.age) _renc=age; [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return 1; } ;; esac
    archive_safe "$af" "$_renc" $(arc_tops "$typ") || { audit "restore refused archive $arc ($ARC_ERR)"; finish false "$ARC_ERR"; return 1; }
    case "$typ" in
      data) _rtg="/data/user/$U/$PKG" ;; data_de) _rtg="/data/user_de/$U/$PKG" ;; profiles|login) _rtg="" ;;
      external) _rtg="/data/media/$U/Android/data/$PKG" ;; *) _rtg="/data/media/$U/Android/$typ/$PKG" ;; esac
    room_add "$ARC_BYTES" "$_rtg"
    { [ -n "$RBASE" ] && [ "$typ" != profiles ]; } || continue
    base_item_ok "$typ" || { audit "restore: base archive of $typ missing, damaged or unsafe $PKG ($ARC_ERR)"; finish false "$ARC_ERR"; return 1; }
    room_add "$ARC_BYTES"
  done
  room_ok "/data/user/$U" || return 1
  return 0
}
restore() {
  [ "$(jget "$ARGS" '.mode')" = snapshot ] && { do_restore_snapshot; return; }
  [ "$(jget "$ARGS" '.mode')" = mirror ]   && { do_restore_mirror;   return; }
  REF="$(jget "$ARGS" '.ref')"
  ASSYS="$(jget "$ARGS" '.as_system')"; DATAONLY="$(jget "$ARGS" '.data_only')"
  [ -n "$REF" ] && [ -d "$REF" ] || { finish false ERR_NO_BACKUP; return; }
  M="$REF/manifest.json"
  [ -f "$M" ] || { finish false ERR_NO_MANIFEST; return; }
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  _enc=0; ls "$REF"/*.age >/dev/null 2>&1 && _enc=1
  # an encrypted-data backup keeps its real manifest in manifest.full.age; manifest.json is a
  # non-sensitive marker (no package/perms/items). Resolve the package from the path, decrypt the
  # full manifest with the passphrase, then read everything from the plaintext exactly as before.
  _encmani=0; [ -f "$REF/manifest.full.age" ] && _encmani=1
  restore_items || return
  # integrity: verify the marker before trusting it.
  if [ -f "$M.sha256" ]; then
    want="$(cat "$M.sha256")"; got="$(sha256sum "$M" | cut -d' ' -f1)"
    [ "$want" = "$got" ] || { finish false ERR_MANIFEST_SHA; return; }
  fi
  if [ "$_encmani" = 1 ]; then
    # package from the path (<backups_dir>/<pkg>/<TS_VC>); needed to find the stored passphrase
    PKG="$(basename "$(dirname "$REF")")"
    [ -z "$PW" ] && PW="$(default_pass "$PKG")"
    [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }
    crypto_available || { finish false ERR_CRYPTO_UNAVAIL; return; }
    _pm="$STATE/staging/manifest.$OPID"
    dec_age "$REF/manifest.full.age" > "$_pm" 2>/dev/null
    if [ ! -s "$_pm" ]; then
      # wrong default -> a batch may supply one shared passphrase; try it before giving up
      _bpw="$(jget "$ARGS" '.batch_password')"
      if [ -n "$_bpw" ]; then PW="$_bpw"; dec_age "$REF/manifest.full.age" > "$_pm" 2>/dev/null; fi
      [ -s "$_pm" ] || { rm -f "$_pm"; finish false ERR_CRYPTO_PASS; return; }
    fi
    # integrity of the decrypted manifest (sha of the plaintext, recorded at backup time)
    if [ -f "$REF/manifest.full.age.sha256" ]; then
      [ "$(cat "$REF/manifest.full.age.sha256")" = "$(sha256sum "$_pm" | cut -d' ' -f1)" ] \
        || { rm -f "$_pm"; finish false ERR_MANIFEST_SHA; return; }
    fi
    M="$_pm"   # read the real manifest from here on; the passphrase is already proven
  fi
  PKG="$("$JQ" -r '.package.name' "$M")"; U="$("$JQ" -r '.user_id // 0' "$M")"
  is_root_manager "$PKG" && { audit "refused root manager restore: $PKG"; finish false ERR_ROOT_MANAGER; return; }
  case "$U" in ""|*[!0-9]*) U=0 ;; esac
  # a schedule restores the backups of the user it is for: this one would write over somebody else's data
  _ou="$(jget "$ARGS" '.only_user // empty')"
  [ -z "$_ou" ] || [ "$_ou" = "$U" ] || { audit "restore refused: $REF belongs to user $U, not $_ou"; finish false ERR_BAD_REF; return; }
  valid_pkg "$PKG" || { finish false ERR_NO_PACKAGE; return; }
  # encrypted DATA archives need the passphrase. For an encrypted-manifest backup it is
  # already proven (the manifest decrypted above), so skip the re-check. For an older encrypted
  # backup with a plaintext manifest, resolve the stored default (the app's OWN pass.app.<pkg> if
  # set, else the global) and verify it up front so a wrong one prompts cleanly instead of failing
  # partway through. A wrong age scrypt passphrase decrypts to nothing.
  [ "$_enc" = 1 ] && [ -z "$PW" ] && PW="$(default_pass "$PKG")"
  if [ "$_enc" = 1 ] && [ "$_encmani" = 0 ]; then
    [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }           # nothing stored to try
    crypto_available || { finish false ERR_CRYPTO_UNAVAIL; return; }
    _vt="$(ls -S "$REF"/*.age 2>/dev/null | tail -n1)"
    if [ -n "$_vt" ] && [ -z "$(dec_age "$_vt" 2>/dev/null | head -c1)" ]; then
      # a batch restore may supply one shared password (for older backups made with a different
      # passphrase); try it before giving up, so a mixed batch completes with it entered once.
      _bpw="$(jget "$ARGS" '.batch_password')"
      if [ -n "$_bpw" ]; then _opw="$PW"; PW="$_bpw"
        [ -n "$(dec_age "$_vt" 2>/dev/null | head -c1)" ] || { PW="$_opw"; finish false ERR_CRYPTO_PASS; return; }
      else finish false ERR_CRYPTO_PASS; return; fi
    fi
  fi

  # restore-test: extract every archive into a temp dir under the state dir and report
  # whether each extracts cleanly and its sha256 matches the manifest. Touches no live
  # app dir (/data/data, /data/user_de, ...), no install, no force-stop. Temp removed.
  if [ "$(jget "$ARGS" '.test')" = true ]; then
    prog 5 testing "$PKG"; audit "restore-test start $PKG"
    TDIR="$STATE/staging/rtest.$OPID"; rm -rf "$TDIR"; mkdir -p "$TDIR"
    TERR=""; TTOTAL=0; TFAIL=0
    diff_base || { TFAIL=1; TERR=" base"; RBASE=""; }
    apks_whole "$REF" "$M" || { TFAIL=$((TFAIL+1)); TERR="$TERR apk:$APK_BAD"; }
    n="$("$JQ" '.items | length' "$M")"; i=0
    while [ "$i" -lt "${n:-0}" ]; do
      typ="$("$JQ" -r ".items[$i].type // empty" "$M")"
      arc="$("$JQ" -r ".items[$i].archive // empty" "$M")"
      want="$("$JQ" -r ".items[$i].sha256 // empty" "$M")"
      i=$((i+1))
      [ -n "$arc" ] || continue
      if [ -n "$RBASE" ] && [ "$typ" != profiles ] && ! base_item_ok "$typ"; then TFAIL=$((TFAIL+1)); TERR="$TERR base:$typ"; fi
      TTOTAL=$((TTOTAL+1)); af="$REF/$arc"
      [ -s "$af" ] || { TFAIL=$((TFAIL+1)); TERR="$TERR missing:$arc"; continue; }
      if [ -n "$want" ]; then
        got="$(sha256sum "$af" 2>/dev/null | cut -d' ' -f1)"
        [ "$got" = "$want" ] || { TFAIL=$((TFAIL+1)); TERR="$TERR sha:$arc"; continue; }
      fi
      sub="$TDIR/item$i"; mkdir -p "$sub"
      _tenc=none; echo "$arc" | grep -q '\.age$' && _tenc=age
      archive_safe "$af" "$_tenc" $(arc_tops "$typ") || { TFAIL=$((TFAIL+1)); TERR="$TERR unsafe:$arc"; continue; }
      if echo "$arc" | grep -q '\.age$'; then
        if [ -z "$PW" ]; then TFAIL=$((TFAIL+1)); TERR="$TERR nopass:$arc"; continue; fi
        dec_age "$af" | { case "$arc" in
            *.tar.gz*) "$GZIP" -dc ;; *.tar.lz4*) "$LZ4" -dqc ;;
            *.tar.zst*) "$ZSTD" -dqc ;; *) cat ;; esac; } | exec_ns "$TAR" $NAN -x -C "$sub" 2>/dev/null \
          || { TFAIL=$((TFAIL+1)); TERR="$TERR extract:$arc"; }
      else
        decomp "$af" | exec_ns "$TAR" $NAN -x -C "$sub" 2>/dev/null || { TFAIL=$((TFAIL+1)); TERR="$TERR extract:$arc"; }
      fi
    done
    rm -rf "$TDIR"
    TERR="$(printf '%s' "$TERR" | sed 's/^ *//')"
    audit "restore-test done $PKG ok=$([ "$TFAIL" = 0 ] && echo true || echo false) failed=$TFAIL"
    # in a batch, record the per-app result instead of writing the op's terminal state.
    if [ "${IN_BATCH:-0}" = 1 ]; then if [ "$TFAIL" -eq 0 ]; then LAST_OK=true; else LAST_OK=false; fi; return; fi
    "$JQ" -n --arg opid "$OPID" --arg pkg "$PKG" --argjson total "$TTOTAL" --argjson failed "$TFAIL" --arg errs "$TERR" \
      '{opid:$opid,percent:100,phase:"finished",done:true, ok:($failed==0),
        code:(if $failed==0 then "ERR_NONE" else "ERR_RESTORE_TEST" end),
        restore_test:true, package:$pkg, archives:$total, failed:$failed,
        errors:($errs|split(" ")|map(select(length>0)))}' | put_prog
    return
  fi

  # an uninstalled target can only be restored by (re)installing its APK first: the data
  # dirs do not exist yet, so data/obb/media have nowhere to land. Force the APK in even
  # if the selection omitted it; with no APK in the backup the app cannot be restored.
  APK_PRESENT=false; ls "$REF"/base*.apk.zst* >/dev/null 2>&1 && APK_PRESENT=true
  INSTALLED=false; fw pm path --user "$U" "$PKG" >/dev/null 2>&1 && INSTALLED=true
  if [ "$INSTALLED" = false ]; then
    [ "$APK_PRESENT" = true ] || { audit "restore: $PKG not installed and backup has no APK"; finish false ERR_INSTALL; return; }
    [ -n "$RITEMS" ] && case " $RITEMS " in *" apk "*) : ;; *) RITEMS="apk $RITEMS" ;; esac
  fi

  if [ "$ASSYS" != true ]; then
    _have="$("$JQ" -r '[.items[]?.type] | join(" ")' "$M" 2>/dev/null)"; [ "$APK_PRESENT" = true ] && _have="$_have apk"
    items_hit "$_have" || return
  fi

  prog 3 fetching "$PKG"; audit "restore start $PKG"; notify restore_start "$PKG"
  restore_preflight || return

  freeze "$PKG"

  # restore as a system app: mount the backed-up APK(s) in /system (no pm-install, so PMS
  # scans it as a real system app at next boot) and defer the data restore to that boot,
  # when the app finally has a uid and data dir. Encrypted data is not deferred (the
  # passphrase is not persisted): mount only, the user restores that data after the reboot.
  if [ "$ASSYS" = true ]; then
    prog 25 installing "$PKG"
    [ "$APK_PRESENT" = true ] || { finish false ERR_INSTALL; return; }
    _stage_new || { finish false ERR_INSTALL; return; }; _as="$STAGE_NEW"; _asbase=""; _assplits=""
    for af in "$REF"/base*.apk.zst* "$REF"/split_*.apk.zst*; do
      [ -e "$af" ] || continue
      outname="$(basename "$af" | sed 's/\.zst\(\.age\)\{0,1\}$//')"
      if echo "$af" | grep -q '\.age$'; then
        [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; _stage_free "$_as"; return; }
        dec_age "$af" | "$ZSTD" -dqc > "$_as/$outname" || { finish false ERR_INSTALL; _stage_free "$_as"; return; }
      else "$ZSTD" -dqc "$af" > "$_as/$outname" || { finish false ERR_INSTALL; _stage_free "$_as"; return; }; fi
      case "$outname" in base*) _asbase="$_as/$outname" ;; *) _assplits="$_assplits $_as/$outname" ;; esac
    done
    [ -n "$_asbase" ] || { finish false ERR_INSTALL; _stage_free "$_as"; return; }
    _spj="$(for s in $_assplits; do printf '%s\n' "$s"; done | "$JQ" -R -s 'split("\n")|map(select(length>0))')"
    _ispriv="$("$JQ" -r '.package.isPriv // false' "$M" 2>/dev/null)"
    _margs="$(printf '{"apk":"%s","splits":%s,"priv":%s,"package":"%s"}' "$_asbase" "$_spj" "$_ispriv" "$PKG" | base64 | tr -d '\n')"
    _mres="$(sh "$MODDIR/scripts/helper.sh" sysmount-apk "$_margs" 2>/dev/null)"
    _stage_free "$_as"
    if ! printf '%s' "$_mres" | grep -q '"ok":true'; then
      _mc="$(printf '%s' "$_mres" | "$JQ" -r '.code // "ERR_SYSMOUNT"' 2>/dev/null)"
      audit "restore-as-system mount failed $PKG: ${_mc:-ERR_SYSMOUNT}"; finish false "${_mc:-ERR_SYSMOUNT}"; return
    fi
    _enc="$("$JQ" -r '[.items[].encryption//"none"]|any(.!="none")' "$M" 2>/dev/null)"; _pd=false
    if [ "$_enc" != true ]; then
      mkdir -p "$STATE/pending_sysrestore"
      "$JQ" -nc --arg ref "$REF" --argjson user "$U" --arg pkg "$PKG" '{ref:$ref,user:$user,package:$pkg}' > "$STATE/pending_sysrestore/$PKG.json"
      _pd=true
    fi
    audit "restore-as-system mounted $PKG pending_data=$_pd"
    "$JQ" -nc --arg opid "$OPID" --arg pkg "$PKG" --argjson pd "$_pd" \
      '{opid:$opid,percent:100,phase:"finished",done:true,ok:true,code:"ERR_NONE",as_system:true,reboot_needed:true,pending_data:$pd,package:$pkg}' | put_prog
    return
  fi

  if [ "$DATAONLY" != true ]; then
  # install APKs (decompress to /data/local/tmp, never leave raw behind)
  prog 25 installing "$PKG"
  _stage_new || { finish false ERR_RESTORE; return; }; TMP="$STAGE_NEW"
  [ "${IN_BATCH:-0}" = 1 ] || verifier_off   # a batch turns it off once in the parent (see restore_batch)
  RINST="$("$JQ" -r '.package.installer // empty' "$M" 2>/dev/null)"
  SESSION=""; want_item apk && auto_own && SESSION="$(fw pm install-create $(pm_install_flags) $(installer_flag "$RINST") --user "$U" 2>/dev/null | sed -n 's/.*\[\([0-9]*\)\].*/\1/p')"
  if [ -n "$SESSION" ]; then
    for af in "$REF"/base*.apk.zst* "$REF"/split_*.apk.zst*; do
      [ -e "$af" ] || continue
      outname="$(basename "$af" | sed 's/\.zst\(\.age\)\{0,1\}$//')"
      if echo "$af" | grep -q '\.age$'; then
        [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; _stage_free "$TMP"; return; }
        dec_age "$af" | "$ZSTD" -dqc > "$TMP/$outname"
      else
        "$ZSTD" -dqc "$af" > "$TMP/$outname"
      fi || { apk_unstaged "$TMP"; return; }
      fw pm install-write "$SESSION" "${outname%.apk}" "$TMP/$outname" >/dev/null 2>&1
    done
    exec_ns restorecon -R "$TMP" 2>/dev/null
    CMT="$(fw pm install-commit "$SESSION" 2>&1 | cat)"
  fi
  _stage_free "$TMP"

  # verify the APK actually installed when it was part of this restore: a silent pm
  # failure (broken binder call, rejected session) must never be reported as success,
  # or data is restored into a package that is not there.
  if want_item apk && [ "$APK_PRESENT" = true ]; then
    if [ -z "$SESSION" ] || apk_refused || ! fw pm path --user "$U" "$PKG" >/dev/null 2>&1; then
      audit "restore: APK install failed for $PKG: $(printf '%s' "${CMT:-no session}" | tr '\n' ' ' | cut -c1-200)"
      finish false ERR_INSTALL; return
    fi
  fi
  fi   # end of the APK-install phase (skipped on a data-only boot-apply)

  # live owner of the freshly installed data dir (uid differs per device)
  wait_datadir "/data/user/$U/$PKG"
  [ -n "$SESSION" ] && freeze "$PKG"   # the install may have started it again
  live_owner
  # live SELinux context of the freshly installed dir: it carries THIS install's per-app
  # MCS categories (c<n>,...). restorecon only applies the base file_contexts label and
  # does not recompute the seapp_contexts categories on some ROMs, so the backup's stale
  # categories would persist and the app gets EACCES on its own data. Captured
  # BEFORE the wipe; /data/user and /data/user_de share the same per-app categories.
  LIVECTX="$(exec_ns ls -Zd "/data/user/$U/$PKG" 2>/dev/null | cut -d' ' -f1)"

  # restore each data item + remap ownership/context
  prog 55 extracting "$PKG"
  n="$("$JQ" '.items | length' "$M")"; i=0
  while [ "$i" -lt "${n:-0}" ]; do
    typ="$("$JQ" -r ".items[$i].type" "$M")"
    want_item "$typ" || { i=$((i+1)); continue; }   # selective restore
    arc="$("$JQ" -r ".items[$i].archive" "$M")"
    ctx="$("$JQ" -r ".items[$i].root_context // empty" "$M")"
    case "$typ" in
      data)     parent="/data/user/$U";                 target="/data/user/$U/$PKG" ;;
      data_de)  parent="/data/user_de/$U";            target="/data/user_de/$U/$PKG" ;;
      external) parent="/data/media/$U/Android/data"; target="/data/media/$U/Android/data/$PKG" ;;
      obb)      parent="/data/media/$U/Android/obb";  target="/data/media/$U/Android/obb/$PKG" ;;
      media)    parent="/data/media/$U/Android/media";target="/data/media/$U/Android/media/$PKG" ;;
      profiles) parent="/data/misc/profiles"; target="/data/misc/profiles" ;;   # 2 members (ref+cur); never wiped as a whole
      *) i=$((i+1)); continue ;;
    esac
    mkdir -p "$parent"
    af="$REF/$arc"
    [ -s "$af" ] || { i=$((i+1)); continue; }   # only optional profiles get here without a file (restore_preflight)
    # faithful restore: reproduce the backed-up state exactly (wipe then extract),
    # so files created after the backup do not linger. Extraction is checked; a
    # failure after the wipe is reported (never a silent success).
    # gate the passphrase BEFORE the destructive wipe, so a missing PW never loses live data
    _rage=no; echo "$arc" | grep -q '\.age$' && _rage=yes
    [ "$_rage" = yes ] && [ -z "$PW" ] && { finish false ERR_CRYPTO_PASS; return; }
    [ "$typ" = profiles ] || wipe_target "$target"   # profiles target is the shared dir; extract overwrites just its members
    if [ "$RMODE" = differential ] && [ -n "$RBASE" ] && [ "$typ" != profiles ]; then
      # Differential: extract the Full base's archive for this item first, then this diff on top.
      # GNU --listed-incremental=/dev/null = restore mode, so the diff's recorded deletions are applied
      # (files removed since the base disappear). Differential is plaintext, so no age branch here.
      _ba="$(ls "$RBASE/${typ}".tar* 2>/dev/null | grep -v '\.age$' | head -1)"
      if [ -n "$_ba" ] && [ -s "$_ba" ]; then
        decomp "$_ba" | exec_ns "$TAR" $TARX --listed-incremental=/dev/null -x -C "$parent" 2>/dev/null \
          || { audit "restore base extract failed $typ $PKG"; finish false ERR_RESTORE; return; }
      fi
      decomp "$af" | exec_ns "$TAR" $TARX --listed-incremental=/dev/null -x -C "$parent" 2>/dev/null
    elif [ "$_rage" = yes ]; then
      dec_age "$af" | { case "$arc" in
          *.tar.gz*) "$GZIP" -dc ;; *.tar.lz4*) "$LZ4" -dqc ;;
          *.tar.zst*) "$ZSTD" -dqc ;; *) cat ;; esac; } | exec_ns "$TAR" $TARX -x -C "$parent" 2>/dev/null
    else
      decomp "$af" | exec_ns "$TAR" $TARX -x -C "$parent" 2>/dev/null
    fi
    [ $? -eq 0 ] || { audit "restore extract failed $arc"; finish false ERR_RESTORE; return; }
    # Portability (universal restore): app-data ownership and SELinux context are
    # re-derived from the TARGET, never copied from the source. chown to the freshly
    # installed app's LIVE uid/gid (differs per device/user), and restorecon to re-derive
    # the context from this device's policy; the stored context carries the source's
    # per-install seinfo categories, which are wrong on another device/user and would stop
    # the app reading its own data. (The stored root context $ctx is kept in the manifest
    # for reference/audit only, not applied.)
    case "$typ" in
      profiles)
        # ref/<pkg> is system(1000):<app shared gid>; cur/<u>/<pkg> is the app uid. The
        # context (user_profile_data_file) carries no per-install category, so restorecon
        # re-derives it portably. ART ignores a profile it cannot trust, so this is safe.
        if [ "$LIVEU" != 0 ]; then
          _sgid=$(( LIVEU - U * 100000 + 40000 ))   # app shared gid = appId + 40000 (AID_SHARED_GID_START 50000 - AID_APP_START 10000)
          exec_ns chown -R "1000:$_sgid" "/data/misc/profiles/ref/$PKG" 2>/dev/null
          exec_ns chown -R "$LIVEU:$LIVEU" "/data/misc/profiles/cur/$U/$PKG" 2>/dev/null
        fi
        exec_ns restorecon -R "/data/misc/profiles/ref/$PKG" "/data/misc/profiles/cur/$U/$PKG" 2>/dev/null ;;
      *) remap_restored "$typ" "$target" ;;
    esac
    i=$((i+1))
  done

  # restore runtime permissions / appops / Doze / listener+accessibility grants / enabled
  # flag: shared helper so Full, Snapshot and Mirror restore identically.
  # install-source attribution is applied at install time via install-create -i (see
  # installer_flag); pm set-installer is rejected for uid 0, so nothing to do here.
  prog 90 framework "$PKG"
  fwstate_apply "$M"
  # deep install-source spoof (OPT-IN per-op): also forge initiatingPackageName +
  # packageSource in packages.xml so the app looks fully Play-installed. Reboot required.
  if want_item apk && [ "$(jget "$ARGS" '.deep_spoof')" = true ]; then
    DSP="$(cfg .spoof_installer_pkg)"; { [ -z "$DSP" ] || [ "$DSP" = null ]; } && DSP=com.android.vending
    deep_spoof_installer "$PKG" "$DSP" || true
  fi
  want_item apk && verify_install_source   # record/verify the live install source post-install
  # ssaid: OPT-IN only (.ssaid arg). Rewrites the device ANDROID_ID file; applies
  # after the next reboot (the settings provider caches it). Edit is validated by a
  # decode round-trip before the live file is overwritten; any failure leaves it untouched.
  SS="$("$JQ" -r '.permissions.ssaid // empty' "$M" 2>/dev/null)"
  # A single restore passes .ssaid=true (whole op); a batch restore passes .ssaid_pkgs, the apps
  # the user ticked for SSAID, so the device ID is applied per-app, not broadly.
  if want_ssaid; then
    case "$SS" in
      ''|null|*[!0-9a-fA-F]*) warn_mark WARN_SSAID_MISSING; audit "ssaid asked for, not in this backup $PKG" ;;
      *) if ssaid_restore "$PKG" "$U" "$SS"; then
           # Android holds the list in memory and writes it over ours if another app asks for its first ID: again at boot
           mkdir -p "$STATE/ssaid.pending"; printf '%s\n' "$SS" > "$STATE/ssaid.pending/$U.$PKG"; warn_mark WARN_SSAID_REBOOT
         else warn_mark WARN_SSAID_FAILED; fi ;;
    esac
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
  # its KeyStore keys and accounts, when the backup has them. LOGIN: ok = all back and proven, part = some are not, empty = none saved
  LOGIN=""; _lga="$("$JQ" -r '.items[]|select(.type=="login")|.archive // empty' "$M" 2>/dev/null | head -1)"
  if want_item data && [ -n "$_lga" ] && [ -s "$REF/$_lga" ] && login_wanted "$PKG"; then
    _lgd="$STATE/staging/login.$OPID"; ( umask 077; rm -rf "$_lgd"; mkdir -p "$_lgd" ); LOGIN=part
    dec_age "$REF/$_lga" | { case "$_lga" in *.tar.gz*) "$GZIP" -dc ;; *.tar.lz4*) "$LZ4" -dqc ;; *.tar.zst*) "$ZSTD" -dqc ;; *) cat ;; esac; } \
      | exec_ns "$TAR" $NAN -x -C "$_lgd" 2>/dev/null && login_put "$PKG" "$U" "$_lgd/$PKG" && LOGIN=ok
    rm -rf "$_lgd"
  fi
  # This app kept secrets (logins/tokens) behind an Android KeyStore key, and that key is not proven to be here.
  # The data was restored, but those secrets may not decrypt, so warn (not an error). If the
  # KeyStore/KeyMint backend changed since the backup (e.g. TrickyStore -> teesim), the old keys are
  # definitely dead: say so with the sharper, backend-aware warning.
  _rwarn=""; [ "$LOGIN" != part ] || _rwarn=WARN_KEYSTORE_SECRETS
  if [ "$LOGIN" != ok ] && [ "$("$JQ" -r '.summary.keystore_secrets // false' "$M" 2>/dev/null)" = true ]; then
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

# Import a backup from another app (Neo-Backup / DataBackup) and restore it through our pipeline.
do_import() {
  FROM="$(jget "$ARGS" '.from')"; REF="$(jget "$ARGS" '.ref')"; U="$(jget "$ARGS" '.user // 0')"; case "$U" in ""|*[!0-9]*) U=0 ;; esac
  case "$FROM" in neo) do_import_neo ;; databackup) do_import_databackup ;; *) finish false ERR_IMPORT_FROM ;; esac
}

# DataBackup (XayahSuSuSu) layout: <ref=apps/<pkg>/user_N>/ with apk (./base.apk, ./split_*.apk),
# user (data, entries <pkg>/...), user_de, data (external), obb and media, each one a .tar.zst,
# .tar.lz4 or .tar, and package_restore_config.json. No encryption.
db_arc() { for _dx in tar.zst tar.lz4 tar; do [ -f "$REF/$1.$_dx" ] && { echo "$REF/$1.$_dx"; return; }; done; }   # <item> -> its archive, empty if absent
do_import_databackup() {
  PKG="$(basename "$(dirname "$REF")")"
  [ -d "$REF" ] || { finish false ERR_NO_BACKUP; return; }
  valid_pkg "$PKG" || { finish false ERR_NO_PACKAGE; return; }
  is_root_manager "$PKG" && { audit "refused root manager import: $PKG"; finish false ERR_ROOT_MANAGER; return; }
  prog 5 fetching "$PKG"; audit "import-db start $PKG"; notify restore_start "$PKG"
  _dbn=0; room_reset
  for _a in apk user user_de data obb media; do   # all of them before the first change
    _af="$(db_arc "$_a")"; [ -n "$_af" ] || continue; _dbn=$((_dbn+1))
    case "$_a" in
      apk) _dt="" ;; user) _dt="/data/user/$U/$PKG" ;; user_de) _dt="/data/user_de/$U/$PKG" ;; *) _dt="/data/media/$U/Android/$_a/$PKG" ;; esac
    archive_safe "$_af" none ${_dt:+"$PKG"} && room_add "$ARC_BYTES" "$_dt" || { audit "import-db refused archive $_a $PKG ($ARC_ERR)"; finish false "$ARC_ERR"; return; }
  done
  [ "$_dbn" -gt 0 ] || { audit "import-db found no known archive in $REF"; finish false ERR_NO_BACKUP; return; }
  room_ok "/data/user/$U" || return
  freeze "$PKG"
  prog 30 installing "$PKG"
  _af="$(db_arc apk)"
  if [ -n "$_af" ]; then
    _stage_new || { finish false ERR_RESTORE; return; }; TMP="$STAGE_NEW"   # /data/local/tmp: pm (system_server) cannot read /data/adb under strict SELinux
    decomp "$_af" | exec_ns "$TAR" $NAN -x -C "$TMP" 2>/dev/null || { apk_unstaged "$TMP"; return; }
    verifier_off
    auto_own; SESSION="$(fw pm install-create $(pm_install_flags) $(installer_flag "") --user "$U" 2>/dev/null | sed -n 's/.*\[\([0-9]*\)\].*/\1/p')"
    if [ -n "$SESSION" ]; then
      for apk in "$TMP"/*.apk; do [ -e "$apk" ] || continue
        fw pm install-write "$SESSION" "$(basename "$apk" .apk)" "$apk" >/dev/null 2>&1; done
      exec_ns restorecon -R "$TMP" 2>/dev/null
      CMT="$(fw pm install-commit "$SESSION" 2>&1 | cat)"
    else CMT="no session"; fi
    _stage_free "$TMP"
  fi
  install_ok import-db || return
  wait_datadir "/data/user/$U/$PKG"
  [ -n "$SESSION" ] && freeze "$PKG"   # the install may have started it again
  live_owner
  LIVECTX="$(exec_ns ls -Zd "/data/user/$U/$PKG" 2>/dev/null | cut -d' ' -f1)"
  prog 60 extracting "$PKG"
  db_item() { # <item> <parent> <target> <type>
    f="$(db_arc "$1")"; [ -n "$f" ] || return 0
    wipe_target "$3"                                  # faithful: wipe then extract (migration)
    mkdir -p "$2"; decomp "$f" | exec_ns "$TAR" $TARX -x -C "$2" 2>/dev/null
    [ $? -eq 0 ] || { audit "import-db extract failed $1 $PKG"; finish false ERR_RESTORE; return 1; }
    remap_restored "$4" "$3"
  }
  db_item user    "/data/user/$U"                 "/data/user/$U/$PKG"              data     || return
  db_item user_de "/data/user_de/$U"            "/data/user_de/$U/$PKG"        data_de  || return
  db_item data    "/data/media/$U/Android/data" "/data/media/$U/Android/data/$PKG" external || return
  db_item obb     "/data/media/$U/Android/obb"  "/data/media/$U/Android/obb/$PKG"  obb      || return
  db_item media   "/data/media/$U/Android/media" "/data/media/$U/Android/media/$PKG" media    || return
  # runtime permissions + appops from package_restore_config.json
  prog 90 framework "$PKG"
  CFG="$REF/package_restore_config.json"
  if [ -f "$CFG" ]; then
    # recursive descent so it works regardless of where DataBackup nests the array
    "$JQ" -r '[.. | objects | select(.isGranted==true and (.name!=null))] | .[].name' "$CFG" 2>/dev/null | while IFS= read -r perm; do
      [ -n "$perm" ] && fw pm grant --user "$U" "$PKG" "$perm" >/dev/null 2>&1
    done
    # appops: mode int (0 allow,1 ignore,2 deny,3 default) -> name; op may be a name or code
    appops_reset "$CFG"
    "$JQ" -r '[.. | objects | select(.op!=null and .mode!=null)] | .[] | "\(.op)\t\(.mode)"' "$CFG" 2>/dev/null | while IFS="$(printf '\t')" read -r op mode; do
      case "$mode" in 0) m=allow ;; 1) m=ignore ;; 2) m=deny ;; 3) m=default ;; *) continue ;; esac
      [ -n "$op" ] && fw cmd appops set --user "$U" "$PKG" "$op" "$m" >/dev/null 2>&1
    done
  fi
  prog 97 framework "$PKG"; audit "import-db done $PKG"; notify restore_done "$PKG"
  finish true ERR_NONE
}

# Neo-Backup layout: <ref>.properties (JSON) + <ref>/ (data folder with base.apk/split_*.apk
# and <item>.tar.<zst|gz> where item = data|device_protected_files|external_files|obb_files|media_files).
do_import_neo() {
  PROP="$REF.properties"; [ -f "$PROP" ] || { finish false ERR_NO_MANIFEST; return; }
  PKG="$("$JQ" -r '.packageName' "$PROP")"
  valid_pkg "$PKG" || { finish false ERR_NO_PACKAGE; return; }
  is_root_manager "$PKG" && { audit "refused root manager import: $PKG"; finish false ERR_ROOT_MANAGER; return; }
  # The real encryption signal is the per-file .enc suffix, NOT metadata cipherType/iv:
  # recent Neo writes cipherType/iv even when a given backup's archives are left plain.
  ENC=no; ls "$REF"/*.enc >/dev/null 2>&1 && ENC=yes
  COMP="$("$JQ" -r '.compressionType // "zst"' "$PROP")"
  prog 5 fetching "$PKG"; audit "import-neo start $PKG"; notify restore_start "$PKG"
  # Neo AES-256-GCM (PBKDF2-HmacSHA256 iter 2020). Decryption is a real Java Cipher,
  # done by the dex helper (openssl enc has no proper GCM). Password via env (not argv).
  if [ "$ENC" = yes ]; then
    PASS="$(jget "$ARGS" '.password')"; [ "$PASS" = null ] && PASS=""
    SALT="$(jget "$ARGS" '.salt')"; { [ -z "$SALT" ] || [ "$SALT" = null ]; } && SALT="oandbackupx"
    IV="$("$JQ" -c '.iv' "$PROP" 2>/dev/null)"
    { [ -n "$PASS" ] && [ -f "$MODDIR/etc/vdbackup_helper.dex" ] && [ -n "$IV" ]; } \
      || { finish false ERR_IMPORT_ENCRYPTED; return; }
  fi
  # decrypt a Neo .enc archive to stdout-equivalent temp (plaintext = compressed tar)
  neo_decrypt_to() { # <enc-file> <out-file>  -> 0 on success
    VDB_NEO_PASS="$PASS" LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" \
      /system/bin ru.vd171.vdbackup.Helper neo-decrypt "$1" "$2" - "$SALT" "$IV" 2>/dev/null \
      | grep -q '"ok":true'
  }
  neo_item() { # <neo-archive-base> <dest-data-dir> <type> <check|apply>
    for ext in "tar.$COMP" tar.zst tar.gz tar; do
      f="$REF/$1.$ext"; src="$f"
      if [ -f "$f.enc" ]; then                       # encrypted archive: decrypt via dex (keeps the suffix, decomp reads it)
        src="$STATE/staging/neo.$OPID.$1.$ext"
        neo_decrypt_to "$f.enc" "$src" || { rm -f "$src"; audit "import-neo could not decrypt $1 $PKG"; finish false ERR_CRYPTO_PASS; return 1; }
      elif [ -f "$f" ]; then :                        # plain archive
      else continue; fi
      if [ "$4" = check ]; then
        archive_safe "$src" none; _erc=$?; [ "$src" != "$f" ] && rm -f "$src"; NEON=$((NEON+1)); room_add "$ARC_BYTES" "$2"
        [ "$_erc" -eq 0 ] || { audit "import-neo refused archive $1 $PKG ($ARC_ERR)"; finish false "$ARC_ERR"; return 1; }
        return 0
      fi
      wipe_target "$2"                                # faithful: wipe then extract (migration)
      mkdir -p "$2"                                    # Neo archives are ./-relative (dir contents)
      decomp "$src" | exec_ns "$TAR" $TARX -x -C "$2" 2>/dev/null
      _erc=$?
      [ "$src" != "$f" ] && rm -f "$src"
      [ "$_erc" -eq 0 ] || { audit "import-neo extract failed $1 $PKG"; finish false ERR_RESTORE; return 1; }
      remap_restored "$3" "$2"
      return 0
    done
    for f in "$REF/$1".tar*; do   # there, but in a format this import does not read: say so, never skip it quietly
      [ -e "$f" ] && { audit "import-neo unknown archive format $f"; finish false ERR_VERIFY; return 1; }
    done
    return 0
  }
  neo_items() {
    neo_item data                   "/data/user/$U/$PKG"                 data     "$1" || return 1
    neo_item device_protected_files "/data/user_de/$U/$PKG"              data_de  "$1" || return 1
    neo_item external_files         "/data/media/$U/Android/data/$PKG"   external "$1" || return 1
    neo_item obb_files              "/data/media/$U/Android/obb/$PKG"    obb      "$1" || return 1
    neo_item media_files            "/data/media/$U/Android/media/$PKG"  media    "$1" || return 1
  }
  NEON=0; room_reset
  neo_items check || return   # all of them before the first change
  # the APKs too: staged (pm reads neither /data/adb nor every shared folder) and decrypted now, so a wrong password or a
  # damaged split stops here
  _stage_new || { finish false ERR_RESTORE; return; }; APKTMP="$STAGE_NEW"; _neoapk=""
  for apk in "$REF"/base*.apk "$REF"/split_*.apk "$REF"/base*.apk.enc "$REF"/split_*.apk.enc; do
    [ -e "$apk" ] || continue
    src="$APKTMP/$(basename "${apk%.enc}")"
    case "$apk" in
      *.enc) neo_decrypt_to "$apk" "$src" || { audit "import-neo could not decrypt ${apk##*/} $PKG"; finish false ERR_CRYPTO_PASS; return; } ;;
      *) cp "$apk" "$src" 2>/dev/null || { audit "import-neo could not stage ${apk##*/} $PKG"; finish false ERR_INSTALL; return; } ;;
    esac
    case "${src##*/}" in base*) _neoapk=1 ;; esac
  done
  [ "$NEON" -gt 0 ] || [ -n "$_neoapk" ] || { audit "import-neo found nothing to import in $REF"; finish false ERR_NO_BACKUP; return; }
  room_ok "/data/user/$U" || return
  freeze "$PKG"
  # install APKs if the backup carries them (data-only Neo backups have none)
  prog 30 installing "$PKG"
  if [ -n "$_neoapk" ]; then
    verifier_off
    auto_own; SESSION="$(fw pm install-create $(pm_install_flags) $(installer_flag "") --user "$U" 2>/dev/null | sed -n 's/.*\[\([0-9]*\)\].*/\1/p')"
    if [ -n "$SESSION" ]; then
      exec_ns restorecon -R "$APKTMP" 2>/dev/null
      for src in "$APKTMP"/*.apk; do fw pm install-write "$SESSION" "$(basename "${src%.apk}")" "$src" >/dev/null 2>&1; done
      CMT="$(fw pm install-commit "$SESSION" 2>&1 | cat)"
    else CMT="no session"; fi
  fi
  _stage_free "$APKTMP"
  install_ok import-neo || return
  wait_datadir "/data/user/$U/$PKG"
  [ -n "$SESSION" ] && freeze "$PKG"   # the install may have started it again
  live_owner
  LIVECTX="$(exec_ns ls -Zd "/data/user/$U/$PKG" 2>/dev/null | cut -d' ' -f1)"
  prog 60 extracting "$PKG"
  neo_items apply || return
  # runtime permissions from Neo's properties (array of permission name strings)
  prog 90 framework "$PKG"
  "$JQ" -r '(.permissions // [])[]' "$PROP" 2>/dev/null | while IFS= read -r perm; do
    perm="$(printf '%s' "$perm" | tr -d ' ')"
    case "$perm" in android.permission.*|*.permission.*) fw pm grant --user "$U" "$PKG" "$perm" >/dev/null 2>&1 ;; esac
  done
  prog 97 framework "$PKG"; audit "import-neo done $PKG"; notify restore_done "$PKG"
  finish true ERR_NONE
}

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
  _stg="$STATE/staging/sqx.$OPID"; mkdir -p "$_stg"
  # the -wal/-shm too: in WAL mode the newest rows live there
  _copy() { for _cs in '' -wal -shm; do exec_ns cp "$1$_cs" "$_stg/" 2>/dev/null; done; }
  _jexport() {  # <db> <sql> <outfile>
    [ -f "$1" ] || return 0
    "$SQLITE" -readonly -json "$1" "$2" > "$3" 2>/dev/null || { "$SQLITE" -json "$1" "$2" > "$3" 2>/dev/null; }
    [ -s "$3" ] || { rm -f "$3"; return 0; }
    # sidecars hold plaintext message bodies/contacts: encrypt them too when the
    # backup is encrypted, so the portable copy never leaks what the archive protects.
    # If encryption fails, DROP the plaintext (never leak) rather than leave it behind.
    if use_special_age; then
      if enc_age "$3.age" < "$3"; then rm -f "$3"
      else rm -f "$3" "$3.age"; audit "portable sidecar encryption failed, dropped ${3##*/}"; fi
    fi
  }
  case "$_cat" in
    messages)
      _db="/data/user/${U:-0}/com.android.providers.telephony/databases/mmssms.db"
      ns_test -f "$_db" && { _copy "$_db"; _jexport "$_stg/mmssms.db" \
        "SELECT _id,thread_id,address,person,date,date_sent,protocol,read,status,type,subject,body,service_center FROM sms ORDER BY date;" \
        "$_ed/sms.json"; } ;;
    rcs)
      # Google Messages (Bugle): bugle_db holds RCS + the app's SMS/MMS, told apart by message_protocol.
      # WAL mode -> copy the -wal/-shm too so recent messages are included. Timestamps are Bugle epoch
      # (microseconds). Body text lives in `parts`, sender in `participants`.
      _db="/data/user/${U:-0}/com.google.android.apps.messaging/databases/bugle_db"
      ns_test -f "$_db" && { _copy "$_db"; _jexport "$_stg/bugle_db" \
        "SELECT m._id,m.conversation_id,m.message_protocol,CASE m.message_protocol WHEN 3 THEN 'RCS' WHEN 0 THEN 'SMS/MMS' ELSE 'other('||m.message_protocol||')' END AS kind,m.sent_timestamp,m.received_timestamp,m.read,(SELECT send_destination FROM participants WHERE _id=m.sender_id) AS sender,(SELECT group_concat(text,char(10)) FROM parts WHERE message_id=m._id AND text IS NOT NULL AND text<>'') AS text FROM messages m ORDER BY COALESCE(NULLIF(m.received_timestamp,0),m.sent_timestamp);" \
        "$_ed/rcs.json"; } ;;
    contacts)
      _cl="/data/user/${U:-0}/com.android.providers.contacts/databases/calllog.db"
      ns_test -f "$_cl" && { _copy "$_cl"; _jexport "$_stg/calllog.db" \
        "SELECT _id,number,date,duration,type,name,countryiso,geocoded_location FROM calls ORDER BY date;" \
        "$_ed/calls.json"; }
      _cc="/data/user/${U:-0}/com.android.providers.contacts/databases/contacts2.db"
      ns_test -f "$_cc" && { _copy "$_cc"; _jexport "$_stg/contacts2.db" \
        "SELECT rc._id AS contact_id, (SELECT d1.data1 FROM data d1 WHERE d1.raw_contact_id=rc._id AND d1.mimetype_id=(SELECT _id FROM mimetypes WHERE mimetype='vnd.android.cursor.item/name') LIMIT 1) AS name, (SELECT group_concat(d2.data1,';') FROM data d2 WHERE d2.raw_contact_id=rc._id AND d2.mimetype_id=(SELECT _id FROM mimetypes WHERE mimetype='vnd.android.cursor.item/phone_v2')) AS phones, (SELECT group_concat(d3.data1,';') FROM data d3 WHERE d3.raw_contact_id=rc._id AND d3.mimetype_id=(SELECT _id FROM mimetypes WHERE mimetype='vnd.android.cursor.item/email_v2')) AS emails FROM raw_contacts rc WHERE rc.deleted=0;" \
        "$_ed/contacts.json"; } ;;
    calendar)
      _cdb="/data/user/${U:-0}/com.android.providers.calendar/databases/calendar.db"
      ns_test -f "$_cdb" && { _copy "$_cdb"; _jexport "$_stg/calendar.db" \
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
sget() { fw /system/bin/settings "$@" </dev/null; }   # its input must not be a file under /data/adb: Android then refuses the whole call
# encrypt a settings sidecar in place when the backup is encrypted; drop the
# plaintext (never leak) if encryption fails. Mirrors special_export's _jexport.
enc_sidecar() {   # <plaintext-file>
  use_special_age || return 0
  if enc_age "$1.age" < "$1"; then rm -f "$1"
  else rm -f "$1" "$1.age"; audit "settings sidecar encryption failed ${1##*/}"; fi
}
special_dns_export() {   # private DNS (mode + specifier) -> dns.json, no raw archive
  _m="$(sget get global private_dns_mode 2>/dev/null)"; case "$_m" in null) _m="" ;; esac
  _s="$(sget get global private_dns_specifier 2>/dev/null)"; case "$_s" in null) _s="" ;; esac
  "$JQ" -n --arg mode "$_m" --arg specifier "$_s" '{mode:$mode,specifier:$specifier}' > "$DEST/dns.json" || return 0
  enc_sidecar "$DEST/dns.json"
  emit_special_settings dns '["dns.json"]'
}
special_sys_export() {   # full system/global/secure settings dump (opt-in, sensitive)
  _files='[]'
  for _ns in system global secure; do
    sget list "$_ns" > "$DEST/settings_$_ns.txt" 2>/dev/null
    if [ -s "$DEST/settings_$_ns.txt" ]; then
      enc_sidecar "$DEST/settings_$_ns.txt"
      _files="$(printf '%s' "$_files" | "$JQ" --arg f "settings_$_ns.txt" '. + [$f]')"
    else rm -f "$DEST/settings_$_ns.txt"; fi
  done
  emit_special_settings system_settings "$_files"
}
# read a settings sidecar (decrypting when the item is encrypted) to stdout
special_sidecar_cat() {   # <basename-without-age> <enc>
  if [ "$2" = age-scrypt ]; then dec_age "$REF/$1.age"
  else cat "$REF/$1" 2>/dev/null; fi
}
special_dns_restore() {   # <enc>; put mode+specifier back (idempotent), audit old->new
  _tmp="$STATE/staging/dns.$OPID.json"
  special_sidecar_cat dns.json "$1" > "$_tmp" 2>/dev/null
  [ -s "$_tmp" ] || { rm -f "$_tmp"; return 0; }
  _m="$("$JQ" -r '.mode // empty' "$_tmp" 2>/dev/null)"
  _s="$("$JQ" -r '.specifier // empty' "$_tmp" 2>/dev/null)"
  _om="$(sget get global private_dns_mode 2>/dev/null)"; _os="$(sget get global private_dns_specifier 2>/dev/null)"
  { [ -n "$_m" ] && [ "$_m" != null ]; } && sget put global private_dns_mode "$_m" >/dev/null 2>&1
  { [ -n "$_s" ] && [ "$_s" != null ]; } && sget put global private_dns_specifier "$_s" >/dev/null 2>&1
  audit "dns-restore mode=${_om}->${_m} specifier=${_os}->${_s}"
  rm -f "$_tmp"
}
# What belongs to this device or to its setup, not to the user's choices: another device's value would change its identity,
# reopen USB debugging or turn the app verifier into something no stock device has.
sys_key_own() { case "$1" in
  android_id|bluetooth_address|bluetooth_addr_valid|boot_count|Phenotype*|*_boot_count|device_provisioned|user_setup_complete) return 0 ;;
  adb_enabled|adb_wifi_enabled|package_verifier_*|verifier_*|private_dns_mode|private_dns_specifier) return 0 ;; esac; return 1; }
special_sys_restore() {   # <enc>; puts back every setting that differs; 1 = Android took none of them
  _sbad=0; _sput=0
  for _ns in system global secure; do
    _tmp="$STATE/staging/set.$OPID.$_ns"
    special_sidecar_cat "settings_$_ns.txt" "$1" > "$_tmp" 2>/dev/null
    [ -s "$_tmp" ] || { rm -f "$_tmp"; continue; }
    # what is already equal stays out: a call per setting takes minutes on a slow device
    sget list "$_ns" 2>/dev/null | cat > "$_tmp.now"
    grep -vxF -f "$_tmp.now" "$_tmp" | grep -E '^[A-Za-z0-9_.:/-]+=' > "$_tmp.put"
    while IFS= read -r _ln <&3; do
      _k="${_ln%%=*}"; _v="${_ln#*=}"; { sys_key_own "$_k" || [ "$_v" = null ]; } && continue
      if sget put "$_ns" "$_k" "$_v" >/dev/null 2>&1; then _sput=$((_sput+1)); audit "system_settings put $_ns $_k"
      else _sbad=$((_sbad+1)); audit "system_settings refused $_ns $_k"; fi
    done 3< "$_tmp.put"
    rm -f "$_tmp" "$_tmp.now" "$_tmp.put"
  done
  audit "system_settings: $_sput changed, $_sbad refused by Android"
  [ "$_sput" -gt 0 ] || [ "$_sbad" = 0 ]
}

do_special_backup() {
  U="$(jget "$ARGS" '.user // 0')"; case "$U" in ""|*[!0-9]*) U=0 ;; esac   # per-user providers (SMS/contacts/calendar/wallpaper); wifi/bluetooth are device-level
  CATS="$(jget "$ARGS" '.categories | join(" ")')"; { [ -z "$CATS" ] || [ "$CATS" = null ]; } && { finish false ERR_NO_CATEGORY; return; }
  COMP="$(jget "$ARGS" '.compression')"; { [ -z "$COMP" ] || [ "$COMP" = null ]; } && COMP="$(cfg .compression)"; [ -n "$COMP" ] || COMP="zstd:10"
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  PORTABLE="$(jget "$ARGS" '.portable')"   # also emit openable JSON sidecars (default on)
  # system_settings is opt-in + sensitive (it overwrites device settings on restore),
  # gated by an explicit .system_settings flag exactly like ssaid; default OFF.
  SYSSET="$(jget "$ARGS" '.system_settings')"
  ENCDATA="$(jget "$ARGS" '.encrypt_data')"; [ "$ENCDATA" = null ] && ENCDATA="$(cfg .encrypt_data)"
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then PW="$(default_pass special)"; fi
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then finish false ERR_CRYPTO_PASS; return; fi   # never fall back to plaintext
  use_special_age() { [ -n "$PW" ]; }
  if use_special_age && ! crypto_available; then finish false ERR_CRYPTO_UNAVAIL; return; fi
  prog 2 preparing "special"; audit "special-backup start $CATS"; notify backup_start "special"
  # Destination: a configured local-dir destination (e.g. an SD card) writes the special backups
  # THERE, directly, so they do not fill internal storage; the default local destination keeps the
  # internal path (unchanged). Cloud destinations are not supported for special backups yet. Same
  # storage allowlist as a full backup's local dest (safe_local_dest: CE/removable only, rejects ..).
  resolve_dest; TS="$(date -u +%Y%m%dT%H%M%SZ)"
  if [ "$DTYPE" = local ] && [ -n "$DPATH" ] && [ "$DPATH" != "$(backups_dir "$U")" ]; then
    safe_local_dest "$DPATH" || { finish false ERR_DEST_UNSAFE; return; }
    BK="$DPATH/vdbackup/.special"; DEST="$BK/$TS"
  elif [ "$DTYPE" = local ]; then
    BK="$(backups_dir "$U")/.special"; DEST="$BK/$TS"; media_own "$(backups_dir "$U")"; media_own "$BK"
  else
    finish false ERR_DEST_INCOMPAT; return
  fi
  [ -e "$DEST" ] && { audit "backup folder already there: $DEST"; finish false ERR_BACKUP; return; }
  dest_ready "$DEST" || { audit "special-backup: destination not available $BK"; finish false ERR_DEST_AUTH; return; }
  media_own "${BK%/*}"; media_own "$BK"
  fail_drops "$DEST"
  IFILE="$DEST/.items.jsonl"; : > "$IFILE"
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
      dns)             special_dns_export ;;
      system_settings) if [ "$SYSSET" = true ]; then special_sys_export
                       else audit "special-backup skip system_settings (not opted in)"; fi ;;
      *)
        idx=0
        special_paths "$cat" | while IFS= read -r src; do
          [ -e "$src" ] || continue
          idx=$((idx+1))
          parent="$(dirname "$src")"; base="$(basename "$src")"
          ctx="$(ls -Zd "$src" 2>/dev/null | cut -d' ' -f1)"
          ext="$(comp_ext "$COMP")"; arc="$cat.$idx.$ext"; use_special_age && arc="$arc.age"
          # same completeness checks as archive_dir: a fatal tar exit (>1) via the .trc sentinel,
          # then the written archive must read back as a complete tar. A failure marks the whole
          # backup failed (.sfail; this loop is a subshell) instead of silently dropping the path.
          rm -f "$DEST/.trc"; _sok=true
          if use_special_age; then
            { exec_ns "$TAR" $TARC -C "$parent" -c "$base" 2>/dev/null || { _tc=$?; [ "$_tc" -gt 1 ] && echo "$_tc" > "$DEST/.trc"; }; } | comp "$COMP" | enc_age "$DEST/$arc" \
              && dec_age "$DEST/$arc" 2>/dev/null | { case "$COMP" in gzip) "$GZIP" -dc ;; lz4) "$LZ4" -dqc ;; none) cat ;; *) "$ZSTD" -dqc ;; esac; } | exec_ns "$TAR" -t >/dev/null 2>&1 || _sok=false
          else
            { exec_ns "$TAR" $TARC -C "$parent" -c "$base" 2>/dev/null || { _tc=$?; [ "$_tc" -gt 1 ] && echo "$_tc" > "$DEST/.trc"; }; } | comp "$COMP" > "$DEST/$arc" \
              && decomp "$DEST/$arc" | exec_ns "$TAR" -t >/dev/null 2>&1 || _sok=false
          fi
          if [ "$_sok" != true ] || [ -f "$DEST/.trc" ]; then
            audit "special archive failed $cat:$src"; rm -f "$DEST/$arc" "$DEST/.trc"; : > "$DEST/.sfail"; continue
          fi
          sha="$(sha256sum "$DEST/$arc" 2>/dev/null | cut -d' ' -f1)"
          emit_special "$cat" "$arc" "$src" "$ctx" "$sha"
        done
        [ "$PORTABLE" != false ] && special_export "$cat" "$DEST" ;;
    esac
    # a selected category that produced nothing (no provider path on this device, or every
    # archive failed) is a failed backup, not an empty success.
    if [ "$cat" != system_settings ] || [ "$SYSSET" = true ]; then
      "$JQ" -e --arg c "$cat" 'select(.category == $c)' "$IFILE" >/dev/null 2>&1 \
        || { audit "special-backup: nothing backed up for $cat"; : > "$DEST/.sfail"; }
    fi
    done_c=$((done_c+1)); prog $(( 10 + done_c * 80 / nc )) archiving "$cat"
  done
  if [ -f "$DEST/.sfail" ]; then
    case "$DEST" in "$BK"/?*) rm -rf "$DEST" ;; esac
    finish false ERR_BACKUP; return
  fi
  prog 92 manifest "special"
  FP="$(getprop ro.build.fingerprint)"; SDK="$(getprop ro.build.version.sdk)"; SEL="$(getenforce 2>/dev/null | tr 'A-Z' 'a-z')"
  "$JQ" -n --arg producer "VDBackup $(sed -n 's/^version=//p' "$MODDIR/module.prop")" \
    --arg created "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson epoch "$(date +%s)" \
    --arg fp "$FP" --argjson sdk "${SDK:-0}" --arg abi "$abi" --arg sel "${SEL:-unknown}" \
    --arg cats "$CATS" --argjson user "$U" --slurpfile items "$IFILE" \
    '{format_version:1, kind:"special", user:$user, producer:$producer, created_at:$created, created_epoch:$epoch,
      device:{fingerprint:$fp, sdk:$sdk, abi:$abi, selinux:$sel},
      categories:($cats|split(" ")), items:$items}' > "$DEST/manifest.json"
  rm -f "$IFILE"
  sha256sum "$DEST/manifest.json" | cut -d' ' -f1 > "$DEST/manifest.json.sha256"
  media_own -R "$DEST"
  [ -s "$DEST/manifest.json" ] || { finish false ERR_BACKUP_INCOMPLETE; return; }
  # seal the metadata when encrypted, like the Full app backup, the list shows the categories
  # from the device-key stub; an attacker with the files reads neither manifest nor stub.
  if use_special_age; then
    seal_meta "$DEST" '{format_version, created_at, encrypted:true, kind, categories:(.categories // [])}' || { finish false ERR_META_ENC; return; }
    cp "$MODDIR/etc/RECOVERY.md" "$DEST/RECOVERY.md" 2>/dev/null; media_own -R "$DEST"
  fi
  BK_FAIL=""
  audit "special-backup done $CATS -> $DEST"; notify backup_done "special"
  finish true ERR_NONE
}

# A special backup lives at <root>/.special/<TS>, internal or on a local-dir destination: same storage
# allowlist as a full backup's local dest. What a restore may overwrite is decided separately, by
# special_candidates (only paths the category owns), never by the ref or the manifest.
special_ref_ok() {   # <ref>
  case "$1" in *"/.special/"*) safe_local_dest "$1" ;; *) return 1 ;; esac; }
# The user a special backup belongs to: recorded in the manifest, else encoded in an internal path, else
# (an older backup on a card) the one the caller names.
special_user() {   # <ref> <manifest>
  _su="$("$JQ" -r '.user // empty' "$2" 2>/dev/null)"
  [ -n "$_su" ] || _su="$(printf '%s' "$1" | sed -n 's#^/data/media/\([0-9][0-9]*\)/VDBackup/.*#\1#p')"
  [ -n "$_su" ] || _su="$(jget "$ARGS" '.user // 0')"
  case "$_su" in ''|*[!0-9]*) _su=0 ;; esac; printf '%s' "$_su"; }
do_special_restore() {
  REF="$(jget "$ARGS" '.ref')"
  special_ref_ok "$REF" || { finish false ERR_BAD_REF; return; }
  M="$REF/manifest.json"; [ -f "$M" ] || { finish false ERR_NO_BACKUP; return; }
  if [ -f "$M.sha256" ]; then   # manifest lives on user-writable /sdcard: reject a tampered one before trusting source_path for rm -rf (same check main/path restore do)
    want="$(cat "$M.sha256")"; got="$(sha256sum "$M" | cut -d' ' -f1)"
    [ "$want" = "$got" ] || { finish false ERR_MANIFEST_SHA; return; }
  fi
  [ "$(jget "$ARGS" '.confirm')" = true ] || { finish false ERR_CONFIRM; return; }   # heavy-friction gate
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  # encrypted-manifest -> decrypt the real manifest with the passphrase before reading its fields
  if [ -f "$REF/manifest.full.age" ]; then
    [ -n "$PW" ] || PW="$(default_pass special)"
    [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }
    crypto_available || { finish false ERR_CRYPTO_UNAVAIL; return; }
    _pm="$STATE/staging/mani.$OPID"; reveal_mani "$REF" "$_pm"; _rr=$?
    [ "$_rr" = 1 ] && { finish false ERR_CRYPTO_PASS; return; }
    [ "$_rr" = 2 ] && { finish false ERR_MANIFEST_SHA; return; }
    M="$_pm"
  fi
  if "$JQ" -e '[.items[]?|select(.encryption=="age-scrypt")]|length>0' "$M" >/dev/null 2>&1 && [ -z "$PW" ]; then
    finish false ERR_CRYPTO_PASS; return; fi
  if "$JQ" -e '[.items[]?|select(.encryption=="age-scrypt")]|length>0' "$M" >/dev/null 2>&1 && ! crypto_available; then
    finish false ERR_CRYPTO_UNAVAIL; return; fi
  U="$(special_user "$REF" "$M")"
  [ -n "$PW" ] || PW="$(default_pass special)"
  [ "$(jget "$ARGS" '(.categories | type) == "array" and (.categories | length) == 0')" = true ] && { finish false ERR_NO_CATEGORY; return; }   # nothing picked is not "all"
  WANTC="$(jget "$ARGS" '.categories | join(" ")')"; [ "$WANTC" = null ] && WANTC=""
  want_cat() { [ -z "$WANTC" ] && return 0; case " $WANTC " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
  SYSSET="$(jget "$ARGS" '.system_settings')"
  prog 5 preparing "special"; audit "special-restore start $REF"; notify restore_start "special"
  # Raw (path-based) categories restore with REPLACE semantics: the provider dir is
  # wiped then re-extracted, so a re-restore never merges or duplicates rows. The
  # settings categories (dns/system_settings) re-apply with idempotent `settings put`.
  # Two passes: every archive picked is checked before the first one is applied.
  n="$("$JQ" '.items | length' "$M")"; _appl=0; room_reset
  for _spass in check apply; do i=0
  [ "$_spass" = check ] || room_ok /data/misc || return
  while [ "$i" -lt "${n:-0}" ]; do
    cat="$("$JQ" -r ".items[$i].category // empty" "$M")"
    kind="$("$JQ" -r ".items[$i].kind // \"path\"" "$M")"
    arc="$("$JQ" -r ".items[$i].archive // empty" "$M")"
    src="$("$JQ" -r ".items[$i].source_path // empty" "$M")"
    enc="$("$JQ" -r ".items[$i].encryption // \"none\"" "$M")"
    i=$((i+1))
    if [ "$kind" = settings ]; then
      want_cat "$cat" || continue
      if [ "$_spass" = check ]; then
        case "$cat" in dns) special_sidecar_cat dns.json "$enc" 2>/dev/null | "$JQ" -e 'type == "object"' >/dev/null 2>&1 \
          || { audit "special-restore: dns.json missing or damaged"; finish false ERR_VERIFY; return; } ;; esac
        continue; fi
      prog $(( 10 + i * 80 / (n>0?n:1) )) applying "$cat"
      case "$cat" in
        dns)             special_dns_restore "$enc"; _appl=$((_appl+1)) ;;
        system_settings) if [ "$SYSSET" = true ]; then special_sys_restore "$enc" && _appl=$((_appl+1))
                         else audit "special-restore skip system_settings (not opted in)"; fi ;;
      esac
      continue
    fi
    { [ -z "$arc" ] || [ -z "$src" ]; } && continue
    want_cat "$cat" || continue
    case "$src" in *..*) audit "special-restore skip traversal $src"; continue ;; /data/*) : ;; *) audit "special-restore skip unsafe path $src"; continue ;; esac
    # the manifest sits on /sdcard: only restore into a path this category owns
    special_candidates "$cat" | grep -qxF "$src" || { audit "special-restore skip foreign path $cat:$src"; continue; }
    parent="$(dirname "$src")"; base="$(basename "$src")"
    if [ "$_spass" = check ]; then
    # integrity + anti-traversal BEFORE the destructive wipe (same order as restore())
    want="$("$JQ" -r ".items[$((i-1))].sha256 // empty" "$M")"
    if [ -n "$want" ]; then
      got="$(sha256sum "$REF/$arc" 2>/dev/null | cut -d' ' -f1)"
      [ "$want" = "$got" ] || { audit "special-restore sha mismatch $cat:$arc"; finish false ERR_VERIFY; return; }
    fi
    _senc=none; [ "$enc" = age-scrypt ] && _senc=age
    archive_safe "$REF/$arc" "$_senc" "$base" || { audit "special-restore unsafe archive $cat:$arc"; finish false "$ARC_ERR"; return; }
    room_add "$ARC_BYTES" "$src"; continue; fi
    prog $(( 10 + i * 80 / (n>0?n:1) )) extracting "$cat"
    exec_ns rm -rf "$src" 2>/dev/null
    mkdir -p "$parent"
    # the encrypted archive must be decompressed from the dec_age STREAM (stdin): `decomp "$arc"`
    # reads a bare relative name from cwd (nonexistent) and ignores the pipe, extracting nothing
    # after the wipe. Decompress by $arc's suffix off stdin (same inline codec as path/adb restore).
    if [ "$enc" = age-scrypt ]; then dec_age "$REF/$arc" | { case "$arc" in
        *.tar.gz*) "$GZIP" -dc ;; *.tar.lz4*) "$LZ4" -dqc ;;
        *.tar.zst*) "$ZSTD" -dqc ;; *) cat ;; esac; } | exec_ns "$TAR" $TARX -x -C "$parent" 2>/dev/null
    else decomp "$REF/$arc" | exec_ns "$TAR" $TARX -x -C "$parent" 2>/dev/null; fi
    [ $? -eq 0 ] || { audit "special-restore extract failed $cat:$arc"; finish false ERR_RESTORE; return; }
    exec_ns restorecon -R "$src" 2>/dev/null; _appl=$((_appl+1))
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
  rm -f "$STATE/import_result.json"   # a failed run must not leave the previous tally behind
  REF="$(jget "$ARGS" '.ref')"
  special_ref_ok "$REF" || { finish false ERR_BAD_REF; return; }
  [ -d "$REF" ] || { finish false ERR_NO_BACKUP; return; }
  U="$(jget "$ARGS" '.user // 0')"; case "$U" in ''|*[!0-9]*) U=0 ;; esac   # merge into the user the UI is showing
  # content prints provider errors instead of always failing: check both, so a refused row is counted as skipped
  _ins() { _io="$(fw content insert --user "$U" "$@" 2>&1 </dev/null)" || return 1; case "$_io" in *[Ee]rror*|*Exception*) return 1 ;; esac; return 0; }
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  [ -n "$PW" ] || PW="$(default_pass special)"
  [ "$(jget "$ARGS" '(.categories | type) == "array" and (.categories | length) == 0')" = true ] && { finish false ERR_NO_CATEGORY; return; }   # nothing picked is not "all"
  WANTC="$(jget "$ARGS" '.categories | join(" ")')"; [ "$WANTC" = null ] && WANTC=""
  _wic() { [ -z "$WANTC" ] && return 0; case " $WANTC " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
  _st="$STATE/staging/imp.$OPID"; rm -rf "$_st"; mkdir -p "$_st"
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
    if [ -f "$REF/$1" ]; then printf '%s' "$REF/$1"; return 0; fi
    if [ -f "$REF/$1.age" ]; then [ -n "$PW" ] || return 1
      dec_age "$REF/$1.age" > "$_st/$1" 2>/dev/null; [ -s "$_st/$1" ] && { printf '%s' "$_st/$1"; return 0; }; return 1; fi
    return 2; }
  prog 5 preparing import; audit "special-import start $REF"
  # a file cut short reads as "nothing to import": refuse it before the first row goes in
  for _sf in contacts:calls.json calls:calls.json messages:sms.json calendar:calendar.json; do
    _wic "${_sf%%:*}" || continue; _f="$(_side "${_sf#*:}")" || continue
    "$JQ" -e 'type == "array"' "$_f" >/dev/null 2>&1 || { rm -rf "$_st"; audit "special-import: damaged ${_sf#*:}"; finish false ERR_VERIFY; return; }
  done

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
  # unpacked aside and renamed: cut short on a full disk, a tool in its place would count as installed
  _cfn="$CLOUD/.new.$OPID"; rm -rf "$CLOUD"/.new.*; mkdir -p "$_cfn"
  { "$ZSTD" -tq "$_tmp" && "$ZSTD" -dc "$_tmp" | "$TAR" -x -C "$_cfn" -f - && [ -s "$_cfn/rclone" ] && [ -s "$_cfn/restic" ] && chmod 0755 "$_cfn/rclone" "$_cfn/restic"; } 2>/dev/null \
    || { audit "cloud-fetch: extract failed"; rm -rf "$_tmp" "$_cfn"; finish false ERR_FETCH; return; }
  for _cff in "$_cfn"/*; do mv -f "$_cff" "$CLOUD/" || { audit "cloud-fetch: could not install ${_cff##*/}"; rm -rf "$_tmp" "$_cfn"; finish false ERR_FETCH; return; }; done
  rm -rf "$_tmp" "$_cfn"
  if [ -x "$CLOUD/rclone" ] && [ -x "$CLOUD/restic" ]; then audit "cloud-fetch ok ($BINABI)"; finish true ERR_NONE
  else audit "cloud-fetch: missing binary after extract"; finish false ERR_FETCH; fi
}

# ----------------------------------------------------------------------
# Standalone folder/file backup (not per-app): tar.zst any absolute path under
# shared storage or /data into .paths/<sanitized>_<ts>/ with its own manifest, and
# ship it to the resolved destination via the same transfer path as a full backup.
do_path_backup() {
  case "$(jget "$ARGS" '(.paths // []) | length')" in ''|0|*[!0-9]*) path_backup ;; *) path_batch ;; esac; }
# Several folders in one operation: a backup of its own for each, so any of them can be restored or deleted alone.
path_batch() {
  _pbl="$STATE/staging/batch.$OPID"; mkdir -p "$STATE/staging"; jget "$ARGS" '.paths[]?' > "$_pbl"; _base="$ARGS"
  BATCH_N="$(grep -c . "$_pbl")"; _bkeep="$(jget "$_base" '.keep // empty')"; IN_BATCH=1; _bok=0; _bfail=0; BATCH_I=0; : > "$STATE/staging/batchfail.$OPID"
  while IFS= read -r _pbp <&3; do
    [ -n "$_pbp" ] || continue
    BATCH_I=$((BATCH_I + 1)); BATCH_CUR="$_pbp"; BK_FAIL=""; LAST_OK=false; LAST_CODE=ERR_UNKNOWN
    ARGS="$("$JQ" -nc --argjson b "$_base" --arg p "$_pbp" '$b + {path:$p} | del(.paths)')"; path_backup
    if [ "$LAST_OK" = true ]; then _bok=$((_bok + 1)); kind_prune "$BK" "${SAFE}_" "$_bkeep"
      if [ "$DTYPE" = local ] && [ -n "$DPATH" ]; then kind_prune "$(remote_pfx)/.paths/$SAFE" "${SAFE}_" "$_bkeep"; fi
    else _bfail=$((_bfail + 1)); [ -z "$BK_FAIL" ] || rm -rf "${BK_FAIL:?}"; printf '%s\t%s\n' "$LAST_CODE" "$_pbp" >> "$STATE/staging/batchfail.$OPID"; fi
  done 3< "$_pbl"
  BK_FAIL=""; ARGS="$_base"; IN_BATCH=0; cloud_keep "$_bkeep"
  _bfailed="$("$JQ" -R -s -c '[split("\n")[] | select(length > 0) | split("\t") | {pkg:.[1],code:.[0]}]' "$STATE/staging/batchfail.$OPID")"
  batch_finish "$_bok" "$BATCH_N" "$_bfail" "$(printf '%s' "$_bfailed" | "$JQ" -c 'group_by(.code) | map({key:.[0].code,value:length}) | from_entries')" \
    "$(fs_free "$(backups_dir "${U:-0}")" 2>/dev/null | grep -xE '[0-9]+' || echo 0)" "$_bfailed" 0; }
# Keep the newest <keep> folder or /data/adb backups of a schedule. A pinned one never counts nor goes.
kind_prune() {   # <dir> <name before the timestamp> <keep>
  case "$3" in ''|0|*[!0-9]*) return 0 ;; esac; [ -d "$1" ] || return 0; _kpn=0
  ls -1 "$1" | sort -r | while IFS= read -r _kp; do
    _kpt="${_kp#"$2"}"; [ "$2$_kpt" = "$_kp" ] || continue
    case "$_kpt" in [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9][0-9][0-9]Z) : ;; *) continue ;; esac
    { [ -s "$1/$_kp/manifest.json" ] || [ -s "$1/$_kp/$_kp/manifest.json" ]; } && [ ! -f "$1/$_kp/.pinned" ] || continue
    _kpn=$((_kpn + 1)); [ "$_kpn" -gt "$3" ] || continue
    rm -rf "${1:?}/${_kp:?}" && audit "prune $1/$_kp"; done; }
# The shared storage as it is on the disk. What apps see of it goes through the media provider, which refuses root some of
# its own files: deleting there fails without a word.
real_path() {
  case "$1" in
    /sdcard/*) _rpp="/data/media/0/${1#/sdcard/}" ;; /storage/self/primary/*) _rpp="/data/media/0/${1#/storage/self/primary/}" ;;
    /storage/emulated/[0-9]*/*) _rpp="/data/media/${1#/storage/emulated/}" ;; *) printf '%s' "$1"; return ;; esac
  _rpr="${_rpp#/data/media/}"; if ns_test -d "/data/media/${_rpr%%/*}"; then printf '%s' "$_rpp"; else printf '%s' "$1"; fi; }
# The gallery and the file pickers only know what the media index holds: have it look again, once, when the operation ends.
scan_mark() { mkdir -p "$STATE/staging"; : > "$STATE/staging/scan.$OPID"; }
scan_run() { [ -f "$STATE/staging/scan.$OPID" ] || return 0
  (setsid nsenter --mount=/proc/1/ns/mnt -- /system/bin/env -u LD_LIBRARY_PATH -u LD_PRELOAD timeout 120 /system/bin/content call --user "${U:-0}" --uri content://media/ --method scan_volume --arg external_primary </dev/null >/dev/null 2>&1 &); }
path_backup() {
  U="$(jget "$ARGS" '.user // 0')"; case "$U" in ""|*[!0-9]*) U=0 ;; esac
  SRCP="$(jget "$ARGS" '.path')"
  case "$SRCP" in ''|null) finish false ERR_BAD_PATH; return ;; /*) : ;; *) finish false ERR_BAD_PATH; return ;; esac
  case "$SRCP" in *..*) finish false ERR_BAD_PATH; return ;; esac   # never allow traversal in the source
  # shared storage, or any /data path (root can read all); reject anything else.
  case "$SRCP" in /storage/*|/mnt/media_rw/*|/data/*|/sdcard/*) : ;; *) finish false ERR_BAD_PATH; return ;; esac
  ns_test -e "$(real_path "$SRCP")" || { finish false ERR_NO_PATH; return; }
  path_restore_ok "$SRCP" || { audit "path-backup refused, it could not be restored: $SRCP"; finish false ERR_BAD_PATH; return; }
  COMP="$(jget "$ARGS" '.compression')"; { [ -z "$COMP" ] || [ "$COMP" = null ]; } && COMP="$(cfg .compression)"; [ -n "$COMP" ] || COMP="zstd:10"
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  ENCDATA="$(jget "$ARGS" '.encrypt_data')"
  if [ "$ENCDATA" = null ]; then [ -n "$PW" ] && ENCDATA=true || ENCDATA="$(cfg .encrypt_data)"; fi   # a passphrase on its own asks for encryption
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then PW="$(default_pass path)"; fi
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then finish false ERR_CRYPTO_PASS; return; fi
  if [ "$ENCDATA" = true ] && ! crypto_available; then finish false ERR_CRYPTO_UNAVAIL; return; fi
  use_data_age() { [ "$ENCDATA" = true ] && [ -n "$PW" ]; }
  resolve_dest
  transport_guard full || return
  prog 2 preparing "path"; audit "path-backup start $SRCP"; notify backup_start "path"
  SAFE="$(printf '%s' "$SRCP" | sed -e 's#^/##' -e 's#[^A-Za-z0-9._-]#_#g')"; [ -n "$SAFE" ] || SAFE=path
  BACKUPS="$(backups_dir "$U")"; BK="$BACKUPS/.paths"; TS="$(date -u +%Y%m%dT%H%M%SZ)"; DEST="$BK/${SAFE}_${TS}"
  media_own "$BACKUPS"; media_own "$BK"; new_dest "$DEST" || return; fail_drops "$DEST"
  SRCR="$(real_path "$SRCP")"; parent="$(dirname "$SRCR")"; base="$(basename "$SRCR")"
  ctx="$(exec_ns ls -Zd "$SRCR" 2>/dev/null | cut -d' ' -f1)"
  uid="$(exec_ns stat -c %u "$SRCR" 2>/dev/null || echo 0)"; gid="$(exec_ns stat -c %g "$SRCR" 2>/dev/null || echo 0)"
  ext="$(comp_ext "$COMP")"; enc=none; arc="data.$ext"
  prog 20 archiving "path"
  if use_data_age; then enc=age; arc="$arc.age"
    { exec_ns "$TAR" $TARC -C "$parent" -c "$base" 2>/dev/null || { _tc=$?; [ "$_tc" -gt 1 ] && echo "$_tc" > "$DEST/.trc"; }; } | comp "$COMP" | enc_age "$DEST/$arc" \
      || { audit "path-backup archive failed $SRCP"; finish false ERR_BACKUP_TAR; return; }
  else
    { exec_ns "$TAR" $TARC -C "$parent" -c "$base" 2>/dev/null || { _tc=$?; [ "$_tc" -gt 1 ] && echo "$_tc" > "$DEST/.trc"; }; } | comp "$COMP" > "$DEST/$arc" \
      || { audit "path-backup archive failed $SRCP"; finish false ERR_BACKUP_TAR; return; }
  fi
  [ -f "$DEST/.trc" ] && { audit "path-backup tar aborted (exit $(cat "$DEST/.trc")) $SRCP"; rm -f "$DEST/.trc"; finish false ERR_BACKUP_TAR; return; }
  # completeness check: the written archive reads back as a full tar (catches truncation)
  if [ "$enc" = age ]; then
    dec_age "$DEST/$arc" | { case "$COMP" in gzip) "$GZIP" -dc ;; lz4) "$LZ4" -dqc ;; none) cat ;; *) "$ZSTD" -dqc ;; esac; } | exec_ns "$TAR" -t >/dev/null 2>&1 \
      || { audit "path-backup incomplete $SRCP"; finish false ERR_BACKUP_INCOMPLETE; return; }
  else
    decomp "$DEST/$arc" | exec_ns "$TAR" -t >/dev/null 2>&1 \
      || { audit "path-backup incomplete $SRCP"; finish false ERR_BACKUP_INCOMPLETE; return; }
  fi
  sha="$(sha256sum "$DEST/$arc" 2>/dev/null | cut -d' ' -f1)"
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
      root_context:$ctx, owner_uid:$uid, owner_gid:$gid, sha256:$sha}' > "$DEST/manifest.json"
  sha256sum "$DEST/manifest.json" | cut -d' ' -f1 > "$DEST/manifest.json.sha256"
  use_data_age && cp "$MODDIR/etc/RECOVERY.md" "$DEST/RECOVERY.md" 2>/dev/null
  media_own -R "$DEST"
  [ -s "$DEST/manifest.json" ] || { finish false ERR_BACKUP_INCOMPLETE; return; }
  # seal the metadata when encrypted. The listing shows the source from the device-key stub.
  if use_data_age; then
    seal_meta "$DEST" '{format_version, created_at, encrypted:true, kind, source:(.source // "")}' || { finish false ERR_META_ENC; return; }
    media_own -R "$DEST"
  fi
  # reuse the full-backup transfer path (namespaced under .paths/<sanitized>)
  PKG=".paths/$SAFE"; VC="$TS"
  BK_FAIL=""   # whole from here on: an upload that fails keeps the local copy
  prog 95 transfer "path"; transfer_full || return
  audit "path-backup done $SRCP -> $DEST"; notify backup_done "path"
  finish true ERR_NONE
}

# Restore a standalone path backup: verify, anti-traversal guard, wipe the original
# path and extract the archive back into place, restoring ownership/context.
# The restore target comes from a manifest on /sdcard and is wiped before extraction: refuse a
# whole user/storage root (or /data/<dir> itself) and the root manager's /data/adb.
path_restore_ok() {   # <abs path>; 0 = may be replaced
  _p="${1%/}"
  case "$_p" in
    /data/adb|/data/adb/*) return 1 ;;
    /data/user/*/*|/data/user_de/*/*|/data/media/*/*|/storage/emulated/*/*|/sdcard/?*) return 0 ;;
    /data/user/*|/data/user_de/*|/data/media/*|/storage/emulated/*|/storage/self/*) return 1 ;;
    /storage/*/?*|/mnt/media_rw/*/?*) dest_ready "$(dirname "$_p")"; return ;;   # a card that is present, never its root
    /data/*/*) return 0 ;;
  esac
  return 1
}
# Rollback copy taken before a risky overwrite: 0 only when it is whole. A failed tar still leaves a tiny valid zstd
# frame, so the size proves nothing. Encrypted with the backup's own passphrase when the backup is.
rollback_write() {   # <root dir> <list file> <out file> <1 = encrypt>
  _rwf="$STATE/staging/rbfail.$OPID"; rm -f "$_rwf"
  { exec_ns "$TAR" $TARC -C "$1" -c -T "$2" 2>/dev/null || { [ $? -gt 1 ] && : > "$_rwf"; }; } \
    | { "$ZSTD" -q -T0 -c || : > "$_rwf"; } \
    | { if [ "$4" = 1 ]; then enc_age "$3"; else cat > "$3"; fi || : > "$_rwf"; }
  [ ! -f "$_rwf" ] && [ -s "$3" ] && return 0
  rm -f "$3" "$_rwf"; return 1
}
do_path_restore() {
  REF="$(jget "$ARGS" '.ref')"
  case "$REF" in /data/media/*/VDBackup/.paths/*) : ;; *) finish false ERR_BAD_REF; return ;; esac
  case "$REF" in *..*) finish false ERR_BAD_REF; return ;; esac
  M="$REF/manifest.json"; [ -f "$M" ] || { finish false ERR_NO_BACKUP; return; }
  [ "$(jget "$ARGS" '.confirm')" = true ] || { finish false ERR_CONFIRM; return; }   # heavy-friction gate
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  if [ -f "$M.sha256" ]; then
    want="$(cat "$M.sha256")"; got="$(sha256sum "$M" | cut -d' ' -f1)"
    [ "$want" = "$got" ] || { finish false ERR_MANIFEST_SHA; return; }
  fi
  # encrypted-manifest -> decrypt the real manifest with the passphrase before reading its fields
  if [ -f "$REF/manifest.full.age" ]; then
    [ -n "$PW" ] || PW="$(default_pass special)"
    [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }
    crypto_available || { finish false ERR_CRYPTO_UNAVAIL; return; }
    _pm="$STATE/staging/mani.$OPID"; reveal_mani "$REF" "$_pm"; _rr=$?
    [ "$_rr" = 1 ] && { finish false ERR_CRYPTO_PASS; return; }
    [ "$_rr" = 2 ] && { finish false ERR_MANIFEST_SHA; return; }
    M="$_pm"
  fi
  SRCP="$("$JQ" -r '.source // empty' "$M")"
  arc="$("$JQ" -r '.archive // empty' "$M")"
  enc="$("$JQ" -r '.encryption // "none"' "$M")"
  ctx="$("$JQ" -r '.root_context // empty' "$M")"
  uid="$("$JQ" -r '.owner_uid // 0' "$M")"; gid="$("$JQ" -r '.owner_gid // 0' "$M")"
  case "$SRCP" in /storage/*|/mnt/media_rw/*|/data/*|/sdcard/*) : ;; *) finish false ERR_BAD_PATH; return ;; esac
  case "$SRCP" in *..*) finish false ERR_BAD_PATH; return ;; esac
  path_restore_ok "$SRCP" || { audit "path-restore refused $SRCP"; finish false ERR_BAD_PATH; return; }
  { [ -n "$arc" ] && [ "$arc" != null ]; } || { finish false ERR_NO_BACKUP; return; }
  if [ "$enc" = age ] && [ -z "$PW" ]; then finish false ERR_CRYPTO_PASS; return; fi
  if [ "$enc" = age ] && ! crypto_available; then finish false ERR_CRYPTO_UNAVAIL; return; fi
  prog 5 preparing "path"; audit "path-restore start $REF -> $SRCP"; notify restore_start "path"
  # anti-traversal: reject a tampered archive BEFORE the destructive wipe
  _renc=none; [ "$enc" = age ] && _renc=age
  archive_safe "$REF/$arc" "$_renc" "$(tar_name "$(basename "$SRCP")")" || { audit "path-restore unsafe archive $arc"; finish false "$ARC_ERR"; return; }
  # integrity before the destructive restore
  want="$("$JQ" -r '.sha256 // empty' "$M")"
  if [ -n "$want" ] && [ "$want" != null ]; then
    got="$(sha256sum "$REF/$arc" 2>/dev/null | cut -d' ' -f1)"
    [ "$want" = "$got" ] || { audit "path-restore sha mismatch $arc"; finish false ERR_VERIFY; return; }
  fi
  SRCR="$(real_path "$SRCP")"; parent="$(dirname "$SRCR")"
  if ! ns_test -d "$parent"; then   # folders created on the way belong to whoever owns the first one that was there
    _prn="$parent"; while ! ns_test -d "${_prn%/*}/"; do _prn="${_prn%/*}"; done; exec_ns mkdir -p "$parent"
    exec_ns chown -R "$(exec_ns stat -c '%u:%g' "${_prn%/*}/")" "$_prn" 2>/dev/null
    case "$_prn" in /data/media/*) exec_ns chmod -R 2770 "$_prn" 2>/dev/null ;; esac; exec_ns restorecon -R "$_prn" 2>/dev/null
  fi
  room_reset; room_add "$ARC_BYTES" "$SRCR"; room_ok "$parent" || return
  prog 40 extracting "path"
  exec_ns rm -rf "$SRCR" 2>/dev/null
  ns_test -e "$SRCR" && { audit "path-restore: what is there now could not be removed: $SRCP"; finish false ERR_RESTORE; return; }
  if [ "$enc" = age ]; then
    dec_age "$REF/$arc" | { case "$arc" in
        *.tar.gz*) "$GZIP" -dc ;; *.tar.lz4*) "$LZ4" -dqc ;;
        *.tar.zst*) "$ZSTD" -dqc ;; *) cat ;; esac; } | exec_ns "$TAR" $TARX -x -C "$parent" 2>/dev/null
  else
    decomp "$REF/$arc" | exec_ns "$TAR" $TARX -x -C "$parent" 2>/dev/null
  fi
  [ $? -eq 0 ] || { audit "path-restore extract failed $arc"; finish false ERR_RESTORE; return; }
  case "$uid" in ''|*[!0-9]*) uid=0 ;; esac; case "$gid" in ''|*[!0-9]*) gid=0 ;; esac
  # In the shared storage the owner is this device's own, not the one of the device the backup came from. An app's folder there
  # is different: it belongs to the app.
  case "$SRCR" in
    /data/media/*/Android/*) : ;;
    /data/media/*) scan_mark; _pro="$(exec_ns stat -c '%u:%g' "$parent" 2>/dev/null)"; uid=0; ctx=""
      case "$_pro" in [0-9]*:[0-9]*) exec_ns chown -hR "$_pro" "$SRCR" 2>/dev/null ;; esac; exec_ns chmod -R ug+rwX "$SRCR" 2>/dev/null ;; esac
  # The archive carries each file's own owner and label. The single recorded ones are only for an archive whose
  # extraction did not bring them back: applied over a good tree they would flatten it.
  [ "$uid" != 0 ] && [ "$(exec_ns stat -c '%u:%g' "$SRCR" 2>/dev/null)" != "$uid:$gid" ] && exec_ns chown -hR "$uid:$gid" "$SRCR" 2>/dev/null
  if [ -n "$ctx" ] && [ "$(exec_ns ls -Zd "$SRCR" 2>/dev/null | cut -d' ' -f1)" = "$ctx" ]; then :
  elif [ -n "$ctx" ] && [ "$ctx" != null ]; then exec_ns chcon -hR "$ctx" "$SRCR" 2>/dev/null || exec_ns restorecon -R "$SRCR" 2>/dev/null
  else exec_ns restorecon -R "$SRCR" 2>/dev/null; fi
  prog 97 finalizing "path"; audit "path-restore done $SRCP"; notify restore_done "path"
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
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then PW="$(default_pass path)"; fi
  if [ "$ENCDATA" = true ] && [ -z "$PW" ]; then finish false ERR_CRYPTO_PASS; return; fi
  if [ "$ENCDATA" = true ] && ! crypto_available; then finish false ERR_CRYPTO_UNAVAIL; return; fi
  use_data_age() { [ "$ENCDATA" = true ] && [ -n "$PW" ]; }
  U=0   # /data/adb is system-wide, not per-user
  resolve_dest
  transport_guard full || return
  prog 2 preparing "adb"; audit "adb-backup start"; notify backup_start "adb"
  BACKUPS="$(backups_dir "$U")"; BK="$BACKUPS/.adb"; TS="$(date -u +%Y%m%dT%H%M%SZ)"; DEST="$BK/$TS"
  media_own "$BACKUPS"; media_own "$BK"; new_dest "$DEST" || return; fail_drops "$DEST"
  _st="$STATE/staging"; mkdir -p "$_st"; _lst="$_st/adb.$OPID.list"; _exl="$_st/adb.$OPID.excl"; : > "$_lst"; : > "$_exl"
  # include list: validated chosen relpaths (no leading / and no traversal, must exist), or "." total
  _hadpaths="$(printf '%s' "$ARGS" | "$JQ" -r '(.paths // []) | length' 2>/dev/null)"; case "$_hadpaths" in ''|*[!0-9]*) _hadpaths=0 ;; esac
  printf '%s\n' "$(printf '%s' "$ARGS" | "$JQ" -r '.paths[]? // empty' 2>/dev/null)" | while IFS= read -r _p; do
    [ -n "$_p" ] || continue; case "$_p" in /*|*..*|-*) continue ;; esac   # no abs/traversal, no leading - (tar -T option injection)
    ns_test -e "/data/adb/$_p" || continue
    printf '%s\n' "$_p" >> "$_lst"
  done
  # a NON-empty .paths that all got rejected must fail, not silently back up everything
  if [ -s "$_lst" ]; then _mode=selective
  elif [ "$_hadpaths" -gt 0 ]; then rm -f "$_lst" "$_exl"; audit "adb-backup: all selected paths invalid"; finish false ERR_BAD_PATH; return
  else printf '.\n' > "$_lst"; _mode=total; fi
  # self-reference excludes + user excludes (all relative to /data/adb)
  # self-reference + volatile module state: staging (in-progress archive), logs (stale pids/progress
  # that would confuse list-ops on restore), and the regenerable icon cache.
  printf 'vdbackup/staging\nvdbackup/logs\nvdbackup/iconcache\n' >> "$_exl"
  case "$DEST" in /data/adb/*) printf '%s\n' "${DEST#/data/adb/}" >> "$_exl" ;; esac
  printf '%s\n' "$(printf '%s' "$ARGS" | "$JQ" -r '.exclude[]? // empty' 2>/dev/null)" | while IFS= read -r _x; do
    [ -n "$_x" ] || continue; case "$_x" in /*|*..*) continue ;; esac; printf '%s\n' "$_x" >> "$_exl"
  done
  ext="$(comp_ext "$COMP")"; enc=none; arc="data.$ext"
  # pipefail is off + comp/enc is the pipe's last element, so tar's exit is masked. A sentinel file
  # captures a FATAL tar-creation exit (>1, e.g. an unreadable node) so a valid-but-short archive is
  # not reported as success (a benign exit 1 "file changed as we read it" is ignored). Pairs with the
  # readback-exit check below, which catches truncation.
  _trc="$_st/adb.$OPID.trc"; rm -f "$_trc"
  prog 20 archiving "adb"
  if use_data_age; then enc=age; arc="$arc.age"
    { exec_ns "$TAR" $TARC -C /data/adb --exclude-from="$_exl" -c -T "$_lst" 2>/dev/null || { _tc=$?; [ "$_tc" -gt 1 ] && echo "$_tc" > "$_trc"; }; } | comp "$COMP" | enc_age "$DEST/$arc" \
      || { audit "adb-backup archive failed"; rm -f "$_lst" "$_exl" "$_trc"; finish false ERR_BACKUP_TAR; return; }
  else
    { exec_ns "$TAR" $TARC -C /data/adb --exclude-from="$_exl" -c -T "$_lst" 2>/dev/null || { _tc=$?; [ "$_tc" -gt 1 ] && echo "$_tc" > "$_trc"; }; } | comp "$COMP" > "$DEST/$arc" \
      || { audit "adb-backup archive failed"; rm -f "$_lst" "$_exl" "$_trc"; finish false ERR_BACKUP_TAR; return; }
  fi
  [ -f "$_trc" ] && { audit "adb-backup: tar aborted (exit $(cat "$_trc" 2>/dev/null)), archive incomplete"; rm -f "$_lst" "$_exl" "$_trc"; finish false ERR_BACKUP_TAR; return; }
  prog 80 manifest "adb"
  # verbose index; this read-back doubles as the completeness check (a truncated archive fails tar)
  if [ "$enc" = age ]; then
    dec_age "$DEST/$arc" | { case "$COMP" in gzip) "$GZIP" -dc ;; lz4) "$LZ4" -dqc ;; none) cat ;; *) "$ZSTD" -dqc ;; esac; } | exec_ns "$TAR" -tv > "$DEST/index.txt" 2>/dev/null; _irc=$?
  else decomp "$DEST/$arc" | exec_ns "$TAR" -tv > "$DEST/index.txt" 2>/dev/null; _irc=$?; fi
  # gate on the readback tar's exit (last in the pipe, so its status survives pipefail-off): a
  # truncated archive makes tar -tv fail, which a non-empty-index check alone would pass as success.
  { [ "$_irc" -eq 0 ] && [ -s "$DEST/index.txt" ]; } || { audit "adb-backup incomplete/index failed"; rm -f "$_lst" "$_exl"; finish false ERR_BACKUP_INCOMPLETE; return; }
  "$GZIP" -f "$DEST/index.txt" 2>/dev/null
  sha="$(sha256sum "$DEST/$arc" 2>/dev/null | cut -d' ' -f1)"
  _paths="$("$JQ" -R -s -c 'split("\n")|map(select(length>0))' < "$_lst")"
  FP="$(getprop ro.build.fingerprint)"; SDK="$(getprop ro.build.version.sdk)"; SEL="$(getenforce 2>/dev/null | tr 'A-Z' 'a-z')"
  "$JQ" -n --arg producer "VDBackup $(sed -n 's/^version=//p' "$MODDIR/module.prop")" \
    --arg created "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson epoch "$(date +%s)" \
    --arg fp "$FP" --argjson sdk "${SDK:-0}" --arg abi "$abi" --arg sel "${SEL:-unknown}" \
    --argjson paths "$_paths" --arg mode "$_mode" --arg archive "$arc" --arg comp "$COMP" --arg enc "$enc" --arg sha "$sha" \
    '{format_version:1, kind:"adb", producer:$producer, created_at:$created, created_epoch:$epoch,
      device:{fingerprint:$fp, sdk:$sdk, abi:$abi, selinux:$sel}, root:"/data/adb", mode:$mode,
      paths:$paths, archive:$archive, index:"index.txt.gz", compression:$comp, encryption:$enc, sha256:$sha}' > "$DEST/manifest.json"
  sha256sum "$DEST/manifest.json" | cut -d' ' -f1 > "$DEST/manifest.json.sha256"
  use_data_age && cp "$MODDIR/etc/RECOVERY.md" "$DEST/RECOVERY.md" 2>/dev/null
  media_own -R "$DEST"; rm -f "$_lst" "$_exl" "$_trc"
  [ -s "$DEST/manifest.json" ] || { finish false ERR_BACKUP_INCOMPLETE; return; }
  # seal the metadata AND the file index, the listing of every /data/adb path (modules, configs)
  # is the biggest leak; it must not sit in clear beside an encrypted archive.
  if use_data_age; then
    seal_index "$DEST" index.txt.gz || { finish false ERR_META_ENC; return; }
    seal_meta "$DEST" '{format_version, created_at, encrypted:true, kind, mode:(.mode // ""), paths:(.paths // [])}' || { finish false ERR_META_ENC; return; }
    media_own -R "$DEST"
  fi
  PKG=".adb/$TS"; VC="$TS"
  BK_FAIL=""   # whole from here on: an upload that fails keeps the local copy
  prog 95 transfer "adb"; transfer_full || return
  _akeep="$(jget "$ARGS" '.keep // empty')"; kind_prune "$BK" "" "$_akeep"
  if [ "$DTYPE" = local ] && [ -n "$DPATH" ]; then kind_prune "$(remote_pfx)/.adb" "" "$_akeep"; fi
  cloud_keep "$_akeep"
  audit "adb-backup done -> $DEST ($_mode)"; notify backup_done "adb"
  finish true ERR_NONE
}

# Restore files from an /data/adb backup, total, or only chosen sub-paths. Extracts OVER the
# live tree: it NEVER wipes /data/adb (a blanket rm would delete the running root environment),
# relying on tar's per-file SELinux/xattr/owner restoration (TARX) instead of a blanket chcon.
# The user picks total or a subset; we confirm + audit, never silently overwrite.
do_adb_restore() {
  REF="$(jget "$ARGS" '.ref')"
  case "$REF" in /data/media/*/VDBackup/.adb/*) : ;; *) finish false ERR_BAD_REF; return ;; esac
  case "$REF" in *..*) finish false ERR_BAD_REF; return ;; esac
  M="$REF/manifest.json"; [ -f "$M" ] || { finish false ERR_NO_BACKUP; return; }
  [ "$(jget "$ARGS" '.confirm')" = true ] || { finish false ERR_CONFIRM; return; }   # heavy-friction gate
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  if [ -f "$M.sha256" ]; then
    want="$(cat "$M.sha256")"; got="$(sha256sum "$M" | cut -d' ' -f1)"
    [ "$want" = "$got" ] || { finish false ERR_MANIFEST_SHA; return; }
  fi
  # encrypted-manifest -> decrypt the real manifest with the passphrase before reading its fields
  if [ -f "$REF/manifest.full.age" ]; then
    [ -n "$PW" ] || PW="$(default_pass special)"
    [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }
    crypto_available || { finish false ERR_CRYPTO_UNAVAIL; return; }
    _pm="$STATE/staging/mani.$OPID"; reveal_mani "$REF" "$_pm"; _rr=$?
    [ "$_rr" = 1 ] && { finish false ERR_CRYPTO_PASS; return; }
    [ "$_rr" = 2 ] && { finish false ERR_MANIFEST_SHA; return; }
    M="$_pm"
  fi
  arc="$("$JQ" -r '.archive // empty' "$M")"; enc="$("$JQ" -r '.encryption // "none"' "$M")"
  { [ -n "$arc" ] && [ "$arc" != null ]; } || { finish false ERR_NO_BACKUP; return; }
  if [ "$enc" = age ] && [ -z "$PW" ]; then finish false ERR_CRYPTO_PASS; return; fi
  if [ "$enc" = age ] && ! crypto_available; then finish false ERR_CRYPTO_UNAVAIL; return; fi
  prog 5 preparing "adb"; audit "adb-restore start $REF"; notify restore_start "adb"
  # a wrong passphrase otherwise surfaces late as ERR_RESTORE (empty decrypt -> empty extract); probe
  # once here so the user gets a clear ERR_CRYPTO_PASS. One scrypt KDF, cheap next to a real restore.
  if [ "$enc" = age ] && [ "$(dec_age "$REF/$arc" 2>/dev/null | head -c 1 | wc -c)" -lt 1 ]; then
    audit "adb-restore: wrong passphrase"; finish false ERR_CRYPTO_PASS; return; fi
  _renc=none; [ "$enc" = age ] && _renc=age
  archive_safe "$REF/$arc" "$_renc" || { audit "adb-restore unsafe archive"; finish false "$ARC_ERR"; return; }   # anti-traversal BEFORE writing
  want="$("$JQ" -r '.sha256 // empty' "$M")"
  if [ -n "$want" ] && [ "$want" != null ]; then
    got="$(sha256sum "$REF/$arc" 2>/dev/null | cut -d' ' -f1)"
    [ "$want" = "$got" ] || { audit "adb-restore sha mismatch"; finish false ERR_VERIFY; return; }
  fi
  _st="$STATE/staging"; mkdir -p "$_st"; _sel="$_st/adbr.$OPID.list"; : > "$_sel"
  _hadpaths="$(printf '%s' "$ARGS" | "$JQ" -r '(.paths // []) | length' 2>/dev/null)"; case "$_hadpaths" in ''|*[!0-9]*) _hadpaths=0 ;; esac
  printf '%s\n' "$(printf '%s' "$ARGS" | "$JQ" -r '.paths[]? // empty' 2>/dev/null)" | while IFS= read -r _p; do
    [ -n "$_p" ] || continue; case "$_p" in /*|*..*|-*) continue ;; esac; printf '%s\n' "$_p" >> "$_sel"
  done
  # a NON-empty .paths that all got rejected must NOT fall through to a FULL restore over the live tree
  if [ ! -s "$_sel" ] && [ "$_hadpaths" -gt 0 ]; then rm -f "$_sel"; audit "adb-restore: all selected paths invalid"; finish false ERR_BAD_PATH; return; fi
  _decode() { if [ "$enc" = age ]; then dec_age "$REF/$arc" | { case "$arc" in *.tar.gz*) "$GZIP" -dc ;; *.tar.lz4*) "$LZ4" -dqc ;; *.tar.zst*) "$ZSTD" -dqc ;; *) cat ;; esac; }; else decomp "$REF/$arc"; fi; }
  # SAFETY 2nd factor: /data/adb is the live root environment and this restore overwrites it in place,
  # which can brick root if the backup is bad or old. Before writing a single file, snapshot the CURRENT
  # state of exactly the paths this restore will overwrite (full SELinux/xattr fidelity via $TARC) to a
  # rollback archive OUTSIDE /data/adb, so the op is reversible; if the snapshot cannot be taken, ABORT
  # rather than overwrite unrecoverably. Rollback snapshots are never auto-removed (ssaid-backup doctrine).
  _rbdir="${REF%/.adb/*}/.adb_rollback"; mkdir -p "$_rbdir" 2>/dev/null
  _rbe=0; [ "$enc" = age ] && _rbe=1
  _rb="$_rbdir/${OPID}.tar.zst"; [ "$_rbe" = 1 ] && _rb="$_rb.age"; _rbl="$_st/adbrb.$OPID"; _rbx="$_st/adbrbx.$OPID"; : > "$_rbl"; : > "$_rbx"
  if [ -s "$_sel" ]; then cp "$_sel" "$_rbl"
  else _decode | exec_ns "$TAR" -tf - 2>/dev/null | sed -e 's#^\./##' -e 's#/.*##' | sort -u | grep -v '^$' > "$_rbl"; fi
  while IFS= read -r _rp; do case "$_rp" in ''|/*|*..*) continue ;; esac; [ -e "/data/adb/$_rp" ] && printf '%s\n' "$_rp" >> "$_rbx"; done < "$_rbl"
  if [ -s "$_rbx" ]; then
    rollback_write /data/adb "$_rbx" "$_rb" "$_rbe" || { rm -f "$_rbl" "$_rbx"; audit "adb-restore: rollback snapshot FAILED - aborting before any overwrite"; finish false ERR_RESTORE; return; }
    audit "adb-restore: wrote rollback snapshot $_rb ($(grep -c . "$_rbx") live paths) before overwrite"
  fi
  rm -f "$_rbl" "$_rbx"
  prog 40 extracting "adb"
  # a total backup stores its members as ./x, a partial one as x: name the picked paths the way this archive does
  if [ -s "$_sel" ]; then
    _dot=""; case "$(_decode 2>/dev/null | exec_ns "$TAR" -t 2>/dev/null | head -1)" in ./*) _dot="./" ;; esac
    sed -e 's#^\./##' -e "s#^#$_dot#" "$_sel" > "$_sel.n" && mv "$_sel.n" "$_sel"
  fi
  if [ -s "$_sel" ]; then _decode | exec_ns "$TAR" $TARX -x -C /data/adb -T "$_sel" 2>/dev/null
  else _decode | exec_ns "$TAR" $TARX -x -C /data/adb 2>/dev/null; fi
  _rc=$?; rm -f "$_sel"
  [ "$_rc" -eq 0 ] || { audit "adb-restore extract failed"; finish false ERR_RESTORE; return; }
  prog 97 finalizing "adb"; audit "adb-restore done $REF"; notify restore_done "adb"
  finish true ERR_NONE
}

# --- KeyStore vault (advanced): device KeyStore key material + the active backend's crypto ----------
# Apps keep secrets (logins) behind Android KeyStore keys whose wrapping root lives in the KeyMint
# backend, NOT in the app data dir, so no app backup carries them. On a SOFTWARE backend (TEESimulator,
# OhMyKeymint, TrickyStore hack mode) that root is on disk, so the key blobs (/data/misc/keystore) plus
# the backend's own crypto can be snapshotted and restored AS A UNIT, onto the SAME backend, to survive
# a wipe/ROM change. Device-global and sensitive, so: the archive is ALWAYS passphrase-encrypted (raw
# key material), the restore REFUSES a changed backend, takes a rollback snapshot first, verifies the
# staged db opens, and applies the swap at EARLY BOOT (post-fs-data, before keystore2 opens the db);
# overwriting the live db in place would corrupt it. The key material of the backend goes back with it, its settings and
# keybox only where there are none. The whole swap is only for the very same screen lock: the key behind it lives in there
# too. After a format, or a new PIN, only the keys of the apps go back, one app at a time, with no reboot.
ksvault_srcs() {   # echo the source roots present (relative to /), newline-separated
  for _ksp in data/misc/keystore data/adb/teesim data/adb/tricky_store data/system/packages.list; do   # the list says which uid is which app
    ns_test -e "/$_ksp" && printf '%s\n' "$_ksp"
  done
}
# Shared by vault-restore and safeguard-restore: refuse a changed backend, snapshot the CURRENT
# keystore for rollback (abort if it fails), extract the new tree via $1 (a function writing the
# decoded tar to stdout) to same-fs staging, verify the staged db opens, and arm the post-fs-data
# swap. Calls finish false + returns non-zero on any failure. $1=decoder fn, $2=source backend (may
# be empty = skip gate), $3=rollback dir, $4=label.
_ks_stage_arm() {
  _ksdec="$1"; _kssrcbk="$2"; _ksrbdir="$3"; _kslbl="$4"
  _curbk="$(keystore_backend)"
  if [ -n "$_kssrcbk" ] && [ "$_kssrcbk" != "$_curbk" ]; then
    audit "$_kslbl: backend changed ($_kssrcbk -> $_curbk), refusing"; finish false ERR_KS_BACKEND_MISMATCH; return 1; fi
  # raw key material: only a root-only folder may hold it in the clear, shared storage gets it encrypted
  _rbe=1; case "$_ksrbdir" in "$STATE"/*) _rbe=0 ;; esac
  mkdir -p "$_ksrbdir" 2>/dev/null; _rb="$_ksrbdir/${OPID}.tar.zst"; [ "$_rbe" = 1 ] && _rb="$_rb.age"; _st="$STATE/staging"; mkdir -p "$_st"; _rbl="$_st/ksrb.$OPID"; : > "$_rbl"; ksvault_srcs > "$_rbl"
  if [ -s "$_rbl" ]; then
    rollback_write / "$_rbl" "$_rb" "$_rbe" || { rm -f "$_rbl"; audit "$_kslbl: rollback snapshot FAILED, aborting before any change"; finish false ERR_RESTORE; return 1; }
    audit "$_kslbl: rollback snapshot $_rb written before swap"
  fi
  rm -f "$_rbl"
  _sdir="/data/misc/.vdks_staged.$OPID"; exec_ns rm -rf "$_sdir" 2>/dev/null; exec_ns mkdir -p "$_sdir"
  prog 40 extracting "keystore"
  "$_ksdec" | exec_ns "$TAR" $TARX -x -C "$_sdir" 2>/dev/null; _rc=$?
  { [ "$_rc" -eq 0 ] && ns_test -d "$_sdir/data/misc/keystore"; } || { exec_ns rm -rf "$_sdir"; audit "$_kslbl extract failed"; finish false ERR_RESTORE; return 1; }
  if ns_test -f "$_sdir/data/misc/keystore/persistent.sqlite" && [ -x "$SQLITE" ]; then
    _ic="$("$SQLITE" "file:$_sdir/data/misc/keystore/persistent.sqlite?immutable=1" 'PRAGMA integrity_check;' 2>/dev/null | head -1)"
    [ "$_ic" = ok ] || { exec_ns rm -rf "$_sdir"; audit "$_kslbl: staged db integrity_check=$_ic, aborting"; finish false ERR_RESTORE; return 1; }
  fi
  if ! ks_same_lock "$_sdir$KSDIR"; then
    audit "$_kslbl: another screen lock or installation, only the keys of the apps go back"; prog 60 restoring "keystore"
    if ks_apps_put "$_sdir" "$STATE/staging/ksapps.$OPID" && [ "$KSA_N" -gt 0 ]; then
      audit "$_kslbl: keys of $KSA_N apps, $KSA_BAD with something missing"; finish true ERR_NONE WARN_KS_APPS
    else finish false ERR_KS_OTHER_LOCK; fi
    exec_ns rm -rf "$_sdir"; return 1
  fi
  printf '%s\n' "$_sdir/data/misc/keystore" > "$STATE/ksvault.pending"
  # Only now that this one is armed, reap the superseded staging (decrypted key material): a restore that
  # fails above must not disarm an earlier one still waiting for its reboot.
  for _od in /data/misc/.vdks_staged.*; do [ "$_od" = "$_sdir" ] || exec_ns rm -rf "$_od" 2>/dev/null; done
  return 0
}
do_keystore_backup() {
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }      # raw key material: never plaintext
  crypto_available || { finish false ERR_CRYPTO_UNAVAIL; return; }
  COMP="$(cfg .compression)"; { [ -n "$COMP" ] && [ "$COMP" != null ]; } || COMP="zstd:10"
  U=0   # the keystore is system-wide, not per-user
  prog 2 preparing "keystore"; audit "keystore-backup start"; notify backup_start "keystore"
  BACKUPS="$(backups_dir "$U")"; BK="$BACKUPS/.keystore"; TS="$(date -u +%Y%m%dT%H%M%SZ)"; DEST="$BK/$TS"
  media_own "$BACKUPS"; media_own "$BK"; new_dest "$DEST" || return; fail_drops "$DEST"
  _st="$STATE/staging"; mkdir -p "$_st"; _lst="$_st/ksb.$OPID.list"; : > "$_lst"; ksvault_srcs > "$_lst"
  [ -s "$_lst" ] || { rm -f "$_lst"; audit "keystore-backup: nothing to back up"; finish false ERR_NO_BACKUP; return; }
  _bk="$(keystore_backend)"
  ext="$(comp_ext "$COMP")"; arc="data.$ext.age"; _trc="$_st/ksb.$OPID.trc"; rm -f "$_trc"
  prog 20 archiving "keystore"
  { exec_ns "$TAR" $TARC -C / -c -T "$_lst" 2>/dev/null || { _tc=$?; [ "$_tc" -gt 1 ] && echo "$_tc" > "$_trc"; }; } | comp "$COMP" | enc_age "$DEST/$arc" \
    || { audit "keystore-backup archive failed"; rm -f "$_lst" "$_trc"; finish false ERR_BACKUP_TAR; return; }
  [ -f "$_trc" ] && { audit "keystore-backup: tar aborted (exit $(cat "$_trc" 2>/dev/null))"; rm -f "$_lst" "$_trc"; finish false ERR_BACKUP_TAR; return; }
  prog 80 manifest "keystore"
  dec_age "$DEST/$arc" | { case "$COMP" in gzip) "$GZIP" -dc ;; lz4) "$LZ4" -dqc ;; none) cat ;; *) "$ZSTD" -dqc ;; esac; } | exec_ns "$TAR" -t >/dev/null 2>&1 \
    || { audit "keystore-backup archive incomplete"; rm -f "$_lst" "$_trc"; finish false ERR_BACKUP_INCOMPLETE; return; }
  sha="$(sha256sum "$DEST/$arc" 2>/dev/null | cut -d' ' -f1)"
  _roots="$("$JQ" -R -s -c 'split("\n")|map(select(length>0))' < "$_lst")"
  FP="$(getprop ro.build.fingerprint)"; SDK="$(getprop ro.build.version.sdk)"; SEL="$(getenforce 2>/dev/null | tr 'A-Z' 'a-z')"
  "$JQ" -n --arg producer "VDBackup $(sed -n 's/^version=//p' "$MODDIR/module.prop")" \
    --arg created "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson epoch "$(date +%s)" \
    --arg fp "$FP" --argjson sdk "${SDK:-0}" --arg abi "$abi" --arg sel "${SEL:-unknown}" \
    --arg backend "$_bk" --argjson roots "$_roots" --arg archive "$arc" --arg comp "$COMP" --arg sha "$sha" \
    '{format_version:1, kind:"keystore", producer:$producer, created_at:$created, created_epoch:$epoch,
      device:{fingerprint:$fp, sdk:$sdk, abi:$abi, selinux:$sel}, keystore_backend:$backend,
      roots:$roots, archive:$archive, index:null, compression:$comp, encryption:"age", sha256:$sha}' > "$DEST/manifest.json"
  sha256sum "$DEST/manifest.json" | cut -d' ' -f1 > "$DEST/manifest.json.sha256"
  cp "$MODDIR/etc/RECOVERY.md" "$DEST/RECOVERY.md" 2>/dev/null
  media_own -R "$DEST"; rm -f "$_lst" "$_trc"
  [ -s "$DEST/manifest.json" ] || { finish false ERR_BACKUP_INCOMPLETE; return; }
  BK_FAIL=""; audit "keystore-backup done -> $DEST (backend $_bk)"; notify backup_done "keystore"
  finish true ERR_NONE
}
# Restore the KeyStore vault. Refuses a changed backend (the keys would not decrypt anyway), snapshots
# the current keystore for rollback, verifies the staged db opens, and arms a post-fs-data swap (applied
# before keystore2 reads the db on the next boot). Reboot required; nothing is overwritten live.
do_keystore_restore() {
  REF="$(jget "$ARGS" '.ref')"
  case "$REF" in /data/media/*/VDBackup/.keystore/*) : ;; *) finish false ERR_BAD_REF; return ;; esac
  case "$REF" in *..*) finish false ERR_BAD_REF; return ;; esac
  M="$REF/manifest.json"; [ -f "$M" ] || { finish false ERR_NO_BACKUP; return; }
  [ "$(jget "$ARGS" '.confirm')" = true ] || { finish false ERR_CONFIRM; return; }
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }
  crypto_available || { finish false ERR_CRYPTO_UNAVAIL; return; }
  if [ -f "$M.sha256" ]; then [ "$(cat "$M.sha256")" = "$(sha256sum "$M" | cut -d' ' -f1)" ] || { finish false ERR_MANIFEST_SHA; return; }; fi
  arc="$("$JQ" -r '.archive // empty' "$M")"; _bbk="$("$JQ" -r '.keystore_backend // empty' "$M")"
  { [ -n "$arc" ] && [ "$arc" != null ]; } || { finish false ERR_NO_BACKUP; return; }
  prog 5 preparing "keystore"; audit "keystore-restore start $REF"; notify restore_start "keystore"
  [ "$(dec_age "$REF/$arc" 2>/dev/null | head -c1 | wc -c)" -ge 1 ] || { audit "keystore-restore wrong passphrase"; finish false ERR_CRYPTO_PASS; return; }
  archive_safe "$REF/$arc" age || { audit "keystore-restore unsafe archive"; finish false "$ARC_ERR"; return; }
  want="$("$JQ" -r '.sha256 // empty' "$M")"
  if [ -n "$want" ] && [ "$want" != null ]; then [ "$want" = "$(sha256sum "$REF/$arc" 2>/dev/null | cut -d' ' -f1)" ] || { audit "keystore-restore sha mismatch"; finish false ERR_VERIFY; return; }; fi
  _ksdecode() { dec_age "$REF/$arc" | { case "$arc" in *.tar.gz*) "$GZIP" -dc ;; *.tar.lz4*) "$LZ4" -dqc ;; *.tar.zst*) "$ZSTD" -dqc ;; *) cat ;; esac; }; }
  _ks_stage_arm _ksdecode "$_bbk" "${REF%/.keystore/*}/.keystore_rollback" "keystore-restore" || return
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
  _sgdecode() { "$ZSTD" -dqc "$REF"; }
  _ks_stage_arm _sgdecode "$_sgbk" "$STATE/keystore_safeguards/.rollback" "keystore-safeguard-restore" || return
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
_run_item() {   # <fn> <rcf> <label>: run fn (backup|restore) in a background subshell; result -> rcf
  : > "$2"
  ( LAST_OK=false; LAST_CODE=ERR_UNKNOWN; "$1"; printf '%s %s' "$LAST_OK" "$LAST_CODE" > "$2" ) &
  _rip=$!; _rit=0
  while kill -0 "$_rip" 2>/dev/null; do
    [ "${_BTO:-0}" -gt 0 ] && [ "$_rit" -ge "$_BTO" ] && {
      audit "batch: $3 exceeded ${_BTO}s, killing its process tree and skipping"
      _killtree "$_rip"; printf 'false ERR_TIMEOUT' > "$2"; break; }
    sleep 5; _rit=$((_rit + 5))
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
# Read an item's result into _lok/_lcode. An EMPTY rc file means the subshell was killed before it
# could report (LMK / signal); that is ERR_WORKER_DIED, distinct from a non-empty "false
# ERR_UNKNOWN" (a real in-app gap), so no outcome is ever a blind ERR_UNKNOWN again.
_read_rc() {
  _lok=false; _lcode=""; read -r _lok _lcode < "$1" 2>/dev/null
  [ "$_lok" = true ] || _lok=false
  [ -n "$_lcode" ] || { [ -s "$1" ] && _lcode=ERR_UNKNOWN || _lcode=ERR_WORKER_DIED; }
}
batch_finish() {  # <ok_count> <total> <fail_count> <fails_json> <free_bytes> <failed_json>
  # `fails` names WHY apps failed (a {code:count} tally) so a partial result is never a blind
  # "something went wrong", e.g. {"ERR_NO_SPACE":24} says the destination filled.
  # `failed` names WHICH apps failed ([{pkg,code}]) so the UI can list them by name.
  # `free` is the bytes left on the backups filesystem, so the UI can say how much space remains.
  printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":%s,"code":"%s","n":%s,"of":%s,"skipped":%s,"fails":%s,"failed":%s,"free":%s%s}\n' \
    "$OPID" "$([ "$3" -eq 0 ] && echo true || echo false)" \
    "$([ "$3" -eq 0 ] && echo ERR_NONE || echo ERR_BATCH_PARTIAL)" "$1" "$2" "${7:-0}" "$4" "${6:-[]}" "$5" "${8:-}$(_bw="$(warn_marks)"; [ -z "$_bw" ] || printf ',"warn":"%s"' "$_bw")" | put_prog; }
backup_batch() {
  _lst="$STATE/staging/batch.$OPID"; _rcf="$STATE/staging/batchrc.$OPID"; mkdir -p "$STATE/staging"
  jget "$ARGS" '.packages[]?' > "$_lst"
  BATCH_N="$(grep -c . "$_lst" 2>/dev/null)"; case "$BATCH_N" in ''|*[!0-9]*) BATCH_N=0 ;; esac
  [ "$BATCH_N" -gt 0 ] || { rm -f "$_lst"; finish false ERR_NO_PACKAGE; return; }
  audit "batch backup start: $BATCH_N apps"
  _base="$ARGS"; IN_BATCH=1; BATCH_I=0; _bok=0; _bfail=0; _bskip=0; _bcodes=""; _bff="$STATE/staging/batchfail.$OPID"; rm -f "$_bff"
  _bu="$(jget "$_base" '.user // 0')"; case "$_bu" in ''|*[!0-9]*) _bu=0 ;; esac
  _BTO="$(cfg .batch_app_timeout)"; case "$_BTO" in ''|null|*[!0-9]*) _BTO=1800 ;; esac
  # scheduled/auto batches carry .keep: prune each app to <keep> finished backups (helper.sh
  # prune) only after ITS backup succeeded, so a failed run never costs an older good backup.
  _bkeep="$(jget "$_base" '.keep // empty')"; case "$_bkeep" in *[!0-9]*) _bkeep="" ;; esac
  # Several apps picked by hand are manual backups too: the same setting as for a single one decides.
  if [ -z "$_bkeep" ] && [ "$(cfg .manual_keep)" = true ]; then
    _bkeep="$(cfg .auto_backup_keep)"; case "$_bkeep" in ''|*[!0-9]*) _bkeep=5 ;; esac; fi
  # Pre-run space check: a batch to LOCAL storage keeps every app's archive, so a big
  # run can fill the disk partway and end with a bare partial deep in. For a local destination,
  # sum the uncompressed app data (data + data_de, the always-present core footprint) up front;
  # if that alone already exceeds the destination's free space it cannot fit even before
  # compression, so stop here with a clear message instead of failing app-by-app. The message
  # points at streaming destinations and the toggle, since compression may still fit a borderline
  # case (the per-app guard still refuses apps that truly do not fit). Toggle .space_preflight
  # (default on). Skipped for streaming remotes (each app is sent out, one app's temp space only).
  resolve_dest
  if [ "$DTYPE" = local ] && [ "$(cfg .space_preflight)" != false ]; then
    _pfneed=0; _pfall="$(jget "$_base" '.items // [] | join(" ")')"
    while IFS= read -r _pfp; do
      [ -n "$_pfp" ] || continue
      # only what will be backed up: the app's own marks, else the items of this batch
      _pfi="$("$JQ" -r --arg p "$_pfp" '(.app_items[$p] // []) | join(" ")' "$STATE/config.json" 2>/dev/null)"; [ -n "$_pfi" ] || _pfi="${_pfall:-data data_de}"
      for _pfd in "/data/user/$_bu/$_pfp" "/data/user_de/$_bu/$_pfp"; do
        case "$_pfd" in /data/user/*) _pft=data ;; *) _pft=data_de ;; esac
        case " $_pfi " in *" $_pft "*) : ;; *) continue ;; esac
        [ -d "$_pfd" ] && { _pfneed="$(nsum "$_pfneed" "$(du_bytes "$_pfd")")"; }
      done
    done < "$_lst"
    _pfdir="$DPATH"; [ -n "$_pfdir" ] || _pfdir="$(backups_dir "$_bu")"
    _pffree="$(fs_free "$_pfdir")"
    if ngt "$_pffree" 0 && ngt "$_pfneed" "$_pffree"; then
      rm -f "$_lst" "$_rcf"
      audit "space preflight abort: estimate=$_pfneed free=$_pffree at $_pfdir (batch of $BATCH_N)"
      printf '{"opid":"%s","percent":0,"phase":"finished","done":true,"ok":false,"code":"ERR_NO_SPACE","n":0,"of":%s,"fails":{},"failed":[],"free":%s,"need":%s}\n' \
        "$OPID" "$BATCH_N" "$_pffree" "$_pfneed" | put_prog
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
    ARGS="$("$JQ" -nc --argjson b "$_base" --arg p "$_p" '$b + {package:$p} | del(.packages)')"
    thermal_pace; rm -f "$STATE/staging/kept.$OPID"
    _run_item backup "$_rcf" "$_p"; _read_rc "$_rcf"
    if [ "$_lok" != true ] && _transient_code "$_lcode"; then
      audit "batch: $_p failed $_lcode, retrying once"
      _run_item backup "$_rcf" "$_p"; _read_rc "$_rcf"
    fi
    _batch_eta "$(( $(date +%s) - _t0 ))"
    if [ "$_lok" = true ]; then _bok=$((_bok + 1))
    elif _skip_code "$_lcode"; then _bskip=$((_bskip + 1))
    else _bfail=$((_bfail + 1)); _bcodes="$_bcodes $_lcode"; printf '%s %s\n' "$_p" "$_lcode" >> "$_bff"; fi
    [ "$_lok" = true ] && [ -n "$_bkeep" ] && [ -f "$STATE/staging/kept.$OPID" ] && sh "$MODDIR/scripts/helper.sh" prune \
      "$("$JQ" -nc --arg p "$_p" --argjson u "$_bu" --argjson k "$_bkeep" '{package:$p,user:$u,keep:$k}' | base64 | tr -d '\n')" >/dev/null 2>&1
  done 3< "$_lst"
  rm -f "$_lst" "$_rcf"; ARGS="$_base"; IN_BATCH=0
  DESTID="$(jget "$_base" '.dest')"; resolve_dest; [ "$DTYPE" != restic ] || { export RESTIC_PASSWORD_FILE="$SECRETS/creds/$DESTID.pass"; mkdir -p "$STATE/cache"; export XDG_CACHE_HOME="$STATE/cache"; }
  cloud_keep "$_bkeep"
  _bver="$(jget "$_base" '.verify')"; { [ -z "$_bver" ] || [ "$_bver" = null ]; } && _bver="$(cfg .verify)"
  if [ "$(jget "$_base" '.mode')" = snapshot ] && [ "$_bok" -gt 0 ] && [ "$_bver" != false ] && [ "$(jget "$_base" '.dry_run')" != true ]; then
    prog 98 verify; DESTID="$(jget "$_base" '.dest')"; resolve_dest
    export RESTIC_PASSWORD_FILE="$SECRETS/creds/$DESTID.pass"; mkdir -p "$STATE/cache"; export XDG_CACHE_HOME="$STATE/cache"
    # nothing written to a damaged repository counts as saved
    [ -z "$DREPO" ] || restic_check || { _bfail=$((_bfail + _bok)); while [ "$_bok" -gt 0 ]; do _bcodes="$_bcodes ERR_VERIFY"; _bok=$((_bok-1)); done; }
  fi
  _bfails="$(printf '%s\n' $_bcodes | "$JQ" -R -s -c 'split("\n")|map(select(length>0))|group_by(.)|map({key:.[0],value:length})|from_entries' 2>/dev/null)"
  case "$_bfails" in ''|null) _bfails='{}' ;; esac
  _bfailed="$("$JQ" -R -s -c 'split("\n")|map(select(length>0)|split(" ")|{pkg:.[0],code:.[1]})' "$_bff" 2>/dev/null)"
  case "$_bfailed" in ''|null) _bfailed='[]' ;; esac
  rm -f "$_bff"
  _bfree="$(fs_free "$(backups_dir "$_bu")" 2>/dev/null)"; case "$_bfree" in ''|*[!0-9]*) _bfree=0 ;; esac
  audit "batch backup done: $_bok ok, $_bfail failed, fails=$_bfails failed=$_bfailed free=$_bfree"
  _bdry=""; _bdf="$STATE/staging/batchdry.$OPID"
  if [ "$(jget "$_base" '.dry_run')" = true ]; then _bdry=",\"dry_run\":true,\"total_bytes\":$("$JQ" -s 'add // 0' "$_bdf" 2>/dev/null || echo 0)"; fi; rm -f "$_bdf"
  batch_finish "$_bok" "$BATCH_N" "$_bfail" "$_bfails" "$_bfree" "$_bfailed" "$_bskip" "$_bdry"; }
restore_batch() {
  _lst="$STATE/staging/batch.$OPID"; _rcf="$STATE/staging/batchrc.$OPID"; mkdir -p "$STATE/staging"
  jget "$ARGS" '.refs[]?' > "$_lst"; printf '%s' "$ARGS" | "$JQ" -c '.cloud[]? | objects' >> "$_lst"
  BATCH_N="$(grep -c . "$_lst" 2>/dev/null)"; case "$BATCH_N" in ''|*[!0-9]*) BATCH_N=0 ;; esac
  [ "$BATCH_N" -gt 0 ] || { rm -f "$_lst"; finish false ERR_NO_REF; return; }
  audit "batch restore start: $BATCH_N backups"
  _base="$ARGS"; IN_BATCH=1; BATCH_I=0; _bok=0; _bfail=0; _bskip=0; _bcodes=""; _bff="$STATE/staging/batchfail.$OPID"; rm -f "$_bff"
  _bu="$(jget "$_base" '.user // 0')"; case "$_bu" in ''|*[!0-9]*) _bu=0 ;; esac
  _BTO="$(cfg .batch_app_timeout)"; case "$_BTO" in ''|null|*[!0-9]*) _BTO=1800 ;; esac
  # the verifier is switched off here, once, and put back by the parent: a subshell runs no
  # EXIT trap, so per-item verifier_off would save "0" as the old value and never restore it.
  verifier_off
  # each restore runs in a SUBSHELL (fds / shell state reclaimed per item) and reports back
  # through a status file; failure codes are tallied so a partial names why, as in backup.
  _ema=0; BATCH_ETA=""
  while IFS= read -r _r <&3; do
    [ -n "$_r" ] || continue
    BATCH_I=$((BATCH_I + 1)); BATCH_CUR="$_r"; _t0="$(date +%s)"; _rfn=restore; _rnm="$(basename "$(dirname "$_r")")"
    case "$_r" in
      '{'*) _rfn=cloud_item; _rnm="$("$JQ" -rn --argjson c "$_r" '$c.package // $c.rref // $c.name // "?"' | tr -d ' \n')"; BATCH_CUR="$_rnm"
            ARGS="$("$JQ" -nc --argjson b "$_base" --argjson c "$_r" '$b + {citem:$c} | del(.refs,.cloud)')"; _r="$_rnm" ;;
      *) ARGS="$("$JQ" -nc --argjson b "$_base" --arg r "$_r" '$b + {ref:$r} | del(.refs,.cloud)')" ;; esac
    thermal_pace
    _run_item "$_rfn" "$_rcf" "$_r"; _read_rc "$_rcf"
    if [ "$_lok" != true ] && _transient_code "$_lcode"; then
      audit "batch: $_r failed $_lcode, retrying once"
      _run_item "$_rfn" "$_rcf" "$_r"; _read_rc "$_rcf"
    fi
    _batch_eta "$(( $(date +%s) - _t0 ))"
    if [ "$_lok" = true ]; then _bok=$((_bok + 1))
    elif _skip_code "$_lcode"; then _bskip=$((_bskip + 1))
    else _bfail=$((_bfail + 1)); _bcodes="$_bcodes $_lcode"; printf '%s %s\n' "$_rnm" "$_lcode" >> "$_bff"; fi
  done 3< "$_lst"
  rm -f "$_lst" "$_rcf"; ARGS="$_base"; IN_BATCH=0; verifier_restore
  _bfails="$(printf '%s\n' $_bcodes | "$JQ" -R -s -c 'split("\n")|map(select(length>0))|group_by(.)|map({key:.[0],value:length})|from_entries' 2>/dev/null)"
  case "$_bfails" in ''|null) _bfails='{}' ;; esac
  _bfree="$(fs_free "$(backups_dir "$_bu")" 2>/dev/null)"; case "$_bfree" in ''|*[!0-9]*) _bfree=0 ;; esac
  _bfailed="$("$JQ" -R -s -c 'split("\n")|map(select(length>0)|split(" ")|{pkg:.[0],code:.[1]})' "$_bff" 2>/dev/null)"
  case "$_bfailed" in ''|null) _bfailed='[]' ;; esac
  rm -f "$_bff"
  audit "batch restore done: $_bok ok, $_bfail failed, fails=$_bfails failed=$_bfailed"
  batch_finish "$_bok" "$BATCH_N" "$_bfail" "$_bfails" "$_bfree" "$_bfailed" "$_bskip"; }

# --- portable config export / import ----------------------------------------------------
# Carry the module's own state (config + jobs + destinations + credentials + keys) to a new
# device. Encrypted with a passphrase because it holds credentials; the same portable age
# format as backups, so it also opens on a PC.
config_export() {
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }   # carries credentials
  crypto_available || { finish false ERR_CRYPTO_UNAVAIL; return; }  # the export is always encrypted
  secrets_init || { finish false ERR_LOCKED; return; }        # creds/keys live on CE storage
  prog 20 exporting ""
  # Honor a configured local-dir destination (e.g. an SD card), same as app/special backups; the
  # default local destination keeps the internal path. Cloud destinations are not supported here.
  resolve_dest
  if [ "$DTYPE" = local ] && [ -n "$DPATH" ] && [ "$DPATH" != "/data/media/0/VDBackup" ]; then
    safe_local_dest "$DPATH" || { finish false ERR_DEST_UNSAFE; return; }
    _xdir="$DPATH/vdbackup/.export"
    dest_ready "$_xdir" || { finish false ERR_DEST_AUTH; return; }
    media_own "${_xdir%/*}"; media_own "$_xdir"
  elif [ "$DTYPE" = local ]; then
    _xdir="/data/media/0/VDBackup/.export"; exec_ns mkdir -p "$_xdir"; media_own "/data/media/0/VDBackup"; media_own "$_xdir"
  else
    finish false ERR_DEST_INCOMPAT; return
  fi
  _xout="$_xdir/vdbackup-config-$(date -u +%Y%m%dT%H%M%SZ).tar.zst.age"
  prog 50 exporting ""
  # config/jobs/dests come from the DE state tree; creds/keys/rclone.conf from CE secrets.
  _rc=""; [ -f "$SECRETS/rclone.conf" ] && _rc="rclone.conf"
  "$TAR" -c -C "$STATE" config.json jobs dests -C "$SECRETS" creds keys $_rc 2>/dev/null \
    | comp "zstd:19" | enc_age "$_xout" \
    || { audit "config export failed"; finish false ERR_TRANSFER; return; }
  exec_ns restorecon "$_xout" 2>/dev/null; media_own "$_xout"
  audit "config exported -> $_xout"
  printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":true,"code":"ERR_NONE","path":"%s"}\n' \
    "$OPID" "$(jstr "$_xout")" | put_prog
}
config_import() {
  PW="$(jget "$ARGS" '.password')"; [ "$PW" = null ] && PW=""
  IREF="$(jget "$ARGS" '.ref')"
  { [ -n "$IREF" ] && [ -f "$IREF" ]; } || { finish false ERR_NO_REF; return; }
  safe_local_dest "$IREF" || { finish false ERR_BAD_REF; return; }   # import only from allowlisted storage (internal or a local-dir dest like SD); rejects .. and system trees
  [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return; }
  crypto_available || { finish false ERR_CRYPTO_UNAVAIL; return; }  # decrypt needs the same pty helper
  secrets_init || { finish false ERR_LOCKED; return; }        # creds/keys land on CE storage
  prog 30 importing ""
  _itmp="$STATE/staging/import.$OPID"; rm -rf "$_itmp"; mkdir -p "$_itmp"
  dec_age "$IREF" | "$ZSTD" -dc 2>/dev/null | "$TAR" -C "$_itmp" -x 2>/dev/null
  if [ ! -f "$_itmp/config.json" ]; then rm -rf "$_itmp"; audit "config import: bad archive or passphrase"; finish false ERR_CRYPTO_PASS; return; fi
  prog 70 importing ""
  # merge config (never blind-overwrite); jobs/dests go to the DE tree, creds/keys/rclone.conf
  # to CE secrets (an older export may still carry them under the archive root).
  "$JQ" -e 'type=="object"' "$STATE/config.json" >/dev/null 2>&1 || echo '{}' > "$STATE/config.json"
  # lists are joined: presets by id (the imported one wins), excluded apps from both sides
  "$JQ" -s '.[0] as $a | .[1] as $b | $a * $b | .format_version = (.format_version // 1)
      | if ($a.presets // $b.presets) then .presets = ([($a.presets // [])[] | select(.id as $i | [($b.presets // [])[].id] | index($i) == null)] + ($b.presets // [])) else . end
      | if ($a.blocklist // $b.blocklist) then .blocklist = ((($a.blocklist // []) + ($b.blocklist // [])) | unique) else . end' "$STATE/config.json" "$_itmp/config.json" > "$STATE/config.json.new" 2>/dev/null \
    && mv "$STATE/config.json.new" "$STATE/config.json" \
    || { rm -rf "$_itmp" "$STATE/config.json.new"; audit "config import: merge failed"; finish false ERR_CONFIG_WRITE; return; }
  for _id in jobs dests; do [ -d "$_itmp/$_id" ] && { mkdir -p "$STATE/$_id"; cp -a "$_itmp/$_id/." "$STATE/$_id/" 2>/dev/null; }; done
  [ -d "$_itmp/creds" ] && { mkdir -p "$SECRETS/creds"; cp -a "$_itmp/creds/." "$SECRETS/creds/" 2>/dev/null; }
  # this device keeps its own key, or its encrypted backups would list as locked. The imported one is added after it:
  # age tries every key in the file, so the other device's backups open too.
  mkdir -p "$SECRETS/keys"; _ik="$_itmp/keys/age.key"; _ok="$SECRETS/keys/age.key"
  if [ -f "$_ik" ]; then
    if grep -q '^AGE-SECRET-KEY-' "$_ok" 2>/dev/null; then
      grep '^AGE-SECRET-KEY-' "$_ik" | while IFS= read -r _il; do grep -qxF -- "$_il" "$_ok" || printf '%s\n' "$_il" >> "$_ok"; done
    else cp -a "$_itmp/keys/." "$SECRETS/keys/" 2>/dev/null; fi
  fi
  if [ -f "$_itmp/rclone.conf" ]; then   # remotes too: only one with the same name is replaced
    _rn="$STATE/staging/rnames.$OPID"; sed -n 's/^\[\(.*\)\] *$/\1/p' "$_itmp/rclone.conf" > "$_rn"; _rk=1
    { [ -f "$SECRETS/rclone.conf" ] && while IFS= read -r _rl || [ -n "$_rl" ]; do
        case "$_rl" in '['*']'*) _rs="${_rl#?}"; _rs="${_rs%]*}"; _rk=1; grep -qxF -- "$_rs" "$_rn" && _rk=0 ;; esac
        [ "$_rk" = 1 ] && printf '%s\n' "$_rl"; done < "$SECRETS/rclone.conf"
      printf '\n'; cat "$_itmp/rclone.conf"; } > "$SECRETS/rclone.conf.new" && mv -f "$SECRETS/rclone.conf.new" "$SECRETS/rclone.conf"; rm -f "$_rn"
  fi
  chmod 700 "$STATE/jobs" "$STATE/dests" "$SECRETS/creds" "$SECRETS/keys" 2>/dev/null
  chmod 600 "$STATE/config.json" 2>/dev/null
  for _f in "$SECRETS/creds"/* "$SECRETS/keys"/* "$SECRETS/rclone.conf"; do [ -f "$_f" ] && chmod 600 "$_f" 2>/dev/null; done
  rm -rf "$_itmp"
  audit "config imported from $IREF"
  finish true ERR_NONE
}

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
# A pull is written beside the final folder under a hidden name and swapped in when whole, so a failed or cancelled
# download never costs the local copy and is never listed as a backup. BK_PART is dropped by the exit trap.
pull_part() {   # <pkg dir>; sets BK_PART
  for _op in "$1"/.part.*; do [ -d "$_op" ] && ! op_alive "${_op##*/.part.}" && rm -rf "$_op"; done
  BK_PART="$1/.part.$OPID"; rm -rf "$BK_PART"; mkdir -p "$BK_PART"
}
pull_commit() {   # <final dir>; 1 = finished with an error
  if [ ! -f "$BK_PART/manifest.json" ]; then audit "pull: no manifest $PKG"; finish false ERR_NO_BACKUP; return 1; fi
  if [ -f "$BK_PART/manifest.json.sha256" ] && [ "$(cat "$BK_PART/manifest.json.sha256")" != "$(sha256sum "$BK_PART/manifest.json" | cut -d' ' -f1)" ]; then
    audit "pull: manifest damaged $PKG"; finish false ERR_MANIFEST_SHA; return 1; fi
  _pold=""
  if [ -d "$1" ]; then
    [ -e "$1/.pinned" ] && cp -a "$1/.pinned" "$BK_PART/" 2>/dev/null
    _pold="$BK_PART.old"; mv "$1" "$_pold" || { audit "pull: could not set the local copy aside $PKG"; finish false ERR_RESTORE; return 1; }
  fi
  if ! mv "$BK_PART" "$1"; then
    [ -n "$_pold" ] && mv "$_pold" "$1"
    audit "pull: swap failed $PKG"; finish false ERR_RESTORE; return 1; fi
  BK_PART=""; [ -n "$_pold" ] && rm -rf "$_pold"
  media_own -R "$1"
}
# What <rref> names in a cloud and where it lives here. Folder and /data/adb backups sit one level deeper there:
# .paths/<folder>/<ts>_<ts> is .paths/<folder>_<ts> here. Sets PKG, _tsvc, BACKUPS, _cbase and _ddir.
cloud_ref() {
  case "$1" in ''|/*|*..*|*' '*) finish false ERR_INVALID_REF; return 1 ;; esac
  case "$1" in
    .paths/*|.adb/*)
      PKG="${1%/*}"; _tsvc="${1##*/}"; _crn="${PKG#.*/}"
      case "$PKG:$_crn" in *:|*:*[!A-Za-z0-9._-]*|.paths:*|.adb:*) finish false ERR_INVALID_REF; return 1 ;; esac
      case "$_tsvc" in [0-9]*Z*) : ;; *) finish false ERR_INVALID_REF; return 1 ;; esac
      case "$_tsvc" in *[!0-9TZ_]*) finish false ERR_INVALID_REF; return 1 ;; esac
      case "$PKG" in .adb/*) U=0 ;; esac; BACKUPS="$(backups_dir "$U")"; _cbase="$BACKUPS/${PKG%%/*}"
      case "$PKG" in .adb/*) _ddir="$_cbase/${_tsvc%%_*}" ;; *) _ddir="$_cbase/${_crn}_${_tsvc%%_*}" ;; esac ;;
    *)
      PKG="${1%%/*}"; _tsvc="${1#*/}"; valid_pkg "$PKG" || { finish false ERR_NO_PACKAGE; return 1; }
      case "$_tsvc" in ''|*/*) finish false ERR_INVALID_REF; return 1 ;; esac
      BACKUPS="$(backups_dir "$U")"; _cbase="$BACKUPS/$PKG"; _ddir="$_cbase/$_tsvc" ;; esac; }
# One item of a restore of several from the clouds: a snapshot or a Mirror is restored from where it is, anything else is
# fetched first. The copy fetched for this goes away once it is restored.
cloud_item() {
  _ci="$(printf '%s' "$ARGS" | "$JQ" -c '.citem')"; _cit="$("$JQ" -rn --argjson c "$_ci" '$c.type // empty')"; _cbs="$(printf '%s' "$ARGS" | "$JQ" -c 'del(.citem)')"
  ARGS="$("$JQ" -nc --argjson b "$_cbs" --argjson c "$_ci" '$b + ($c | {dest,rref,folder,message_id,name,snapshot,package,mode} | with_entries(select(.value != null)))')"
  case "$_cit" in
    restic|mirror) restore; return ;;
    telegram) _cif=do_telegram_pull ;; rclone) _cif=do_rclone_pull ;; gdrive) _cif=do_gdrive_pull ;;
    *) finish false ERR_INVALID_REF; return ;; esac
  PULL_HAVE=""; PULL_REUSE=1; "$_cif"
  [ "$LAST_OK" = true ] || { [ -z "${BK_PART:-}" ] || rm -rf "${BK_PART:?}"; BK_PART=""; return; }
  _cid="$_ddir"; _cih="$PULL_HAVE"; LAST_OK=false; LAST_CODE=ERR_UNKNOWN
  ARGS="$("$JQ" -nc --argjson b "$_cbs" --arg r "$_cid" '$b + {ref:$r}')"; restore
  if [ "$LAST_OK" = true ] && [ -z "$_cih" ]; then rm -rf "${_cid:?}"; rmdir "${_cid%/*}" 2>/dev/null; fi; }
pull_have() {   # the same backup is already here whole: nothing to fetch
  [ "${PULL_REUSE:-0}" = 1 ] && [ -s "$_ddir/manifest.json" ] || return 1; PULL_HAVE=1; finish true ERR_NONE; }
# Delete snapshots from a restic repository, by full id, and only those this app made. Then free the space they held: if that
# part fails the snapshots are gone all the same, and the next time frees it.
do_snapshot_delete() {
  resolve_dest; { [ "$DTYPE" = restic ] && [ -n "$DREPO" ]; } || { finish false ERR_NO_REPO; return; }
  _sdi="$(printf '%s' "$ARGS" | "$JQ" -r '.snapshots[]? | strings')"
  [ -n "$_sdi" ] && [ -z "$(printf '%s\n' "$_sdi" | grep -vxE '[0-9a-f]{64}')" ] || { finish false ERR_INVALID_REF; return; }
  case "$DREPO" in /*) : ;; *) net_guard || return ;; esac
  need_cloud_bin restic || return
  export RESTIC_PASSWORD_FILE="$SECRETS/creds/$DESTID.pass"; mkdir -p "$STATE/cache"; export XDG_CACHE_HOME="$STATE/cache"
  prog 10 preparing "$DESTID"
  _sdo="$(exec_ns "$RESTIC" -r "$DREPO" snapshots --no-lock --tag vdbackup --json 2>/dev/null | "$JQ" -r '.[].id' 2>/dev/null)"
  for _sd in $_sdi; do printf '%s\n' "$_sdo" | grep -qxF "$_sd" || { audit "snapshot-delete refused, not one of ours in $DESTID: $_sd"; finish false ERR_NO_BACKUP; return; }; done
  prog 30 finalizing "$DESTID"; exec_ns "$RESTIC" -r "$DREPO" unlock >/dev/null 2>&1
  # shellcheck disable=SC2086
  restic_run forget $_sdi || { audit "snapshot-delete failed in $DESTID"; finish false ERR_DELETE; return; }
  audit "snapshot-delete in $DESTID: $(printf '%s' "$_sdi" | tr '\n' ' ')"
  prog 60 finalizing "$DESTID"; restic_run prune || { audit "snapshot-delete: space in $DESTID not freed yet"; warn_mark WARN_SNAPSHOT_SPACE; }
  finish true ERR_NONE; }
do_telegram_pull() {   # download a backup from Telegram into local storage; it then restores via the normal flow
  MID="$(jget "$ARGS" '.message_id')"; case "$MID" in ''|*[!0-9-]*) finish false ERR_INVALID_REF; return ;; esac
  NAME="$(jget "$ARGS" '.name')"
  U="$(jget "$ARGS" '.user // 0')"; case "$U" in ""|*[!0-9]*) U=0 ;; esac
  case "$NAME" in
    */*) finish false ERR_INVALID_REF; return ;;
    *__*.vdb.tar) _rest="${NAME%.vdb.tar}"; cloud_ref "${_rest%%__*}/${_rest#*__}" || return ;;
    *__*.vdbf.tar) _rest="${NAME%.vdbf.tar}"; cloud_ref ".paths/${_rest%__*}/${_rest##*__}" || return ;;
    adb__*.vdba.tar) _rest="${NAME%.vdba.tar}"; cloud_ref ".adb/adb/${_rest##*__}" || return ;;
    *) finish false ERR_INVALID_REF; return ;; esac
  pull_have && return
  net_guard || return
  [ -x "$TGBIN" ] || { finish false ERR_TG_BIN; return; }
  tg_authed || { finish false ERR_TG_AUTH; return; }
  prog 10 fetching "$PKG"; audit "telegram-pull start $PKG msg $MID"
  media_own "$BACKUPS"; media_own "$_cbase"
  pull_part "$_cbase"
  prog 30 extracting "$PKG"
  # stream the reassembled object straight into tar: no full copy staged. pipefail is NOT assumed here,
  # so a sentinel catches a download failure (the pipeline otherwise only sees tar's exit). A short or
  # failed stream (sentinel set, or tar error) stays in the hidden folder and is dropped.
  _dlsent="$STATE/staging/dlsent.$OPID"; rm -f "$_dlsent"; mkdir -p "$STATE/staging"
  { tg_cmd download --ref "$MID" --stdout --opid "$OPID" || : > "$_dlsent"; } | exec_ns "$TAR" -C "$BK_PART" -x
  _tarrc=$?
  if [ -f "$_dlsent" ] || [ "$_tarrc" != 0 ]; then
    rm -f "$_dlsent"; audit "telegram-pull download/extract failed $PKG"; finish false ERR_DOWNLOAD; return; fi
  rm -f "$_dlsent"
  pull_commit "$_ddir" || return
  prog 97 done "$PKG"; audit "telegram-pull done $PKG -> $_ddir"
  finish true ERR_NONE
}
do_rclone_pull() {   # download an rclone remote-only backup into local storage; it then restores via the normal flow
  _rref="$(jget "$ARGS" '.rref')"
  U="$(jget "$ARGS" '.user // 0')"; case "$U" in ""|*[!0-9]*) U=0 ;; esac
  cloud_ref "$_rref" || return; pull_have && return
  resolve_dest
  { [ "$DTYPE" = rclone ] && [ -n "$DREMOTE" ]; } || { finish false ERR_INVALID_REF; return; }
  net_guard || return
  need_cloud_bin rclone || return
  prog 10 fetching "$PKG"; audit "rclone-pull start $PKG from $DESTID:$_rref"
  media_own "$BACKUPS"; media_own "$_cbase"; pull_part "$_cbase"
  rclone_live fetching 90 copy "$DREMOTE:$(remote_pfx)/$PKG/$_tsvc" "$BK_PART" \
    || { audit "rclone-pull download failed $PKG"; finish false ERR_DOWNLOAD; return; }
  pull_commit "$_ddir" || return
  prog 97 done "$PKG"; audit "rclone-pull done $PKG -> $_ddir"
  finish true ERR_NONE
}
do_gdrive_pull() {   # download a gdrive remote-only backup (its Drive folder) into local storage; then restores via the normal flow
  _rref="$(jget "$ARGS" '.rref')"; _gfolder="$(jget "$ARGS" '.folder')"
  U="$(jget "$ARGS" '.user // 0')"; case "$U" in ""|*[!0-9]*) U=0 ;; esac
  cloud_ref "$_rref" || return; pull_have && return
  case "$_gfolder" in ''|*[!A-Za-z0-9_-]*) finish false ERR_INVALID_REF; return ;; esac   # Drive file-id charset
  resolve_dest
  [ "$DTYPE" = gdrive ] || { finish false ERR_INVALID_REF; return; }
  net_guard || return
  companion_ensure || { finish false ERR_COMPANION; return; }
  drive_ok "$(drive_cmd check)" || { finish false ERR_DRIVE_CONSENT; return; }
  prog 10 fetching "$PKG"; audit "gdrive-pull start $PKG from $DESTID:$_rref"
  _lf="$(drive_cmd list-folder -e id "$_gfolder")"
  drive_ok "$_lf" || { audit "gdrive-pull list failed $PKG: $(drive_err "$_lf")"; finish false ERR_DOWNLOAD; return; }
  _n="$(printf '%s' "$_lf" | "$JQ" -r '.data.files | length' 2>/dev/null)"; case "$_n" in ''|*[!0-9]*) _n=0 ;; esac
  [ "$_n" -gt 0 ] || { audit "gdrive-pull empty folder $PKG"; finish false ERR_NO_BACKUP; return; }
  media_own "$BACKUPS"; media_own "$_cbase"; pull_part "$_cbase"
  _dl="$(companion_resdir)/dl.$OPID"; exec_ns rm -rf "$_dl"; exec_ns mkdir -p "$_dl"; companion_own "$_dl" 0700
  _k=0
  while [ "$_k" -lt "$_n" ]; do
    _fid="$(printf '%s' "$_lf" | "$JQ" -r ".data.files[$_k].id // empty" 2>/dev/null)"
    _fnm="$(printf '%s' "$_lf" | "$JQ" -r ".data.files[$_k].name // empty" 2>/dev/null)"
    _k=$((_k+1))
    case "$_fnm" in ''|*/*|*..*|.) continue ;; esac   # the file name feeds the local backup path
    case "$_fid" in ''|*[!A-Za-z0-9_-]*) continue ;; esac
    exec_ns rm -f "$_dl/$_fnm"
    DRIVE_GROW="$_dl/$_fnm"
    _dd="$(drive_cmd download -e id "$_fid" -e dst "$_dl/$_fnm")"
    DRIVE_GROW=""; drive_ok "$_dd" \
      || { exec_ns rm -rf "$_dl"; audit "gdrive-pull download failed $_fnm: $(drive_err "$_dd")"; finish false ERR_DOWNLOAD; return; }
    exec_ns cp "$_dl/$_fnm" "$BK_PART/$_fnm" \
      || { exec_ns rm -rf "$_dl"; audit "gdrive-pull stage failed $_fnm"; finish false ERR_DOWNLOAD; return; }
    exec_ns rm -f "$_dl/$_fnm"
  done
  exec_ns rm -rf "$_dl"
  pull_commit "$_ddir" || return
  prog 97 done "$PKG"; audit "gdrive-pull done $PKG -> $_ddir"
  finish true ERR_NONE
}
# Set or clear an app's install source (packages.xml). Standalone, applies after reboot.
do_install_source() {
  _isp="$(jget "$ARGS" '.package')"
  _ismd="$(jget "$ARGS" '.mode')"; case "$_ismd" in clear|store) ;; *) _ismd=clear ;; esac
  _isin="$(jget "$ARGS" '.installer')"; { [ -z "$_isin" ] || [ "$_isin" = null ]; } && _isin=com.android.vending
  valid_pkg "$_isp" || { finish false ERR_BAD_PKG; return; }
  if install_source_set "$_isp" "$_ismd" "$_isin"; then finish true ERR_NONE; else finish false ERR_INSTALL_SOURCE; fi
}

# Integrity sweep: re-check every local Full backup against the checksums it recorded at write time,
# so silent corruption or truncation of a stored backup (bit rot, a full disk mid-copy) is surfaced
# before the user ever needs to restore it. Read-only. A plaintext backup gets a full per-archive
# re-hash; an encrypted backup cannot be hashed without its passphrase, so it is checked for presence
# and non-empty archives plus its own manifest.full.age. The op always finishes ok (the sweep ran);
# the pass/fail tally lands in sweep_result.json for the WebUI to show.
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
    for _t in $(dec_stub_dev "$1/stub.dev.age" 2>/dev/null | "$JQ" -r '.types[]? // empty' 2>/dev/null); do
      ls "$1/$_t".* >/dev/null 2>&1 || { _bad="missing:$_t"; return; }
    done
    return
  fi
  _bn="$("$JQ" -r 'select(.mode == "differential") | .base // "?"' "$_m" 2>/dev/null)"
  [ -z "$_bn" ] || [ -f "$(dirname "$1")/$_bn/manifest.json" ] || { _bad="base:$_bn"; return; }
  # <archive> TAB <sha256>, from the item list or from the single-archive manifests
  _swi="$STATE/staging/sweepi.$OPID"
  "$JQ" -r '((.items // [])[], (if .archive then . else empty end)) | select((.archive // "") != "" and (.sha256 // "") != "") | "\(.sha256) \(.archive)"' "$_m" > "$_swi" 2>/dev/null
  while read -r _vw _va <&4; do
    _vg="$(sha256sum "$1/$_va" 2>/dev/null | cut -d' ' -f1)"; [ -n "$_vg" ] || _vg="$(sha256sum "$1/$_va" 2>/dev/null | cut -d' ' -f1)"
    [ "$_vg" = "$_vw" ] || { _bad="$_va"; break; }
  done 4< "$_swi"
  rm -f "$_swi"; [ -z "$_bad" ] || return
  # the APKs have no recorded hash: zstd carries its own content checksum
  for _va in $("$JQ" -r '.package.apk.files[]? // empty' "$_m" 2>/dev/null); do
    case "$_va" in *.age) [ -s "$1/$_va" ] ;; *) "$ZSTD" -tq "$1/$_va" >/dev/null 2>&1 ;; esac || { _bad="$_va"; return; }
  done
}
do_integrity_sweep() {
  U="$(jget "$ARGS" '.user // 0')"; case "$U" in ''|*[!0-9]*) U=0 ;; esac
  _res="$STATE/sweep_result.json"; rm -f "$_res"   # a cancelled run must not leave the previous verdict behind
  _roots="$(backups_dir "$U")"
  for _dj in "$STATE"/dests/*.json; do
    [ -f "$_dj" ] || continue
    [ "$("$JQ" -r '.type // "local"' "$_dj" 2>/dev/null)" = local ] || continue
    _dp="$("$JQ" -r '.path // empty' "$_dj" 2>/dev/null)"; case "$_dp" in ''|null|*..*) continue ;; esac
    _roots="$_roots
$_dp/vdbackup"
  done
  # app backups sit at <root>/<pkg>/<ts>, special / folder / system-file / KeyStore ones at <root>/.<kind>/<name>
  _swl="$STATE/staging/sweep.$OPID"; mkdir -p "$STATE/staging"
  printf '%s\n' "$_roots" | while IFS= read -r _r; do
    [ -d "$_r" ] || continue
    for _m in "$_r"/*/*/manifest.json "$_r"/.special/*/manifest.json "$_r"/.paths/*/manifest.json "$_r"/.adb/*/manifest.json "$_r"/.keystore/*/manifest.json; do
      [ -f "$_m" ] && printf '%s\n' "${_m%/manifest.json}"; done
  done > "$_swl"
  _tot="$(grep -c . "$_swl")"; case "$_tot" in ''|*[!0-9]*) _tot=0 ;; esac
  _chk=0; _okc=0; _failj=""; _ffirst=1
  while IFS= read -r _bd <&3; do
    _pkg="$(basename "$(dirname "$_bd")")"; _chk=$((_chk+1))
    prog "$(( 5 + _chk * 90 / _tot ))" verify "$_pkg"
    sweep_check "$_bd"
    if [ -n "$_bad" ]; then
      [ "$_ffirst" = 1 ] || _failj="$_failj,"; _ffirst=0
      _failj="$_failj{\"package\":\"$(jstr "$_pkg")\",\"backup\":\"$(jstr "$(basename "$_bd")")\",\"problem\":\"$(jstr "$_bad")\"}"
      audit "integrity FAIL $_pkg/$(basename "$_bd"): $_bad"
    else _okc=$((_okc+1)); fi
  done 3< "$_swl"
  rm -f "$_swl"
  printf '{"checked":%s,"ok":%s,"failed":[%s]}\n' "$_chk" "$_okc" "$_failj" > "$_res.tmp" && mv -f "$_res.tmp" "$_res"
  audit "integrity sweep: checked=$_chk ok=$_okc"
  printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":true,"code":"ERR_NONE","sweep":{"checked":%s,"failed":%s}}\n' "$OPID" "$_chk" "$((_chk-_okc))" | put_prog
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
  snapshot-delete) do_snapshot_delete ;;
  install-source)  do_install_source ;;
  integrity-sweep) do_integrity_sweep ;;
  keep-source)     do_keep_source ;;
  *)               finish false ERR_UNKNOWN_VERB ;;
esac
keep_source_start
