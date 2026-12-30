#!/bin/sh
# Count real worker calls to a simulated repository. No Android or cloud access.
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
secrets="$root/data/misc_ce/0/vdbackup"
mkdir -p "$secrets/creds" "$root/etc" "$root/webroot/lang"
cp module/etc/notify.sh "$root/etc/"
cp module/webroot/lang/en.json "$root/webroot/lang/"
printf 'fixture-password\n' > "$secrets/creds/snap.pass"
echo '{"type":"restic","repo":"/fixture/repo"}' > "$state/dests/snap.json"
sed -i "s/0:0/$(id -u):$(id -g)/g" "$scripts/secrets.sh"
cat >> "$scripts/common.sh" <<'MOCK'
getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }
restorecon() { :; }
fw() {
  if [ "$1" = cmd ] && [ "$2" = notification ]; then echo "$7" >> "$TRACE.notify"; fi
}
# Shorten polling only in this fixture, with the per-app timeout disabled.
sleep() { if [ "$CASE" = hold ]; then command sleep "$@"; else command sleep 0.01; fi; }
MOCK
export TRACE="$root/trace" CASE TEST_STATE="$state"
cat > "$bin/restic" <<'MOCK'
#!/bin/sh
printf '%s\n' "$3" >> "$TRACE"
case "$3" in
  cat) printf '{"id":"%064d"}\n' 1 ;;
  backup)
    package_tag=''
    for arg do
      case "$arg" in vdbackup,*) package_tag=${arg#vdbackup,}; break ;; esac
    done
    [ -n "$package_tag" ] || exit 99
    case "$CASE:$package_tag" in
      mixed:com.example.app1|mixedFail:com.example.app1|allFail:*) exit 3 ;;
      policy:com.example.app1) echo '{"network_policy":"off"}' > "$TEST_STATE/config.json" ;;
    esac ;;
  check)
    case " $* " in *' --read-data-subset=5% '*) : ;; *) exit 99 ;; esac
    case "$CASE" in
      corrupt|mixedFail|manualFail) echo 'fixture pack error'; exit 1 ;;
      locked) exit 11 ;;
      hold) exec sleep 30 ;;
    esac ;;
  unlock) : ;;
  *) exit 99 ;;
esac
MOCK
chmod +x "$bin/restic"
run() {
  CASE=$1; : > "$TRACE"; : > "$TRACE.notify"
  progress="$logs/progress-$1.json"
  "$scripts/worker.sh" "$2" "$1" "$(b64 "$3")" > "$logs/$1.out" 2>&1 || :
  jq -e ".done and ($4)" "$progress" >/dev/null ||
    { cat "$logs/$1.out" "$progress" "$TRACE"; exit 1; }
  echo "$CASE backup=$(grep -c '^backup$' "$TRACE") check=$(grep -c '^check$' "$TRACE") total=$(wc -l < "$TRACE")"
}
expect() { test "$(paste -sd ' ' "$TRACE")" = "$1" || { cat "$TRACE"; exit 1; }; }
echo '{"thermal_throttle":"off","batch_app_timeout":0}' > "$state/config.json"
args=$(jq -nc '{packages:[range(84)|"com.example.app\(.)"],mode:"snapshot",dest:"snap",items:["data"]}')
echo "$args" | jq -r '.packages[]' | while read -r app; do
  mkdir "$root/data/user/0/$app"
  echo "$app" > "$root/data/user/0/$app/input"
done
run large backup-batch "$args" '.ok and .n==84 and .of==84 and .failed==[]'
test "$(grep -c '^backup$' "$TRACE")" = 84
test "$(grep -c '^check$' "$TRACE")" = 1
test "$(tail -1 "$TRACE")" = check
test "$(wc -l < "$TRACE")" -eq 88
test "$(grep -c 'Backup finished' "$TRACE.notify")" = 1

