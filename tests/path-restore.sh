#!/bin/sh
. "$(dirname "$0")/worker-fixture.sh"
export LC_ALL=C
target="$root/data/media/0/Documents 测试"
mkdir "$target"; echo first > "$target/report"
args=$(jq -nc --arg p "$target" '{user:0,path:$p,compression:"gzip"}')
"$scripts/worker.sh" path-backup op-path "$(b64 "$args")" >/dev/null 2>&1 || :
jq -e '.ok' "$logs/progress-op-path.json" >/dev/null || { cat "$logs/progress-op-path.json"; exit 1; }
arg=$(helper path-list '{"user":0}' | jq -ce '.backups[0] | {ref,source,manifest_hash,user:0,confirm:true}')
dir=$(echo "$arg" | jq -r .ref)
echo later > "$target/report"
check() {
  "$scripts/worker.sh" path-restore "op-$1" "$(b64 "$2")" > "$logs/$1.out" 2>&1 || :
  jq -e --arg code "$3" '.code==$code' "$logs/progress-op-$1.json" >/dev/null ||
    { cat "$logs/$1.out" "$logs/progress-op-$1.json"; exit 1; }
}
check changed "$(echo "$arg" | jq '.manifest_hash="other"')" ERR_MANIFEST_SHA
check denied "$(echo "$arg" | jq '.source+="other"')" ERR_BAD_PATH
check user "$(echo "$arg" | jq '.user=1')" ERR_BAD_REF
test "$(cat "$target/report")" = later
check ok "$arg" ERR_NONE
test "$(cat "$target/report")" = first
. "$scripts/restore.sh"
. "$scripts/repository.sh"
exec_ns() { "$@"; }
U=0
ln -s "$target" "$root/data/media/0/link"
for bad in "$root/data/adb/other" "$root/data/media/0" "$target/" "$target/.." "$target/./more" "$target//more" "$root/data/media/0/link" "$backups" "$root/data/media/1/other"; do
  if path_restore_ok "$bad"; then echo "unexpected path: $bad"; exit 1; fi
done
echo "Path confirmation, ownership scope and replacement passed"
