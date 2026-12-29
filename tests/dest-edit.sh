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
. "$(dirname "$0")/worker-fixture.sh"
sed -i "s/0:0/$(id -u):$(id -g)/g" "$scripts/secrets.sh"
cat >> "$scripts/common.sh" <<'MOCK'
getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }
mv() { [ -z "$BREAK_SAVE" ] && command mv "$@"; }
MOCK
check() {
  response=$(printf '%s' "$2" | "$scripts/helper.sh" "$1" --stdin)
  printf '%s' "$response" | jq -es "length==1 and (.[0] | ($3))" >/dev/null || { echo "$1 failed: $response"; exit 1; }
}
# Editing never changes the identity stored in settings, jobs or file names.
check config-set '{"default_dest":"cloud"}' '.ok'
check schedule-set '{"id":"daily","all":true,"dest":"cloud"}' '.ok'
check dest-add '{"id":"cloud","edit":false,"type":"rclone","remote":"nas","path":"phone"}' '.ok'
check dest-add '{"id":"cloud","edit":true,"name":"移动 云盘","type":"rclone","remote":"nas","path":"new folder"}' '.ok and .saved=="cloud"'
check dest-add '{"id":"cloud","snapshot_only":true,"type":"rclone","remote":"nas","path":"new folder","password":"private1"}' '.ok'
check dests-list '{}' '.ok and (.dests|length)==1 and (.dests[0] | .id=="cloud" and .name=="移动 云盘" and .remote=="nas" and .path=="new folder" and .snapshot_ready and (has("pass_file")|not))'
check config-get '{}' '.default_dest=="cloud"'
check schedule-list '{}' '.jobs[0].dest=="cloud"'
check dest-add '{"id":"cloud","edit":true,"name":"Home","type":"rclone","remote":"nas","path":"new folder///"}' '.ok'
check dests-list '{}' '.dests[0].snapshot_ready and .dests[0].name=="Home"'
file="$state/dests/cloud.json"
cp "$file" "$root/previous"
check dest-add '{"id":"other","edit":false,"name":"Home","type":"local"}' '.code=="ERR_DEST_EXISTS"'
check dest-add '{"id":"cloud","edit":false,"type":"local"}' '.code=="ERR_DEST_EXISTS"'
check dest-add '{"id":"other","edit":true,"type":"local"}' '.code=="ERR_DEST_NONE"'
check dest-add '{"id":"cloud","edit":true,"type":"local"}' '.code=="ERR_DEST_NONE"'
check dest-add '{"id":"cloud","edit":true,"type":"rclone","remote":"nas","path":"../bad"}' '.code=="ERR_DEST_CONFIG"'
check dest-add '{"id":"cloud","edit":true,"name":" ","type":"rclone","remote":"nas"}' '.code=="ERR_DEST_ID"'
BREAK_SAVE=1 check dest-add '{"id":"cloud","edit":true,"name":"Renamed","type":"rclone","remote":"nas"}' '.ok==false'
cmp "$file" "$root/previous"
test ! -e "$state/dests/other.json"
check dest-add '{"id":"cloud","edit":true,"name":"New","type":"rclone","remote":"other","path":"work"}' '.ok'
check dests-list '{}' '.dests[0] | .name=="New" and .remote=="other" and .path=="work" and (.snapshot_ready|not)'

# A REST login and a repository password are distinct. Neither should be
# printed, lost on an unrelated edit, or inherited by a different server.
check dest-add '{"id":"vault","type":"restic","repo":"https://alice:private2@host.test/photos","password":"private3"}' '.ok'
file="$state/dests/vault.json"
cp "$file" "$root/previous"
# An imported legacy descriptor can omit the rest: prefix.
jq '.repo |= sub("^rest:"; "")' "$root/previous" > "$file"
check dest-add '{"id":"vault","name":"Monthly","edit":true,"type":"restic","repo":"rest:https://host.test/photos"}' '.ok'
jq -e --slurpfile old "$root/previous" '.==($old[0]+{name:"Monthly"})' "$file" >/dev/null
check dest-add '{"id":"vault","name":"Monthly","edit":true,"type":"restic","repo":"rest:https://host.test/photos","password":"private4"}' '.ok'
jq -e --slurpfile old "$root/previous" '.login_file==$old[0].login_file and .pass_file!=$old[0].pass_file' "$file" >/dev/null
check dest-add '{"id":"vault","name":"Monthly","edit":true,"type":"restic","repo":"https://bob:private5@host.test/photos"}' '.ok'
cat > "$bin/restic" <<'MOCK'
#!/bin/sh
[ "$RESTIC_REST_USERNAME" = bob ] && [ "$RESTIC_REST_PASSWORD" = private5 ] &&
  [ "$(cat "$RESTIC_PASSWORD_FILE")" = private4 ] || exit 1
echo '[]'
MOCK
chmod +x "$bin/restic"
check dest-test '{"id":"vault"}' '.ok and .reachable'
check dests-list '{}' 'all(.dests[]; tostring|test("private|alice|bob|login_file|pass_file")|not)'
cp "$file" "$root/previous"
check dest-add '{"id":"vault","name":"Monthly","edit":true,"type":"restic","repo":"https://new.test/photos"}' '.ok==false'
cmp "$file" "$root/previous"
check dest-add '{"id":"vault","name":"Monthly","edit":true,"type":"restic","repo":"https://new.test/photos","password":"private6"}' '.ok'
jq -e '.repo=="rest:https://new.test/photos" and (has("login_file")|not)' "$file" >/dev/null
if grep -REq 'alice|bob|private[1-6]' "$state"; then exit 1; fi

# Protect the last reference to app backups when retargeting local storage.
local_dir="$root/data/media/0/files"
check dest-add '{"id":"phone","type":"local","path":"/sdcard/old"}' '.ok'
local_arg=$(jq -nc --arg path "$local_dir" '{id:"phone",name:"My phone",edit:true,type:"local",path:$path}')
check dest-add "$local_arg" '.ok'
check dest-add '{"id":"phone","name":"Monthly","edit":true,"type":"local","path":"/sdcard/phone"}' '.code=="ERR_DEST_EXISTS"'
check dest-add '{"id":"phone","edit":true,"type":"local","path":"/storage/foo/../bad"}' '.code=="ERR_DEST_UNSAFE"'
mkdir -p "$local_dir/vdbackup/$pkg/2026"
touch "$local_dir/vdbackup/$pkg/2026/manifest.json"
check dest-add '{"id":"phone","edit":true,"type":"local","path":"/sdcard/new"}' '.code=="ERR_DEST_HAS_BACKUPS"'
check dest-add "$(echo "$local_arg" | jq '.name="Personal"')" '.ok'
jq -e --arg dir "$local_dir" '.path==$dir and .name=="Personal"' "$state/dests/phone.json" >/dev/null
jq -es 'map(select(.op=="dest-edit")) | length==9 and all(.[]; keys==["id","op","ts"])' "$logs/audit.jsonl" >/dev/null
check dest-del '{"id":"cloud"}' '.ok'
check dest-add '{"id":"cloud","edit":true,"type":"rclone","remote":"nas"}' '.code=="ERR_DEST_NONE"'
echo 'Destination edits, stable IDs, repository credentials, local backup protection and atomic failure passed'
