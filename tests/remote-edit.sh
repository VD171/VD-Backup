#!/bin/sh
# ======================================================================
#  VD BACKUP  ::  root backup & restore, no grant prompt
#  Full app/data backup & restore as root: KernelSU/APatch/Magisk WebUI.
#
#  Copyright (C) 2026  VD171
#  SPDX-License-Identifier: AGPL-3.0-or-later
#
#  Free software under the GNU AGPL v3 or later. NETWORK COPYLEFT: run a
#  modified version, even as a service, and you MUST offer its source.
#
#  Site           : https://vd171.ru
#  Site           : https://vd.priv8.ru
#  Site           : https://vd171.github.io/VD-Modules/
#  Source         : https://github.com/VD171/VD-Backup
#  GitHub         : @VD171 https://github.com/VD171
#  XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
#  XDA thread     : https://xdaforums.com/t/VD-Backup.4807267/
#  Telegram       : @VD_Priv8 https://t.me/VD_Priv8
#  Channel        : @Priv8_VD https://t.me/Priv8_VD
#  Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
#  E-mail         : vd.priv8@pm.me
# ======================================================================
#
# Exercise the real rclone config parser on an isolated lite-install tree.
. "$(dirname "$0")/worker-fixture.sh"
if ! command -v rclone >/dev/null 2>&1; then echo 'SKIP - rclone unavailable'; exit 0; fi
REAL_RCLONE=$(command -v rclone)
export REAL_RCLONE
secrets="$root/data/misc_ce/0/vdbackup"
config="$secrets/rclone.conf"
mkdir -p "$state/bin" "$secrets"
cat >> "$scripts/common.sh" <<'SH'
getprop() { [ "$1" != sys.user.0.ce_available ] || echo "${UNLOCKED:-true}"; }
chown() { [ "${FAIL_OWNER:-}" != 1 ]; }
stat() {
  if [ "$1 $2" = '-c %u:%g:%a' ]; then shift 2; command stat -c '0:0:%a' "$@"
  else command stat "$@"; fi
}
SH
cat > "$state/bin/rclone" <<'SH'
#!/bin/sh
case "$*" in *secret*|*account-*|*private-*) exit 92 ;; esac
if [ "$1" = obscure ]; then [ "$2" = - ] && echo called >> "$OBSCURE_LOG" || exit 93; fi
exec "$REAL_RCLONE" "$@"
SH
chmod +x "$state/bin/rclone"
export OBSCURE_LOG="$root/obscured"
cat > "$config" <<'CONF'
[embedded]
type = webdav
url = https://private-user:secret@example.invalid/path
bearer_token = secret

[object]
type = s3
provider = Other
endpoint = https://example.invalid/?key=secret
access_key_id = demo
secret_access_key = secret

[drive]
type = drive
token = {"access_token":"secret"}

