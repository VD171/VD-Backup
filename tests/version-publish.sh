#!/bin/sh
# Exercise two concurrent workers sharing the same clock tick and versionCode.
. "$(dirname "$0")/worker-fixture.sh"
cat > "$bin/date" <<'DATE'
#!/bin/sh
case "$*" in *%Y%m%dT%H%M%SZ*) echo 20261225T123456Z ;; *) exec /bin/date "$@" ;; esac
DATE
chmod +x "$bin/date"
args="$(b64 "{\"package\":\"$pkg\",\"items\":[\"data\"],\"compression\":\"gzip\"}")"
run_backup() {
  "$scripts/worker.sh" backup "$1" "$args" >"$logs/$1.out" 2>&1 || :
  jq -e '.done and .ok' "$logs/progress-$1.json" >/dev/null ||
    { cat "$logs/$1.out" "$logs/progress-$1.json"; exit 1; }
}
run_backup op-one & one=$!
run_backup op-two & two=$!
wait "$one"
wait "$two"
set -- "$backups/$pkg"/20261225T123456Z-*_0
test "$#" = 2
for dest; do
  test -s "$dest/manifest.json"
  tar -xOzf "$dest/data.tar.gz" "$pkg/input" | cmp - "$src/input"
done
test -z "$(find "$state/staging" -name 'version.*')"
test -z "$(find "$backups" -name '.incoming.*')"

# A conflict, partial copy or failed final rename cannot take an old version.
. "$scripts/versions.sh"
mkdir "$root/existing" "$root/to"
echo new > "$root/existing/item"
mkdir "$root/to/existing"
echo old > "$root/to/existing/item"
if version_copy "$root/existing" "$root/to"; then exit 1; fi
test "$(cat "$root/to/existing/item")" = old
mv "$root/existing" "$root/fresh"
if (cp() { mkdir "$3"; }; version_copy "$root/fresh" "$root/to"); then exit 1; fi
if (mv() { return 1; }; version_copy "$root/fresh" "$root/to"); then exit 1; fi
test ! -e "$root/to/fresh"
test -z "$(find "$root/to" -name '.incoming.*')"
echo 'concurrent and failed publication OK'
