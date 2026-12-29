#!/bin/sh
# WORKER_SHELL=mksh sh tests/operations.sh (also runs with dash and bash).
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
check() {
  result="$(helper "$1" "$2")"
  printf '%s\n' "$result" | jq -e "$3" >/dev/null || {
    echo "Unexpected $1 result for $2: $result"; exit 1; }
}
wait_for() {
  i=0
  until "$@"; do
    i=$((i+1))
    if [ "$i" -gt 150 ]; then
      echo "Timed out waiting for $*"
      cat "$logs/"*.out "$logs/"*.json
      exit 1
    fi
    sleep 0.1
  done
}
at_data() { grep -q '"phase":"data"' "$logs/progress-$1.json"; }
released() { [ ! -f "$logs/$1.pid" ]; }
seed() {
  printf '{"opid":"%s","percent":40,"phase":"data","done":false}\n' "$1" > "$logs/progress-$1.json"
}
died='.done and (.ok==false) and .code=="ERR_WORKER_DIED"'
seed gone
check cancel gone '.ok and .worker_gone and (.progress.done==true)'
check progress gone "$died"
printf '%s' '{"opid":"truncated","done":true,"ok":' > "$logs/progress-truncated.json"
check cancel truncated '.worker_gone and .progress.done and .progress.code=="ERR_WORKER_DIED"'
check progress truncated "$died"
printf '%s\n' '{"opid":"nested","phase":"data","percent":40,"done":false,"item":{"done":true}}' > "$logs/progress-nested.json"
check progress nested "$died"
seed stale
printf '99999999\n' > "$logs/stale.pid"
check progress stale "$died"
check cancel stale '.ok and .already_done and .progress.code=="ERR_WORKER_DIED"'
printf 'starting 1\n' > "$logs/launch.pid"
check progress launch "$died"
"$scripts/worker.sh" backup launch '' >"$logs/launch.out" 2>&1 && exit 1
check progress launch "$died"
printf 'starting %s\n' "$(date +%s)" > "$logs/wait.pid"
check progress wait '.phase=="starting" and (.done==false)'
check cancel wait '.ok==false and .code=="ERR_CANCEL_FAILED"'
rm -f "$logs/wait.pid"
printf '%s\n' "$$" > "$logs/scheduler.loop.pid"
check cancel scheduler.loop '.code=="ERR_BAD_OPID"'
test -s "$logs/scheduler.loop.pid"
echo 'Missing worker, stale PID, failed launch and scheduler guard passed'

args="$(jq -nc --arg pkg "$pkg" '{package:$pkg,items:["data"],compression:"gzip"}')"
# A real, detached worker waiting on the fixture's slow archive command.
export ARCHIVE_TEST=slow
op="$(helper backup "$args" | jq -er .opid)"
wait_for at_data "$op"
check progress "$op" '.percent==40 and .done==false'
check list-ops '' ".ops|length==1 and .[0].opid==\"$op\""
read -r pid tick registered < "$logs/$op.pid"
test "$registered" = "$op"
# Recycled PID, wrong opid and a legacy PID file must never kill a sibling.
seed recycled; printf '%s 1 recycled\n' "$pid" > "$logs/recycled.pid"
check cancel recycled '.worker_gone and .progress.code=="ERR_WORKER_DIED"'
seed other; printf '%s\n' "$pid" > "$logs/other.pid"
check cancel other '.worker_gone and .progress.code=="ERR_WORKER_DIED"'
seed forged; printf '%s %s forged\n' "$pid" "$tick" > "$logs/forged.pid"
check cancel forged '.ok==false and .code=="ERR_CANCEL_FAILED"'
rm -f "$logs/forged.pid"
test -f "$state/apply.busy"
check progress "$op" '.percent==40 and .done==false'
# A backup's EXIT cleanup must not consume another operation's verifier snapshot.
printf 'sentinel\n' > "$state/verifier.snap"
printf 'sibling\n' > "$state/staging/dump.${op}0"
check cancel "$op" '.ok and .cancelling'
wait_for released "$op"
check progress "$op" '.done and (.ok==false) and .code=="ERR_CANCELLED"'
test "$(cat "$state/staging/dump.${op}0")" = sibling
test "$(cat "$state/verifier.snap")" = sentinel
test ! -f "$state/apply.busy"
test -z "$(find "$backups" -name 'data.tar*')"
echo 'PID reuse, sibling protection, live cancel at data 40%, cleanup and reattach passed'

op="$(helper backup "$args" | jq -er .opid)"
wait_for at_data "$op"
read -r pid tick registered < "$logs/$op.pid"
# The group below must be our own disposable detached worker.
test "$registered" = "$op"
test "$(ps -p "$pid" -o sid= | tr -d ' ')" = "$pid"
tr '\000' '\n' < "/proc/$pid/cmdline" | grep -Fxq "$scripts/worker.sh"
kill -KILL -"$pid"
sleep 0.2
check progress "$op" "$died"
check cancel "$op" '.ok and .already_done'
test ! -f "$state/apply.busy"
echo 'SIGKILL reconciliation passed'

# Simulate an unforeseen early return before finish(), then let a successful
# dry run write its richer result. Neither EXIT nor late cancel can replace it.
sed -i '/^case "\$VERB" in$/a\  early) prog 40 data ""; return 1 2>/dev/null || exit 1 ;;' "$scripts/worker.sh"
"$scripts/worker.sh" early early '' >"$logs/early.out" 2>&1 || :
jq -e "$died" "$logs/progress-early.json" >/dev/null
op="$(helper backup "$(echo "$args" | jq -c '.dry_run=true')" | jq -er .opid)"
wait_for released "$op"
check cancel "$op" '.ok and .already_done and .progress.ok and .progress.dry_run'
check progress "$op" '.done and .ok and .plan.items'
check list-ops '' '.ops==[]'
echo 'Unexpected exit, successful result and late cancel passed'

# A killed worker may have published its full result before dropping its PID.
# Test a result larger than Linux's single-argument limit for mksh's printf.
jq -nc '{opid:"large",done:true,ok:false,code:"ERR_BATCH_PARTIAL",failed:[range(5000)|{pkg:"fixture.app",code:"ERR_NO_PACKAGE"}]}' > "$logs/progress-large.json"
printf '99999999\n' > "$logs/large.pid"
: > "$state/apply.busy"
helper cancel large | jq -e '.already_done and (.progress.failed|length)==5000' >/dev/null
test ! -f "$state/apply.busy"
released large
seed lost
printf '99999999\n' > "$logs/lost.pid"
check list-ops '' '.ops==[]'
released lost
check progress lost "$died"
echo 'Large terminal result and stale registration cleanup passed'

# The first item without a tar snapshot must not finish the parent or turn
# into ERR_UNKNOWN. The second item's own error survives the EXIT trap.
unset ARCHIVE_TEST
export NO_SNAR=1
printf '{"thermal_throttle":"off"}\n' > "$state/config.json"
batch="$(printf '%s' "$args" | jq -c '.packages=[.package,"invalid"] | del(.package)')"
op="$(helper backup-batch "$batch" | jq -er .opid)"
wait_for released "$op"
check progress "$op" '.done and .code=="ERR_BATCH_PARTIAL" and .of==2 and .n==1 and .failed==[{pkg:"invalid",code:"ERR_NO_PACKAGE",index:2}]'
echo 'Batch completion and per-item results passed'