[custom]
type = local
user = private-user
secret = secret
CONF
check() {
  result=$(printf '%s' "$2" | "$scripts/helper.sh" "$1" --stdin)
  case "$result" in *secret*|*private-*|*'pass='*) echo "Unexpected private data in $1"; exit 1 ;; esac
  printf '%s' "$result" | jq -es "length == 1 and (.[0] | ($3))" >/dev/null || { echo "$1 failed - $result"; exit 1; }
}
dump() { "$REAL_RCLONE" --config "$config" config dump; }
UNLOCKED=false check remote-get '{"name":"embedded"}' '.code=="ERR_LOCKED"'
check remote-get '{"name":"embedded"}' '.ok and .params=={}'
check remote-get '{"name":"object"}' '.ok and .params=={provider:"Other",access_key_id:"demo"}'
check remote-get '{"name":"drive"}' '.ok and .params=={}'
check remote-get '{"name":"custom"}' '.ok and .params=={}'
check remote-get '{"name":"missing"}' '.code=="ERR_DEST_CONFIG"'
check remote-add '{"name":"cloud","backend":"webdav","edit":false,"params":{"url":"https://one.invalid","vendor":"other","user":"account-1","pass":"secret-pass","headers":"private-headers"}}' '.ok'
check remote-list '{}' 'any(.remotes[]; .name=="cloud" and .type=="webdav")'
check remote-get '{"name":"cloud"}' '.ok and .name=="cloud" and .backend=="webdav" and .params=={url:"https://one.invalid",user:"account-1",vendor:"other"}'
cp "$config" "$root/previous.conf"
dump > "$root/before"
# Missing/deleted profiles, stale types, duplicate creation, unconfirmed changes
# and failed writes must leave the published configuration untouched.
check remote-add '{"name":"missing","backend":"webdav","edit":true}' '.code=="ERR_DEST_CONFIG"'
check remote-add '{"name":"cloud","backend":"sftp","edit":true}' '.code=="ERR_DEST_CONFIG"'
check remote-add '{"name":"cloud","backend":"webdav","edit":false}' '.code=="ERR_REMOTE_ADD"'
check remote-add '{"name":"cloud","backend":"webdav","edit":true,"params":{"url":"https://two.invalid"}}' '.code=="ERR_DEST_CONFIG"'
check remote-add '{"name":"cloud","backend":"webdav","edit":true,"params":{"type":"sftp"}}' '.code=="ERR_DEST_CONFIG"'
FAIL_OWNER=1 check remote-add '{"name":"cloud","backend":"webdav","edit":true,"params":{"vendor":"owncloud"}}' '.code=="ERR_DEST_CONFIG"'
cmp "$config" "$root/previous.conf"
check remote-add '{"name":"cloud","backend":"webdav","edit":true,"confirm_address":true,"params":{"url":"https://two.invalid/new","user":"account-2","vendor":"","pass":""}}' '.ok'
check remote-get '{"name":"cloud"}' '.ok and .params=={url:"https://two.invalid/new",user:"account-2"}'
dump | jq -e --slurpfile old "$root/before" '.==($old[0] | .cloud.url="https://two.invalid/new" | .cloud.user="account-2" | del(.cloud.vendor))' >/dev/null
test "$(wc -l < "$OBSCURE_LOG")" = 1
check remote-add '{"name":"cloud","backend":"webdav","edit":true,"params":{"user":"account-2","pass":"new-secret"}}' '.ok'
dump | jq -e --slurpfile old "$root/before" '.cloud.pass!=$old[0].cloud.pass and (.cloud.pass|length)>0 and .cloud.headers=="private-headers"' >/dev/null
test "$(wc -l < "$OBSCURE_LOG")" = 2
if grep -q 'new-secret' "$config"; then exit 1; fi
# Hidden addresses, custom options, and OAuth tokens never make a round trip
# through the editor. The latest on-disk values survive a partial patch.
check remote-add '{"name":"embedded","backend":"webdav","edit":true,"params":{"vendor":"other"}}' '.ok'
check remote-add '{"name":"drive","backend":"drive","edit":true,"params":{"token":""}}' '.ok'
check remote-add '{"name":"object","backend":"s3","edit":true,"params":{"secret_access_key":"","region":"eu-west-1"}}' '.ok'
dump | jq -e --slurpfile old "$root/before" 'del(.cloud)==($old[0] | del(.cloud) | .embedded.vendor="other" | .object.region="eu-west-1")' >/dev/null
check remote-add '{"name":"wrapped","backend":"crypt","edit":false,"params":{"remote":"cloud:folder","password":"secret-a"}}' '.ok'
check remote-add '{"name":"wrapped","backend":"crypt","edit":true,"params":{"password":"secret-b"}}' '.ok'
check remote-get '{"name":"wrapped"}' '.params=={}'
dump | jq -e '.wrapped | .remote=="cloud:folder" and (.password|length)>10 and (has("pass")|not)' >/dev/null
test "$(wc -l < "$OBSCURE_LOG")" = 4
test "$(stat -c %a "$config")" = 600
test -z "$(find "$secrets" -name '.remote.*')"
jq -es 'map(.name)==["cloud","cloud","embedded","drive","object","wrapped"] and
  all(.[]; .op=="remote-edit" and keys==["name","op","ts"])' "$logs/audit.jsonl" >/dev/null
if grep -REq 'secret|private-|account-' "$state" --exclude=rclone; then exit 1; fi
echo 'Remote edit, credential retention, redaction, atomic failure and lite rclone checks passed'
