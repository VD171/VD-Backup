#!/bin/sh
# Exercise the actual snapshot worker and a local restic repository. Android's
# PackageManager and app_process are simulated, including real signal exits.
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
command -v restic >/dev/null || { echo 'SKIP snapshot APK fixture needs restic'; exit 0; }
ulimit -c 0
secrets="$root/data/misc_ce/0/vdbackup"
mkdir -p "$secrets/creds" "$root/etc" "$root/data/user/0/com.example.healthy"
printf 'fixture-password\n' > "$secrets/creds/snap.pass"
printf 'original APK bytes\n' > "$root/base.apk"
printf 'second app data\n' > "$root/data/user/0/com.example.healthy/input"
touch "$root/etc/vdbackup_helper.dex"
jq -nc --arg repo "$root/repo" '{type:"restic",repo:$repo,id:"snap"}' > "$state/dests/snap.json"
echo '{"thermal_throttle":"off","batch_app_timeout":0}' > "$state/config.json"
sed -i "s/0:0/$(id -u):$(id -g)/g" "$scripts/secrets.sh"
# Keep the timeout code and its process-group behavior, with a shorter deadline.
sed -i 's/-s KILL 45 /-s KILL 0.75 /' "$scripts/apk.sh"
cat >> "$scripts/common.sh" <<'MOCK'
getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }
fw() {
  if [ "$1 $2" = 'pm path' ]; then printf 'package:%s/base.apk\n' "$MODDIR"; fi
}
stat() {
  if [ "$*" = "-c %u $MODDIR/data/user/0/com.example.fixture" ]; then echo 10003
  else command stat "$@"; fi
}
sleep() { command sleep 0.01; }
MOCK
export REAL_RESTIC XDG_CACHE_HOME="$root/cache" TEST_ROOT="$root" TEST_CASE=normal
REAL_RESTIC=$(command -v restic)
cat > "$bin/restic" <<'MOCK'
#!/bin/sh
printf '%s\n' "$3" >> "$TEST_ROOT/restic.trace"
if [ "$TEST_CASE:$3" = concurrent:backup ]; then
  : > "$TEST_ROOT/holding"
  i=0
  while [ ! -f "$TEST_ROOT/release" ] && [ "$i" -lt 300 ]; do sleep 0.1; i=$((i+1)); done
  [ -f "$TEST_ROOT/release" ] || exit 98
fi
exec "$REAL_RESTIC" "$@"
MOCK
cat > "$bin/app_process" <<'MOCK'
#!/bin/sh
[ "$4 $5 $6" = 'apk-info installed 0' ] &&
  [ "${LD_LIBRARY_PATH+x}${LD_PRELOAD+x}" = '' ] || exit 77
printf '%s\n' "$7" >> "$TEST_ROOT/apk.trace"
version=42
if [ "$7" = com.example.fixture ]; then
  case "$TEST_CASE" in
    signal)
      kill -SEGV "$$" ;;
    status)
      printf 'private-marker %s/private directory/secret.apk\n' "$TEST_ROOT" >&2
      exit 139 ;;
    native|sent)
      case "$TEST_CASE" in native) signal_code='1 (SEGV_MAPERR)' ;; sent) signal_code='0 (SI_USER)' ;; esac
      printf 'Fatal signal 11 (SIGSEGV), code %s, fault addr 0x1234 in %s/private directory/private-marker\n' \
        "$signal_code" "$TEST_ROOT" >&2
      kill -SEGV "$$" ;;
    killed) kill -KILL "$$" ;;
    timeout) exec sleep 10 ;;
    recheck)
      if [ "$(wc -l < "$TEST_ROOT/apk.trace")" -gt 1 ]; then version=43; fi ;;
  esac
fi
printf '{"ok":true,"package":"%s","uid":10003,"versionCode":%s,"signers":"%064d","count":1,"paths":["%s/base.apk"]}\n' \
  "$7" "$version" 1 "$TEST_ROOT"
