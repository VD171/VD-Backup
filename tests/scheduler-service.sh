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
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"

# Exercise the actual save, scheduler process, clock math, Android-state
# parsers, and detached launcher. The host substitutes the device inputs and
# the worker body. The test advances time only between completed daemon ticks.
sed -i "s/0:0/$(id -u):$(id -g)/g" "$scripts/secrets.sh"
rm -f "$root/.scheduler.skip"
export TZ=Asia/Shanghai
TEST_ROOT="$root"; REAL_DATE=$(command -v date); REAL_SLEEP=$(command -v sleep)
export TEST_ROOT REAL_DATE REAL_SLEEP
PATH="$bin:$PATH"; export PATH
ln -s "$shell" "$bin/sh" # The daemon uses sh explicitly, as on Android.
if [ "${SCHEDULER_TOYBOX:-0}" = 1 ]; then
  # Exercise Toybox flock's fd syntax under mksh as used on Android.
  ln -s "$(command -v toybox)" "$bin/toybox"
  sed -i "s@/system/bin/flock@$root/no-system-flock@g; s@/system/bin/toybox@$bin/toybox@g" "$scripts/flock.sh"
  for applet in setsid nohup stat; do ln -s "$bin/toybox" "$bin/$applet"; done
fi
paused=
cleanup() {
  if [ -n "$paused" ]; then kill -CONT "-$paused" 2>/dev/null || :; fi
  if [ -f "$scripts/scheduler-service.sh" ]; then
    "$shell" "$scripts/scheduler-service.sh" stop >/dev/null 2>&1 || :
  fi
  rm -rf "$root"
}
trap cleanup EXIT

cat > "$bin/date" <<'CLOCK'
#!/bin/sh
for arg do
  case "$arg" in -d|--date|--date=*) exec "$REAL_DATE" "$@" ;; esac
done
read -r epoch < "$TEST_ROOT/now" || exit 1
exec "$REAL_DATE" -d "@$epoch" "$@"
CLOCK
cat > "$bin/sleep" <<'CLOCK'
#!/bin/sh
case "$1" in
  30)
    read -r epoch < "$TEST_ROOT/now" || exit 1
    : > "$TEST_ROOT/tick-$epoch"
    while read -r current < "$TEST_ROOT/now" && [ "$epoch" = "$current" ]; do
      "$REAL_SLEEP" 0.02
    done
    ;;
  *) exec "$REAL_SLEEP" "$@" ;;
esac
CLOCK
chmod +x "$bin/date" "$bin/sleep"
# Source after the Android command wrappers and the real gate definitions.
# shellcheck disable=SC2016
sed -i '/^verb=/i . "$MODDIR/scripts/scheduler-fixture.sh"' "$scripts/helper.sh"
cat > "$scripts/scheduler-fixture.sh" <<'FRAMEWORK'
getprop() {
  case "$1" in
    sys.boot_completed) echo 1 ;;
    sys.user.0.ce_available) cat "$TEST_ROOT/unlocked" ;;
  esac
}
pm() {
  if [ "$*" = 'list users' ]; then
    printf 'UserInfo{0:Owner:0}\nUserInfo{999:XSpace:999}\n'
  fi
}
dumpsys() {
  case "$1" in
    connectivity|battery) cat "$TEST_ROOT/$1" ;;
  esac
}
cmd() { [ "$*" != 'wifi status' ] || echo 'Wifi is connected to "Fixture"'; }
ip() { echo '1.1.1.1 dev tun0'; }
sched_too_hot() { [ -e "$TEST_ROOT/thermal" ]; }
FRAMEWORK
cat > "$scripts/worker.sh" <<'WORKER'
#!/bin/sh
[ "$1" = backup-batch ] && [ "$3" = --stdin ] || exit 1
base64 -d > "$TEST_ROOT/launches/$2.tmp" && mv "$TEST_ROOT/launches/$2.tmp" "$TEST_ROOT/launches/$2.json"
WORKER
# Retain the selected shell when testing an Android-style mksh.
sed -i "1s|^#!.*|#!$shell|" "$scripts/worker.sh"

