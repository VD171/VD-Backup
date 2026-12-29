#!/bin/sh
# Host-only. Run under dash, bash and mksh with age, age-keygen and zstd.
set -eu
cd "$(dirname "$0")/.."
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
SECRETS="$root/ce"
BIN="$root/bin"; mkdir -p "$BIN" "$root/media" "$root/src/config"
for binary in age-keygen age zstd tar; do ln -s "$(command -v "$binary")" "$BIN/$binary"; done
AGE="$BIN/age"; ZSTD="$BIN/zstd"; TAR="$BIN/tar"; export TARC=-p
ce_ready() { [ "${locked:-0}" = 0 ]; }
secrets_init() { mkdir -p "$SECRETS"; }
exec_ns() { "$@"; }
# Keep the permission checks on a non-root host. Substitute only the uid.
sed -e "s/'0:700'/'$(id -u):700'/g" -e "s/'0:600'/'$(id -u):600'/g" -e 's/chown 0:0 /true /g' \
  module/scripts/rollback.sh > "$root/rollback.sh"
. "$root/rollback.sh"
printf 'original\n' > "$root/src/config/fixture"
printf 'config\n' > "$root/paths"
v="$SECRETS/rollback"
rollback_snapshot adb op-1 "$root/src" "$root/paths"
test "$(stat -c %a "$v/adb-op-1.tar.zst.age")" = 600
test "$(stat -c %a "$v")" = 700
"$AGE" -d -i "$v/identity.txt" -o "$root/clear.zst" "$v/adb-op-1.tar.zst.age"
"$ZSTD" -dqc "$root/clear.zst" > "$root/a.tar"
test "$("$TAR" -xOf "$root/a.tar" config/fixture)" = original
printf 'changed\n' > "$root/src/config/fixture"
if rollback_snapshot adb op-1 "$root/src" "$root/paths"; then exit 1; fi
"$AGE" -d -i "$v/identity.txt" -o "$root/same.zst" "$v/adb-op-1.tar.zst.age"
cmp "$root/clear.zst" "$root/same.zst"
echo 'Encrypted rollback round-trip and duplicate protection passed'
printf '#!/bin/sh\necho partial\nexit 1\n' > "$root/broken"
chmod +x "$root/broken"
for which in TAR ZSTD AGE; do
  if (export "$which=$root/broken"; rollback_snapshot keystore op-2 "$root/src" "$root/paths"); then exit 1; fi
  test ! -e "$v/keystore-op-2.tar.zst.age"
done
if locked=1 rollback_snapshot adb op-3 "$root/src" "$root/paths"; then exit 1; fi
test ! -e "$v/adb-op-3.tar.zst.age"
echo 'Failed tar, zstd, age and locked credential storage abort publication'
old="$root/media/.keystore_rollback"
mkdir "$old"
cp "$root/clear.zst" "$old/op-4.tar.zst"
rollback_migrate "$root/media" 0
test ! -d "$old"
"$AGE" -d -i "$v/identity.txt" "$v/keystore-legacy-0-op-4.tar.zst.age" > "$root/migrated.zst"
cmp "$root/clear.zst" "$root/migrated.zst"
mkdir "$old"
printf 'corrupt\n' > "$old/op-5.tar.zst"
if rollback_migrate "$root/media" 0 2>/dev/null; then exit 1; fi
test "$(cat "$old/op-5.tar.zst")" = corrupt
test "$(stat -c %a "$old")" = 700
test ! -e "$v/keystore-legacy-0-op-5.tar.zst.age"
test -z "$(find "$v" -name '.work.*' -print)"
echo 'Legacy migration, source retention on error and cleanup passed'
