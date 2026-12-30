#!/bin/sh
# Exercise both transports of one destination with a real restic repository
# behind a local rclone alias. No Android device or cloud account is used.
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
for tool in rclone restic; do
  command -v "$tool" >/dev/null || { echo "SKIP cloud snapshot fixture needs $tool"; exit 0; }
  ln -s "$(command -v "$tool")" "$bin/$tool"
done
secrets="$root/data/misc_ce/0/vdbackup"
cloud="$root/cloud/手机 test"
mkdir -p "$secrets" "$cloud" "$root/etc"
touch "$root/etc/vdbackup_helper.dex"
printf '[fixture]\ntype = alias\nremote = %s/cloud\n' "$root" > "$secrets/rclone.conf"
cat >> "$scripts/common.sh" <<'MOCK'
getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }
stat() {
  case "$*" in
    "-c %u:%g:%a "*) shift 2; command stat -c '0:0:%a' "$@" ;;
    "-c %u $MODDIR/data/user/0/com.example.fixture") echo 10003 ;;
    *) command stat "$@" ;;
  esac
}
chown() { :; }
restorecon() { :; }
MOCK
cat > "$bin/app_process" <<'MOCK'
#!/bin/sh
[ "$4 $5 $6 $7" = 'apk-info installed 0 com.example.fixture' ] || exit 1
printf '{"ok":true,"package":"%s","uid":10003,"versionCode":42,"signers":"%064d","count":1}\n' "$7" 1
MOCK
chmod +x "$bin/app_process"

destination='{"id":"移动云盘","type":"rclone","remote":"fixture","path":"手机 test///"}'
request='{"dest":"移动云盘"}'
args=$(jq -nc --arg p "$pkg" '{package:$p,user:0,dest:"移动云盘",mode:"snapshot",items:["data","external"],verify:true}')
save() { # password, options, expected result
  printf '%s' "$destination" | jq -c --arg p "$1" --argjson opts "$2" '. + $opts | .password=$p' |
    "$scripts/helper.sh" dest-add --stdin | jq -e --argjson ok "$3" '.ok==$ok and (.ok==false or .saved=="移动云盘")' >/dev/null
}
run() {
  id="op-$1"
  "$scripts/worker.sh" "$2" "$id" "$(b64 "$3")" >"$logs/$id.out" 2>&1 || :
  jq -e --arg code "$4" '.done and .code==$code and .ok==($code=="ERR_NONE")' \
    "$logs/progress-$id.json" >/dev/null || { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
  echo "$id $4"
}

# Existing archive-only destinations must not use an implicit password.
save '' '{}' true
# A legacy descriptor can use its filename for the ID. One broken file
# must not turn the entire destination list into malformed JSON.
jq 'del(.id)' "$state/dests/移动云盘.json" > "$root/legacy"
mv "$root/legacy" "$state/dests/移动云盘.json"
echo '{' > "$state/dests/invalid.json"
helper dests-list '{}' | jq -e '(.dests|length)==1 and (.dests[0] | .id=="移动云盘" and .snapshot_ready==false)' >/dev/null
rm "$state/dests/invalid.json"
run missing backup "$args" ERR_NO_REPO
test ! -e "$cloud/vdbackup-restic"
run full backup "$(echo "$args" | jq -c '.mode="full" | .compression="gzip"')" ERR_NONE
archive=$(helper rclone-list "$request" | jq -er 'select(.ok and .count==1) | .backups[0].rref')
cp "$cloud/vdbackup/$archive/manifest.json" "$root/original"

# A delayed dialog can only attach a password to the destination it showed.
cp "$state/dests/移动云盘.json" "$root/before"
save 'fixture-wrong-password' '{"snapshot_only":true,"id":"missing"}' false
save 'fixture-wrong-password' '{"snapshot_only":true,"remote":"other"}' false
save 'fixture-wrong-password' '{"snapshot_only":true,"path":"other"}' false
save 'fixture-wrong-password' '{"snapshot_only":true,"type":"local","path":""}' false
save '' '{"snapshot_only":true}' false
test ! -e "$state/dests/missing.json"
cmp "$state/dests/移动云盘.json" "$root/before"
save 'fixture-仓库-password' '{"snapshot_only":true}' true
save 'fixture-wrong-password' '{"snapshot_only":true}' false
save '' '{}' true
helper dests-list '{}' | jq -e '(.dests|length)==1 and (.dests[0] |
  .id=="移动云盘" and .type=="rclone" and .remote=="fixture" and .snapshot_ready==true and
  (has("password") or has("pass_file") or (tostring|contains("fixture-仓库-password")) | not))' >/dev/null
