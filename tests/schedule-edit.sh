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
# Exercise actual scheduling logic without relying on host thermal sensors,
# Android framework calls, or running a detached backup.
sed -i '/^verb=/i . "$MODDIR/scripts/schedule-fixture.sh"' "$scripts/helper.sh"
cat > "$scripts/schedule-fixture.sh" <<'SH'
ce_ready() { return 0; }
sched_too_hot() { return 1; }
sched_is_wifi() { return 1; }
pm() {
  [ "$*" = 'list users' ] || return 1
  # Simulate an edit or deletion while this tick resolves the original job.
  if [ -s "$STATE/interleave" ]; then
    "$MODDIR/scripts/helper.sh" "$(cat "$STATE/interleave")" --stdin < "$STATE/args" > "$STATE/result"
  fi
  printf 'UserInfo{0:Owner:0}\nUserInfo{10:Work:10}\n'
}
detach() {
  echo "$2" > "$STATE/worker"
  printf '%s' "$3" | base64 -d > "$STATE/dispatched"
}
mv() { [ -z "$BREAK_SAVE" ] && command mv "$@"; }
SH
check() {
  response=$(helper "$1" "$2")
  printf '%s' "$response" | jq -e "$3" >/dev/null || { echo "$1 failed: $response"; exit 1; }
}
job="$state/jobs/nightly.json"
check schedule-set '{"id":"nightly","edit":false,"action":"backup","all":true,"users":"all",
  "mode":"full","dest":"local","keep":7,"cron":"daily","at":"02:30","require_wifi":true,
  "require_charging":true,"days":[1,2],"min_battery":50,"last_run":42,"items":["data"],"custom":"keep"}' \
  '.ok and .job.last_run==42 and (.job|has("edit")|not)'
check scheduler-tick '{}' '.ok and .ran==[]'
jq -e '.last_run==42' "$job" >/dev/null
cp "$job" "$root/before"
edit='{"id":"nightly","edit":true,"action":"backup","packages":["com.example.a","com.example.b"],
  "users":[10],"mode":"snapshot","dest":"drive","keep":3,"cron":"weekly","at":"00:00",
  "last_run":1,"items":["apk"],"password":"fixture","batch_password":"fixture"}'
check schedule-set '{"id":"nightly","edit":false,"package":"com.other"}' '.code=="ERR_JOB_WRITE"'
check schedule-set '{"id":"nightly","edit":true}' '.code=="ERR_JOB_PKG"'
check schedule-set '{"id":"nightly","edit":true,"action":"invalid","all":true}' '.code=="ERR_JOB_ACTION"'
BREAK_SAVE=1 check schedule-set "$edit" '.code=="ERR_JOB_WRITE"'
cmp "$root/before" "$job"
check schedule-set "$edit" '.ok and .job.last_run==42'
check schedule-list '{}' '.ok and (.jobs|length)==1 and (.jobs[0] |
  .id=="nightly" and .packages==["com.example.a","com.example.b"] and .users==[10] and
  .mode=="snapshot" and .dest=="drive" and .keep==3 and .cron=="weekly" and .at=="00:00" and
  .custom=="keep" and .items==["data"] and .last_run==42 and
  ([.all,.user,.package,.require_wifi,.require_charging,.days,.min_battery,.edit]|all(.==null)))'
test "$(stat -c %a "$job")" = 600
jq -es '[.[] | select(.op=="schedule-edit")] | length==1 and .[0].id=="nightly"' "$logs/audit.jsonl" >/dev/null
if grep -Eq 'password|fixture' "$job" "$logs/audit.jsonl"; then exit 1; fi
check scheduler-tick '{}' '.ok and (.ran|length)==2 and all(.ran[]; .id=="nightly" and .user==10)'
test "$(cat "$state/worker")" = backup-batch
jq -e '.packages==["com.example.a","com.example.b"] and .user==10 and .mode=="snapshot" and .dest=="drive" and .keep==3 and .items==["data"]' "$state/dispatched" >/dev/null
stamp=$(jq -e '.last_run|select(.>42)' "$job")
check schedule-set '{"id":"nightly","edit":true,"package":"com.example.a","user":0,
  "days":["1",5],"min_battery":"75","require_charging":true}' \
  ".ok and .job.last_run==$stamp and .job.days==[1,5] and .job.min_battery==75 and
  .job.require_charging and .job.packages==null and .job.users==null"

# A pinned restore reference belongs only to the original app and user.
restore='{"id":"nightly","action":"restore","package":"com.example.a","user":0,"ref":"fixed"}'
check schedule-set "$restore" ".ok and .job.last_run==$stamp and .job.ref==\"fixed\""
check schedule-set '{"id":"nightly","edit":true,"action":"restore","packages":["com.example.a"],"users":[0]}' '.ok and .job.ref=="fixed"'
check schedule-set '{"id":"nightly","edit":true,"action":"restore","package":"com.example.a","user":10}' '.ok and .job.ref==null'
ref="$root/data/media/10/VDBackup/com.example.a/20260101T000000Z"
mkdir -p "$ref"
echo '{}' > "$ref/manifest.json"
jq '.last_run=0' "$job" > "$root/due"; mv "$root/due" "$job"
check scheduler-tick '{}' '.ok and .ran[0].user==10 and .ran[0].action=="restore"'
test "$(cat "$state/worker")" = restore-batch
jq -e --arg ref "$ref" '.user==10 and .refs==[$ref]' "$state/dispatched" >/dev/null
check schedule-set "$restore" '.ok'
check schedule-set '{"id":"nightly","edit":true,"action":"restore","package":"com.example.b","user":0}' '.ok and .job.ref==null'

# Never overwrite a newer job or recreate a deleted one from an old tick.
check schedule-set '{"id":"nightly","package":"com.example.a","last_run":0}' '.ok'
rm -f "$state/dispatched"
echo schedule-set > "$state/interleave"
echo "$edit" > "$state/args"
check scheduler-tick '{}' '.ok and .ran==[]'
jq -e '.ok' "$state/result" >/dev/null
jq -e '.last_run==0 and .dest=="drive"' "$job" >/dev/null
echo schedule-delete > "$state/interleave"
echo '{"id":"nightly"}' > "$state/args"
check scheduler-tick '{}' '.ok and .ran==[]'
jq -e '.ok' "$state/result" >/dev/null
check schedule-set "$edit" '.code=="ERR_JOB_WRITE"'
test ! -e "$job"
test ! -e "$state/dispatched"
check schedule-list '{}' '.ok and .jobs==[]'
echo 'Schedule creation, editing, dispatch, restore targets and interleaved writes passed'