fail() {
  printf 'scheduler service test: %s\n' "$*" >&2
  if [ -f "$logs/audit.jsonl" ]; then cat "$logs/audit.jsonl" >&2; fi
  exit 1
}
check() {
  reply=$(helper "$1" "$2")
  printf '%s\n' "$reply" | jq -e "$3" >/dev/null || fail "$1 yielded $reply"
}
set_clock() {
  CLOCK_NOW=$1
  printf '%s\n' "$CLOCK_NOW" > "$root/next-clock"
  mv "$root/next-clock" "$root/now"
}
epoch() { "$REAL_DATE" -u -d "$1" +%s; }
await() {
  tries=0
  until "$@"; do
    tries=$((tries + 1))
    [ "$tries" -lt 500 ] || fail "timed out waiting for $*"
    "$REAL_SLEEP" 0.02
  done
}
tick() {
  set_clock "$1"
  await test -f "$root/tick-$CLOCK_NOW"
}
step() { tick "$((CLOCK_NOW + 30))"; }
scheduler_pid() { awk '{ print $1; exit }' "$logs/scheduler.loop.pid"; }
watch_pid() { awk '{ print $1; exit }' "$logs/scheduler.watch"; }
runs() { jq -sc --arg id "$1" '[.[] | select(.op=="scheduler-run" and .id==$id)]' "$logs/audit.jsonl"; }
no_runs() { [ "$(runs "$1")" = '[]' ] || fail "$1 dispatched before its schedule or while gated"; }
gated() {
  jq -es --arg id "$1" --arg reason "$2" 'any(.[]; .op=="scheduler-gated" and .id==$id and .reason==$reason)' \
    "$logs/audit.jsonl" >/dev/null || fail "missing $2 gate for $1"
}
launch_count() {
  want=$1
  set -- "$root/launches/"*.json
  [ -f "$1" ] && [ "$#" = "$want" ]
}

mkdir "$root/launches"
printf 'true\n' > "$root/unlocked"
printf '%s\n' 'AC powered: true' 'status: 5' 'level: 100' > "$root/battery"
cat > "$root/wifi" <<'NETWORK'
Active default network: 102
NetworkAgentInfo{network{101} ni{WIFI CONNECTED} nc{[ Transports: WIFI Capabilities: INTERNET ]}}
NetworkAgentInfo{network{102} ni{VPN CONNECTED} nc{[ Transports: VPN UnderlyingNetworks: [101] ]}}
NETWORK
cp "$root/wifi" "$root/connectivity"
printf '{"type":"rclone","remote":"fixture","path":"backup"}\n' > "$state/dests/drive.json"
touch "$logs/audit.jsonl"

# Emulate a live install over the VD10–VD12 service. It can finish its current
# tick before the watcher replaces it. Keep git out of the runtime fixture.
set_clock "$(epoch '2026-12-28 01:15:31')"
cp "$scripts/scheduler-service.sh" "$root/current-service"
git show 302e93d:module/scripts/scheduler-service.sh |
  sed "s@/data/adb@$root/data/adb@g; s@/system/bin/flock@$root/no-system-flock@g; s@/system/bin/toybox@$bin/toybox@g" > "$root/pre-vd13-service"
cp "$root/pre-vd13-service" "$scripts/scheduler-service.sh"
"$shell" "$scripts/scheduler-service.sh" ensure || fail 'baseline scheduler failed to start'
await test -f "$root/tick-$CLOCK_NOW"
old_pid=$(scheduler_pid)
mv "$root/current-service" "$scripts/scheduler-service.sh"
"$shell" "$scripts/scheduler-service.sh" ensure || fail 'watcher failed to start over the old loop'
upgrade_sent() { jq -es 'any(.[]; .op=="scheduler-restart" and .reason=="service_upgrade")' "$logs/audit.jsonl" >/dev/null; }
await upgrade_sent
set_clock "$((CLOCK_NOW + 30))"
upgraded() { [ "$(scheduler_pid 2>/dev/null)" != "$old_pid" ] && [ "$("$shell" "$scripts/scheduler-service.sh" status)" = running ]; }
await upgraded
await test -f "$root/tick-$CLOCK_NOW"

# When both sides are alive, an old watcher could wait indefinitely for its
# healthy child and never discover the upgrade. Exercise the real VD15 pair.
"$shell" "$scripts/scheduler-service.sh" stop || fail 'failed to stop scheduler before VD15 upgrade test'
cp "$scripts/scheduler-service.sh" "$root/current-service"
git show 8b3254a:module/scripts/scheduler-service.sh |
  sed "s@/data/adb@$root/data/adb@g; s@/sys/fs/cgroup/cgroup.procs@$root/cgroup.procs@g; s@/system/bin/flock@$root/no-system-flock@g; s@/system/bin/toybox@$bin/toybox@g" > "$root/vd15-service"