echo '{"network_policy":"off"}' > "$state/config.json"
run offline backup "$args" ERR_NET_POLICY
test ! -e "$cloud/vdbackup-restic"
# Snapshot encryption uses the repository password even when tar encryption
# is enabled and there is no saved global age passphrase.
echo '{"encrypt_data":true,"encrypt_apk":true}' > "$state/config.json"
echo 'restic snapshot' > "$src/input"
external="$root/data/media/0/Android/data/$pkg"
mkdir -p "$src/cache" "$src/code_cache" "$src/files/cache" "$external/cache" "$external/code_cache" "$external/files/cache"
echo disposable > "$src/cache/temp"
echo disposable > "$src/code_cache/temp"
echo persistent > "$src/files/cache/record"
echo disposable > "$external/cache/temp"
echo persistent > "$external/code_cache/record"
echo persistent > "$external/files/cache/record"
truncate -s 1048583 "$src/files/sparse file"
# Android's installer-owned lib symlink is ignored by the restore staging path.
ln -s files "$src/lib"
# Cross the default pack size with incompressible data. A missing launcher
# temp directory must not prevent restic from writing its temporary packs.
dd if=/dev/urandom of="$src/large" bs=1048576 count=24 2>/dev/null
cp "$src/large" "$root/expected"
TMPDIR="$root/missing" run snapshot backup "$args" ERR_NONE
test ! -e "$logs/op-snapshot.restic.jsonl"
test -s "$cloud/vdbackup-restic/config"
cmp "$cloud/vdbackup/$archive/manifest.json" "$root/original"
helper rclone-list "$request" | jq -e --arg ref "$archive" '.ok and .count==1 and .backups[0].rref==$ref' >/dev/null
expected_size=$(stat -c %s "$src/input" "$src/large" "$src/files/sparse file" "$src/files/cache/record" \
  "$external/code_cache/record" "$external/files/cache/record" | jq -s add)
