#!/system/bin/sh
# ======================================================================
#  VD BACKUP  ::  shared backend library (COMMON SSOT)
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
#  A vendored copy of the shared backend library. The region between the
#  markers is fleet-canonical (tooling/common-parity.sh enforces it byte-for-byte).
#  MODDIR must be set before sourcing; STATE + VDTOOL are the only lines outside
#  the region a module may change.
STATE=/data/adb/vdbackup
VDTOOL=vdbackup

# >>> COMMON SSOT >>>  (common-parity: byte-identical to the canonical scripts/common.sh)
umask 022    # managers run module scripts with umask 0; a file with secrets still sets 077 where it is written
# In mksh, Android's sh, printf is the program in /system/bin, and the kernel refuses an argument over 128 KB: a long
# list then came out empty. The two plain forms go through the builtin print, which has no limit and starts no process.
case "${KSH_VERSION:-}" in *MIRBSD*)
  printf() {
    if [ $# = 2 ]; then
      case "$1" in
        '%s')   print -rn -- "$2"; return "$?" ;;
        '%s\n') print -r -- "$2"; return "$?" ;;
      esac
    fi
    command printf "$@"
  } ;;
esac
LOGS="$STATE/logs"
STAGING="$STATE/staging"
CONFIG="$STATE/config.json"
STAGEREG="$STATE/.staging"
_STAGE_ROOTS=""

# --- resolve ABI and bundled-binary PATH --------------------------------
abi="$(getprop ro.product.cpu.abi)"
case "$abi" in
  arm64-v8a)   BINABI=arm64-v8a   ;;
  armeabi-v7a) BINABI=armeabi-v7a ;;
  x86_64)      BINABI=x86_64      ;;
  x86)         BINABI=x86         ;;
  *)           BINABI=arm64-v8a   ;;
esac
BIN="$MODDIR/bin/$BINABI"
export PATH="$BIN:$PATH"
export LD_LIBRARY_PATH="$BIN/lib:${LD_LIBRARY_PATH:-}"
JQ="$BIN/jq"

mkdir -p "$LOGS" "$STAGING" 2>/dev/null

# pm/dumpsys are app_process based: run them with a CLEAN env, or the bundled Termux libs on
# LD_LIBRARY_PATH shadow ART's and binder marshalling fails on some ROMs. These wrappers shadow
# the bare calls; bundled binaries keep LD_LIBRARY_PATH via their full $BIN path.
pm()      { /system/bin/env -u LD_LIBRARY_PATH -u LD_PRELOAD PATH=/system/bin:/system_ext/bin:/vendor/bin:/product/bin /system/bin/pm "$@"; }
dumpsys() { /system/bin/env -u LD_LIBRARY_PATH -u LD_PRELOAD PATH=/system/bin:/system_ext/bin:/vendor/bin:/product/bin /system/bin/dumpsys "$@"; }
cmd()     { /system/bin/env -u LD_LIBRARY_PATH -u LD_PRELOAD PATH=/system/bin:/system_ext/bin:/vendor/bin:/product/bin /system/bin/cmd "$@"; }

# Every write-path shell enters init's mount namespace, matching the manager's own view.
# The `--` ends toybox nsenter's option parsing so the command after it is verbatim.
if command -v nsenter >/dev/null 2>&1; then exec_ns() { nsenter --mount=/proc/1/ns/mnt -- "$@"; }
else exec_ns() { "$@"; }; fi
fw() { exec_ns /system/bin/env -u LD_LIBRARY_PATH -u LD_PRELOAD PATH=/system/bin:/system_ext/bin:/vendor/bin:/product/bin "$@"; }

