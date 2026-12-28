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

# A fixed/branded segment right after /data/local/tmp/ : an optional dot then an alnum. A variable
# token is `.$tok` (dot then `$`, not alnum) and never matches; the bare dir has nothing after it.
FIXED='/data/local/tmp/\.?[A-Za-z0-9]'
# A CREATION of a fixed staging path: a `mkdir` of it, or an assignment of a variable to it. A READ or
# TEST ([ -f ], cat, a user-dropped CLI flag file), a command substitution, a REMOVAL (rm, migration)
# and the bare dir are not creations and pass. Catches the common inline regression; a cross-line
# variable that resolves to a fixed name is not traced (same conservative stance as the other guards).
CREATE="(mkdir([[:space:]]+-[A-Za-z]+)*[[:space:]]+['\"]?${FIXED})|(=['\"]?${FIXED})"

if [ "${1:-}" = "--self-test" ]; then
	# A checker that cannot fail proves nothing: flag a fixed-name staging, pass a clean module.
	set +e
	_st=$(mktemp -d); mkdir -p "$_st/bad/module/scripts" "$_st/ok/module/scripts"
	printf '%s\n' '_sd=/data/local/tmp/.vdstage' 'mkdir -p "$_sd"' > "$_st/bad/module/scripts/worker.sh"
	# clean: uses the random helper, and a legitimate migration rm of the retired CONST (must be allowed)
	printf '%s\n' '. "$MODDIR/scripts/common.sh"' '_stage_new; d="$STAGE_NEW"' \
		'rm -rf /data/local/tmp/.sx7.* 2>/dev/null   # migration: drop retired fixed-name staging' \
		> "$_st/ok/module/scripts/worker.sh"
	sh "$0" "$_st/bad" >/dev/null 2>&1; _bad=$?
	sh "$0" "$_st/ok"  >/dev/null 2>&1; _ok=$?
	# what stays behind: a temp dir with no trap, a flag file read and never removed, an uninstall with no sweep
	_w=""
	mkdir -p "$_st/notrap/module" "$_st/trap/module" "$_st/flag/module" "$_st/eaten/module" "$_st/nosweep/module/scripts" "$_st/sweep/module/scripts"
	printf '%s\n' 'd=$(mktemp -d /data/local/tmp/x.XXXXXX)' 'work "$d"' 'rm -rf "$d"' > "$_st/notrap/module/a.sh"
	printf '%s\n' 'd=$(mktemp -d "${TMPDIR:-/data/local/tmp}/x.XXXXXX")' "trap 'rm -rf \"\$d\"' EXIT INT TERM HUP" 'work "$d"' > "$_st/trap/module/a.sh"
	printf '%s\n' '[ -f /data/local/tmp/.mod_cli ] && CLI=true' > "$_st/flag/module/customize.sh"
	printf '%s\n' '[ -f /data/local/tmp/.mod_cli ] && CLI=true' 'rm -f /data/local/tmp/.mod_cli' > "$_st/eaten/module/customize.sh"
	printf '%s\n' '_stage_new; d="$STAGE_NEW"' > "$_st/nosweep/module/scripts/worker.sh"; printf '%s\n' 'rm -rf /data/adb/mod' > "$_st/nosweep/module/uninstall.sh"
	cp "$_st/nosweep/module/scripts/worker.sh" "$_st/sweep/module/scripts/"; printf '%s\n' 'for _m in /data/adb/mod/.staging/*; do [ -e "$_m" ] || continue; rm -rf "/data/local/tmp/.${_m##*/}" "$_m"; done' > "$_st/sweep/module/uninstall.sh"
	for _k in notrap flag nosweep; do sh "$0" "$_st/$_k" >/dev/null 2>&1 && _w="$_w $_k"; done
	for _k in trap eaten sweep; do sh "$0" "$_st/$_k" >/dev/null 2>&1 || _w="$_w $_k"; done
	rm -rf "$_st"
	if [ "$_bad" = 1 ] && [ "$_ok" = 0 ] && [ -z "$_w" ]; then
		echo "SELF-TEST OK: flags a fixed-name staging (rc 1), passes a random-token module with a migration rm (rc 0); a temp dir with no trap, a flag file never removed and an uninstall with no sweep FAIL, their fixed forms pass"; exit 0
	fi
	echo "SELF-TEST FAIL: fixed-name rc=$_bad (want 1), clean rc=$_ok (want 0), wrong:${_w:- none}"; exit 1
fi