cp "$root/vd15-service" "$scripts/scheduler-service.sh"
set_clock "$((CLOCK_NOW + 30))"
"$shell" "$scripts/scheduler-service.sh" ensure || fail 'VD15 scheduler failed to start'
await test -f "$root/tick-$CLOCK_NOW"
old_pid=$(scheduler_pid)
old_watch=$(watch_pid)
mv "$root/current-service" "$scripts/scheduler-service.sh"
"$shell" "$scripts/scheduler-service.sh" ensure || fail 'failed to upgrade the VD15 scheduler'
[ "$(watch_pid)" != "$old_watch" ] || fail 'live upgrade left the old watcher running'
upgrade_sent_vd15() {
  jq -es --argjson pid "$old_pid" 'any(.[]; .op=="scheduler-restart" and .reason=="service_upgrade" and .pid==$pid)' "$logs/audit.jsonl" >/dev/null
}
await upgrade_sent_vd15
set_clock "$((CLOCK_NOW + 30))"
await upgraded
await test -f "$root/tick-$CLOCK_NOW"

# Reproduce the reported case in UTC+08. A 02:45 run is preserved when edited
# at 09:16:31. The 09:18 occurrence is less than 12 hours after the earlier run.
previous=$(epoch '2026-12-27 18:45:53')
set_clock "$(epoch '2026-12-28 01:16:31')"
check schedule-set "$(jq -nc --arg pkg "$pkg" --argjson last "$previous" \
  '{id:"nightly",edit:false,package:$pkg,cron:"daily",at:"02:45",last_run:$last}')" '.ok'
await test -f "$root/tick-$CLOCK_NOW"
pid=$(scheduler_pid)
kill -0 "$pid" || fail 'daemon did not start after schedule creation'
no_runs nightly
edit='{"id":"nightly","edit":true,"action":"backup","packages":["com.example.fixture"],"users":[0,999],
  "mode":"snapshot","dest":"drive","keep":3,"cron":"daily","at":"09:18","require_wifi":true,"require_charging":true,"days":[]}'
check schedule-set "$edit" ".ok and .job.last_run==$previous and .job.at==\"09:18\" and .job.days==[]"
[ "$(scheduler_pid)" = "$pid" ] || fail 'edit replaced the healthy daemon'
step; no_runs nightly # 09:17:01
step; no_runs nightly # 09:17:31
step                  # 09:18:01
first_run=$CLOCK_NOW
await launch_count 2
runs nightly | jq -e 'length==2 and (map(.user)|sort)==[0,999] and
  all(.[]; .ts=="2026-12-28T01:18:01Z" and .action=="backup" and .package=="com.example.fixture")' >/dev/null \
  || fail 'expected both scheduled audit records just after 09:18 local time'
jq -es 'length==2 and (map(.user)|sort)==[0,999] and all(.[];
  .sched and .mode=="snapshot" and .dest=="drive" and .keep==3 and .packages==["com.example.fixture"])' \
  "$root/launches/"*.json >/dev/null || fail 'incorrect snapshot worker parameters'
step
[ "$(runs nightly | jq length)" = 2 ] || fail 'daily schedule fired twice for the same occurrence'

# The daemon should read another edit while running. Exercise the due job with
# changed device state. In each case record the reason and preserve last_run.
second_edit=$(printf '%s' "$edit" | jq -c '.at="09:19" | .days=[1] | .min_battery=70')
check schedule-set "$second_edit" ".ok and .job.last_run==$first_run"
printf 'false\n' > "$root/unlocked"
step; gated nightly ce_locked # 09:19:01
printf 'true\n' > "$root/unlocked"
cat > "$root/connectivity" <<'NETWORK'
Active default network: 100
NetworkAgentInfo{network{100} ni{MOBILE CONNECTED} nc{[ Transports: CELLULAR Capabilities: INTERNET ]}}
NetworkAgentInfo{network{101} ni{WIFI CONNECTED} nc{[ Transports: WIFI Capabilities: INTERNET ]}}
NETWORK
step; gated nightly wifi
jq -es 'any(.[]; .op=="scheduler-gated" and .id=="nightly" and .reason=="wifi" and .transport=="mobile")' \
  "$logs/audit.jsonl" >/dev/null || fail 'Wi-Fi gate did not report the active cellular transport'
