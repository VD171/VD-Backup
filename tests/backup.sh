#!/bin/sh
# WORKER_SHELL=mksh sh tests/backup.sh  (also runs with dash and bash)
. "$(dirname "$0")/worker-fixture.sh"

run_backup() {
  id="op-test-$1"
  args=$(jq -nc --arg pkg "$pkg" --argjson opt "$2" '{package:$pkg,items:["data"],compression:"gzip"} + $opt')
  "$scripts/worker.sh" backup "$id" "$(b64 "$args")" >"$logs/$id.out" 2>&1 || :
  jq -e --arg code "$3" '.done and .code==$code and .ok==($code=="ERR_NONE")' \
    "$logs/progress-$id.json" >/dev/null || { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
  echo "$id $3"
}
check_archive() {
  test "$(cut -d' ' -f1 "$1/manifest.json.sha256")" = "$(sha256sum "$1/manifest.json" | cut -d' ' -f1)"
  jq -e '.summary.types==["data"] and .items[0].stored_bytes>0 and (.items[0].sha256|length)==64' "$1/manifest.json" >/dev/null
  tar -xOzf "$1/data.tar.gz" "$pkg/input" | cmp - "$src/input"
}

NO_SNAR=1 run_backup plain '{}' ERR_NONE
check_archive "$backups/$pkg/"*
NO_SNAR=1 run_backup unsupported '{"mode":"differential"}' ERR_DIFF_UNSUPPORTED
rm -rf "$backups/$pkg"
custom="$root/data/media/0/custom"
jq -n --arg path "$custom" '{type:"local",path:$path}' > "$state/dests/other.json"
run_backup custom '{"dest":"other"}' ERR_NONE
check_archive "$custom/vdbackup/$pkg/"*
run_backup full '{}' ERR_NONE
check_archive "$backups/$pkg/"*
mv "$backups/$pkg/"* "$backups/$pkg/base"
test -s "$backups/$pkg/base/data.snar"
run_backup diff '{"mode":"differential"}' ERR_NONE
jq -e '.mode=="differential" and .base=="base"' "$backups/$pkg/"[0-9]*/manifest.json >/dev/null
rm -rf "$backups/$pkg/"[0-9]*
mv "$backups/$pkg/base/data.snar" "$backups/$pkg/base/media.snar"
run_backup missing '{"mode":"differential"}' ERR_NO_BASE
ARCHIVE_TEST=fatal run_backup fatal '{}' ERR_BACKUP_TAR

# With rclone installed, perform the first transfer and checksum check against a
# fresh, local alias remote. No existing account or network service is used.
if command -v rclone >/dev/null; then
  ln -s "$(command -v rclone)" "$bin/rclone"
  secrets="$root/data/misc_ce/0/vdbackup"
  mkdir -p "$secrets" "$root/cloud"
  printf '[fixture]\ntype = alias\nremote = %s/cloud\n' "$root" > "$secrets/rclone.conf"
  printf '{"type":"rclone","remote":"fixture","path":"test"}\n' > "$state/dests/cloud.json"
  run_backup cloud '{"dest":"cloud"}' ERR_NONE
  check_archive "$root/cloud/test/vdbackup/$pkg/"*
fi
