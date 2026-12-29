#!/bin/sh
# WORKER_SHELL=mksh sh tests/backup.sh  (also runs with dash and bash)
. "$(dirname "$0")/worker-fixture.sh"

# A preview with a retention setting must leave all previous versions intact.
for stamp in 20261220T100000Z 20261221T100000Z; do
  folder="$backups/$pkg/${stamp}_42"
  mkdir -p "$folder"
  jq -n --arg p "$pkg" '{format_version:1,user_id:0,mode:"full",package:{name:$p,versionCode:42}}' > "$folder/manifest.json"
done
preview=$(jq -nc --arg p "$pkg" '{packages:[$p],dry_run:true,keep:1}')
"$scripts/worker.sh" backup-batch op-preview "$(b64 "$preview")" > "$logs/preview.out" 2>&1
jq -e '.done and .ok and .n==1' "$logs/progress-op-preview.json" >/dev/null
test -s "$backups/$pkg/20261220T100000Z_42/manifest.json" || { echo 'Preview pruned the older backup'; exit 1; }
test -s "$backups/$pkg/20261221T100000Z_42/manifest.json"
rm -rf "$backups/$pkg"
echo 'Batch preview preserved both backups'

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
set -- "$backups/$pkg/"*
base=$1
test -s "$base/data.snar"
run_backup diff '{"mode":"differential"}' ERR_NONE
for leaf in "$backups/$pkg/"*; do
  if [ "$leaf" != "$base" ]; then delta=$leaf; fi
done
jq -e --arg b "${base##*/}" '.mode=="differential" and .base==$b' "$delta/manifest.json" >/dev/null
rm -rf "$delta"
mv "$base/data.snar" "$base/media.snar"
run_backup missing '{"mode":"differential"}' ERR_NO_BASE
ARCHIVE_TEST=fatal run_backup fatal '{}' ERR_BACKUP_TAR

# With rclone installed, perform the first transfer and checksum check against a
# fresh, local alias remote. No existing account or network service is used.
if command -v rclone >/dev/null; then
  ln -s "$(command -v rclone)" "$bin/rclone"
  secrets="$root/data/misc_ce/0/vdbackup"
  mkdir -p "$secrets" "$root/cloud"
  printf '[fixture]\ntype = alias\nremote = %s/cloud\n' "$root" > "$secrets/rclone.conf"
  printf '{"type":"rclone","remote":"fixture","path":"手机 test///"}\n' > "$state/dests/云端.json"
  # The independent cloud policy must agree with the scheduler on VPNs.
  cat >> "$scripts/common.sh" <<'SH'
dumpsys() {
  [ "$1" = connectivity ] || return 1
  echo 'Active default network: 101'
  echo "NetworkAgentInfo{network{101} ni{VPN CONNECTED} nc{[ Transports: $UNDERLAY|VPN ]}}"
}
ip() { return 1; }
cmd() { return 1; }
SH
  echo '{"network_policy":"wifi"}' > "$state/config.json"
  export UNDERLAY=CELLULAR
  run_backup blocked '{"dest":"云端"}' ERR_NET_POLICY
  UNDERLAY=WIFI
  echo '{"network_policy":"mobile"}' > "$state/config.json"
  run_backup wrong-policy '{"dest":"云端"}' ERR_NET_POLICY
  test ! -e "$root/cloud/手机 test"
  echo '{"network_policy":"wifi"}' > "$state/config.json"
  run_backup cloud '{"dest":"云端"}' ERR_NONE
  check_archive "$root/cloud/手机 test/vdbackup/$pkg/"*
  request=$(helper rclone-list '{"dest":"云端"}' | jq -ce '
    select(.ok and .count==1) | .backups[0] | {dest,rref,user:0}')
  ref=$(echo "$request" | jq -er .rref)
  test ! -e "$backups/$ref"
  "$scripts/worker.sh" rclone-pull op-download "$(b64 "$request")" >"$logs/download.out" 2>&1 || :
  jq -e '.done and .ok' "$logs/progress-op-download.json" >/dev/null ||
    { cat "$logs/download.out" "$logs/progress-op-download.json"; exit 1; }
  check_archive "$backups/$ref"
  diff -r "$root/cloud/手机 test/vdbackup/$ref" "$backups/$ref"
  echo 'Real rclone upload, listing and verified download passed'
fi
