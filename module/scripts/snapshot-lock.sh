#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later

# The destination ID and Android user are independent of the repository.
# Use its resolved location before initialization and its restic config ID,
# when available, to catch aliases for an existing repository.
snapshot_lock_key() (
  case "$1" in
    '') exit 1 ;;
    /*|./*|../*) ;;
    local:*) set -- "${1#local:}" ;;
    rest:http://*|rest:https://*)
      # Restic adds a trailing slash when opening REST repositories.
      case "$1" in */) printf '%s' "$1" ;; *) printf '%s/' "$1" ;; esac
      exit ;;
    *:*) printf '%s' "$1"; exit ;; # Remote locator or id:<config ID>.
  esac
  case "$1" in
    /sdcard) set -- /data/media/0 ;;
    /sdcard/*|/storage/*) set -- "$(direct_root "$1")" ;;
  esac
  _sl_real="$(exec_ns realpath -- "$1" 2>/dev/null)" && [ -n "$_sl_real" ] && set -- "$_sl_real"
  printf 'local:%s' "$1"
)

snapshot_flock_command() { # fd, opened by snapshot_lock_acquire
  if [ -x /system/bin/flock ]; then /system/bin/flock -n "$1"
  elif [ -x /system/bin/toybox ]; then /system/bin/toybox flock -n "$1"
  else command flock -n "$1"; fi
}

snapshot_flock() {
  # Toybox returns 1 for both contention and errors. Contention is silent.
  if _sl_flock_msg="$(snapshot_flock_command "$1" 2>&1)"; then return 0
  elif [ "$?" = 1 ] && [ -z "$_sl_flock_msg" ]; then return 1; fi
  [ -z "$_sl_flock_msg" ] || printf '%s\n' "$_sl_flock_msg" >&2
  return 2
}

# A private, persistent inode per key. Never unlink a lock file: contenders
# must use the same inode. The kernel releases it when the last holder exits.
# Return 0 on success, 1 for contention and 2 for a local setup error.
# Call in the worker shell. FDs 8 and 9 are reserved for its two keys.
snapshot_lock_acquire() {
  _sl_key="$(snapshot_lock_key "$1")" && [ -n "$_sl_key" ] || return 2
  _sl_hash="$(printf '%s' "$_sl_key" | sha256sum)" || return 2
  _sl_hash="${_sl_hash%% *}"
  case "$_sl_hash" in *[!0-9a-f]*) return 2 ;; esac
  [ "${#_sl_hash}" = 64 ] || return 2

  _sl_dir="$STATE/snapshot-locks"
  [ ! -L "$_sl_dir" ] && (umask 077; mkdir -p "$_sl_dir") &&
    [ "$(stat -c %u:%a "$_sl_dir")" = "$(id -u):700" ] || return 2
  _sl_file="$_sl_dir/$_sl_hash"
  [ ! -L "$_sl_file" ] && { [ ! -e "$_sl_file" ] || [ -f "$_sl_file" ]; } || return 2
  if [ "${SNAP_LOCK_FIRST:-}" = "$_sl_file" ] || [ "${SNAP_LOCK_SECOND:-}" = "$_sl_file" ]; then return 0; fi

  # mksh sets close-on-exec on FDs kept with exec. A command redirection
  # to a different FD explicitly passes the same open file description.
  if [ -z "${SNAP_LOCK_FIRST:-}" ]; then
    command exec 8>>"$_sl_file" || return 2
    if snapshot_flock 6 6>&8; then SNAP_LOCK_FIRST="$_sl_file"; return 0; else _sl_rc=$?; fi
    exec 8>&-
  elif [ -z "${SNAP_LOCK_SECOND:-}" ]; then
    command exec 9>>"$_sl_file" || return 2
    if snapshot_flock 6 6>&9; then SNAP_LOCK_SECOND="$_sl_file"; return 0; else _sl_rc=$?; fi
    exec 9>&-
  else
    return 2
  fi
  return "$_sl_rc"
}

# A restic child keeps the mutex if the worker is killed first. Without a
# mutex (for example read-only calls), run the command in the usual namespace.
snapshot_lock_exec() {
  if [ -n "${SNAP_LOCK_SECOND:-}" ]; then exec_ns "$@" 6>&8 7>&9
  elif [ -n "${SNAP_LOCK_FIRST:-}" ]; then exec_ns "$@" 6>&8
  else exec_ns "$@"; fi
}

snapshot_lock_release_second() {
  if [ -n "${SNAP_LOCK_SECOND:-}" ]; then exec 9>&-; SNAP_LOCK_SECOND=""; fi
}

snapshot_lock_release() {
  snapshot_lock_release_second
  if [ -n "${SNAP_LOCK_FIRST:-}" ]; then exec 8>&-; SNAP_LOCK_FIRST=""; fi
}
