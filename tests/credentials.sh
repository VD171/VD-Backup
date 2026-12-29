#!/bin/sh
# Run the installed helper on a synthetic CE tree. No UID 0 needed for these tests.
. "$(dirname "$0")/worker-fixture.sh"
secrets="$root/data/misc_ce/0/vdbackup"
mkdir -p "$state/creds" "$state/keys" "$secrets/creds"
cat >> "$scripts/common.sh" <<'SH'
getprop() { [ "$1" != sys.user.0.ce_available ] || echo "${UNLOCKED:-true}"; }
base64() {
  command base64 "$@" || return 1
  # The transform may write a syntactically complete prefix before failure.
  case "${FAIL_CREDENTIAL:-}:${1:-}" in encode:|decode:-d) return 1 ;; esac
}
cp() {
  if [ "${FAIL_CREDENTIAL:-}" = copy ]; then echo partial > "$2"; return 1; fi
  command cp "$@"
}
chown() { [ "${FAIL_CREDENTIAL:-}" != owner ]; }
stat() {
  if [ "$1 $2" = '-c %u:%g:%a' ]; then
    shift 2; command stat -c '0:0:%a' "$@"
  else command stat "$@"; fi
}
SH
api() { printf '%s' "$2" | "$scripts/helper.sh" "$1" --stdin; }
check() {
  response=$(api "$1" "$2")
  printf '%s' "$response" | jq -e "$3" >/dev/null || { echo "$1 failed: $response"; exit 1; }
}

# An interrupted upgrade may have created .init despite uncopied credentials.
touch "$secrets/.init"
echo sample > "$state/creds/secret"
echo key > "$state/keys/key"
echo 'rclone-config' > "$state/rclone.conf"
echo '{"id":"legacy","type":"restic","repo":"https://test_user:private%2Fvalue%E5%AF%86@example.test/repo"}' > "$state/dests/legacy.json"
echo '{"id":"pending","type":"restic","repo":"https://example.test/repo?token=private"}' > "$state/dests/pending.json"
echo 'older' > "$secrets/creds/pass.global"
UNLOCKED=false check pass-set-global '{"password":"new"}' '.code=="ERR_LOCKED"'
UNLOCKED=false check dests-list '{}' '(.dests|tostring|test("test_user|private")|not)'
FAIL_CREDENTIAL=copy check pass-set-global '{"password":"new"}' '.code=="ERR_CREDENTIAL_WRITE"'
test ! -e "$secrets/.init"
test "$(cat "$state/creds/secret")" = sample
test "$(cat "$secrets/creds/pass.global")" = older
echo different > "$secrets/rclone.conf"
check pass-set-global '{"password":"new"}' '.code=="ERR_CREDENTIAL_WRITE"'
test "$(cat "$state/rclone.conf")" = rclone-config
test "$(cat "$secrets/rclone.conf")" = different
test ! -e "$secrets/.init"
mv "$secrets/rclone.conf" "$root/retry"
# An unsupported legacy URL must stay unpublished. Each retry keeps the same
# byte-for-byte recovery copy in CE until the old descriptor can be corrected.
for try in 1 2; do
  check pass-set-global '{"password":"new"}' '.code=="ERR_CREDENTIAL_WRITE"'
  test ! -e "$secrets/.init"
  set -- "$secrets/creds/pending.json.legacy."*
  test "$#" = 1
  cmp "$state/dests/pending.json" "$1"