MOCK
chmod +x "$bin/app_process" "$bin/restic"
export LD_LIBRARY_PATH="$root/never-inherit"
repo() { RESTIC_PASSWORD_FILE="$secrets/creds/snap.pass" "$REAL_RESTIC" -r "$root/repo" "$@"; }
repo init >/dev/null
repo_id=$(repo cat config | jq -er .id)
args=$(jq -nc --arg p "$pkg" '{package:$p,mode:"snapshot",dest:"snap",user:0,items:["apk","data"]}')
data=$(printf '%s' "$args" | jq -c '.items=["data"]')
run() { # case, worker verb, request, expected terminal result
  TEST_CASE=${1%%-*}; id="op-$1"; progress="$logs/progress-$id.json"
  : > "$root/apk.trace"; : > "$root/restic.trace"
  "$scripts/worker.sh" "$2" "$id" "$(b64 "$3")" > "$logs/$id.out" 2>&1 || :
  jq -e ".done and ($4)" "$progress" >/dev/null ||
    { cat "$logs/$id.out" "$progress"; exit 1; }
  test -z "$(find "$state/staging" -name 'apk-info.*')"
  echo "$id $(jq -c '{code,warn,degraded}' "$progress")"
}
latest() { repo snapshots --tag "vdbackup,$pkg" --json | jq -er 'sort_by(.time)|last.id'; }
meta="$state/snapmeta/$repo_id/0/$pkg.json"
warning='.ok and .code=="ERR_NONE" and .warn=="WARN_SNAPSHOT_APK"'
verify_write() { test "$(grep -Ec '^(backup|check)$' "$root/restic.trace")" -eq 2; }
diagnostic() { # stage, reason, rc, required fragment
  jq -se --arg id "$id" --arg stage "$1" --arg reason "$2" --argjson rc "$3" --arg stderr "$4" '
    [.[] | select(.opid==$id and .code=="WARN_SNAPSHOT_APK")] | length==1 and
      (.[0] | .stage==$stage and .reason==$reason and .rc==$rc and .mode=="snapshot" and
        (.stderr_summary // "" | contains($stderr)))' "$logs/audit.jsonl" >/dev/null
}

run normal backup "$args" '.ok and .code=="ERR_NONE" and (.warn|not)'
verify_write
test "$(wc -l < "$root/apk.trace")" -eq 2
snap=$(latest)
repo dump "$snap" "$root/base.apk" | cmp - "$root/base.apk"
repo dump "$snap" "$src/input" | cmp - "$src/input"
expected_size=$(stat -c %s "$root/base.apk" "$src/input" | jq -s add)
repo dump "$snap" "$meta" | jq -e --arg sha "$(sha256sum "$root/base.apk" | cut -d' ' -f1)" \
  --argjson size "$expected_size" \
  --arg signer "$(printf '%064d' 1)" --argjson bytes "$(wc -c < "$root/base.apk")" '
  .types==["data"] and .logical_size_bytes==$size and (.backup_warning|not) and
    (.package | .signers==$signer and .versionCode==42 and
      .apk=={count:1,payloads:[{file:"base.apk",sha256:$sha,bytes:$bytes}]})' >/dev/null
helper snapshot-list '{"dest":"snap"}' | jq -e --argjson size "$expected_size" '
  .ok and (.backups|length)==1 and .backups[0].size==$size' >/dev/null

run signal backup "$args" "$warning"
verify_write
# Shells may report the signaled wrapper or only return its status.
if ! diagnostic apk_info segv_reported 139 'Segmentation fault'; then
  diagnostic apk_info exit_139 139 'empty stderr'
fi
snap=$(latest)
repo dump "$snap" "$src/input" | cmp - "$src/input"
if repo dump "$snap" "$root/base.apk" > /dev/null 2>&1; then exit 1; fi
repo dump "$snap" "$meta" | jq -e '.types==["data"] and .backup_warning=="WARN_SNAPSHOT_APK" and
  (.package | .signers==null and .versionCode==null and .apk=={count:0,payloads:[]})' >/dev/null
run restore-degraded restore "$(printf '%s' "$data" | jq -c --arg snap "$snap" '.snapshot=$snap | .confirm=true')" \
  '.ok==false and .code=="ERR_SNAPSHOT_IDENTITY"'

run status backup "$data" "$warning"
diagnostic apk_info exit_139 139 'unrecognized stderr'
run native backup "$data" "$warning"
diagnostic apk_info native_fault 139 'Fatal signal 11; SEGV_MAPERR'
run sent backup "$data" "$warning"
diagnostic apk_info segv_signal 139 'Fatal signal 11; SI_USER'
run killed backup "$data" "$warning"
diagnostic apk_info termination_status 137 ''
run timeout backup "$data" "$warning"
diagnostic apk_info timeout 137 'timeout sent KILL'
run recheck backup "$args" "$warning"
diagnostic apk_recheck identity_changed 0 ''
test "$(wc -l < "$root/apk.trace")" -eq 2
if repo dump "$(latest)" "$root/base.apk" > /dev/null 2>&1; then exit 1; fi

for item in apk obb; do
  if [ "$item" = apk ]; then items='["apk"]'; else items='["apk","obb"]'; fi
  run "status-$item" backup "$(printf '%s' "$args" | jq -c --argjson i "$items" '.items=$i')" \
    '.ok==false and .code=="ERR_BACKUP_APK" and .rc==139 and (.warn|not)'
  if grep -Eq '^(backup|check)$' "$root/restic.trace"; then exit 1; fi
done

# In the scheduled batch, only the healthy app enters retention, after check.
cp "$scripts/helper.sh" "$scripts/helper-original.sh"
cat > "$scripts/helper.sh" <<'MOCK'
#!/bin/sh
if [ "$1" = prune ]; then
  printf 'prune %s\n' "$(printf '%s' "$2" | base64 -d | jq -r .package)" >> "$TEST_ROOT/restic.trace"
else
  exec "${0%/*}/helper-original.sh" "$@"
fi
MOCK
batch=$(printf '%s' "$args" | jq -c '.packages=["com.example.healthy",.package] | del(.package) | .sched=true | .keep=3')
run native-batch backup-batch "$batch" "$warning and .n==2 and .of==2 and .degraded==1 and .failed==[]"
test "$(grep -c "^$pkg$" "$root/apk.trace")" -eq 1
test "$(grep -E '^(backup|check|prune)' "$root/restic.trace" | paste -sd ' ' -)" = \
  'backup backup check prune com.example.healthy'
report=$(helper log-export '{}' | jq -er 'select(.ok).path')
grep '^{' "$report" | jq -se 'any(.[]; .opid=="op-native-batch" and .op=="backup-batch" and .batch_index==2 and
  .code=="WARN_SNAPSHOT_APK" and .reason=="native_fault" and
  (.stderr_summary | contains("Fatal signal 11; SEGV_MAPERR")))' >/dev/null ||
  { grep 'WARN_SNAPSHOT_APK' "$report"; exit 1; }
if grep -RE 'private-marker|private directory|0x1234' "$logs" "$report"; then exit 1; fi
echo 'Snapshot APK identity, signal diagnostics, data-only fallback and batch retention passed'

# A second repository may take the same app's snapshot while the first has
# already written its metadata but has yet to pass that file to restic.
cp "$secrets/creds/snap.pass" "$secrets/creds/other.pass"
jq -nc --arg path "$root/other" '{type:"restic",repo:$path,id:"other"}' > "$state/dests/other.json"
other() { RESTIC_PASSWORD_FILE="$secrets/creds/other.pass" "$REAL_RESTIC" -r "$root/other" "$@"; }
other init >/dev/null
other_id=$(other cat config | jq -er .id)
TEST_CASE=concurrent "$scripts/worker.sh" backup op-concurrent "$(b64 "$args")" > "$logs/op-concurrent.out" 2>&1 &
first=$!
trap 'touch "$root/release"; wait "$first" || :; rm -rf "$root"' EXIT
for i in $(seq 1 300); do
  [ ! -f "$root/holding" ] || break
  sleep 0.1
done
test -f "$root/holding"
run status-other backup "$(printf '%s' "$data" | jq -c '.dest="other"')" "$warning"
touch "$root/release"
wait "$first"
trap 'rm -rf "$root"' EXIT
jq -e '.done and .ok and (.warn|not)' "$logs/progress-op-concurrent.json" >/dev/null
snap=$(latest)
repo dump "$snap" "$meta" | jq -e '(.backup_warning|not) and .package.apk.count==1' >/dev/null
other dump latest "$state/snapmeta/$other_id/0/$pkg.json" | jq -e '.backup_warning=="WARN_SNAPSHOT_APK" and .package.apk.count==0' >/dev/null

# Source repository metadata paths must still work after restic copies the
# healthy snapshot to another repository with equivalent credentials.
other copy --from-repo "$root/repo" --from-password-file "$secrets/creds/snap.pass" "$snap" >/dev/null
copied=$(other snapshots --json | jq -er --arg snap "$snap" '.[] | select(.original==$snap) | .id')
run copied restore "$(printf '%s' "$data" | jq -c --arg snap "$copied" '.snapshot=$snap | .dest="other" | .confirm=true | .test=true')" \
  '.ok and .code=="ERR_NONE"'
echo 'Concurrent snapshots isolated their metadata and copied snapshot restored in test mode'
