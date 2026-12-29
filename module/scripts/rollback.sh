#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# ADB and KeyStore rollback archives belong to this device. Their age identity
# lives outside keys/ so a configuration import cannot overwrite it. Neither
# the identity nor these archives are needed by the early-boot KeyStore swap.
rollback_snapshot() ( # kind, opid, source root, relative path list (or legacy file if root is empty)
  umask 077
  ce_ready && secrets_init || exit 1
  case "$1" in adb|keystore) ;; *) exit 1 ;; esac
  case "$2" in ''|.*|*[!A-Za-z0-9_.-]*) exit 1 ;; esac
  _vault="$SECRETS/rollback"
  _identity="$_vault/identity.txt"
  _target="$_vault/$1-$2.tar.zst.age"
  [ ! -L "$_vault" ] && mkdir -p "$_vault" && chmod 700 "$_vault" &&
    [ "$(stat -c '%u:%a' "$_vault")" = '0:700' ] || exit 1
  _boot="$(cat /proc/sys/kernel/random/boot_id)" || exit 1
  case "$_boot" in ''|*[!0-9a-f-]*) exit 1 ;; esac
  # Reclaim private plaintext abandoned by an uncatchable kill. A concurrent
  # worker from this boot cannot match the cleanup predicate.
  for _orphan in "$_vault"/.work.*; do
    case "$_orphan" in "$_vault/.work.$_boot."*) continue ;; esac
    [ ! -d "$_orphan" ] || rm -rf "$_orphan"
  done
  _work="$(mktemp -d "$_vault/.work.$_boot.XXXXXX")" || exit 1
  trap 'rm -rf "$_work"' EXIT
  trap 'exit 1' HUP INT TERM
  [ ! -L "$_identity" ] && [ ! -L "$_target" ] || exit 1
  if [ ! -f "$_identity" ]; then
    "$BIN/age-keygen" -o "$_work/key" 2>/dev/null && ln "$_work/key" "$_identity" || exit 1
  fi
  [ "$(stat -c '%u:%a' "$_identity")" = '0:600' ] &&
    "$BIN/age-keygen" -y "$_identity" > "$_work/recipient" 2>/dev/null || exit 1
  if [ -n "$3" ]; then
    [ -s "$4" ] || exit 1
    # Keep each exit status, including tar's "changed as we read it".
    # shellcheck disable=SC2086 # TARC is a fixed list of tar options
    exec_ns "$TAR" $TARC -C "$3" -c --verbatim-files-from -T "$4" > "$_work/tree.tar" || exit 1
    "$ZSTD" -q -T0 -c "$_work/tree.tar" > "$_work/plain" &&
      rm -f "$_work/tree.tar" || exit 1
  else
    # Old versions wrote plain zstd files in shared storage. Read a stable
    # private copy, and compare with the original again before removing it.
    [ -f "$4" ] && [ ! -L "$4" ] && [ "$(stat -c %h "$4")" = 1 ] &&
      cp "$4" "$_work/plain" || exit 1
  fi
  [ -s "$_work/plain" ] || exit 1
  if [ -e "$_target" ]; then
    # A legacy migration can be interrupted after publication. Only resume
    # if the existing ciphertext really contains the same archive.
    [ -z "$3" ] && [ -f "$_target" ] || exit 1
    _sealed="$_target"
  else
    _sealed="$_work/sealed"
    "$AGE" -R "$_work/recipient" -o "$_sealed" "$_work/plain" 2>/dev/null &&
      chmod 600 "$_sealed" || exit 1
  fi
  "$AGE" -d -i "$_identity" -o "$_work/readback" "$_sealed" 2>/dev/null &&
    cmp -s "$_work/plain" "$_work/readback" &&
    "$ZSTD" -dqc "$_work/readback" > "$_work/verify.tar" &&
    "$TAR" -tf "$_work/verify.tar" > "$_work/index" && [ -s "$_work/index" ] || exit 1
  if [ "$_sealed" != "$_target" ]; then
    ln "$_sealed" "$_target" && [ -f "$_target" ] || exit 1
  fi
  if [ -z "$3" ]; then
    [ ! -L "$4" ] && cmp -s "$_work/plain" "$4" && rm -f "$4" || exit 1
  fi
  exit 0
)

rollback_migrate() ( # verified media root, numeric Android user
  TAR="$BIN/tar"; ZSTD="$BIN/zstd"
  for _kind in adb keystore; do
    _legacy="$1/.${_kind}_rollback"
    [ ! -L "$_legacy" ] || exit 1
    [ -e "$_legacy" ] || continue
    [ -d "$_legacy" ] && [ "$(realpath "$_legacy")" = "$_legacy" ] || exit 1
    # Do not relax permissions on a skipped, locked or damaged old archive.
    chown 0:0 "$_legacy" && chmod 700 "$_legacy" || exit 1
    for _item in "$_legacy"/op-*.tar.zst; do
      [ -e "$_item" ] || continue
      _name="${_item##*/}"
      rollback_snapshot "$_kind" "legacy-$2-${_name%.tar.zst}" '' "$_item" || exit 1
    done
    # Unknown entries and malformed snapshots require manual inspection.
    rmdir "$_legacy" || exit 1
  done
)
