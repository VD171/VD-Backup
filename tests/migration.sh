#!/bin/sh
# Simulate a partial upgrade, retry and same-name collision.
set -eu
cd "$(dirname "$0")/.."
. module/scripts/versions.sh
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
old="$root/old"; new="$root/new"; group=com.example.fixture
s="$old/$group"; d="$new/$group"
mkdir -p "$s/a" "$s/b" "$d/b" "$s/incomplete" "$old/.paths/doc" "$old/.adb_rollback"
for item in "$s/a" "$s/b" "$old/.paths/doc"; do
  echo '{}' > "$item/manifest.json"; echo content > "$item/payload"; touch "$item/.pinned"
done
echo before > "$d/b/payload"
echo unknown > "$s/incomplete/item"
echo rollback > "$old/.adb_rollback/file"
if (cp() { return 1; }; migrate_backups "$old" "$new"); then exit 1; fi
test -f "$s/a/.pinned"
if (cp() { command cp "$@" && echo broken > "$3/payload"; }; migrate_backups "$old" "$new"); then exit 1; fi
test ! -e "$d/a"
if migrate_backups "$old" "$new"; then exit 1; fi
test ! -e "$s/a" && test -f "$d/a/.pinned"
test "$(cat "$d/a/payload")" = content
test "$(cat "$d/b/payload")" = before
test "$(cat "$s/b/payload")" = content
test -f "$s/incomplete/item" && test -f "$old/.adb_rollback/file"
test -f "$new/.paths/doc/.pinned" && test ! -e "$old/.paths"
test -z "$(find "$new" -name '.incoming.*')"
mv "$d/b" "$root/previous"
mv "$old/.adb_rollback" "$s/incomplete" "$root/"
migrate_backups "$old" "$new"
test ! -e "$old" && test -f "$d/b/.pinned"
echo 'Migration retained failed, corrupt, conflicting and unknown sources. Verified retry passed'
