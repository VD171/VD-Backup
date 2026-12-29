#!/bin/sh
# Snapshot failure paths, including the exported, shareable diagnostic.
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
secrets="$root/data/misc_ce/0/vdbackup"
mkdir -p "$secrets/creds" "$root/data/user/0/com.other.app"
printf 'private-password\n' > "$secrets/creds/snap.pass"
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
cat > "$bin/restic" <<'MOCK'
#!/bin/sh
[ "$RESTIC_READ_CONCURRENCY" = 1 ] &&
  [ "$(stat -c %a "$TMPDIR")" = 700 ] || exit 99
case "$2" in
  rest:*|rclone:*)
    [ "$4 $5 $6" = "-o ${2%%:*}.connections=5 --pack-size=8" ] || exit 99 ;;
  *) case " $* " in *' --pack-size='*|*'.connections='*) exit 99 ;; esac ;;
esac
stage="$3"
case " $* " in
  *' --retry-lock'*|*' --remove-all '*) exit 99 ;;
  *' --no-lock '*)
    case "$3: $* " in cat:*' config '*) stage=cat-config-unlocked ;; *) exit 99 ;; esac ;;
esac
echo "$stage" >> "$TRACE"
case "$stage:$CASE" in
  unlock:init|cat:init|cat-config-unlocked:init) echo 'Fatal: repository does not exist' >&2; exit 10 ;;
  init:init) echo 'Fatal: init refused' >&2; exit 1 ;;
  cat:lock|cat:legacyLock)
    echo 'Fatal: repository is already locked exclusively' >&2
    [ "$CASE" != legacyLock ] || exit 1
    exit 11 ;;
  cat:*|cat-config-unlocked:*)
    case " $* " in *' config '*) : ;; *) exit 99 ;; esac
    printf '{"id":"%064d"}\n' 1 ;;
  backup:unlockWarn)
    echo 'error while unlocking: Remove(<lock/abc123>) returned HTTP/1.1 502 Bad Gateway' >&2
    echo 'other successful backup output on stderr' >&2 ;;
  backup:midLock)
    case "$*" in
      *com.other.app*) echo 'Fatal: repository is already locked exclusively' >&2; exit 11 ;;
    esac ;;
  backup:batch)
    case "$*" in *com.other.app*) exit 0 ;; esac
    echo 'error: open /data/user/0/com.example.fixture/files/private note: permission denied' >&2
    echo 'error: open /data/media/0/Android/data/com.example.fixture/cache/temp: permission denied' >&2
    echo 'error: open /data/user_de/0/com.example.fixture/code_cache/temp: permission denied' >&2
    echo 'Warning: at least one source file could not be read' >&2
    exit 3 ;;
  backup:remote)
    echo 'Fatal: upload failed: HTTP/1.1 413 Request Entity Too Large' >&2
    echo 'error: write /tmp/restic-temp-pack-1234: file too large' >&2
    echo 'error: io: read/write on closed pipe' >&2
    echo 'error: I/O error' >&2
    echo 'Post "https://demo:private-login@remote.test/hidden?token=private-token": connection reset by peer' >&2
    echo 'Authorization: Bearer private-auth' >&2
    echo '{"access_token":"private-token"}' >&2
    echo "$2 $(cat "$RESTIC_PASSWORD_FILE")" >&2
    exit 1 ;;
  backup:long)
    echo 'error: first read error' >&2
    head -c 32768 /dev/zero | tr '\000' x >&2
    echo 'Fatal: final upload error' >&2
    exit 1 ;;
  backup:empty) exit 137 ;;
  check:check) echo 'pack check failed on stdout'; exit 1 ;;
