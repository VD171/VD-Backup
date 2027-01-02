#!/usr/bin/env sh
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
set -u

if [ "${1:-}" = "--self-test" ]; then
	# Every pm install source must resolve to /data/local/tmp. PASS: staged-in-tmp, literal AND via a
	# $VAR assigned a tmp path. FAIL: /data/adb on the install line, AND the two-line
	# APK=/data/adb/...; pm install "$APK" form (same-file variable resolution - the P-1 regression).
	st=$(mktemp -d); mkdir -p "$st/ok/module" "$st/okvar/module" "$st/bad/module" "$st/badvar/module"
	printf '#!/system/bin/sh\ncp /data/adb/modules/x/app.apk /data/local/tmp/app.apk\npm install -r /data/local/tmp/app.apk\n' > "$st/ok/module/install.sh"
	printf '#!/system/bin/sh\nAPK=/data/local/tmp/app.apk\npm install -r "$APK"\n' > "$st/okvar/module/install.sh"
	printf '#!/system/bin/sh\npm install -r /data/adb/modules/x/app.apk\n' > "$st/bad/module/install.sh"
	printf '#!/system/bin/sh\nAPK=/data/adb/modules/x/app.apk\npm install -r "$APK"\n' > "$st/badvar/module/install.sh"
	"$0" "$st/ok"     >/dev/null 2>&1 && _ok=0  || _ok=$?
	"$0" "$st/okvar"  >/dev/null 2>&1 && _okv=0 || _okv=$?
	"$0" "$st/bad"    >/dev/null 2>&1 && _bad=0 || _bad=$?
	"$0" "$st/badvar" >/dev/null 2>&1 && _badv=0 || _badv=$?
	mk() { mkdir -p "$st/$1/module"; printf '%s\n' "$2" > "$st/$1/module/w.sh"; }
	mk lpm 'while IFS= read -r p; do
  pm path "$p" >/dev/null
done < "$L"'; mk lwrap 'sget() { fw /system/bin/settings "$@"; }
f() {
  for n in system global; do
    while IFS= read -r l; do
      case "$l" in *=*) : ;; *) continue ;; esac
      sget put "$n" "${l%%=*}" "${l#*=}" >/dev/null 2>&1
    done < "$T"
  done
}'; mk lone 'while read -r p; do pm clear "$p"; done < /data/adb/x/list'
	mk pdir 'D=/data/adb/x
pm install -r "$D"/a.apk'; mk pdirin 'D=/data/adb/x
pm install -r "$D/a.apk"'; mk pquoted 'pm install -r "/data/adb/x/a.apk"'
	mk pstage '_stage_new; T="$STAGE_NEW"