ROOT="${1:?usage: staging-opacity-check.sh <module-root>}"
[ -d "$ROOT" ] || { echo "not a directory: $ROOT" >&2; exit 2; }

hits=0; left=0
# Runtime scripts only (shell + WebUI JS); skip .git, CI tooling and this guard's own vendored copy.
files="$(find "$ROOT" -type f \( -name '*.sh' -o -name '*.js' \) ! -path '*/.git/*' ! -path '*/.github/*' ! -path '*/tooling/*' 2>/dev/null)"

OIFS=$IFS; IFS='
'   # split the find list on newline only, so a space in the module-root path cannot break it
for f in $files; do
	[ -f "$f" ] || continue
	matches="$(grep -nE "$FIXED" "$f" 2>/dev/null \
		| grep -vE '^[0-9]+:[[:space:]]*#' \
		| grep -E "$CREATE")" || true
	[ -z "$matches" ] && continue
	printf '%s\n' "$matches" | while IFS= read -r m; do
		ln="${m%%:*}"
		echo "::error::$f:$ln creates a fixed/branded staging name under /data/local/tmp (a learnable fleet-shared tell); use the random _stage_new helper (/data/local/tmp/.\$tok)"
	done
	n="$(printf '%s\n' "$matches" | grep -c .)"
	hits=$((hits + n))
done
# Nothing stays behind. Another app cannot list /data/local/tmp, but it can stat any name it guesses, so a
# finished operation leaves no file there: not on success, not on failure, not after the module is removed.
for f in $files; do
	[ -f "$f" ] || continue
	code="$(grep -nvE '^[[:space:]]*(#|//)' "$f" 2>/dev/null)"
	# a temp dir made there is removed on every exit path
	if printf '%s\n' "$code" | grep -E 'mktemp' | grep -q '/data/local/tmp' && ! printf '%s\n' "$code" | grep -qE '^[0-9]+:[[:space:]]*trap[[:space:]]'; then
		ln="$(printf '%s\n' "$code" | grep -E 'mktemp' | grep '/data/local/tmp' | head -n 1)"; ln="${ln%%:*}"
		echo "::error::$f:$ln makes a temp dir under /data/local/tmp with no trap: a kill between the mktemp and the rm leaves it there (add a trap on EXIT INT TERM HUP, or use a private dir under /data/adb)"
		left=$((left + 1))
	fi
	# a fixed-name file the script reads there (a flag the user dropped) is consumed: read it, then remove it
	for p in $(printf '%s\n' "$code" | grep -E "$FIXED" | grep -vE "$CREATE" | grep -vE '(^|[^A-Za-z_])rm[[:space:]]' | grep -oE '/data/local/tmp/\.?[A-Za-z0-9][A-Za-z0-9._-]*' | sort -u); do
		printf '%s\n' "$code" | grep -E '(^|[^A-Za-z_])rm[[:space:]]' | grep -qF "$p" && continue
		ln="$(printf '%s\n' "$code" | grep -F "$p" | head -n 1)"; ln="${ln%%:*}"
		echo "::error::$f:$ln reads the fixed name $p and never removes it: a documented name is one any app can stat (rm -f it once it is read)"
		left=$((left + 1))
	done
done
IFS=$OIFS
# a module that stages through the registry sweeps it when it is removed
if grep -rlE '(^|[^A-Za-z_])_stage_new([^A-Za-z_(]|$)' --include='*.sh' "$ROOT" 2>/dev/null | grep -vE '/(\.git|\.github|tooling)/|/common\.sh$' | grep -q .; then
	for u in $(find "$ROOT" -name uninstall.sh ! -path '*/.git/*' ! -path '*/.github/*' ! -path '*/tooling/*' ! -path '*/templates/*' 2>/dev/null); do
		grep -vE '^[[:space:]]*#' "$u" | grep -qE 'STAGEREG|\.staging' && continue
		echo "::error::$u does not sweep the staging registry: an operation cut short before the module was removed stays in /data/local/tmp for good (remove /data/local/tmp/.<token> for every marker in the registry)"
		left=$((left + 1))
	done
fi

if [ "$hits" -gt 0 ]; then
	echo "FAIL: $hits fixed-name staging path(s) under /data/local/tmp (staging must be a random per-op token)"
	exit 1
fi
if [ "$left" -gt 0 ]; then
	echo "FAIL: $left path(s) under /data/local/tmp can be left behind (transient use only, cleaned on every exit and on uninstall)"
	exit 1
fi
echo "OK: no fixed-name staging under /data/local/tmp, and nothing is left there (random _stage_new token, trap, consumed flags, uninstall sweep)"
