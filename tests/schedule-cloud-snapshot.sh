#!/bin/sh
# Exercise the scheduler and detached workers with a real restic repository
# reached through a local rclone alias. Android inputs and the clock are simulated.
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
for tool in restic rclone; do
  command -v "$tool" >/dev/null || { echo "SKIP scheduled cloud snapshots need $tool"; exit 0; }
  ln -s "$(command -v "$tool")" "$bin/$tool"
done
export TZ=Asia/Shanghai GOMAXPROCS=2
sed -i "s/0:0/$(id -u):$(id -g)/g" "$scripts/secrets.sh"
sed -i '/^verb=/i . "$MODDIR/scripts/clock-fixture.sh"' "$scripts/helper.sh"
cat > "$scripts/clock-fixture.sh" <<'MOCK'
# Leave worker and operation liveness checks on real time.
date() {
  if [ "${1:-}" = +%s ] && [ -f "$STATE/test-clock" ]; then cat "$STATE/test-clock"
  else command date "$@"; fi
}
sched_too_hot() { return 1; }
MOCK
cat >> "$scripts/common.sh" <<'MOCK'
getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }
restorecon() { :; }
pm() {
  if [ "$*" = 'list users' ]; then
    printf 'UserInfo{0:Owner:0}
UserInfo{999:XSpace:0}
'
  fi
}
dumpsys() {
  case "$1" in
    connectivity)
      printf '%s
' 'Active default network: 102' 'Current Networks:'         'NetworkAgentInfo{network{102} ni{VPN CONNECTED} nc{[ Transports: VPN UnderlyingNetworks: [101] ]}}'         'NetworkAgentInfo{network{101} ni{WIFI CONNECTED} nc{[ Transports: WIFI Capabilities: INTERNET&VALIDATED ]}}'
      ;;
    battery)
      printf '%s
' 'AC powered: true' 'status: 5' 'level: 100'
      ;;
  esac
}
MOCK
secrets="$root/data/misc_ce/0/vdbackup"
repo="$root/cloud/vdbackup-restic"
mkdir -p "$secrets" "$root/cloud" "$root/data/user/999/$pkg" "$root/data/media/999/VDBackup"
printf 'XSpace sample
' > "$root/data/user/999/$pkg/input"
printf '[fixture]
type = alias
remote = %s/cloud
' "$root" > "$secrets/rclone.conf"
printf '%s
' '{"verify":false,"network_policy":"wifi","thermal_throttle":"off"}' > "$state/config.json"
helper dest-add '{"id":"cloud","type":"rclone","remote":"fixture","path":"","password":"fixture-password"}' |
  jq -e '.ok' >/dev/null

schedule=$(jq -cn --arg pkg "$pkg" '{id:"nightly",edit:false,cron:"daily",at:"02:45",mode:"snapshot",
    package:$pkg,users:[0,999],dest:"cloud",require_wifi:true,require_charging:true,items:["data"],last_run:1798397153}')
helper schedule-set "$schedule" | jq -e '.ok' >/dev/null
date -d '2026-12-28 09:16:31' +%s > "$state/test-clock"
helper schedule-set "$(printf '%s
' "$schedule" | jq -c '.edit=true | .at="09:18" | del(.last_run)')" |
  jq -e '.ok and .job.at=="09:18" and .job.last_run==1798397153' >/dev/null
date -d '2026-12-28 09:17:59' +%s > "$state/test-clock"
helper scheduler-tick '{}' | jq -e '.ok and .ran==[]' >/dev/null
test ! -e "$repo"
date -d '2026-12-28 09:18:00' +%s > "$state/test-clock"
tick=$(helper scheduler-tick '{}')
printf '%s
' "$tick" | jq -e '.ok and ([.ran[].user]|sort)==[0,999]' >/dev/null || { printf '%s
' "$tick" >&2; exit 1; }
rm "$state/test-clock"

workers=$(printf '%s
' "$tick" | jq -r '.ran[].opid')
for op in $workers; do
  attempts=0
  until [ ! -e "$logs/$op.pid" ] && jq -e '.done' "$logs/progress-$op.json" >/dev/null 2>&1; do
    attempts=$((attempts + 1))
    if [ "$attempts" -eq 160 ]; then
      cat "$logs/$op.out" "$logs/progress-$op.json" >&2
      exit 1
    fi
    sleep 0.25
  done
  jq -e '.done and .ok and .code=="ERR_NONE" and .n==1 and .of==1' "$logs/progress-$op.json" >/dev/null ||
    { cat "$logs/$op.out" "$logs/progress-$op.json" >&2; exit 1; }
done
pass=$(jq -r '.pass_file' "$state/dests/cloud.json")
restic -r "$repo" -p "$secrets/creds/$pass" check --read-data >/dev/null
restic -r "$repo" -p "$secrets/creds/$pass" snapshots --json | jq -e 'length==2' >/dev/null
printf '%s
' 'Edited 09:18 schedule wrote and verified two real snapshots through rclone for users 0 and 999'