done
mv "$state/dests/pending.json" "$root/pending.json"
check pass-set-global '{"password":"päss  密码 \\ end"}' '.ok and .set'
test "$(cat "$secrets/.init")" = v3
test ! -e "$state/rclone.conf"
test ! -e "$state/creds" && test ! -e "$state/keys"
test "$(cat "$secrets/keys/key")" = key
test "$(cat "$secrets/creds/secret")" = sample
test "$(cat "$secrets/creds/pass.global")" = 'päss  密码 \ end'
test "$(stat -c %a "$secrets/creds/pass.global")" = 600
test "$(stat -c %a "$secrets/rclone.conf")" = 600
test "$(stat -c %a "$secrets/creds")" = 700
lock="$state/.config.$(cat /proc/sys/kernel/random/boot_id).lock"
mkdir "$lock"
check pass-set-global '{"password":"wrong"}' '.code=="ERR_CREDENTIAL_WRITE"' 2>/dev/null
check config-set '{"language":"en"}' '.code=="ERR_CONFIG_WRITE"' 2>/dev/null
rmdir "$lock"
check config-set '{"language":"zh"}' '.ok and .saved'
FAIL_CREDENTIAL=decode check config-set '{"language":"error"}' '.code=="ERR_INVALID_ARGS"'
FAIL_CREDENTIAL=decode check dest-add '{"id":"broken","type":"restic","repo":"https://example.test/repo","password":"invalid"}' '.code=="ERR_INVALID_ARGS"'
test ! -e "$state/dests/broken.json"
FAIL_CREDENTIAL=decode "$scripts/worker.sh" config-export op-decode "$(b64 '{"password":"example"}')" >"$logs/op-decode.out" 2>&1 || :
jq -e '.done and .code=="ERR_INVALID_ARGS"' "$logs/progress-op-decode.json" >/dev/null
check config-set '{"language":"error","password":"private"}' '.code=="ERR_CONFIG_WRITE"'
FAIL_CREDENTIAL=owner check config-set '{"language":"error"}' '.code=="ERR_CONFIG_WRITE"'
check config-get '{}' '.language=="zh" and .format_version==1 and (has("password")|not)'
FAIL_CREDENTIAL=owner check pass-set-global '{"password":"wrong"}' '.code=="ERR_CREDENTIAL_WRITE"'
check pass-set-global '{"password":null}' '.code=="ERR_INVALID_ARGS"'
check pass-set-global '{"password":"line\nbreak"}' '.code=="ERR_INVALID_ARGS"'
FAIL_CREDENTIAL=encode check pass-set-global '{"password":""}' '.code=="ERR_INVALID_ARGS"'
FAIL_CREDENTIAL=decode check pass-set-global '{"password":""}' '.code=="ERR_INVALID_ARGS"'
test "$(cat "$secrets/creds/pass.global")" = 'päss  密码 \ end'
# Simulate a killed import after replacing creds and moving config.json
# aside. The very next credential operation must recover the old pair.
for dir in "$state" "$secrets"; do
  mkdir -p "$dir/.config-import/old" "$dir/.config-import/discard"
done
mv "$state/config.json" "$state/.config-import/old/"
mv "$secrets/creds" "$secrets/.config-import/old/"
mkdir -m 700 "$secrets/creds"
echo wrong > "$secrets/creds/pass.global"
touch "$state/.config-pending"
check pass-set-app '{"package":"com.example.app","password":"demo"}' '.ok and .set'
FAIL_CREDENTIAL=decode check pass-set-app '{"package":"com.example.app","password":"wrong"}' '.code=="ERR_INVALID_ARGS"'
test ! -e "$state/.config-pending"
test "$(cat "$secrets/creds/pass.global")" = 'päss  密码 \ end'
test "$(cat "$secrets/creds/pass.app.com.example.app")" = demo
check config-get '{}' '.language=="zh"'
check pass-set-global '{"password":""}' '.ok and (.set==false)'
test ! -e "$secrets/creds/pass.global"
echo 'CE credential migration retry, locked state, conflicting files, atomic passphrase replacement passed'

# Legacy descriptor backup lives in CE. Public descriptors and list output
# omit the entire login, including the username and internal file handles.
grep -q test_user "$secrets/creds/legacy.json.legacy."*
check dest-add '{"id":"cloud","type":"restic","repo":"https://test_user:private%2Fvalue%E5%AF%86@example.test/repo","password":"repo-password"}' '.ok'
check dests-list '{}' '(.dests|length)==2 and all(.dests[]; .repo=="rest:https://example.test/repo" and (has("login_file") or has("pass_file") or has("password")|not))'
! grep -REq 'test_user|private|repo-password' "$state"
echo repo-password > "$secrets/creds/legacy.pass"
cat > "$bin/restic" <<'SH'
#!/bin/sh
set -eu
[ "$1 $2 $3" = '-r rest:https://example.test/repo snapshots' ]
[ "$RESTIC_REST_USERNAME" = test_user ]
[ "$RESTIC_REST_PASSWORD" = private/value密 ]
[ "$(cat "$RESTIC_PASSWORD_FILE")" = repo-password ]
echo '[]'
SH
chmod +x "$bin/restic"
for id in legacy cloud; do
  check dest-test "{\"id\":\"$id\"}" '.ok and .reachable'
  check snapshot-list "{\"dest\":\"$id\"}" '.ok and .backups==[]'
