#!/bin/sh
# Host integration with real restic and rclone, using a local rclone alias.
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
for tool in restic rclone; do
  command -v "$tool" >/dev/null || { echo "SKIP snapshot lock fixture needs $tool"; exit 0; }
done
TEST_RESTIC=$(command -v restic)
ln -s "$(command -v rclone)" "$bin/rclone"
TEST_BOX="$root"
export TEST_RESTIC TEST_BOX GOMAXPROCS=2
cat > "$bin/restic" <<'MOCK'
#!/bin/sh
stage="$3"
case " $* " in
  *' --retry-lock'*|*' --remove-all '*) exit 99 ;;
  *' --no-lock '*)
    case "$3: $* " in cat:*' config '*) stage=cat-config-unlocked ;; *) exit 99 ;; esac ;;
esac
printf '%s\n' "$stage" >> "$TEST_BOX/trace"
if [ "$HOLD_STAGE" = "$3" ]; then
  : > "$TEST_BOX/holding"
  i=0
  while [ "$i" -lt 600 ]; do sleep 0.1; i=$((i+1)); done
  exit 98
fi
if [ "$HOLD_INIT:$3" = 1:init ]; then
  : > "$TEST_BOX/initializing"
  i=0
  while [ ! -f "$TEST_BOX/init-go" ] && [ "$i" -lt 600 ]; do sleep 0.1; i=$((i+1)); done
fi
exec "$TEST_RESTIC" "$@"
MOCK
chmod +x "$bin/restic"
cat >> "$scripts/common.sh" <<'MOCK'
getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }
stat() {
  case "$*" in
    "-c %u:%g:%a "*) shift 2; command stat -c '0:0:%a' "$@" ;;
    *) command stat "$@" ;;
  esac
}
chown() { :; }
restorecon() { :; }
MOCK

secrets="$root/data/misc_ce/0/vdbackup"
repo="$root/cloud/app backups/vdbackup-restic"
mkdir -p "$secrets/creds" "$(dirname "$repo")"
printf '[fixture]\ntype = alias\nremote = %s/cloud\n' "$root" > "$secrets/rclone.conf"
password="$secrets/creds/cloud.pass.fixture0"
printf 'fixture-password\n' > "$password"
cp "$password" "$secrets/creds/direct.pass"
cp "$password" "$secrets/creds/other.pass"
printf '%s\n' '{"type":"rclone","remote":"fixture","path":"app backups","pass_file":"cloud.pass.fixture0"}' > "$state/dests/cloud.json"
jq -nc --arg r "$repo" '{type:"restic",repo:$r}' > "$state/dests/direct.json"
jq -nc --arg r "$root/other" '{type:"restic",repo:$r}' > "$state/dests/other.json"
printf '%s\n' '{"verify":false,"thermal_throttle":"off"}' > "$state/config.json"
mkdir -p "$root/data/user/0/com.example.second"
printf 'second app\n' > "$root/data/user/0/com.example.second/input"

