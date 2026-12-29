#!/bin/sh
. "$(dirname "$0")/worker-fixture.sh"
check_mirror() {
  id="op-test-$1"
  args=$(jq -nc --arg pkg "$pkg" --argjson opts "$3" '{package:$pkg,packages:[$pkg],mode:"mirror",items:["data"]} + $opts')
  "$scripts/worker.sh" "$2" "$id" "$(b64 "$args")" >"$logs/$id.out" 2>&1 || :
  jq -e '.done and (.ok == false) and .code=="ERR_MIRROR_ENC"' "$logs/progress-$id.json" >/dev/null ||
    { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
}
check_mirror data backup '{"encrypt_data":true}'
check_mirror apk backup '{"encrypt_apk":true}'
check_mirror batch backup-batch '{"password":"example"}'
echo '{"encrypt_data":true}' > "$state/config.json"
check_mirror auto backup-batch '{"auto":true}'
check_mirror stale backup '{"encrypt_data":false}'
helper schedule-set '{"id":"daily","all":true,"mode":"mirror"}' | jq -e '.code=="ERR_MIRROR_ENC"' >/dev/null
test ! -d "$backups/.mirror"
echo "Mirror protection passed"

for tool in rclone rsync zstd; do
  command -v "$tool" >/dev/null || { echo "SKIP cross-user Mirror fixture needs $tool"; exit 0; }
done
ln -s "$(command -v rsync)" "$bin/rsync"
ln -s "$(command -v rclone)" "$bin/rclone"
secrets="$root/data/misc_ce/0/vdbackup"
local_dest="$root/data/media/0/mirror backups"
mkdir -p "$secrets" "$root/etc" "$root/cloud" "$root/data/media/10" "$local_dest"
printf '[mirrorfixture]\ntype = alias\nremote = %s/cloud\n' "$root" > "$secrets/rclone.conf"
printf '{}\n' > "$state/config.json"
sed -i "s/0:0/$(id -u):$(id -g)/g" "$scripts/secrets.sh"
touch "$root/etc/vdbackup_helper.dex"
jq -nc --arg path "$local_dest" '{type:"local",path:$path}' > "$state/dests/local-mirror.json"
printf '%s\n' '{"type":"rclone","remote":"mirrorfixture","path":"mirror backups"}' > "$state/dests/cloud-mirror.json"
printf '42\n' > "$root/0.apk"
printf '43\n' > "$root/10.apk"
cat >> "$scripts/common.sh" <<'MOCK'
getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }
fw() {
  if [ "$1 $2 $3" = 'pm path --user' ]; then printf 'package:%s/%s.apk\n' "$MODDIR" "$4"; fi
}
MOCK
cat > "$bin/app_process" <<'MOCK'
#!/bin/sh
[ "$4" = apk-info ] || exit 1
root=${0%/bin/*}
case "$5" in installed) apk="$root/$6.apk" ;; archive) apk="$7" ;; *) exit 1 ;; esac
version=$(cat "$apk") || exit 1
printf '{"ok":true,"package":"com.example.fixture","uid":%s,"versionCode":%s,"signers":"%064d","count":1,"paths":["%s/%s.apk"]}\n' \
  "$(($6 * 100000 + 10003))" "$version" 1 "$root" "$6"
MOCK
chmod +x "$bin/app_process"

mirror_ok() {
  "$scripts/worker.sh" "$2" "$1" "$(b64 "$3")" > "$logs/$1.out" 2>&1 || :
  jq -e '.done and .ok and .code=="ERR_NONE"' "$logs/progress-$1.json" >/dev/null ||
    { cat "$logs/$1.out" "$logs/progress-$1.json"; exit 1; }
}
for dest in local-mirror cloud-mirror; do
  for user in 0 10; do
    args=$(jq -nc --arg p "$pkg" --arg d "$dest" --argjson u "$user" \
      '{package:$p,dest:$d,user:$u,mode:"mirror",items:["apk"]}')
    mirror_ok "backup-$dest-$user" backup "$args"
  done
  case "$dest" in local-mirror) path="$local_dest" ;; cloud-mirror) path="$root/cloud/mirror backups" ;; esac
  zstd -dc "$path/vdbackup/$pkg/apk/base.apk.zst" | cmp - "$root/0.apk"
  zstd -dc "$path/vdbackup/.user10/$pkg/apk/base.apk.zst" | cmp - "$root/10.apk"
  for user in 0 10; do
    args=$(jq -nc --arg p "$pkg" --arg d "$dest" --argjson u "$user" \
      '{package:$p,dest:$d,user:$u,mode:"mirror",items:["apk"],test:true,confirm:true}')
    mirror_ok "restore-$dest-$user" restore "$args"
  done
  echo "User 0 and user 10 Mirror APKs restored in test mode from $dest"
done
