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
        '%s')   print -rn -- "$2"; return ;;
        '%s\n') print -r -- "$2"; return ;;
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
# What an APK says of itself, read from its binary AndroidManifest.xml with no bundled tool: "package <name>", then one
# "perm <name>" for each permission it asks for. rc 1 = not readable. The file is not trusted: its size, the length of
# a name and the number of names are all bounded, or a few hundred bytes could keep this busy for hours.
apk_manifest() {   # <apk> [1 = the package only]
  [ -f "$1" ] || return 1
  unzip -p "$1" AndroidManifest.xml 2>/dev/null | head -c 4194305 | od -An -v -tu1 2>/dev/null | awk -v only="${2:-0}" '
    # the lines are kept whole and a byte is cut out when asked for: one array entry per byte took half a minute on a big app
    NR==1 { wide=(length($0)==64) }
    { L[NR-1]=$0; n+=(wide ? length($0)/4 : NF) }
    function b(p,  q){
      q=int(p/16); if(wide) return substr(L[q],(p-q*16)*4+1,4)+0
      if(q!=cq || !cs0){ split(L[q],F," "); cq=q; cs0=1 }
      return F[p-q*16+1]+0
    }
    function u16(p){ return b(p)+b(p+1)*256 }
    function u32(p){ return b(p)+b(p+1)*256+b(p+2)*65536+b(p+3)*16777216 }
    function str(i,  o,sp,len,j,s){
      if(i>=sc) return ""
      o=ps+ss+u32(oa+i*4); if(o>=n) return ""
      if(o in memo) return memo[o]
      if(++nd>4000){ bad=1; return "" }
      sp=o; s=""
      if(u8){
        sp+=(b(sp)>=128)?2:1
        if(b(sp)>=128){ len=(b(sp)-128)*256+b(sp+1); sp+=2 } else { len=b(sp); sp++ }
        if(len<=255 && sp+len<=n) for(j=0;j<len;j++) s=s sprintf("%c",b(sp+j))
      } else {
        len=u16(sp); sp+=2
        if(len<=255 && sp+2*len<=n) for(j=0;j<len;j++){ if(b(sp+2*j+1)){ s=""; break } s=s sprintf("%c",b(sp+2*j)) }
      }
      memo[o]=s; return s
    }
    # an attribute goes by its resource id: some builds leave its name empty
    function isname(i){ return (i<rn && u32(rm+i*4)==16842755) || str(i)=="name" }
    function val(ap,  v){ v=u32(ap+8); return str(v!=4294967295 ? v : u32(ap+16)) }
    END{
      if(n<36 || n>4194304 || u32(4)>n) exit 1
      ps=8; sc=u32(ps+8); u8=(int(u32(ps+16)/256)%2==1); ss=u32(ps+20); oa=ps+u16(ps+2)
      if(ss>n || oa+sc*4>n) exit 1
      pos=ps+u32(ps+4)
      while(pos<=n-8 && !bad){
        ct=u16(pos); cs=u32(pos+4); if(cs<8) break
        if(ct==384){ rm=pos+8; rn=int((cs-8)/4); if(rm+rn*4>n) rn=0 }
        else if(ct==258 && pos+36<=n){
          tag=str(u32(pos+20)); end=pos+cs; if(end>n) end=n
          if(!got || tag ~ /^uses-permission/){
            ab=pos+16+u16(pos+24); ac=u16(pos+28)
            for(k=0;k<ac;k++){ ap=ab+k*20; if(ap+20>end) break
              if(!got){ if(str(u32(ap+4))=="package"){ got=1; print "package " val(ap); if(only) exit 0; break } }
              else if(isname(u32(ap+4))){ print "perm " val(ap); break } }
            if(!got) exit 1
          }
        }
        pos+=cs
      }
      exit (got && !bad ? 0 : 1)
    }' 2>/dev/null
}
apk_pkgname() { apk_manifest "$1" 1 | sed -n '1s/^package //p'; }
SMMOD=/data/adb/modules/vdsysmount
_sysmount_seed() {
  rm -f "$SMMOD/remove" 2>/dev/null   # marked for removal in the manager, then asked for a new mount: the later request wins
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
# lives OUTSIDE the mounted module so it never leaks into /system. A SIGKILLed holder cannot release it, so
# _lock_take takes over from a dead owner (a reboot can power the device off, so waiting for the boot-sweep is not acceptable).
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

# Opaque, fully random /data/local/tmp staging. A fixed name is a learnable tell and /data/local/tmp is
# syscall-readable user-side, so the dir name is never constant. A dotless marker is registered under the
# root-only registry BEFORE the mkdir, so a boot-sweep reclaims the dir even after a crash between the two.
_stage_new() {   # sets STAGE_NEW to the new dir; call in the CURRENT shell (never via $(...)) so the
  STAGE_NEW=""    # _STAGE_ROOTS registration survives for cleanup()'s _stage_free_all on a trapped exit.
  mkdir -p "$STAGEREG" 2>/dev/null; chmod 700 "$STAGEREG" 2>/dev/null
  _tok="$(tr -dc 'a-z0-9' </dev/urandom 2>/dev/null | head -c "$((8 + ${RANDOM:-$$} % 13))")"
  [ -n "$_tok" ] || _tok="s$(tr -dc 'a-z0-9' </dev/urandom 2>/dev/null | head -c 14)$$"
  : > "$STAGEREG/$_tok" 2>/dev/null
  _sp="/data/local/tmp/.$_tok"; rm -rf "$_sp" 2>/dev/null
  mkdir -p "$_sp" 2>/dev/null || { rm -f "$STAGEREG/$_tok" 2>/dev/null; return 1; }
  _STAGE_ROOTS="$_STAGE_ROOTS $_sp"
  STAGE_NEW="$_sp"
}
_stage_free() { [ -n "$1" ] || return 0; rm -rf "$1" 2>/dev/null; rm -f "$STAGEREG/${1##*/.}" 2>/dev/null; }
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

# A file test in the namespace of init. By the shell: not every Android has a test program where the PATH looks.
ns_test() { exec_ns sh -c '[ "$1" "$2" ]' sh "$1" "$2"; }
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

# The Drive companion is installed once, on demand. A module update can bring a newer one, and an old one does not know how
# to list, fetch or delete: it is updated in place, which keeps its sign-in. One try per bundled file, or per day if it fails.
companion_sync() {   # <how to call pm...>
  _cya="$MODDIR/etc/companion.apk"; _cym="$STATE/companion.sum"; [ -f "$_cya" ] || return 0
  _cys="$(sha256sum "$_cya" | cut -c1-64)"
  case "$(cat "$_cym" 2>/dev/null)" in "$_cys"|"$_cys $(date +%Y%m%d)") return 0 ;; esac
  _stage_new || return 0; _cyd="$STAGE_NEW"; cp "$_cya" "$_cyd/a.apk"; chmod 644 "$_cyd/a.apk"
  if "$@" install -r "$_cyd/a.apk" >/dev/null 2>&1 </dev/null; then printf '%s\n' "$_cys" > "$_cym"; else printf '%s %s\n' "$_cys" "$(date +%Y%m%d)" > "$_cym"; fi
  _stage_free "$_cyd"; return 0
}

