#!/bin/sh
# Exercise real tar, rclone, helper and worker in a private alias remote.
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
command -v rclone >/dev/null || { echo 'SKIP cloud differential needs rclone'; exit 0; }
tar --help | grep -q -- --listed-incremental || { echo 'SKIP cloud differential needs GNU tar'; exit 0; }
ln -s "$(command -v rclone)" "$bin/rclone"
secrets="$root/data/misc_ce/0/vdbackup"
remote="$root/cloud/手机 test/vdbackup"
mkdir -p "$secrets" "$root/cloud/手机 test" "$root/cloud/other" "$root/etc"
printf '[fixture]\ntype = alias\nremote = %s/cloud\n' "$root" > "$secrets/rclone.conf"

# Only replace Android's framework and ownership operations. Restore the
# actual files into the simulated app tree and compare their contents.
cat >> "$scripts/common.sh" <<'MOCK'
getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }
chown() { :; }
restorecon() { :; }
stat() {
  case "$*" in
    "-c %u:%g:%a "*) shift 2; command stat -c '0:0:%a' "$@" ;;
    "-c %u $MODDIR/data/user/0/com.example.fixture") echo 10001 ;;
    *) command stat "$@" ;;
  esac
}
MOCK
touch "$root/etc/vdbackup_helper.dex"
cat > "$bin/app_process" <<'MOCK'
#!/bin/sh
[ "$4 $5 $6 $7" = 'apk-info installed 0 com.example.fixture' ] || exit 1
printf '{"ok":true,"package":"%s","uid":10001,"versionCode":42,"signers":"%064d","count":1}\n' "$7" 1
MOCK
chmod +x "$bin/app_process"
helper dest-add '{"id":"移动云盘","type":"rclone","remote":"fixture","path":"手机 test///"}' | jq -e .ok >/dev/null
helper dest-add '{"id":"other","type":"rclone","remote":"fixture","path":"other"}' | jq -e .ok >/dev/null

