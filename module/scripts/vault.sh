#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Staging, early-boot activation and orphan cleanup share the same lock as
# their other callers. Keep one inode per key and let the kernel unlock it
# when the last holder exits. Never delete or replace the lock file.
locked_operation() (
  umask 077
  case "$1" in ''|*[!A-Za-z0-9._-]*) exit 1 ;; esac
  boot="$(cat /proc/sys/kernel/random/boot_id)" || exit 1
  case "$boot" in ''|*[!0-9a-f-]*) exit 1 ;; esac
  legacy_lock="$STATE/.$1.$boot.lock"
  lock="$STATE/.$1.lock"; shift
  [ ! -L "$lock" ] && { [ ! -e "$lock" ] || [ -f "$lock" ]; } || exit 1
  command exec 5>>"$lock" || exit 1
  if flock_fd 6 6>&5; then
    # A legacy directory has no owner record. During a live upgrade, don't
    # assume that it is abandoned. Reboot makes any leftover name obsolete.
    [ ! -e "$legacy_lock" ] && [ ! -L "$legacy_lock" ] || exit 1
    # Only synchronous work may run here. It must keep the lock if the wrapper
    # dies while the command is still modifying state. mksh closes fd 5 on
    # exec; explicitly pass another descriptor just as the snapshot lock does.
    "$@" 6>&5
  elif [ "$?" = 127 ]; then
    # Preserve configuration writes on old systems without a flock applet.
    # This legacy fallback still needs a reboot to clear a lock after SIGKILL.
    mkdir "$legacy_lock" || exit 1
    trap 'rmdir "$legacy_lock"' EXIT
    trap 'exit 1' TERM INT HUP
    "$@"
  else exit 1; fi
)

vault_db_ok() {
  regular_input "$1/persistent.sqlite" &&
    [ -x "$BIN/sqlite3" ] &&
    _ic="$("$BIN/sqlite3" "file:$1/persistent.sqlite?immutable=1" 'PRAGMA integrity_check;' 2>/dev/null)" &&
    [ "$_ic" = ok ]
}

vault_path_ok() {
  _vp="${1%/data/misc/keystore}"
  [ "$1" = "$_vp/data/misc/keystore" ] && [ "${_vp%/*}" = /data/misc ] || return 1
  case "${_vp##*/}" in *[!a-zA-Z0-9._-]*) return 1 ;; .vdks_staged.?*) canonical_existing "$_vp" ;; *) return 1 ;; esac
}

vault_prepare() (
  umask 077
  pending="$STATE/ksvault.pending"
  [ ! -e "$STATE/ksvault.switch" ] && [ ! -L "$pending" ] || exit 1
  old=""
  if [ -e "$pending" ]; then old="$(cat "$pending")" && vault_path_ok "$old" || exit 1; fi
  inspect_tar "$1" data/misc/keystore data/adb/teesim data/adb/tricky_store || exit 1
  stage="$(mktemp -d /data/misc/.vdks_staged.XXXXXXXX)" || exit 1
  fresh="$stage/data/misc/keystore"
  tmp="$(mktemp "$STATE/.pending.XXXXXXXX")" || { rmdir "$stage"; exit 1; }
  # A failed read of pending must never cause removal of the directory it
  # points to. Only the successful rename transfers ownership to boot.
  trap 'rm -f "$tmp"; rm -rf "$stage"' EXIT
  trap 'exit 1' TERM HUP INT
  exec_ns "$TAR" $TARX -xf "$1" -C "$stage" -- data/misc/keystore &&
    chmod 700 "$stage" && vault_db_ok "$fresh" &&
    printf '%s\n' "$fresh" > "$tmp" && [ "$(cat "$tmp")" = "$fresh" ] || exit 1
  trap '' TERM HUP INT
  mv -f "$tmp" "$pending" || exit 1
  trap - EXIT
  [ "$(cat "$pending")" = "$fresh" ] || exit 1
  if [ -n "$old" ] && [ "$old" != "$fresh" ]; then rm -rf "${old%/data/misc/keystore}"; fi
  exit 0
)

vault_apply() (
  pending="$STATE/ksvault.pending"; journal="$STATE/ksvault.switch"
  live=/data/misc/keystore
  # Resume an interrupted rename pair before processing the next request.
  if [ -f "$journal" ]; then
    aside="$(cat "$journal")" || exit 1
    case "$aside" in /data/misc/.vdks_prev.*) ;; *) exit 1 ;; esac
    [ "${aside%/*}" = /data/misc ] && canonical_existing "$aside" || exit 1
    if [ ! -e "$live" ]; then
      mv -T "$aside/old" "$live" && vault_db_ok "$live" || exit 1
    elif [ -e "$aside/old" ]; then
      if vault_db_ok "$live"; then
        rm -f "$pending" || exit 1
      else
        # A crash between the second rename and verification must not
        # leave an invalid active database. Preserve both trees and the
        # pending record while putting the verified old database back.
        new="$(cat "$pending")" && vault_path_ok "$new" &&
          [ ! -e "$new" ] && vault_db_ok "$aside/old" &&
          mv -T "$live" "$new" && mv -T "$aside/old" "$live" &&
          vault_db_ok "$live" && rm -f "$journal" || exit 1
        audit_line '"op":"keystore-vault-apply","detail":"interrupted swap rolled back"'
        exit 1
      fi
    else
      vault_db_ok "$live" || exit 1
    fi
    rm -f "$journal" || exit 1
  fi
  [ -f "$pending" ] || exit 0
  new="$(cat "$pending")" && vault_path_ok "$new" && vault_db_ok "$new" &&
    canonical_existing "$live" || exit 1
  aside="$(mktemp -d /data/misc/.vdks_prev.XXXXXXXX)" || exit 1
  trap '' TERM HUP INT
  printf '%s\n' "$aside" > "$journal.tmp" && mv -f "$journal.tmp" "$journal" &&
    mv -T "$live" "$aside/old" || exit 1
  if mv -T "$new" "$live" && vault_db_ok "$live"; then
    rm -f "$pending" && rm -f "$journal" || exit 1
    rm -rf "${new%/data/misc/keystore}"
    audit_line '"op":"keystore-vault-apply","detail":"verified swap, previous retained"'
    exit 0
  fi
  if [ -e "$live" ]; then mv -T "$live" "$new" || exit 1; fi
  mv -T "$aside/old" "$live" && vault_db_ok "$live" && rm -f "$journal" || exit 1
  audit_line '"op":"keystore-vault-apply","detail":"rollback verified, pending retained"'
  exit 1
)

vault_sweep() {
  [ ! -e "$STATE/ksvault.switch" ] || return 1
  keep=""
  if [ -e "$STATE/ksvault.pending" ]; then
    keep="$(cat "$STATE/ksvault.pending")" && vault_path_ok "$keep" || return 1
  fi
  for d in /data/misc/.vdks_staged.*; do
    [ -d "$d" ] && [ "$d/data/misc/keystore" != "$keep" ] || continue
    rm -rf "$d"
  done
}