esac
exit 0
MOCK
chmod +x "$bin/restic"
export CASE TRACE="$root/trace"
args=$(jq -cn --arg p "$pkg" '{package:$p,items:["data"],mode:"snapshot",dest:"snap"}')
run() {
  CASE=$1; id="op-$1"; : > "$TRACE"
  "$scripts/worker.sh" "$2" "$id" "$(b64 "$3")" > "$logs/$id.out" 2>&1 || :
  jq -e --arg code "$4" '.done and .code==$code' "$logs/progress-$id.json" >/dev/null ||
    { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
  test -z "$(find "$state/staging" -name 'restic.*')"
  echo "$id $4"
}
ln -s /bin/true "$bin/rclone"
for repo in rest:https://example.invalid/repo rclone:fixture:repo; do
  jq -nc --arg repo "$repo" '{type:"restic",repo:$repo}' > "$state/dests/snap.json"
  run "${repo%%:*}" backup "$args" ERR_NONE
  test "$(paste -sd ' ' "$TRACE")" = 'cat-config-unlocked unlock cat backup check'
done
echo '{"type":"restic","repo":"/private/repo name"}' > "$state/dests/snap.json"
run batch backup-batch "$(echo "$args" | jq '.packages=[.package,"com.other.app"]')" ERR_BATCH_PARTIAL
test "$(grep -Ec '^(unlock|cat|cat-config-unlocked)$' "$TRACE")" = 3
jq -e '.n==1 and .of==2 and .fails.ERR_RESTIC==1 and .failed[0].index==1' "$logs/progress-op-batch.json" >/dev/null
test "$(stat -c %a "$logs/op-batch.restic.jsonl")" = 600
jq -e --arg p "$pkg" '.stage=="backup" and .rc==3 and .batch_index==1 and .package==$p and
  (.restic_error|contains("/files/private note: permission denied"))' "$logs/op-batch.restic.jsonl" >/dev/null
run lock backup "$args" ERR_RESTIC_LOCKED
test "$(paste -sd ' ' "$TRACE")" = 'cat-config-unlocked unlock cat'
run legacyLock backup-batch "$(echo "$args" | jq '.packages=[.package,"com.other.app"]')" ERR_RESTIC_LOCKED
test "$(paste -sd ' ' "$TRACE")" = 'cat-config-unlocked unlock cat'
jq -e '.n==0 and .of==2 and .unprocessed==2 and .fails=={} and .failed==[]' "$logs/progress-op-legacyLock.json" >/dev/null
run midLock backup-batch "$(echo "$args" | jq '.packages=[.package,"com.other.app",.package]')" ERR_RESTIC_LOCKED
test "$(grep -c '^backup$' "$TRACE")" = 2
jq -e '.n==1 and .of==3 and .unprocessed==1 and .fails.ERR_RESTIC_LOCKED==1 and .failed[0].index==2' \
  "$logs/progress-op-midLock.json" >/dev/null
chmod 755 "$state/snapshot-locks"
run mutexError backup-batch "$(echo "$args" | jq '.packages=[.package]')" ERR_SNAPSHOT_MUTEX
test ! -s "$TRACE"
jq -e '.n==0 and .of==1 and .unprocessed==1' "$logs/progress-op-mutexError.json" >/dev/null
chmod 700 "$state/snapshot-locks"
run init backup "$args" ERR_RESTIC
run empty backup "$args" ERR_RESTIC
run remote backup "$args" ERR_RESTIC
jq -e '.restic_error | contains("HTTP/1.1 413 Request Entity Too Large") and contains("/tmp/restic-temp-pack-1234")' \
  "$logs/op-remote.restic.jsonl" >/dev/null
run long backup "$args" ERR_RESTIC
jq -e '.restic_error | length<17000 and contains("[truncated]")' "$logs/op-long.restic.jsonl" >/dev/null
run check backup "$args" ERR_VERIFY
echo '{"verify":false}' > "$state/config.json"
run checkOff backup "$args" ERR_NONE
if grep -q '^check$' "$TRACE"; then exit 1; fi
run unlockWarn backup "$args" ERR_NONE
jq -se 'length==1 and .[0].code=="WARN_RESTIC_UNLOCK" and .[0].stage=="backup" and .[0].rc==0 and
  (.[0].restic_error | startswith("error while unlocking:") and contains("HTTP/1.1 502 Bad Gateway") and
    (contains("other successful backup output")|not))' "$logs/op-unlockWarn.restic.jsonl" >/dev/null
# Log export includes only the ten most recent progress files.
touch "$logs/progress-op-batch.json"
report=$(helper log-export '{}' | jq -er 'select(.ok).path')
grep '^progress-op-batch.json: ' "$report" | cut -d' ' -f2- |
  jq -e '.failed==[{code:"ERR_RESTIC",index:1}]' >/dev/null
grep '^{' "$report" | jq -se '
  any(.[]; .opid=="op-batch" and .rc==3 and .reason=="incomplete_snapshot" and .batch_index==1 and
    (.restic_error|contains("[path]: permission denied") and contains("[external cache]") and contains("[app cache]") and
      contains("Warning: at least one source file could not be read"))) and
  any(.[]; .opid=="op-lock" and .stage=="cat" and .rc==11 and .restic_error=="Fatal: repository is already locked exclusively") and
  any(.[]; .opid=="op-legacyLock" and .stage=="cat" and .rc==1 and (has("batch_index")|not)) and
  any(.[]; .opid=="op-midLock" and .stage=="backup" and .rc==11 and .batch_index==2) and
  any(.[]; .opid=="op-unlockWarn" and .stage=="backup" and .rc==0 and .code=="WARN_RESTIC_UNLOCK") and
  any(.[]; .stage=="init" and .rc==1 and .restic_error=="Fatal: init refused") and
  any(.[]; .stage=="check" and .code=="ERR_VERIFY" and .restic_error=="pack check failed on stdout") and
  any(.[]; .stage=="backup" and .rc==137 and .restic_error=="[no output]") and
  any(.[]; .opid=="op-long" and (.restic_error|contains("first read error") and contains("final upload error"))) and
  any(.[]; .opid=="op-remote" and (.restic_error | contains("HTTP/1.1 413 Request Entity Too Large") and
    contains("[temporary pack]: file too large") and contains("read/write on closed pipe") and contains("I/O error")))' >/dev/null ||
  { cat "$report"; exit 1; }
if grep -RE 'private-(password|login|token|auth)' "$logs" "$report" ||
   grep -F -e "$pkg" -e 'private note' -e 'remote.test' -e 'repo name' -e "$root" "$report"; then exit 1; fi
echo 'Snapshot diagnostics, batch failure accounting and export redaction passed'