done
before=$(ls -A "$secrets/creds")
FAIL_CREDENTIAL=owner check dest-add '{"id":"cloud","type":"restic","repo":"https://different.test/new","password":"wrong"}' '.code=="ERR_CREDENTIAL_WRITE"'
check dest-add '{"id":"cloud","type":"restic","repo":"https://name:pass@different.test/new","password":"bad\nvalue"}' '.code=="ERR_CREDENTIAL_WRITE"'
test "$before" = "$(ls -A "$secrets/creds")"
check dest-test '{"id":"cloud"}' '.ok and .reachable'
sed -i 's/example.test/other.test/' "$state/dests/cloud.json"
check dest-test '{"id":"cloud"}' '.code=="ERR_CREDENTIAL_WRITE"'
echo 'Restic login separation, CE backup, redacted list, URL binding and runtime credentials passed'

# Exercise real rclone locally with a dummy destination; no remote I/O.
if command -v rclone >/dev/null 2>&1; then
  REAL_RCLONE="$(command -v rclone)"; export REAL_RCLONE
  cat > "$bin/rclone" <<'RC'
#!/bin/sh
case "$*" in *private-pass*|*private-user*|*access_token*) exit 93 ;; esac
exec "$REAL_RCLONE" "$@"
RC
  chmod +x "$bin/rclone"
  printf '[existing]\ntype = local\n' > "$secrets/rclone.conf"
  check remote-add '{"name":"cloud","backend":"webdav","params":{"url":"https://example.invalid","user":"private-user","pass":"private-pass"}}' '.ok'
  test "$(stat -c %a "$secrets/rclone.conf")" = 600
  ! grep -Fq private-pass "$secrets/rclone.conf"
  "$REAL_RCLONE" --config "$secrets/rclone.conf" config dump |
    jq -e '.existing.type=="local" and .cloud.user=="private-user" and (.cloud.pass|length)>0' >/dev/null
  cp "$secrets/rclone.conf" "$root/checked.conf"
  FAIL_CREDENTIAL=owner check remote-add '{"name":"cloud","backend":"webdav","params":{"pass":"new"}}' '.code=="ERR_REMOTE_ADD"'
  check remote-add '{"name":"cloud","backend":"webdav","params":{"user":"x\ny"}}' '.code=="ERR_REMOTE_ADD"'
  cmp "$root/checked.conf" "$secrets/rclone.conf"
  check remote-add '{"name":"cloud","backend":"webdav","params":{"url":"https://example.invalid/other","password":"private-pass"}}' '.ok'
  "$REAL_RCLONE" --config "$secrets/rclone.conf" config dump |
    jq -e '.existing.type=="local" and .cloud.url=="https://example.invalid/other" and (.cloud.pass|length)>0' >/dev/null
  test -z "$(find "$secrets" -name '.remote.*')"
  echo 'rclone CE staging, stdin password, replacement and failed update passed'
fi

# The manager-facing dispatcher detaches with only verb, operation ID and
# --stdin. Use a stand-in worker inside this fixture to inspect that contract.
cat > "$scripts/worker.sh" <<'SH_WORKER'
#!/bin/sh
[ "$#" = 3 ] && [ "$1" = restore-batch ] && [ "$3" = --stdin ] || exit 1
base64 -d | jq -e '.batch_password=="demo" and .refs==["a","b"]' >/dev/null &&
  touch "$TEST_DETACHED"
SH_WORKER
export TEST_DETACHED="$root/detached"
check restore-batch '{"batch_password":"demo","refs":["a","b"]}' '.ok and .opid'
for i in 1 2 3 4 5 6 7 8 9 10; do
  [ ! -e "$TEST_DETACHED" ] || break
  sleep 0.2
done
test -e "$TEST_DETACHED"
echo 'Detached worker receives private request over stdin passed'
