#!/bin/sh
# Restore disposable data under the fixture, using a real encrypted rollback.
. "$(dirname "$0")/worker-fixture.sh"
for tool in age age-keygen zstd; do
  command -v "$tool" >/dev/null || { echo "SKIP rollback fixture requires $tool"; exit 0; }
  ln -s "$(command -v "$tool")" "$bin/$tool"
done
echo 'ce_ready() { return 0; }' >> "$scripts/secrets.sh"
sed -i "s/0:0/$(id -u):$(id -g)/g" "$scripts/secrets.sh"
sed -i "s/'0:700'/'$(id -u):700'/g;s/'0:600'/'$(id -u):600'/g" "$scripts/rollback.sh"
run() {
  "$scripts/worker.sh" "$1" "op-$2" "$(b64 "$3")" > "$logs/$2.out" 2>&1 || :
  jq -e --arg c "$4" '.done and .code==$c' "$logs/progress-op-$2.json" >/dev/null ||
    { cat "$logs/$2.out" "$logs/progress-op-$2.json"; exit 1; }
}
source_dir="$root/data/adb/demo folder"
mkdir -p "$source_dir"
echo backup > "$source_dir/item"
run adb-backup save '{"paths":["demo folder"],"compression":"gzip"}' ERR_NONE
set -- "$backups/.adb/"*
restore=$(jq -nc --arg r "$1" '{ref:$r,confirm:true}')
echo current > "$source_dir/item"
echo keep > "$source_dir/unrelated"
run adb-restore empty "$(echo "$restore" | jq '.paths=[]')" ERR_BAD_PATH
run adb-restore invalid "$(echo "$restore" | jq '.paths=["demo folder/-name"]')" ERR_BAD_PATH
run adb-restore missing "$(echo "$restore" | jq '.paths=["demo folder/missing"]')" ERR_BAD_PATH
test "$(cat "$source_dir/item")" = current
run adb-restore all "$restore" ERR_NONE
test "$(cat "$source_dir/item")" = backup
test "$(cat "$source_dir/unrelated")" = keep
vault="$root/data/misc_ce/0/vdbackup/rollback"
test ! -e "$backups/.adb_rollback"
age -d -i "$vault/identity.txt" "$vault/adb-op-all.tar.zst.age" | zstd -dqc > "$root/before.tar"
test "$(tar -xOf "$root/before.tar" 'demo folder/item')" = current
echo next > "$source_dir/item"
run adb-restore one "$(echo "$restore" | jq '.paths=["demo folder/item"]')" ERR_NONE
test "$(cat "$source_dir/item")" = backup
test "$(cat "$source_dir/unrelated")" = keep
test -s "$vault/adb-op-one.tar.zst.age"
mkdir -p "$state/keystore_safeguards"
echo private > "$state/keystore_safeguards/snapshot"
run adb-backup reserved '{"paths":["vdbackup/keystore_safeguards"]}' ERR_BAD_PATH
run adb-backup total '{"compression":"gzip"}' ERR_NONE
for d in "$backups/.adb/"*; do
  if [ "$d" != "$1" ]; then total=$d; fi
done
tar -tzf "$total/data.tar.gz" > "$root/list"
grep -q 'demo folder/item' "$root/list"
if grep -E 'vdbackup/(keystore_safeguards|staging|logs)' "$root/list"; then exit 1; fi
echo 'ADB selection, literal paths, overlay and encrypted rollback passed'

# Corrupt legacy plaintext must stay private for manual recovery. It must
# not prevent normal backups from regaining shared-media permissions.
legacy="$backups/.adb_rollback"
mkdir -m 700 "$legacy"
printf 'unreadable archive\n' > "$legacy/op-bad.tar.zst"
chmod 700 "$total"
sed -i 's/chown 0:0 /true /g' "$scripts/rollback.sh"
helper sanitize '' | jq -e '.ok and .sanitized==1 and .rollback_migration_pending==1' >/dev/null
test "$(stat -c %a "$total")" = 770
test "$(stat -c %a "$legacy")" = 700
test "$(cat "$legacy/op-bad.tar.zst")" = 'unreadable archive'
echo 'Pending rollback migration keeps its source private and still heals normal backup permissions'