native() { "$TEST_RESTIC" -r "$repo" -p "$password" "$@"; }
cleanup() {
  if [ -n "$check_pid" ]; then
    kill -KILL "$check_pid" 2>/dev/null || :
    wait "$check_pid" 2>/dev/null || :
  fi
  if [ -n "$holder" ]; then helper cancel "$holder" >/dev/null 2>&1 || :; fi
  if [ -n "$scheduled" ]; then helper cancel "$scheduled" >/dev/null 2>&1 || :; fi
  rm -rf "$root"
}
die() {
  echo "$*" >&2
  for file in "$logs"/*.json "$logs"/*.out "$logs"/*.log "$logs"/*.restic.jsonl "$root/check.out"; do
    [ ! -f "$file" ] || { echo "--- $file"; cat "$file"; }
  done
  exit 1
}
wait_for() {
  attempts=0
  until "$@"; do
    attempts=$((attempts + 1))
    [ "$attempts" -lt 240 ] || die "Timed out waiting for $*"
    sleep 0.25
  done
}
result() { jq -e "$2" "$logs/progress-$1.json" >/dev/null 2>&1; }
released() { [ ! -f "$logs/$1.pid" ]; }
run() {
  # A global cap makes a return of the old two-minute retry fail quickly.
  timeout 30 "$scripts/worker.sh" backup-batch "$1" "$(b64 "$2")" > "$logs/$1.out" 2>&1 || :
  result "$1" "$3" || die "Unexpected result for $1"
}

native init >/dev/null
dd if=/dev/urandom of="$root/seed" bs=1048576 count=2 2>/dev/null
native backup "$root/seed" >/dev/null
check_pid=""; holder=""; scheduled=""
trap cleanup EXIT
"$TEST_RESTIC" -r "$repo" -p "$password" check --read-data --limit-download=32 > "$root/check.out" 2>&1 &
check_pid=$!
# Local restic publishes by renaming <id>-tmp-<nonce>. Only read the final ID.
lock_exists() {
  set -- "$repo"/locks/*
  [ "$#" = 1 ] && [ -s "$1" ] || return 1
  id="${1##*/}"
  case "$id" in *[!0-9a-f]*) return 1 ;; esac
  [ "${#id}" = 64 ] || return 1
  lock=$1
}
wait_for lock_exists
cp "$lock" "$root/expected-lock"
native cat --no-lock lock "$(basename "$lock")" | jq -se \
  --argjson pid "$check_pid" 'length==1 and .[0].exclusive and .[0].pid==$pid' >/dev/null

args=$(jq -nc --arg p "$pkg" '{packages:[$p,"com.example.second"],mode:"snapshot",items:["data"],dest:"cloud"}')
large=$(printf '%s' "$args" | jq -c '.packages=[range(88) | "com.example.app\(.)"]')
i=0
while [ "$i" -lt 88 ]; do
  app="$root/data/user/0/com.example.app$i"
  mkdir "$app"
  printf '%s\n' "$i" > "$app/input"
  i=$((i+1))
done
: > "$root/trace"
started=$(date +%s)
run live "$large" '.done and (.ok|not) and .code=="ERR_RESTIC_LOCKED" and .of==88 and .n==0 and .unprocessed==88 and .fails=={} and .failed==[]'
elapsed=$(( $(date +%s) - started ))
kill -0 "$check_pid"
cmp "$root/expected-lock" "$lock"
test "$(paste -sd ' ' "$root/trace")" = 'cat-config-unlocked unlock cat' || die 'Unexpected live-lock restic commands'
test ! -e "$state/snapmeta"
jq -se 'length==1 and .[0].stage=="cat" and (.[0].restic_error|contains("locked exclusively"))' \
  "$logs/live.restic.jsonl" >/dev/null
echo "Live restic exclusive lock preserved, one failure for all 88 apps in $elapsed seconds"

kill -KILL "$check_pid"
wait "$check_pid" 2>/dev/null || :
check_pid=""
cmp "$root/expected-lock" "$lock"
: > "$root/trace"
verified=$(printf '%s' "$args" | jq -c '.verify=true')
run recovered "$verified" '.done and .ok and .n==2 and .of==2'
test ! -e "$lock"
test "$(paste -sd ' ' "$root/trace")" = 'cat-config-unlocked unlock cat backup backup check'
native check --read-data >/dev/null
native snapshots --json | jq -e 'length==3' >/dev/null
echo 'Killed restic process left an exclusive lock, next batch removed it and saved both apps'