wifi_gate_time=$CLOCK_NOW
wifi_gate_count() {
  jq -es --argjson expected "$1" '[.[] | select(.op=="scheduler-gated" and .id=="nightly" and .reason=="wifi")] | length==$expected' \
    "$logs/audit.jsonl" >/dev/null || fail "expected $1 Wi-Fi gate audit entries"
}
step
wifi_gate_count 1
tick "$((wifi_gate_time + 900))"
wifi_gate_count 2
cp "$root/wifi" "$root/connectivity"
printf '%s\n' 'AC powered: false' 'status: 3' 'level: 55' > "$root/battery"
step; gated nightly charging
printf '%s\n' 'USB powered: true' 'status: 2' 'level: 55' > "$root/battery"
step; gated nightly battery
touch "$root/thermal"
printf '%s\n' 'USB powered: true' 'status: 2' 'level: 85' > "$root/battery"
step; gated nightly thermal
[ "$(runs nightly | jq length)" = 2 ] || fail 'the worker launched despite gates'
[ "$(jq -r .last_run "$state/jobs/nightly.json")" = "$first_run" ] || fail 'a gate consumed the occurrence'
rm "$root/thermal"
step
await launch_count 4
[ "$(runs nightly | jq length)" = 4 ] || fail 'the daemon did not retry after the gates cleared'
check schedule-delete '{"id":"nightly"}' '.ok'

# Across local midnight, the allowed weekday must come from local time even
# while UTC remains Monday. The previous-day plan was removed through helper.
tick "$(epoch '2026-12-28 16:00:31')" # Tuesday 00:00:31 local, Monday 16:00:31 UTC.
check schedule-set '{"id":"tuesday","package":"com.example.fixture","at":"00:01","days":[2]}' '.ok'
check schedule-set '{"id":"monday","package":"com.example.fixture","at":"00:01","days":[1]}' '.ok'
step
await launch_count 5
[ "$(runs tuesday | jq length)" = 1 ] || fail 'Tuesday schedule did not follow local time'
no_runs monday
gated monday days

# Recover an absent loop on the next save, with a stale registration pointing
# at a live unrelated PID. Never signal that process or mistake it for a loop.
"$shell" "$scripts/scheduler-service.sh" stop || fail 'failed to stop scheduler'
[ ! -e "$logs/scheduler.loop.pid" ] || fail 'stop left scheduler registration behind'
rm -f "$root/tick-$CLOCK_NOW"
bootid=$(cat /proc/sys/kernel/random/boot_id)
printf '%s %s %s\n' "$$" 1 "$bootid" > "$logs/scheduler.loop.pid"
check schedule-set '{"id":"tuesday","edit":true,"package":"com.example.fixture","at":"00:03","days":[2]}' '.ok'
new_loop() {
  new_pid=$(scheduler_pid 2>/dev/null) && [ "$new_pid" != "$pid" ] && [ "$new_pid" != "$$" ] && kill -0 "$new_pid" 2>/dev/null
}
await new_loop
await test -f "$root/tick-$CLOCK_NOW"
step
[ "$(runs tuesday | jq length)" = 1 ] || fail 'restarted daemon acted before the saved time'
tick "$(epoch '2026-12-28 16:03:01')"
await launch_count 6
[ "$(runs tuesday | jq length)" = 2 ] || fail 'restarted daemon missed the new time'

# A real SIGKILL with no save/ensure call after it. The supervisor must recover
# the loop itself, and the same occurrence must not launch again.
await test -f "$root/tick-$CLOCK_NOW"
pid=$(scheduler_pid)
watch=$(watch_pid)
rm -f "$root/tick-$CLOCK_NOW"
kill -KILL "-$pid"
await new_loop
await test -f "$root/tick-$CLOCK_NOW"
[ "$(watch_pid)" = "$watch" ] || fail 'the watcher was lost with the loop'
[ "$(runs tuesday | jq length)" = 2 ] || fail 'a recovered loop dispatched twice'
jq -es 'any(.[]; .op=="scheduler-restart" and .reason=="loop_exit")' "$logs/audit.jsonl" >/dev/null \
  || fail 'automatic loop recovery was not logged'
kill -KILL "-$watch"
step
new_watch() {
  new_watch_pid=$(watch_pid 2>/dev/null) && [ "$new_watch_pid" != "$watch" ] && kill -0 "$new_watch_pid" 2>/dev/null
}
await new_watch
[ "$(scheduler_pid)" = "$new_pid" ] || fail 'rebuilding the watcher replaced the live loop'