single=$(echo "$args" | jq -c '.manual=true | .package=.packages[0] | del(.packages)')
run manual backup "$single" '.ok'
expect 'cat unlock cat backup check'
run manualFail backup "$single" '.ok==false and .code=="ERR_VERIFY"'
expect 'cat unlock cat backup check'
run manualOff backup "$(echo "$single" | jq '.verify=false')" '.ok'
expect 'cat unlock cat backup'

pair=$(echo "$args" | jq -c '.packages |= .[:2]')
run dry backup-batch "$(echo "$pair" | jq '.dry_run=true')" '.ok'
expect ''
run skip backup-batch "$(echo "$pair" | jq '.packages=["me.weishu.kernelsu"]')" '.n==0 and .skipped==1'
expect 'cat unlock cat'
run allFail backup-batch "$pair" '.ok==false and .n==0 and .fails.ERR_RESTIC==2'
expect 'cat unlock cat backup backup'
run off backup-batch "$(echo "$pair" | jq '.verify=false')" '.ok and .n==2'
expect 'cat unlock cat backup backup'
echo '{"verify":false,"thermal_throttle":"off","batch_app_timeout":0}' > "$state/config.json"
run configOff backup-batch "$pair" '.ok and .n==2'
expect 'cat unlock cat backup backup'
run override backup-batch "$(echo "$pair" | jq '.verify=true | .auto=true')" '.ok and .n==2'
expect 'cat unlock cat backup backup check'
echo '{"thermal_throttle":"off","batch_app_timeout":0}' > "$state/config.json"

# Intercept retention to check ordering, including a failed and a skipped app.
cat > "$scripts/helper.sh" <<'MOCK'
#!/bin/sh
printf '%s %s\n' "$1" "$(echo "$2" | base64 -d | jq -r .package)" >> "$TRACE"
MOCK
scheduled=$(echo "$pair" | jq -c '.sched=true | .keep=3')
run dryKeep backup-batch "$(echo "$scheduled" | jq '.dry_run=true')" '.ok'
expect ''
mixed=$(echo "$scheduled" | jq -c '.packages += ["me.weishu.kernelsu"]')
run mixed backup-batch "$mixed" '.ok==false and .code=="ERR_BATCH_PARTIAL" and .n==1 and .skipped==1 and .failed[0].index==2'
expect 'cat unlock cat backup backup check prune com.example.app0'
run mixedFail backup-batch "$mixed" '.ok==false and .code=="ERR_VERIFY" and .stage=="check" and .n==1 and .skipped==1 and .fails.ERR_RESTIC==1 and .failed[0].index==2'
expect 'cat unlock cat backup backup check'
run corrupt backup-batch "$scheduled" '.ok==false and .code=="ERR_VERIFY" and .stage=="check" and .failed==[] and .unprocessed==0'
expect 'cat unlock cat backup backup check'
jq -se 'length==1 and (.[0] | .stage=="check" and .rc==1 and .code=="ERR_VERIFY" and .package=="" and (has("batch_index")|not) and .restic_error=="fixture pack error")' "$logs/corrupt.restic.jsonl" >/dev/null
grep -q 'Verification failed.*ERR_VERIFY' "$TRACE.notify"
if grep -q 'Backup finished' "$TRACE.notify"; then exit 1; fi
run locked backup-batch "$scheduled" '.ok==false and .code=="ERR_RESTIC_LOCKED" and .stage=="check"'
expect 'cat unlock cat backup backup check'
echo '{"thermal_throttle":"off","batch_app_timeout":3}' > "$state/config.json"
run hold backup-batch "$scheduled" '.ok==false and .code=="ERR_TIMEOUT" and .stage=="check"'
expect 'cat unlock cat backup backup check'
echo '{"thermal_throttle":"off","batch_app_timeout":0}' > "$state/config.json"
echo '{"type":"restic","repo":"rest:https://example.invalid/repo"}' > "$state/dests/snap.json"
run policy backup-batch "$scheduled" '.ok==false and .code=="ERR_NET_POLICY" and .stage=="check"'
expect 'cat unlock cat backup backup'
echo 'Snapshot batch verification, retention and individual results passed'