# --- JSON + logging helpers ---------------------------------------------
jstr() { printf '%s' "$1" | "$JQ" -Rsa . | sed -e 's/^"//' -e 's/"$//'; }
ok()   { printf '%s\n' "{\"ok\":true${1:+,$1}}"; }   # a plain form: an answer can pass the 128 KB of an argument
err()  { printf '%s\n' "{\"ok\":false,\"code\":\"$1\",\"message\":\"$(jstr "$2")\"}"; }
jget() { printf '%s' "$1" | "$JQ" -r "$2" 2>/dev/null; }
cfg()  { "$JQ" -r "$1 | select(. != null)" "$CONFIG" 2>/dev/null; }   # not `// empty`: that drops a saved false
valid_pkg() { case "$1" in ''|null|.*|*.|*..*|*[!A-Za-z0-9._]*) return 1 ;; *.*) return 0 ;; *) return 1 ;; esac; }
SMMOD=/data/adb/modules/vdsysmount
_sysmount_seed() {
  [ -f "$SMMOD/module.prop" ] && return 0
  mkdir -p "$SMMOD"
  printf 'id=vdsysmount\nname=System app mounts\nversion=v1.0\nversionCode=1\nauthor=VD\ndescription=Systemless system-app mounts. Never changes the real /system partition.\n' > "$SMMOD/module.prop"
}
_sysmount_meta() {
  mkdir -p "$SMMOD/.vdmeta/$1" 2>/dev/null
  printf 'by=%s\nts=%s\n' "$VDTOOL" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$SMMOD/.vdmeta/$1/$2" 2>/dev/null
}
_sysmount_prune_if_empty() {
  [ -d "$SMMOD" ] || return 0
  for _spd in "$SMMOD"/system/app/* "$SMMOD"/system/priv-app/*; do [ -d "$_spd" ] && return 0; done
  rm -rf "$SMMOD"; audit_line '"msg":"sysmount-prune removed vdsysmount"'; return 1
}
# Already mounted? echo "<by> <sub>" and return 0 if <pkg> has a .vdmeta marker (either sub), else 1.
# by = the tool that mounted it (vdinstaller or vdbackup); the collision guard warns before a re-mount.
_sysmount_collision() {   # <pkg>
  for _csub in app priv-app; do
    [ -f "$SMMOD/.vdmeta/$_csub/$1" ] || continue
    _cby="$(sed -n 's/^by=//p' "$SMMOD/.vdmeta/$_csub/$1" 2>/dev/null)"; [ -n "$_cby" ] || _cby=unknown
    printf '%s %s' "$_cby" "$_csub"; return 0
  done
  return 1
}
# Cross-tool mutex for the shared vdsysmount module (VDInstaller and VDBackup both mutate it). The lock dir
# lives OUTSIDE the mounted module so it never leaks into /system. A SIGKILLed holder cannot release it, so a
# lock older than 30s is stolen (a reboot can power the device off, so waiting for the boot-sweep is not acceptable).
SMLOCK=/data/adb/.vdsysmount.lock
_SM_HELD=0
# Directory lock that names its owner, for state shared across tools and processes. It is taken over only when the
# owner is gone (10 min cover a pid reused after a reboot, 60 s a lock without a pid), and by renaming it first: two
# waiters can never both remove it, and a slow but living owner keeps it.
_lock_take() {   # <dir> <tries of 0.2 s>
  _lk=0
  until mkdir "$1" 2>/dev/null; do
    _lkp="$(cat "$1/pid" 2>/dev/null)"; _lka="$(stat -c %Y "$1" 2>/dev/null)"
    case "$_lka" in ''|*[!0-9]*) _lka=0 ;; *) _lka=$(( $(date +%s) - _lka )); [ "$_lka" -ge 0 ] || _lka=0 ;; esac   # a clock that stepped back: age 0, a dead owner still loses it
    case "$_lkp" in
      ''|*[!0-9]*) _lkm=60 ;;
      *) if kill -0 "$_lkp" 2>/dev/null; then _lkm=600; else _lkm=-1; fi ;;
    esac
    if [ "$_lka" -gt "$_lkm" ] && mv "$1" "$1.$$" 2>/dev/null; then
      if [ "$(cat "$1.$$/pid" 2>/dev/null)" = "$_lkp" ]; then rm -f "$1.$$/pid"; rmdir "$1.$$" 2>/dev/null; continue; fi
      [ -e "$1" ] || mv "$1.$$" "$1" 2>/dev/null   # it changed hands meanwhile: give it back
    fi
    _lk=$((_lk+1)); [ "$_lk" -ge "$2" ] && return 1
    sleep 0.2
  done
  echo $$ > "$1/pid"
}
_lock_free() {   # <dir>: only the owner's own lock
  if [ "$(cat "$1/pid" 2>/dev/null)" = "$$" ]; then rm -f "$1/pid"; rmdir "$1" 2>/dev/null; fi
}
_sysmount_lock() { _lock_take "$SMLOCK" 50 || return 1; _SM_HELD=1; }
_sysmount_unlock() { _lock_free "$SMLOCK"; _SM_HELD=0; }
new_opid() { printf 'op-%s-%s' "$(date +%s)" "$$"; }
# audit_line: stamp ts, append one JSON line to the audit log. The caller composes the
# JSON body (jstr-escaped values); each module layers its own audit() wrapper on top.
audit_line() { printf '%s\n' "{\"ts\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",$1}" >> "$LOGS/audit.jsonl" 2>/dev/null; }
# Keep only the newest <keep> *.bak in <dir>; prune the rest (XML backups accumulate otherwise).
prune_backups() {   # <dir> <keep>
  _pk="${2:-10}"
  ls -1t "$1"/*.bak 2>/dev/null | tail -n +"$((_pk+1))" | while IFS= read -r _f; do rm -f "$_f"; done
}

# Only APKs for PackageManager use /data/local/tmp. Register the physical
# directory in this shell. A failed allocation must never remove a collision.
_stage_new() {
  STAGE_NEW=""
  [ ! -L "$STAGEREG" ] && mkdir -p "$STAGEREG" &&
    [ "$(realpath "$STAGEREG")" = "$STAGEREG" ] && chmod 700 "$STAGEREG" &&
    [ "$(stat -c %u:%a "$STAGEREG")" = "$(id -u):700" ] || return 1
  # Reserve a random token in the private registry before creating the
  # matching PackageManager directory. Never adopt an existing directory.
  _reg="$(mktemp "$STAGEREG/XXXXXXXXXXXXXXXX")" || return 1
  _tok="${_reg##*/}"
  _sp="/data/local/tmp/.$_tok"
  if ! mkdir -m 700 "$_sp"; then rm -f "$_reg"; return 1; fi
  if [ "$(realpath "$_sp")" = "$_sp" ] &&
     [ "$(stat -c %u:%a "$_sp")" = "$(id -u):700" ] &&
     stat -c %d:%i "$_sp" > "$_reg" && [ -s "$_reg" ]; then
    _STAGE_ROOTS="$_STAGE_ROOTS $_sp"
    STAGE_NEW="$_sp"
  else
    rmdir "$_sp" && rm -f "$_reg"
    return 1
  fi
}