direct=$(printf '%s' "$args" | jq -c '.dest="direct"')
other=$(printf '%s' "$args" | jq -c '.dest="other" | .packages=[.packages[0]]')
export HOLD_STAGE=check
holder=$(helper backup-batch "$verified" | jq -er .opid)
unset HOLD_STAGE
wait_for test -f "$root/holding"
result "$holder" '(.done|not) and .phase=="verify" and .cur=="" and .n==2 and .of==2' || die 'Expected batch verification'
run same "$args" '.done and (.ok|not) and .code=="ERR_SNAPSHOT_BUSY" and .of==2 and .n==0 and .unprocessed==2'
run alias "$direct" '.done and (.ok|not) and .code=="ERR_SNAPSHOT_BUSY" and .of==2 and .n==0 and .unprocessed==2'
run different "$other" '.done and .ok and .n==1'
test -s "$root/other/config"
: > "$root/trace"
scheduled=$(helper backup-batch "$(printf '%s' "$args" | jq -c '.sched=true')" | jq -er .opid)
wait_for result "$scheduled" '(.done|not) and .phase=="snapshot-wait"'
test ! -s "$root/trace"
helper cancel "$holder" | jq -e '.ok and .cancelling' >/dev/null
wait_for released "$holder"
result "$holder" '.done and .code=="ERR_CANCELLED"' || die 'Holder did not cancel'
holder=""
wait_for released "$scheduled"
result "$scheduled" '.done and .ok and .n==2 and .of==2' || die 'Queued scheduled batch did not resume'
scheduled=""
run after_cancel "$direct" '.done and .ok and .n==2'
echo 'Batch check blocked both repository aliases, independent repo ran, scheduled batch resumed after cancellation'

# Network policy may change while a remote batch waits on the device lock.
rm -f "$root/holding"
export HOLD_STAGE=backup
holder=$(helper backup-batch "$args" | jq -er .opid)
unset HOLD_STAGE
wait_for test -f "$root/holding"
: > "$root/trace"
scheduled=$(helper backup-batch "$(printf '%s' "$args" | jq -c '.sched=true')" | jq -er .opid)
wait_for result "$scheduled" '(.done|not) and .phase=="snapshot-wait"'
printf '%s\n' '{"verify":false,"thermal_throttle":"off","network_policy":"off"}' > "$state/config.json"
helper cancel "$holder" | jq -e '.ok and .cancelling' >/dev/null
wait_for released "$holder"
result "$holder" '.done and .code=="ERR_CANCELLED"' || die 'Holder did not cancel after policy change'
holder=""
wait_for released "$scheduled"
result "$scheduled" '.done and (.ok|not) and .code=="ERR_NET_POLICY" and .unprocessed==2' ||
  die 'Queued batch ignored changed network policy'
scheduled=""
test ! -s "$root/trace"
printf '%s\n' '{"verify":false,"thermal_throttle":"off"}' > "$state/config.json"
echo 'Queued batch checked network policy again before contacting the repository'

# Two locators for an empty repository have no shared ID until init completes.
mkdir "$root/cloud/new"
cp "$password" "$secrets/creds/fresh-direct.pass"
cp "$password" "$secrets/creds/fresh.pass.fixture0"
jq -c '.path="new" | .pass_file="fresh.pass.fixture0"' "$state/dests/cloud.json" > "$state/dests/fresh.json"
jq -nc --arg r "$root/cloud/new/vdbackup-restic" '{type:"restic",repo:$r}' > "$state/dests/fresh-direct.json"
fresh=$(printf '%s' "$other" | jq -c '.dest="fresh"')
fresh_direct=$(printf '%s' "$other" | jq -c '.dest="fresh-direct"')
: > "$root/trace"
HOLD_INIT=1
export HOLD_INIT
holder=$(helper backup-batch "$fresh" | jq -er .opid)
unset HOLD_INIT
wait_for test -f "$root/initializing"
scheduled=$(helper backup-batch "$(printf '%s' "$fresh_direct" | jq -c '.sched=true')" | jq -er .opid)
wait_for result "$scheduled" '(.done|not) and .phase=="snapshot-wait"'
test "$(grep -c '^init$' "$root/trace")" = 1
: > "$root/init-go"
wait_for released "$holder"
result "$holder" '.done and .ok and .n==1' || die 'Initial batch failed on empty repository'
holder=""
wait_for released "$scheduled"
result "$scheduled" '.done and .ok and .n==1' || die 'Second batch did not use newly initialized repository'
scheduled=""
test "$(grep -c '^init$' "$root/trace")" = 1
"$TEST_RESTIC" -r "$root/cloud/new/vdbackup-restic" -p "$password" snapshots --json | jq -e 'length==2' >/dev/null
echo 'Concurrent aliases initialized a new repository only once, then saved both batches'