# Freeze the session while the simulated clock advances past 02:00 in UTC+08.
check schedule-delete '{"id":"monday"}' '.ok'
check schedule-delete '{"id":"tuesday"}' '.ok'
check schedule-set '{"id":"wake","package":"com.example.fixture","cron":"daily","at":"02:00"}' '.ok'
tick "$(epoch '2026-12-28 17:59:01')"
no_runs wake
paused=$(scheduler_pid)
kill -STOP "-$paused"
set_clock "$(epoch '2026-12-28 18:10:01')"
"$REAL_SLEEP" 0.15
[ ! -e "$root/tick-$CLOCK_NOW" ] || fail 'scheduler checked while stopped'
no_runs wake
kill -CONT "-$paused"
paused=
await test -f "$root/tick-$CLOCK_NOW"
await launch_count 7
runs wake | jq -e 'length==1 and .[0].ts=="2026-12-28T18:10:01Z"' >/dev/null || fail 'wake did not catch up on the same day'
step
[ "$(runs wake | jq length)" = 1 ] || fail 'catch-up repeated the same occurrence'
printf '%s\n' 'SIGKILL recovery, watchdog recovery and same-day catch-up passed'

# Advance from Tuesday 21:59 to Thursday before 22:00. The previous selected
# slot is skipped once and should not rewrite last_run or launch a worker.
tick "$(epoch '2026-12-29 13:59:01')"
check schedule-set '{"id":"expired","package":"com.example.fixture","at":"22:00","days":[2]}' '.ok'
check schedule-set '{"id":"no-tuesday","package":"com.example.fixture","at":"22:00","days":[1]}' '.ok'
check schedule-set '{"id":"new","package":"com.example.fixture","at":"22:00"}' '.ok'
touch -d "@$CLOCK_NOW" "$state/jobs/expired.json" "$state/jobs/no-tuesday.json"
touch -d "@$(epoch '2026-12-30 17:00:00')" "$state/jobs/new.json"
check schedule-delete '{"id":"wake"}' '.ok'
step
paused=$(scheduler_pid)
kill -STOP "-$paused"
set_clock "$(epoch '2026-12-30 17:01:01')" # Thursday 01:01 local
kill -CONT "-$paused"
paused=
await test -f "$root/tick-$CLOCK_NOW"
no_runs expired
no_runs no-tuesday
no_runs new
[ "$(jq -r .last_run "$state/jobs/expired.json")" = 0 ] || fail 'an expired slot consumed last_run'
step
jq -es '[.[] | select(.op=="scheduler-skipped")] == [{ts:"2026-12-30T17:01:01Z",op:"scheduler-skipped",id:"expired",reason:"window_expired",slot_date:"2026-12-29",at:"22:00"}]' \
  "$logs/audit.jsonl" >/dev/null || fail 'incorrect or repeated cross-date expiration'

# Every completed check has a start/end pair, separate from the activity log.
# Force rotation at the real size threshold without waiting several days.
hb="$logs/scheduler-heartbeat.jsonl"
jq -es --argjson pid "$(scheduler_pid)" 'map(select(.pid==$pid)) | any(.[]; .phase=="start") and any(.[]; .phase=="end" and .result=="ok")' "$hb" >/dev/null \
  || fail 'missing heartbeat pair'
awk 'BEGIN { for(i=0;i<6000;i++) print "{\"op\":\"scheduler-heartbeat\",\"phase\":\"start\",\"ts\":\"2026-12-28T16:03:01Z\",\"pid\":123,\"uptime_seconds\":123}" }' >> "$hb"
step
[ -f "$hb.1" ] && [ "$(wc -c < "$hb")" -lt 2048 ] || fail 'heartbeat did not rotate'
export_file=$(helper log-export '{}' | jq -er '.path')
grep -q '^watchdog: *running$' "$export_file" || fail 'watchdog missing from export'
grep -q '^-------------------- scheduler checks' "$export_file" || fail 'heartbeats missing from export'
[ "$(grep -c '"op":"scheduler-heartbeat"' "$export_file")" = 4096 ] || fail 'export did not include the bounded heartbeat history'
jq -es 'all(.[]; .op!="scheduler-heartbeat")' "$logs/audit.jsonl" >/dev/null || fail 'heartbeats crowded the activity log'
"$shell" "$scripts/scheduler-service.sh" stop || fail 'explicit stop failed'
"$REAL_SLEEP" 1.2
[ "$("$shell" "$scripts/scheduler-service.sh" status)" = stopped ] &&
  [ "$("$shell" "$scripts/scheduler-service.sh" watch-status)" = stopped ] || fail 'stop caused a restart'
printf '%s\n' 'Scheduler edits, gated retries, detached dispatch, expired slots and heartbeat export passed'