_stage_free() {
  _tok="${1##*/.}"
  case "$_tok" in ''|*[!A-Za-z0-9]*) return 1 ;; esac
  _reg="$STAGEREG/$_tok"
  [ "$1" = "/data/local/tmp/.$_tok" ] && [ ! -L "$_reg" ] || return 1
  [ -f "$_reg" ] || return 0
  if [ -e "$1" ] || [ -L "$1" ]; then
    [ -d "$1" ] && [ "$(realpath "$1")" = "$1" ] &&
      [ "$(stat -c %u "$1")" = "$(id -u)" ] || return 1
    # Registrations from older releases have no device/inode field.
    if [ -s "$_reg" ]; then
      [ "$(stat -c %d:%i "$1")" = "$(cat "$_reg")" ] || return 1
    fi
    rm -rf "$1" || return 1
  fi
  rm -f "$_reg"
}
_stage_free_all() { for _sr in $_STAGE_ROOTS; do _stage_free "$_sr"; done; _STAGE_ROOTS=""; }

# --- ABX-aware system-XML editing (SSAID, packages.xml, netpolicy ...) ---
# HARD house rule: EVERY Android XML the module touches is checked for ABX (ABX\0 magic) and
# decoded before edit / re-encoded after. Primary = the device's AOSP abx2xml/xml2abx
# (app_process wrappers, so clear LD_LIBRARY_PATH or Termux libs shadow ART's libz); fallback =
# the bundled standalone converter (bin/<abi>, no app_process) for pre-A12 / where app_process fails.
is_abx() { [ "$(head -c3 "$1" 2>/dev/null)" = ABX ]; }
abx_to_xml() {
  if [ -x /system/bin/abx2xml ] && /system/bin/env -u LD_LIBRARY_PATH -u LD_PRELOAD PATH=/system/bin:/system_ext/bin:/vendor/bin:/product/bin /system/bin/abx2xml "$1" "$2" 2>/dev/null && [ -s "$2" ]; then return 0; fi
  [ -x "$BIN/abx2xml" ] && "$BIN/abx2xml" "$1" "$2" 2>/dev/null && [ -s "$2" ]; }
