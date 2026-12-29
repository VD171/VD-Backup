#!/bin/sh
# Private, synthetic DBs only. Rewrite the host path, keeping the tar member
# names relative to the device root exactly as they are in deployed archives.
set -eu
cd "$(dirname "$0")/.."
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
STATE="$root/state"; BIN="$root/bin"; RESTORE_TMP="$root/tmp"
TAR="$(command -v tar)"; TARX=-p
misc="$root/data/misc"; live="$misc/keystore"; input="$root/input"
mkdir -p "$STATE" "$BIN" "$RESTORE_TMP" "$live" "$input/data/misc/keystore"
exec_ns() { "$@"; }
audit_line() { :; }
. module/scripts/restore.sh
sed -e "s@\([ =]\)/data/misc@\1$misc@g" module/scripts/vault.sh > "$root/vault.sh"
. module/scripts/flock.sh
. "$root/vault.sh"
cat > "$BIN/sqlite3" <<'PY'
#!/usr/bin/env python3
import sqlite3, sys
with sqlite3.connect(sys.argv[1], uri=True) as db:
    print(db.execute(sys.argv[2]).fetchone()[0])
PY
chmod +x "$BIN/sqlite3"
make_db() {
  python3 - "$1/persistent.sqlite" "$2" <<'PY'
import sqlite3, sys
with sqlite3.connect(sys.argv[1]) as db:
    db.execute("create table fixture (val text)")
    db.execute("insert into fixture values (?)", (sys.argv[2],))
PY
}
make_db "$live" before
cp "$live/persistent.sqlite" "$root/original"
make_db "$input/data/misc/keystore" after
tar -cf "$root/good" -C "$input" data/misc/keystore
echo corrupt > "$input/data/misc/keystore/persistent.sqlite"
tar -cf "$root/bad" -C "$input" data/misc/keystore
pending="$STATE/ksvault.pending"
locked_operation vault vault_prepare "$root/good"
first="$(cat "$pending")"; test -d "$first"
if locked_operation vault vault_prepare "$root/bad"; then exit 1; fi
if (mv() { return 1; }; locked_operation vault vault_prepare "$root/good"); then exit 1; fi
test "$(cat "$pending")" = "$first" && test -d "$first"
if locked_operation vault locked_operation vault vault_apply 2>/dev/null; then exit 1; fi
locked_operation vault vault_sweep
test -d "$first"
locked_operation vault vault_prepare "$root/good"
next="$(cat "$pending")"; test "$next" != "$first" && test ! -d "$first"
cmp "$live/persistent.sqlite" "$root/original"
# Simulate a failed second rename. Keep the old tree and retry on next boot.
if (mv() { if [ "${2:-}" = "$next" ]; then return 1; fi; command mv "$@"; }; locked_operation vault vault_apply); then exit 1; fi
test "$(cat "$pending")" = "$next" && test -d "$next"
cmp "$live/persistent.sqlite" "$root/original"
cp "$next/persistent.sqlite" "$root/expected"
locked_operation vault vault_apply
cmp "$live/persistent.sqlite" "$root/expected"
test ! -e "$pending" && test ! -e "$STATE/ksvault.switch"
echo 'Vault serialization, pending retention, failed swap rollback and activation passed'

# A power loss after the second rename leaves a journal and a pending
# pointer to the now-empty stage. Never discard the verified old tree.
locked_operation vault vault_prepare "$root/good"
fresh="$(cat "$pending")"
aside="$(mktemp -d "$misc/.vdks_prev.XXXXXXXX")"
printf '%s\n' "$aside" > "$STATE/ksvault.switch"
mv "$live" "$aside/old"
mv "$fresh" "$live"
echo incomplete > "$live/persistent.sqlite"
if locked_operation vault vault_sweep; then exit 1; fi
if locked_operation vault vault_apply 2>/dev/null; then exit 1; fi
cmp "$live/persistent.sqlite" "$root/expected"
test "$(cat "$pending")" = "$fresh" && test -d "$fresh"
test ! -e "$STATE/ksvault.switch"
echo 'Boot journal recovered the old database after an interrupted swap'