snapshot_entry=$(helper snapshot-list "$request" | jq -ce --arg p "$pkg" --argjson size "$expected_size" '
  select(.ok and (.backups|length)==1 and .backups[0].package==$p and .backups[0].size==$size) | .backups[0]')
snapshot_id=$(printf '%s' "$snapshot_entry" | jq -r '.snapshot')
repo_id=$(RESTIC_PASSWORD='fixture-仓库-password' restic -r "$cloud/vdbackup-restic" cat config | jq -r .id)
meta_path=$(RESTIC_PASSWORD='fixture-仓库-password' restic -r "$cloud/vdbackup-restic" snapshots --json |
  jq -er --arg suffix "/snapmeta/$repo_id/0/$pkg.json" --arg id "$snapshot_id" '.[] | select(.short_id==$id) | .paths[] | select(endswith($suffix))')
RESTIC_PASSWORD='fixture-仓库-password' restic -r "$cloud/vdbackup-restic" dump "$snapshot_id" "$meta_path" |
  jq -e --argjson size "$expected_size" '.logical_size_bytes==$size' >/dev/null

# Only a real snapshot remains. The empty archive directory must not turn
# the connection test into a count of zero backups.
mv "$cloud/vdbackup/$pkg" "$root/archives"
helper dest-test '{"id":"移动云盘"}' | jq -e '.=={ok:true,reachable:true}' >/dev/null
helper rclone-list "$request" | jq -e '.ok and .listed and .backups==[]' >/dev/null
restore=$(helper snapshot-list "$request" | jq -ce --arg p "$pkg" '
  select(.ok and (.backups|length)==1 and .backups[0].package==$p and .backups[0].dest=="移动云盘") |
  {user:0,items:["data","external"],confirm:true,cloud:[.backups[] | {dtype:"restic",package,dest,snapshot}]}')
mv "$root/archives" "$cloud/vdbackup/$pkg"
echo changed > "$src/input"
rm -f "$src/large" "$src/files/cache/record" "$external/files/cache/record"
save 'fixture-wrong-password' '{}' true
helper snapshot-list "$request" | jq -e '.ok==false' >/dev/null
run wrong backup "$args" ERR_RESTIC
jq -se 'length==1 and .[0].stage=="cat" and (.[0].restic_error | contains("wrong password"))' \
  "$logs/op-wrong.restic.jsonl" >/dev/null
save 'fixture-仓库-password' '{}' true
run restore restore-batch "$restore" ERR_NONE
test "$(cat "$src/input")" = 'restic snapshot'
cmp "$src/large" "$root/expected"
test "$(cat "$src/files/cache/record")" = persistent
test "$(cat "$external/files/cache/record")" = persistent
test "$(cat "$external/code_cache/record")" = persistent
test "$(stat -c %s "$src/files/sparse file")" = 1048583
test ! -e "$src/cache/temp"
test ! -e "$src/code_cache/temp"
test ! -e "$external/cache/temp"
test ! -e "$backups/$pkg"
helper wipe-credentials '{}' | jq -e '.ok and .wiped' >/dev/null
helper dests-list '{}' | jq -e '.dests[0].snapshot_ready==false' >/dev/null
run wiped backup "$args" ERR_NO_REPO
# v1.30 removes the remote login as well. Reconnect before reopening the repo.
test ! -e "$secrets/rclone.conf"
printf '[fixture]\ntype = alias\nremote = %s/cloud\n' "$root" > "$secrets/rclone.conf"
chmod 600 "$secrets/rclone.conf"
save 'fixture-仓库-password' '{"snapshot_only":true}' true
helper snapshot-list "$request" | jq -e '.ok and (.backups|length)==1' >/dev/null
# Opting into caches must still round-trip the real bytes.
echo '{"include_cache":true}' > "$state/config.json"
mkdir -p "$src/cache" "$external/cache"
echo opted-in > "$src/cache/temp"
echo opted-in > "$external/cache/temp"
run included backup "$args" ERR_NONE
included_size=$(stat -c %s "$src/cache/temp" "$external/cache/temp" | jq -s --argjson previous "$expected_size" 'add + $previous')
helper snapshot-list "$request" | jq -e --argjson size "$included_size" 'any(.backups[]; .size==$size)' >/dev/null
rm "$src/cache/temp" "$external/cache/temp"
run restore-included restore "$(echo "$args" | jq '.confirm=true | .snapshot="latest"')" ERR_NONE
test "$(cat "$src/cache/temp")" = opted-in
test "$(cat "$external/cache/temp")" = opted-in
# A snapshot without a size tag supports lookup through the rclone destination.
RESTIC_PASSWORD='fixture-仓库-password' restic -r "$cloud/vdbackup-restic" backup --quiet --host legacy --tag "vdbackup,$pkg" "$src/input"
legacy_id=$(helper snapshot-list "$request" | jq -er '.backups[] | select(.host=="legacy" and .size==null) | .snapshot')
helper snapshot-size "$(jq -cn --arg id "$legacy_id" '{dest:"移动云盘",snapshot:$id}')" |
  jq -e --argjson size "$(stat -c %s "$src/input")" '.ok and .size==$size' >/dev/null
save '' '{"path":"other"}' true
helper dests-list '{}' | jq -e '.dests[0].snapshot_ready==false' >/dev/null
run changed backup "$args" ERR_NO_REPO
test ! -e "$root/cloud/other/vdbackup-restic"
if grep -REq 'fixture-仓库-password|fixture-wrong-password' "$state/dests" "$logs"; then exit 1; fi
echo 'One rclone destination stored isolated archives and password-protected restic snapshots'