xml_to_abx() {
  if [ -x /system/bin/xml2abx ] && /system/bin/env -u LD_LIBRARY_PATH -u LD_PRELOAD PATH=/system/bin:/system_ext/bin:/vendor/bin:/product/bin /system/bin/xml2abx "$1" "$2" 2>/dev/null && [ -s "$2" ]; then return 0; fi
  [ -x "$BIN/xml2abx" ] && "$BIN/xml2abx" "$1" "$2" 2>/dev/null && [ -s "$2" ]; }
# Centralised ABX-aware in-place edit: decode -> <editor> on plaintext (<in> <out>) -> re-encode ->
# round-trip decode and assert <count-pat> count is unchanged (catches a lossy encode) -> optional
# <verify> on the re-decoded result -> backup live under <bakdir> -> atomic swap preserving
# owner/mode/SELinux. The live file is NEVER touched unless every step passed. Sets XMLEDIT_BAK.
xml_edit() {  # <file> <editor> <count-pat> <verify> <bakdir>
  _xf="$1"; _xe="$2"; _xcp="$3"; _xvf="$4"; _xbd="$5"; XMLEDIT_BAK=""
  [ -f "$_xf" ] || return 1
  _xabx=no; is_abx "$_xf" && _xabx=yes
  if [ "$_xabx" = yes ]; then { [ -x /system/bin/abx2xml ] && [ -x /system/bin/xml2abx ]; } || { [ -x "$BIN/abx2xml" ] && [ -x "$BIN/xml2abx" ]; } || return 1; fi
  _xi="$STAGING/xe.$OPID.in"; _xo="$STAGING/xe.$OPID.out"; _xn="$STAGING/xe.$OPID.enc"; _xc="$STAGING/xe.$OPID.chk"
  rm -f "$_xi" "$_xo" "$_xn" "$_xc"
  if [ "$_xabx" = yes ]; then abx_to_xml "$_xf" "$_xi" || { rm -f "$_xi"; return 1; }
  else cp "$_xf" "$_xi" || return 1; fi
  [ -s "$_xi" ] || { rm -f "$_xi"; return 1; }
  "$_xe" "$_xi" "$_xo" || { rm -f "$_xi" "$_xo"; return 1; }
  [ -s "$_xo" ] || { rm -f "$_xi" "$_xo"; return 1; }
  _xcb="$(grep -o "$_xcp" "$_xo" 2>/dev/null | wc -l)"
  if [ "$_xabx" = yes ]; then xml_to_abx "$_xo" "$_xn" || { rm -f "$_xi" "$_xo" "$_xn"; return 1; }
  else cp "$_xo" "$_xn" || { rm -f "$_xi" "$_xo" "$_xn"; return 1; }; fi
  if [ "$_xabx" = yes ]; then abx_to_xml "$_xn" "$_xc" || { rm -f "$_xi" "$_xo" "$_xn" "$_xc"; return 1; }
  else cp "$_xn" "$_xc" || { rm -f "$_xi" "$_xo" "$_xn" "$_xc"; return 1; }; fi
  _xca="$(grep -o "$_xcp" "$_xc" 2>/dev/null | wc -l)"
  [ "$_xcb" = "$_xca" ] || { rm -f "$_xi" "$_xo" "$_xn" "$_xc"; return 1; }
  if [ -n "$_xvf" ]; then "$_xvf" "$_xc" || { rm -f "$_xi" "$_xo" "$_xn" "$_xc"; return 1; }; fi
  if [ -n "$_xbd" ]; then
    mkdir -p "$_xbd"; chmod 700 "$_xbd" 2>/dev/null
    XMLEDIT_BAK="$_xbd/$(basename "$_xf")_$(date -u +%Y%m%dT%H%M%SZ)_$OPID.bak"
    cp "$_xf" "$XMLEDIT_BAK" 2>/dev/null || { XMLEDIT_BAK=""; rm -f "$_xi" "$_xo" "$_xn" "$_xc"; return 1; }
  fi
  _xown="$(stat -c '%u:%g' "$_xf" 2>/dev/null)"; _xmode="$(stat -c '%a' "$_xf" 2>/dev/null)"
  _xtmp="$(dirname "$_xf")/.xe.$OPID"
  cp "$_xn" "$_xtmp" 2>/dev/null || { rm -f "$_xi" "$_xo" "$_xn" "$_xc" "$_xtmp"; return 1; }
  case "$_xown" in *[0-9]:*[0-9]) chown "$_xown" "$_xtmp" 2>/dev/null ;; esac
  [ -n "$_xmode" ] && chmod "$_xmode" "$_xtmp" 2>/dev/null
  mv -f "$_xtmp" "$_xf" 2>/dev/null || { rm -f "$_xi" "$_xo" "$_xn" "$_xc" "$_xtmp"; return 1; }
  restorecon "$_xf" 2>/dev/null
  rm -f "$_xi" "$_xo" "$_xn" "$_xc"
  return 0
}
# --- Play Protect verifier: one state for every tool that turns it off ----
# VDInstaller and VDBackup may install at the same time. With a snapshot each, the second one records the value
# the first had already turned off and "restores" the verifier to off for good. So there is ONE snapshot of the
# original values (snap: adb, consent) and one holder file per running op (holders/<tag>: pid, boot id): the first
# holder saves, the last one restores. A holder counts only while its process lives in this same boot: its pid AND
# the moment it was born, because the number of a killed process is soon handed to another one.
VFDIR=/data/adb/.vdverifier
# When a process was born (field 22 of /proc/<pid>/stat): unique per process within a boot. This file never
# blocks, unlike cmdline on a stuck process. rc 1 = no such process.
_pid_start() {
  _ps="$(cat "/proc/$1/stat" 2>/dev/null)" || return 1
  [ -n "$_ps" ] || return 1
  _ps="${_ps##*) }"; set -- $_ps; printf '%s' "${20:-}"
}
_vf_get() { fw settings get global "$1" 2>/dev/null; }
_vf_put() {   # <key> <value; anything but a number = the key was absent>. Both streams: see worker.sh
  case "$2" in ''|*[!0-9-]*) fw settings delete global "$1" >/dev/null 2>&1 ;; *) fw settings put global "$1" "$2" >/dev/null 2>&1 ;; esac
}
_vf_is() {   # <key> <value>: the setting reads back as written
  _vfc="$(_vf_get "$1")"; case "$2" in ''|*[!0-9-]*) [ "$_vfc" = null ] ;; *) [ "$_vfc" = "$2" ] ;; esac
}
_vf_both() {   # rc 0 only when both took effect: a caller drops the saved original on this answer
  _vf_put verifier_verify_adb_installs "$1"; _vf_put package_verifier_user_consent "$2"
  _vf_is verifier_verify_adb_installs "$1" && _vf_is package_verifier_user_consent "$2"
}
_vf_sane() { case "$1" in null) return 0 ;; ''|*[!0-9-]*) return 1 ;; esac; }   # an error text is not a setting
_vf_snap() { printf '%s\n%s\n' "$1" "$2" > "$VFDIR/snap.$$" && mv -f "$VFDIR/snap.$$" "$VFDIR/snap"; }
_vf_held() {   # rc 0 = some op still needs the verifier off; dead holders are dropped
  _vfb="$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
  for _vfh in "$VFDIR"/holders/*; do
    [ -f "$_vfh" ] || continue
    _vfp="$(sed -n 1p "$_vfh" 2>/dev/null)"; case "$_vfp" in ''|*[!0-9]*) _vfp=x ;; esac
    _vfs="$(sed -n 3p "$_vfh" 2>/dev/null)"   # absent in a holder written before the start time was recorded
    [ "$_vfp" != x ] && [ "$(sed -n 2p "$_vfh" 2>/dev/null)" = "$_vfb" ] && kill -0 "$_vfp" 2>/dev/null \
      && { [ -z "$_vfs" ] || [ "$(_pid_start "$_vfp")" = "$_vfs" ]; } && return 0
    rm -f "$_vfh"
  done
  return 1
}
verifier_hold() {   # <tag>: turn it off for this op; rc 1 = left untouched
  _lock_take "$VFDIR.lock" 50 || return 1
  mkdir -p "$VFDIR/holders" 2>/dev/null; chmod 700 "$VFDIR" 2>/dev/null; _vfr=0
  if [ ! -s "$VFDIR/snap" ]; then   # one left by a killed op still has the original: never overwritten
    if _vf1="$(_vf_get verifier_verify_adb_installs)" && _vf2="$(_vf_get package_verifier_user_consent)" \
      && _vf_sane "$_vf1" && _vf_sane "$_vf2"; then _vf_snap "$_vf1" "$_vf2" || _vfr=1
    else _vfr=1; fi
  fi
  if [ "$_vfr" = 0 ]; then
    printf '%s\n%s\n%s\n' "$$" "$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)" "$(_pid_start $$)" > "$VFDIR/holders/$1"
    # not turned off: this op does not hold it. The snapshot stays, so the next release or sweep puts back whatever
    # half of it did change.
    _vf_both 0 -1 || { rm -f "$VFDIR/holders/$1"; _vfr=1; }
  fi
  _lock_free "$VFDIR.lock"; return $_vfr
}
verifier_release() {   # [tag]: this op is done; the last one puts the original back. No tag = sweep. rc 0 = restored
  [ -d "$VFDIR" ] || return 1
  _lock_take "$VFDIR.lock" 50 || return 1
  _vfr=1; [ -n "${1:-}" ] && rm -f "$VFDIR/holders/$1"
  if ! _vf_held && [ -s "$VFDIR/snap" ]; then
    _vf_both "$(sed -n 1p "$VFDIR/snap")" "$(sed -n 2p "$VFDIR/snap")" && { rm -f "$VFDIR/snap"; _vfr=0; }   # else the next sweep retries
  fi
  _lock_free "$VFDIR.lock"; return $_vfr
}
verifier_keep() {   # <adb> <consent>: the user's permanent choice. While others hold it, it becomes what they restore
  _lock_take "$VFDIR.lock" 50 || return 1
  mkdir -p "$VFDIR/holders" 2>/dev/null; chmod 700 "$VFDIR" 2>/dev/null
  if _vf_held; then _vf_snap "$1" "$2"; _vfr=$?; else _vf_both "$1" "$2" && rm -f "$VFDIR/snap"; _vfr=$?; fi
  _lock_free "$VFDIR.lock"; return $_vfr
}
# <<< COMMON SSOT <<<

# Is the operation <opid> still running? Its pid file outlives a killed worker and Android hands the number to
# another process soon after, so a live pid alone proves nothing: it must be the process recorded at launch
# (<opid>.start). For an operation launched before that record existed, the process must be older than the file.
op_alive() {
  _oap="$(cat "$LOGS/$1.pid" 2>/dev/null)"
  case "$_oap" in ''|*[!0-9]*) return 1 ;; esac
  _oan="$(_pid_start "$_oap")" || return 1
  if [ ! -s "$LOGS/$1.start" ]; then
    # no record (launched before it existed, or it could not be written): the process must at least be older
    # than its pid file
    _oab="$(sed -n 's/^btime //p' /proc/stat 2>/dev/null)"; _oam="$(stat -c %Y "$LOGS/$1.pid" 2>/dev/null)"
    _oah="$(getconf CLK_TCK 2>/dev/null)"; case "$_oah" in ''|*[!0-9]*|0) _oah=100 ;; esac
    case "$_oan$_oab$_oam" in ''|*[!0-9]*) return 0 ;; esac
    [ $(( _oab + _oan / _oah )) -le $(( _oam + 2 )) ]; return
  fi
  [ -n "$_oan" ] && [ "$_oan" = "$(cat "$LOGS/$1.start" 2>/dev/null)" ]
}
