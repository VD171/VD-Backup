#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Shared by helper.sh and worker.sh after common.sh. Never substitute an unrelated
# PATH binary for a broken bundle. Both the check and the operation use these paths.
_crypto_bin() {
  for _cb_dir in "$BIN" "$STATE/bin" /system/bin; do
    if [ -e "$_cb_dir/$1" ]; then printf '%s' "$_cb_dir/$1"; return; fi
  done
  printf '%s' "$BIN/$1"
}
AGE="$(_crypto_bin age)"
SCRIPT="$(_crypto_bin script)"
# Termux script's default login shell may not exist in the manager's namespace.
SCRIPT_SH=/system/bin/sh; [ -x "$SCRIPT_SH" ] || SCRIPT_SH=/bin/sh

# Passphrases arrive on stdin. Paths stay out of shell source. Only probes and
# small helper reads have a deadline here, never the transfer of a whole archive.
age_pty() { # -p|-d input output [seconds]
  _cap_mode="$1"; _cap_in="$2"; _cap_out="$3"; _cap_limit="${4:-}"
  # shellcheck disable=SC2016 # the inner shell expands these variables
  set -- "$SCRIPT" -qec 'exec "$AGE_BIN" "$AGE_MODE" -o "$AGE_OUT" "$AGE_IN"' /dev/null
  [ -z "$_cap_limit" ] || set -- timeout -s KILL "$_cap_limit" "$@"
  SHELL="$SCRIPT_SH" AGE_BIN="$AGE" AGE_MODE="$_cap_mode" AGE_IN="$_cap_in" AGE_OUT="$_cap_out" "$@"
}

# Only the synthetic probe writes a transcript. Classify it locally, then discard
# it. Never copy raw terminal output, argv, passphrases or user paths into logs.
_crypto_fail() { # stage rc fallback-code
  CRYPTO_CODE="$3"
  case "$2:$3" in
    12[67]:ERR_CRYPTO_PTY|12[67]:ERR_CRYPTO_CHECK) CRYPTO_CODE=ERR_CRYPTO_EXEC ;;
    124:*|137:*|143:*) CRYPTO_CODE=ERR_CRYPTO_TIMEOUT ;;
  esac
  if [ "$CRYPTO_CODE" != ERR_CRYPTO_TIMEOUT ] && [ -n "$_cp_dir" ] && [ -s "$_cp_dir/log" ]; then
    # A loader failure often uses the same exit code as a failed exec.
    # With a wrong ABI, execvp can fall back to sh and parse the ELF as a script.
    if grep -qiE 'cannot link executable|error (while )?loading shared librar|cannot locate symbol|linker:|dlopen failed|library .* not found|cannot open shared object file' "$_cp_dir/log"; then
      CRYPTO_CODE=ERR_CRYPTO_LINK
    elif grep -qiE 'pseudo-terminal|/dev/(ptmx|pts|tty)|openpty|controlling terminal|inappropriate ioctl for device' "$_cp_dir/log"; then
      CRYPTO_CODE=ERR_CRYPTO_PTY
    elif grep -qiE 'exec format error|invalid ELF|bad ELF magic|syntax error|failed to (execute|run command)|cannot execute' "$_cp_dir/log"; then
      CRYPTO_CODE=ERR_CRYPTO_EXEC
    elif grep -qiE 'no space left|read-only file system|failed to (write|create)|disk quota' "$_cp_dir/log"; then
      CRYPTO_CODE=ERR_CRYPTO_WRITE
    elif grep -qiE '(failed to|could not) (read|confirm).*passphrase|incorrect passphrase|passphrases?.*(mismatch|didn.t match|did not match|do not match)' "$_cp_dir/log"; then
      CRYPTO_CODE=ERR_CRYPTO_PROMPT
    fi
  fi
  audit_line "\"op\":\"crypto_available\",\"opid\":\"$(jstr "${OPID:-${verb:-ping}}")\",\"stage\":\"$1\",\"rc\":$2,\"code\":\"$CRYPTO_CODE\""
  return 1
}

_crypto_probe() {
  for _cp_bin in "$AGE" "$SCRIPT"; do
    [ -e "$_cp_bin" ] || { _crypto_fail "${_cp_bin##*/}" 127 ERR_CRYPTO_MISSING; return 1; }
    # execvp may run a truncated, empty executable as a successful shell script.
    if [ ! -f "$_cp_bin" ] || [ ! -s "$_cp_bin" ] || [ ! -x "$_cp_bin" ]; then
      _crypto_fail "${_cp_bin##*/}" 126 ERR_CRYPTO_EXEC; return 1
    fi
  done
  command -v timeout >/dev/null 2>&1 || { _crypto_fail timeout 127 ERR_CRYPTO_NO_TIMEOUT; return 1; }
  { timeout -s KILL 2 "$AGE" --version </dev/null; } > "$_cp_dir/log" 2>&1 \
    || { _crypto_fail age "$?" ERR_CRYPTO_EXEC; return 1; }
  { SHELL="$SCRIPT_SH" timeout -s KILL 2 "$SCRIPT" -qec 'test -t 0 && test -t 1' /dev/null </dev/null; } > "$_cp_dir/log" 2>&1 \
    || { _crypto_fail script "$?" ERR_CRYPTO_PTY; return 1; }
  [ "${1:-}" = quick ] && return 0

  # Only the expensive round trip is cached. Always recheck execution and PTY
  # access, and rerun the round trip after a binary change or the boot sweep.
  _cp_key="$(sha256sum "$AGE" "$SCRIPT" "$SCRIPT_SH" 2>/dev/null)" || _cp_key=""
  if [ -n "$_cp_key" ] && [ "$_cp_key" = "$(cat "$STAGING/crypto-ok" 2>/dev/null)" ]; then return 0; fi
  printf 'VDBackup self-test\n' > "$_cp_dir/plain" || { _crypto_fail prepare "$?" ERR_CRYPTO_WRITE; return 1; }
  printf 'vd-probe\nvd-probe\n' | age_pty -p "$_cp_dir/plain" "$_cp_dir/sealed" 10 > "$_cp_dir/log" 2>&1 \
    || { _crypto_fail encrypt "$?" ERR_CRYPTO_CHECK; return 1; }
  [ -s "$_cp_dir/sealed" ] || { _crypto_fail encrypt 0 ERR_CRYPTO_WRITE; return 1; }
  printf 'vd-probe\n' | age_pty -d "$_cp_dir/sealed" "$_cp_dir/opened" 10 > "$_cp_dir/log" 2>&1 \
    || { _crypto_fail decrypt "$?" ERR_CRYPTO_CHECK; return 1; }
  [ -s "$_cp_dir/opened" ] || { _crypto_fail decrypt 0 ERR_CRYPTO_WRITE; return 1; }
  cmp -s "$_cp_dir/plain" "$_cp_dir/opened" || { _crypto_fail compare "$?" ERR_CRYPTO_CHECK; return 1; }
  if [ -n "$_cp_key" ]; then
    printf '%s\n' "$_cp_key" > "$_cp_dir/ok" && mv -f "$_cp_dir/ok" "$STAGING/crypto-ok"
  fi
  return 0
}

crypto_available() {
  CRYPTO_CODE=ERR_NONE
  _cp_dir="$(mktemp -d "$STAGING/crypto.XXXXXX" 2>/dev/null)" || { _crypto_fail staging "$?" ERR_CRYPTO_WRITE; return 1; }
  _crypto_probe "$@"; _cp_rc=$?
  rm -rf "$_cp_dir"
  return "$_cp_rc"
}