# Kind of the active network, from `dumpsys connectivity` on stdin: wifi | mobile | other | unknown. Read as a stream
# and kept in a file: the dump is far over what a variable can be handed to a command with. Android names the
# transports as "Transports: WIFI" and, for a VPN, adds what it runs over.
net_kind() {
  _nkf="$STATE/staging/netkind.$$"; mkdir -p "$STATE/staging"; cat > "$_nkf"
  _nki="$(sed -n 's/.*[Aa]ctive default network: *\([0-9][0-9]*\).*/\1/p' "$_nkf" | head -1)"; _nk=""
  if [ -n "$_nki" ]; then
    case "$(grep -E "network\\{$_nki\\}" "$_nkf" | grep -m1 -oE 'Transports: [A-Z_|]+')" in
      *WIFI*) _nk=wifi ;; *CELLULAR*) _nk=mobile ;; *:*) _nk=other ;; esac
  fi
  [ -n "$_nk" ] || case "$(grep -m1 -iE 'type: (WIFI|MOBILE).*CONNECTED' "$_nkf" | grep -oiE 'type: (WIFI|MOBILE)' | head -1)" in
    *WIFI*|*wifi*) _nk=wifi ;; *MOBILE*|*mobile*) _nk=mobile ;; esac
  rm -f "$_nkf"
  # last resort, the way out to the internet: Android keeps no plain default route, so ask for one
  [ -n "$_nk" ] || case "$({ ip route get 1.1.1.1 || ip -6 route get 2606:4700:4700::1111; } 2>/dev/null | sed -n 's/.* dev \([^ ]*\).*/\1/p' | head -1)" in
    wlan*) _nk=wifi ;; rmnet*|ccmni*|v4-rmnet*|pdp*) _nk=mobile ;; "") _nk=unknown ;; *) _nk=other ;; esac
  printf '%s' "$_nk"
}

# The allowlist a privileged app needs beside it: without it the platform denies its privileged permissions, and a ROM
# that enforces the list may not even start. A name that is not privileged is ignored there.
privapp_xml() {   # <package>; permission names on stdin
  printf '<?xml version="1.0" encoding="utf-8"?>\n<permissions>\n    <privapp-permissions package="%s">\n' "$1"
  while IFS= read -r _pxp; do [ -n "$_pxp" ] && printf '        <permission name="%s"/>\n' "$_pxp"; done
  printf '    </privapp-permissions>\n</permissions>\n'; }