for s in "$T"/*.apk; do pm install-write 1 a "$s"; done'; mk ptmp 'D=/data/local/tmp/x
pm install -r "$D"/a.apk'
	mk pmod 'MODDIR=${0%/*}
pm install -r "$MODDIR/app.apk"'; mk pmodq 'pm install -r "$MODPATH"/app.apk'; mk pown 'HERE=$(dirname "$0")
pm install -r "$HERE/app.apk"'; mk pvia 'APK="$MODDIR/app.apk"
pm install -r "$APK"'
	mk lwhile 'while read -r p; do
  pm path "$p"
  while [ "$n" -lt 3 ]; do n=$((n+1)); done
  while [ "$m" -lt 3 ]; do
    m=$((m+1))
  done
done < "$L"'; mk lforone 'while read -r p; do
  for a in 1 2; do echo "$a"; done
  pm clear "$p"
done < "$L"'
	mk preuse 'T=/data/adb/x
T="$STAGE_NEW"
pm install -r "$T"/a.apk'
	mk lnull 'while IFS= read -r p; do
  pm path "$p" >/dev/null </dev/null
done < "$L"'; mk lpipe 'printf x | while read -r p; do
  pm path "$p"
done'; mk lhere 'while read -r p; do
  pm path "$p"
done <<EOF
x
EOF'; mk lafter 'while read -r p; do
  echo "$p"
done < "$L"
pm list packages'; mk lfor 'while read -r p; do
  for a in 1 2; do
    echo "$a"
  done
  settings put global x "$p"
done < "$L"'
	_lp=""; for _k in lpm lwrap lone lfor pdir pdirin pquoted pmod pmodq pown pvia lwhile lforone; do "$0" "$st/$_k" >/dev/null 2>&1 && _lp="$_lp $_k(1)"; done
	for _k in lnull lpipe lhere lafter pstage ptmp preuse; do "$0" "$st/$_k" >/dev/null 2>&1 || _lp="$_lp $_k(0)"; done
	rm -rf "$st"
	[ -z "$_lp" ] || { echo "SELF-TEST FAIL: wrong verdict on:$_lp"; exit 1; }
	if [ "${_ok:-9}" = 0 ] && [ "${_okv:-9}" = 0 ] && [ "${_bad:-9}" = 1 ] && [ "${_badv:-9}" = 1 ]; then
		echo "SELF-TEST OK: tmp-staged (literal and via var) pass; /data/adb literal and the 2-line var form FAIL"; exit 0
	fi
	echo "SELF-TEST FAIL: ok=$_ok(0) okvar=$_okv(0) bad=$_bad(1) badvar=$_badv(1)"; exit 1
fi

ROOT="${1:?usage: selinux-pm-stage-lint.sh <module-root>}"
[ -d "$ROOT" ] || { echo "not a directory: $ROOT" >&2; exit 2; }

# Scripts that could run an install: shell + WebUI JS. Scan the module's RUNTIME scripts only
# (module/, webroot, root helpers); skip .git and CI tooling (.github/, tooling/), those are
# build-time, and this guard's own vendored copy lives there and would self-match its examples.
files="$(find "$ROOT" -type f \( -name '*.sh' -o -name '*.js' \) ! -path '*/.git/*' ! -path '*/.github/*' ! -path '*/tooling/*' 2>/dev/null)"

errs="$(mktemp)"; trap 'rm -f "$errs"' EXIT INT TERM
OIFS=$IFS; IFS='
'   # split the find list on newline only, so a space in the module-root path cannot break it
for f in $files; do
	[ -f "$f" ] || continue
	# Positive rule: every pm/cmd-package install source MUST resolve to /data/local/tmp. On an install
	# line, flag any ABSOLUTE APK-ish path not under /data/local/tmp (literal, piped `cat` source, or
	# install-write redirect), and any $VAR used there whose same-file assignment is such a path (the
	# APK=/data/adb/x.apk ; pm install "$APK" two-line form). Conservative on what is not statically
	# resolvable: a bare relative path (may follow a `cd /data/local/tmp`) and a cross-file/command-
	# substitution variable are NOT flagged, so a correct staged install never false-positives.
	awk -v F="$f" '
		function is_tmp(p){ return (p ~ /^\/data\/local\/tmp\//) }
		function emit(ln,src,how){ print "::error::" F ":" ln " pm install reads [" src "] not under /data/local/tmp (" how "): system_server cannot read it under SELinux strict and the install aborts SILENTLY; stage the APK in /data/local/tmp first" }
		BEGIN { mod="/data/adb/modules/id"; assign["MODDIR"]=mod; assign["MODPATH"]=mod }    # where a module runs from
		{
			a=$0; sub(/^[[:space:]]+/,"",a); sub(/^(local|export|readonly)[[:space:]]+/,"",a)
			if (a ~ /^[A-Za-z_][A-Za-z0-9_]*=/){
				nm=a; sub(/=.*/,"",nm); vl=a; sub(/^[A-Za-z_][A-Za-z0-9_]*=/,"",vl); sub(/[[:space:]].*$/,"",vl); gsub(/^"|"$/,"",vl)
				if (vl ~ /^\// && vl !~ /[$]/) assign[nm]=vl
				else if (a ~ /=["]?([$][{]0|[$][(].*[$][{]?0)/) assign[nm]=mod           # ${0%/*}, $(dirname "$0")
				else if (match(vl,/^[$][{]?[A-Za-z_][A-Za-z0-9_]*[}]?/)){              # T="$OTHER"/x: what the other one holds
					v=substr(vl,1,RLENGTH); gsub(/[${}]/,"",v); r=substr(vl,RLENGTH+1); gsub(/"/,"",r)
					if (v in assign) assign[nm]=assign[v] r; else if (nm !~ /^MOD(DIR|PATH)$/) delete assign[nm]
				} else if (nm !~ /^MOD(DIR|PATH)$/) delete assign[nm]
			}
			if ($0 ~ /(pm|cmd[[:space:]]+package)[[:space:]]+install/){
				t=$0
				while (match(t,/\/[^[:space:]"|<>=]*[.](apk|apks|xapk|apkm|apex)/)){
					p=substr(t,RSTART,RLENGTH); b=substr(t,1,RSTART-1); t=substr(t,RSTART+RLENGTH)
					# the tail of $STAGE/app.apk or "$STAGE"/*.apk: judged by what the variable holds, when this file says it
					if (match(b,/[$][{]?[A-Za-z_][A-Za-z0-9_]*[}]?"?$/)){
						v=substr(b,RSTART); gsub(/[${}"]/,"",v); if (!(v in assign)) continue
						p=assign[v] p
					} else if (b ~ /[A-Za-z0-9_}]$/) continue
					if (!is_tmp(p)) emit(NR,p,"literal path")
				}
				t=$0
				while (match(t,/[$][{]?[A-Za-z_][A-Za-z0-9_]*[}]?/)){
					v=substr(t,RSTART,RLENGTH); t=substr(t,RSTART+RLENGTH); gsub(/[${}]/,"",v)
					if (v in assign){ pv=assign[v]; if (pv ~ /[.](apk|apks|xapk|apkm|apex)$/ && !is_tmp(pv)) emit(NR,"$" v "=" pv,"variable to non-tmp path") }
				}
			}
		}
	' "$f" >> "$errs"
	# A framework call inherits the stdin of its loop: with the list in /data/adb it is refused, and nothing says so. Every
	# pm/settings/cmd/am call (or a one-line wrapper of one) in a loop fed by a file needs </dev/null of its own.
	case "$f" in *.sh) awk -v F="$f" '
		function calls(t,  r){
			if (t ~ /<[ ]*\/dev\/null/) return 0
			sub(/^[^#]*\|[ ]*/,"&",t)
			if (t ~ /(^|[ \t;&|({`])((\/system\/bin\/)?(pm|settings|cmd|am)|fw)[ \t]+[A-Za-z$"\/]/) return 1
			for (r in wrap) if (t ~ ("(^|[ \t;&|({`])" r "([ \t]|$)")) return 1
			return 0
		}
		/^[ \t]*#/ { next }
		/^[A-Za-z_][A-Za-z0-9_]*\(\)[ \t]*\{.*\}[ \t]*(#.*)?$/ {
			n=$0; sub(/\(.*/,"",n); if (n !~ /^(pm|settings|cmd|am|fw)$/ && $0 ~ /(pm|settings|cmd|am)[ \t]/ && $0 !~ /<[ ]*\/dev\/null/ && $0 !~ /(printf|echo)[ \t]/) wrap[n]=1; next
		}
		# every loop is a level, whatever its kind; a call belongs to the innermost one that reads a file or a pipe
		function judge(  k){
			if (judged || !calls($0)) return
			judged=1; for (k=d;k>0;k--) if (kind[k]=="r") { hits[k]=hits[k] (hits[k]==""?"":" ") NR; return }
		}
		{
			t=$0; sub(/[ \t]#[^"\047]*$/,"",t); judged=0
			while (1) {
				o=match(t,/(^|[;&|({]|do|then|else)[ \t]*(for|while|until)[ \t]/); ol=RLENGTH
				c=match(t,/(^|;)[ \t]*done([ \t;)|<>&]|$)/); cl=RLENGTH
				if (o && (!c || o<c)) {
					w=substr(t,o,ol); r=substr(t,o+ol); d++; hits[d]=""
					kind[d]=(w !~ /for/ && r ~ /^([^;]*[ \t])?read([ \t]|$)/) ? "r" : "o"; piped[d]=(w ~ /^[|]/ || (o>1 && substr(t,1,o-1) ~ /[^|][|][ \t]*$/))
					t=r
				} else if (c) {
					judge(); r=substr(t,c+cl-1); t=substr(t,c+cl)
					if (d>0) {
						if (kind[d]=="r" && !piped[d] && r ~ /^[^#;|]*<[ ]*["$\/A-Za-z]/ && r !~ /<</ && hits[d]!="") print "::error::" F ":" hits[d] " framework call inside a loop fed by a file (done at line " NR "): it inherits that file as stdin and Android refuses it when it is under /data/adb. Add </dev/null to the call"
						d--
					}
				} else break
			}
			judge()
		}
	' "$f" >> "$errs" ;; esac
done
IFS=$OIFS

if [ -s "$errs" ]; then
	cat "$errs"
	hits="$(grep -c '^::error::' "$errs")"
	echo "FAIL: $hits framework call(s) that Android refuses in silence (install source outside /data/local/tmp, or a loop file as stdin)"
	exit 1
fi
echo "OK: every pm install reads from /data/local/tmp, and no framework call inherits a loop file"
