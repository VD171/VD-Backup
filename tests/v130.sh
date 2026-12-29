#!/bin/sh
# Check the release storage, settings and credential lifecycle with VD15 workers.
. "$(dirname "$0")/worker-fixture.sh"
echo 'ce_ready() { return 0; }' >> "$scripts/secrets.sh"
sed -i "s/0:0/$(id -u):$(id -g)/g" "$scripts/secrets.sh"
secrets="$root/data/misc_ce/0/vdbackup"
echo '{' > "$state/config.json"
helper config-get '{}' | jq -e '.=={}' >/dev/null
test -s "$state/config.json.bad"
helper config-set '{"app_note":{"com.example.fixture":"old"},"language":"zh"}' | jq -e .ok >/dev/null
helper config-set '{"app_note":{}}' | jq -e .ok >/dev/null
helper config-get '{}' | jq -e '.app_note=={} and .language=="zh"' >/dev/null
printf '%s\n' '{"id":"card","type":"local","path":"/sdcard/My Card///"}' > "$state/dests/card.json"
folder="$root/data/media/0/My Card/vdbackup"
version=20261225T090102Z_42
leaf="$folder/$pkg/$version"
mkdir -p "$leaf"
printf '{"format_version":1,"package":{"name":"%s","versionCode":42},"mode":"full","user_id":0}\n' "$pkg" > "$leaf/manifest.json"
args=$(jq -nc --arg ref "/sdcard/My Card/vdbackup/$pkg/$version" '{user:0,ref:$ref,note:"new",pinned:true}')
helper note-set "$args" | jq -e .ok >/dev/null
helper pin-set "$args" | jq -e '.ok and .pinned' >/dev/null
test -f "$leaf/.pinned"
jq -e '.note=="new"' "$leaf/note.json" >/dev/null
helper pin-set "$(printf %s "$args" | jq '.pinned=false')" | jq -e .ok >/dev/null
test ! -e "$leaf/.pinned"
run() {
  "$scripts/worker.sh" "$1" "op-$2" "$(b64 "$3")" > "$logs/$2.out" 2>&1 || :
  jq -e '.ok and .done' "$logs/progress-op-$2.json" >/dev/null ||
    { cat "$logs/$2.out" "$logs/progress-op-$2.json"; exit 1; }
}
run special-backup dns '{"dest":"card","categories":["dns"],"user":0,"encrypt_data":false}'
ref=$(helper special-list '{"user":0,"dest":"card"}' | jq -er '.backups[0].ref')
test "$(dirname "$ref")" = "$folder/.special" && test -f "$ref/dns.json" || exit 1
helper delete-backup "$(jq -cn --arg r "$ref" '{ref:$r,user:0}')" | jq -e .ok >/dev/null
test ! -e "$ref"
# The PTY substitute copies both directions. crypto.sh tests actual encryption.
ln -s "$(command -v age)" "$bin/age"
cat > "$bin/script" <<'MOCK'
#!/bin/sh
[ -n "$AGE_MODE" ] || exit 0
cp "$AGE_IN" "$AGE_OUT"
MOCK
chmod +x "$bin/script"
helper pass-set-global '{"password":"fixture"}' | jq -e .ok >/dev/null
run special-backup sealed '{"dest":"card","categories":["dns"],"user":0,"encrypt_data":true}'
set -- "$folder"/.special/*
test -s "$1/manifest.full.age" && test -s "$1/dns.json.age" || exit 1
helper delete-backup "$(jq -cn --arg r "$1" '{ref:$r,user:0}')" | jq -e .ok >/dev/null
test ! -e "$1"
run config-export save '{"dest":"card","password":"fixture"}'
ref=$(helper config-exports '{"dest":"card"}' | jq -er '.exports[0].ref')
test "$(dirname "$ref")" = "$folder/.export"
run config-import load "$(jq -cn --arg r "$ref" '{ref:$r,password:"fixture"}')"
mkdir -p "$secrets/telegram"
echo session > "$secrets/telegram/session"
echo '[fixture]' > "$secrets/rclone.conf"
helper wipe-credentials '{}' | jq -e '.ok and .wiped' >/dev/null
test ! -e "$secrets/rclone.conf"
test ! -e "$secrets/telegram"
test ! -e "$secrets/creds/pass.global"
test -s "$state/dests/card.json"
test -s "$ref"
echo 'v1.30 settings, custom roots, pins, special, default passphrase, config and login cleanup passed'
