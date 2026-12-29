#!/bin/sh
. "$(dirname "$0")/worker-fixture.sh"
run() {
  id="op-$1"
  "$scripts/worker.sh" "$2" "$id" "$(b64 "$3")" >"$logs/$id.out" 2>&1 || :
  jq -e --arg c "$4" '.done and .code==$c' "$logs/progress-$id.json" >/dev/null ||
    { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
  echo "$id $4"
}
a=$(jq -nc --arg p "$pkg" '{package:$p,items:["data"],compression:"gzip",user:0}')
# Android group-inheritance directories are normal, even though set-id
# executables cannot be accepted from an untrusted backup.
mkdir "$src/databases"; chmod 2770 "$src/databases"
run full backup "$a" ERR_NONE
set -- "$backups/$pkg/"*
dir=$1
r=$(echo "$a" | jq -c --arg d "$dir" '.+{ref:$d,test:true}')
echo live > "$src/input"
run test restore "$r" ERR_NONE
run baduser restore "$(echo "$r" | jq '.user=10')" ERR_BAD_REF
run badpkg restore "$(echo "$r" | jq '.package="com.other"')" ERR_BAD_REF
other="$backups/$pkg/20000101T000000Z_${dir##*_}"
cp -a "$dir" "$other"
run wrong-version restore "$(echo "$r" | jq --arg d "$other" '.ref=$d')" ERR_BAD_REF
rm -rf "$other"
mkdir "$root/other"
echo sibling > "$root/other/input"
cp "$dir/data.tar.gz" "$root/original"
fixhash() {
  sha=$(sha256sum < "$dir/data.tar.gz" | cut -d' ' -f1)
  jq --arg h "$sha" '.items[0].sha256=$h' "$dir/manifest.json" > "$dir/new"
  mv "$dir/new" "$dir/manifest.json"
  sha256sum < "$dir/manifest.json" | cut -d' ' -f1 > "$dir/manifest.json.sha256"
}
tar -C "$root" -czf "$dir/data.tar.gz" other
fixhash
run sibling restore "$(echo "$r" | jq '.test=false')" ERR_UNSAFE_ARCHIVE
ln -s "$root/other" "$src/link"
tar -C "${src%/*}" -czf "$dir/data.tar.gz" "$pkg"
fixhash
run link restore "$r" ERR_UNSAFE_ARCHIVE
unlink "$src/link"
head -c 1024 "$root/original" | gzip -dc 2>/dev/null | head -c 1024 | gzip > "$dir/data.tar.gz"
fixhash
run truncated restore "$r" ERR_UNSAFE_ARCHIVE
mv "$dir/data.tar.gz" "$root/other/archive"
ln -s "$root/original" "$dir/data.tar.gz"
run redirect restore "$r" ERR_UNSAFE_ARCHIVE
unlink "$dir/data.tar.gz"
cp "$root/original" "$dir/data.tar.gz"
fixhash
test "$(cat "$src/input")" = live
test "$(cat "$root/other/input")" = sibling

run missing-type restore "$(echo "$r" | jq '.items=["data","media"]')" ERR_UNSAFE_ARCHIVE
run bad-selection restore "$(echo "$r" | jq '.items="data"')" ERR_BAD_REF
run diff backup "$(echo "$a" | jq '.mode="differential"')" ERR_NONE
for leaf in "$backups/$pkg/"*; do
  if [ "$leaf" != "$dir" ]; then diffdir=$leaf; fi
done
rd=$(echo "$r" | jq -c --arg d "$diffdir" '.ref=$d')
run diff-test restore "$rd" ERR_NONE
cp -a "$dir" "$other"
cp "$diffdir/manifest.json" "$root/diff-manifest"
jq 'del(.base_sha256)' "$root/diff-manifest" > "$diffdir/manifest.json"
sha256sum < "$diffdir/manifest.json" | cut -d' ' -f1 > "$diffdir/manifest.json.sha256"
run unbound-base restore "$rd" ERR_UNSAFE_ARCHIVE
jq --arg v "${other##*/}" '.base=$v' "$root/diff-manifest" > "$diffdir/manifest.json"
sha256sum < "$diffdir/manifest.json" | cut -d' ' -f1 > "$diffdir/manifest.json.sha256"
run swapped-base restore "$rd" ERR_UNSAFE_ARCHIVE
rm -rf "$other"
mv "$root/diff-manifest" "$diffdir/manifest.json"
sha256sum < "$diffdir/manifest.json" | cut -d' ' -f1 > "$diffdir/manifest.json.sha256"
helper delete-backup "$r" | jq -e --arg dep "${diffdir##*/}" \
  '.ok==false and .code=="ERR_BASE_IN_USE" and .message==$dep' >/dev/null
test -f "$dir/data.tar.gz"
mv "$dir/data.tar.gz" "$root/base-input"
run missing-base restore "$(echo "$rd" | jq '.test=false')" ERR_UNSAFE_ARCHIVE
cp "$diffdir/data.tar.gz" "$dir/data.tar.gz"
run wrong-base restore "$rd" ERR_UNSAFE_ARCHIVE
mv "$root/base-input" "$dir/data.tar.gz"
mv "$diffdir/data.tar.gz" "$root/delta-input"
run missing-delta restore "$rd" ERR_UNSAFE_ARCHIVE
test "$(cat "$src/input")" = live
test -z "$(find "$state/staging" -name 'restore.*')"