# Move the credentials an old install kept under /data/adb to storage that only opens with the first unlock. Marked done
# only when every file arrived whole, so a full disk just means another try.
secrets_init() {
  [ -f "$SECRETS/.init" ] && return 0
  ce_ready || return 1
  mkdir -p "$SECRETS/creds" "$SECRETS/keys" 2>/dev/null || return 1
  _sall=1; _so=/data/adb/vdbackup
  for _sf in "$_so"/creds/* "$_so"/keys/* "$_so/rclone.conf"; do
    [ -f "$_sf" ] || continue; _sn="$SECRETS/${_sf#"$_so"/}"
    if cp -a "$_sf" "$_sn" 2>/dev/null && cmp -s "$_sf" "$_sn"; then rm -f "$_sf"; else _sall=0; fi
  done
  rmdir "$_so/creds" "$_so/keys" 2>/dev/null
  chmod 700 "$SECRETS" "$SECRETS/creds" "$SECRETS/keys" 2>/dev/null
  for _sf in "$SECRETS/creds"/* "$SECRETS/keys"/* "$SECRETS/rclone.conf"; do [ -f "$_sf" ] && chmod 600 "$_sf" 2>/dev/null; done
  restorecon -R "$SECRETS" 2>/dev/null
  [ "$_sall" = 1 ] && : > "$SECRETS/.init"
}

# Give an app back the device ID (SSAID) it had. The caller brings audit and xml_locked. The 4th argument is the uid of
# the app, for the boot, when its data folder cannot be read yet. 1 = nothing was changed.
ssaid_restore() {
  _p="$1"; _u="$2"; _val="$3"; _uid="${4:-}"
  _pq="$(printf '%s' "$_p" | sed 's/[.]/\\./g')"   # package used as a grep/sed PATTERN: escape the dots so a name like com.x.y matches literally, not as a wildcard
  _f="/data/system/users/$_u/settings_ssaid.xml"; [ -f "$_f" ] || { audit "ssaid no file $_p"; return 1; }
  _sse() {  # <in-xml> <out-xml>: normalize to one <setting/> per line (the standalone converter may
    # emit one long line), then update-or-insert this package's value so the per-package edit can
    # never touch a neighbour's value.
    _stag="$(grep -o '<settings[^>]*>' "$1" | head -1)"; [ -n "$_stag" ] || return 1   # not the file it should be: every other app's ID is in it
    grep -o '<setting [^>]*>' "$1" | sed -E 's@ */?>$@ />@' > "$1.body"
    _old="$(grep "package=\"$_pq\"" "$1.body" | grep -o 'value="[0-9a-fA-F]*"' | head -1 | sed 's/value="//;s/"//')"
    [ -n "$_uid" ] || _uid="$(stat -c %u "/data/user/$_u/$_p" 2>/dev/null)"; case "$_uid" in *[!0-9]*) _uid="" ;; esac
    # written as Android does for an installed app: the default equals the value, and the name is the uid the app has now
    if grep -q "package=\"$_pq\"" "$1.body"; then
      sed -i -E "/package=\"$_pq\"/ { s/ (value|defaultValue)=\"[^\"]*\"/ \1=\"$_val\"/g; ${_uid:+s/ name=\"[^\"]*\"/ name=\"$_uid\"/;} }" "$1.body"
    else
      [ -n "$_uid" ] || { rm -f "$1.body"; return 1; }
      _nid="$(grep -o 'id="[0-9]*"' "$1.body" | grep -o '[0-9]*' | sort -n | tail -1)"; _nid=$(( ${_nid:-0} + 1 ))
      printf '<setting id="%s" name="%s" value="%s" package="%s" defaultValue="%s" defaultSysSet="false" tag="null" />\n' \
        "$_nid" "$_uid" "$_val" "$_p" "$_val" >> "$1.body"
    fi
    # Android 17 may write a second root element after </settings> (<namespaceHashes />): keep it. Pure
    # shell on purpose: older devices ship an awk that only honours the first character of RS.
    _tail="$(cat "$1")"; case "$_tail" in *'</settings>'*) _tail="${_tail##*</settings>}" ;; *) _tail="" ;; esac
    { printf "<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>\n%s\n" "$_stag"; cat "$1.body"; printf '</settings>'; printf '%s\n' "$_tail"; } > "$2"
    rm -f "$1.body"
  }
  _ssv() {  # <chk-xml>: the target package must carry the new value after the ABX round trip, and what came after the list too
    case "$_tail" in *'<namespaceHashes'*) grep -q '<namespaceHashes' "$1" || return 1 ;; esac
    grep -o '<setting [^>]*>' "$1" 2>/dev/null | grep "package=\"$_pq\"" | grep -q "value=\"$_val\""
  }
  if xml_locked "$_f" _sse '<setting ' _ssv "$STATE/ssaid_backups"; then
    audit "ssaid restored $_p old=${_old:-none} new=$_val backup=$XMLEDIT_BAK (applies after reboot)"
  else audit "ssaid restore skipped or failed, live untouched $_p"; return 1; fi
}