run() {
  id="op-$1"
  "$scripts/worker.sh" "$2" "$id" "$(b64 "$3")" >"$logs/$id.out" 2>&1 || :
  jq -e --arg code "$4" '.done and .code==$code and .ok==($code=="ERR_NONE")' \
    "$logs/progress-$id.json" >/dev/null || { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
  echo "$id $4"
}
backup() {
  args=$(jq -nc --arg p "$pkg" --arg d "$2" --arg m "$3" \
    '{package:$p,user:0,dest:$d,mode:$m,items:(if $m=="full" then ["data","media"] else ["data"] end),compression:"gzip",verify:true}')
  run "$1" backup "$args" "$4"
}

# A full elsewhere (including another subdirectory on the same remote)
# must never be chosen as the base for this destination.
backup local local full ERR_NONE
echo '{"network_policy":"off"}' > "$state/config.json"
backup offline 移动云盘 differential ERR_NET_POLICY
echo '{}' > "$state/config.json"
backup missing 移动云盘 differential ERR_NO_BASE
echo keep > "$src/unchanged"
echo remove > "$src/deleted"
mkdir -p "$root/data/media/0/Android/media/$pkg"
echo media > "$root/data/media/0/Android/media/$pkg/example"
backup full 移动云盘 full ERR_NONE
set -- "$remote/$pkg/"*
base=$1
ver=${base##*/}
test -s "$base/data.snar"
jq -e --arg sha "$(sha256sum < "$base/data.snar" | cut -d' ' -f1)" \
  '.mode=="full" and .items[0].snapshot_sha256==$sha' "$base/manifest.json" >/dev/null
test ! -e "$backups/$pkg/$ver"
backup wrong-folder other differential ERR_NO_BASE
mv "$base/data.tar.gz" "$root/archive"
backup missing-archive 移动云盘 differential ERR_NO_BASE
mv "$root/archive" "$base/data.tar.gz"
cp "$base/data.snar" "$root/index"
echo corrupt > "$base/data.snar"
backup corrupt-index 移动云盘 differential ERR_NO_BASE
mv "$root/index" "$base/data.snar"
mv "$base/media.snar" "$root/media.snar"
backup missing-other-index 移动云盘 differential ERR_NO_BASE
echo corrupt > "$base/media.snar"
backup corrupt-other-index 移动云盘 differential ERR_NO_BASE
mv "$root/media.snar" "$base/media.snar"
touch "$base/unlisted.snar"
backup extra-index 移动云盘 differential ERR_NO_BASE
rm "$base/unlisted.snar"
lock="$state/.rclone.$pkg.$(cat /proc/sys/kernel/random/boot_id).lock"
mkdir "$lock"
helper rclone-delete "$(jq -nc --arg ref "$pkg/$ver" '{dest:"移动云盘",rref:$ref}')" | jq -e '.code=="ERR_DELETE"' >/dev/null
backup locked 移动云盘 differential ERR_TRANSFER
rmdir "$lock"
echo updated > "$src/input"
echo added > "$src/new"
rm "$src/deleted"
cp -a "$src" "$root/expected"
backup delta 移动云盘 differential ERR_NONE

# A mirror can coexist with these versions. Its files must never appear in
# the archive picker or be read as manifests during a dependency check.
mkdir -p "$remote/$pkg/data"
echo unrelated > "$remote/$pkg/data/manifest.json"
# A version-looking folder must meet the same naming rules as pull/delete.
mkdir -p "$remote/$pkg/20261225T090102Ztmp_42"
echo unrelated > "$remote/$pkg/20261225T090102Ztmp_42/manifest.json"
listing=$(helper rclone-list '{"dest":"移动云盘"}' | jq -ce 'select(.ok and .count==2) | [.backups[] | {dest,rref,user:0}]')
full=$(echo "$listing" | jq -ce --arg b "$pkg/$ver" '.[] | select(.rref==$b)')
delta=$(echo "$listing" | jq -ce --arg b "$pkg/$ver" '.[] | select(.rref!=$b)')
ref=$(echo "$delta" | jq -er .rref)
test ! -e "$backups/$ref"
test ! -e "$backups/$pkg/$ver"
tar -tzf "$remote/$ref/data.tar.gz" > "$root/members"
grep -Fxq "$pkg/input" "$root/members"
if grep -Fxq "$pkg/unchanged" "$root/members"; then exit 1; fi
jq -e --arg b "$ver" --arg hash "$(sha256sum < "$base/manifest.json" | cut -d' ' -f1)" \
  '.mode=="differential" and .base==$b and .base_sha256==$hash' "$remote/$ref/manifest.json" >/dev/null
helper rclone-delete "$full" | jq -e '.ok==false and .code=="ERR_BASE_IN_USE"' >/dev/null
run pull rclone-pull "$delta" ERR_NONE
diff -r "$base" "$backups/$pkg/$ver"
diff -r "$remote/$ref" "$backups/$ref"
echo live > "$src/input"
rm "$src/unchanged"
run restore restore "$(jq -nc --arg ref "$backups/$ref" '{user:0,ref:$ref,items:["data"]}')" ERR_NONE
diff -r "$root/expected" "$src"
helper rclone-delete "$delta" | jq -e .ok >/dev/null
helper rclone-delete "$full" | jq -e .ok >/dev/null
test ! -e "$base"
test ! -e "$remote/$ref"
grep -Fxq unrelated "$remote/$pkg/data/manifest.json"
grep -Fxq unrelated "$remote/$pkg/20261225T090102Ztmp_42/manifest.json"

echo '{"local_copy":true}' > "$state/config.json"
backup local-full other full ERR_NONE
set -- "$root/cloud/other/vdbackup/$pkg/"*
test "$#" = 1
# Removing the local base should still leave the next kept differential
# usable offline. Its matching full must be recovered from this remote.
mv "$backups/$pkg/${1##*/}" "$root/removed"
echo second > "$src/input"
backup local-delta other differential ERR_NONE
set -- "$root/cloud/other/vdbackup/$pkg/"*
test "$#" = 2
for version do diff -r "$version" "$backups/$pkg/${version##*/}"; done
echo 'Cloud-only differential, base protection, automatic pull, restore and local copies passed'
