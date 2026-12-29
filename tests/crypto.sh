#!/bin/sh
# WORKER_SHELL=mksh sh tests/crypto.sh (also runs with dash and bash)
. "$(dirname "$0")/worker-fixture.sh"
real_age="$(command -v age || :)"; real_script="$(command -v script || :)"

# Exercise the real helper and worker dispatchers, including error propagation.
expect_error() {
  result="$(helper ping '')"
  printf '%s' "$result" | jq -e --arg code "$1" \
    '.ok and (.crypto_ok == false) and .crypto_code == $code' >/dev/null || { echo "Expected $1, got $result"; exit 1; }
}
check_backup() { # <description> <options> <code>
  id="op-test-$1"
  args="$(jq -nc --arg p "$pkg" --argjson opt "$2" '{package:$p,items:["data"],compression:"gzip"} + $opt')"
  "$scripts/worker.sh" backup "$id" "$(b64 "$args")" >"$logs/$id.out" 2>&1 || :
  jq -e --arg code "$3" '.done and .code==$code and .ok==($code=="ERR_NONE")' \
    "$logs/progress-$id.json" >/dev/null || { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
}
check_probe() {
  check_backup "$FAIL" '{"encrypt_data":true,"password":"marker-password"}' "$1"
}

expect_error ERR_CRYPTO_MISSING
cat > "$bin/age" <<'MOCK'
#!/bin/sh
case "$FAIL" in
  link) echo 'CANNOT LINK EXECUTABLE age: private-marker' >&2; exit 1 ;;
  hang) exec sleep 15 ;;
esac
echo v1
MOCK
cat > "$bin/script" <<'MOCK'
#!/bin/sh
case "$FAIL" in
  shell) echo "script: failed to execute shell: Permission denied" >&2; exit 1 ;;
  hungpty) exec sleep 15 ;;
  pty) echo 'script: failed to create pseudo-terminal: Permission denied' >&2; exit 1 ;;
  exec) exit 126 ;;
  abi) echo 'Invalid ELF image for this architecture' >&2; exit 255 ;;
  enoexec) echo 'script: 1: Syntax error: "(" unexpected' >&2; exit 2 ;;
  lib) echo 'error while loading shared libraries: private-marker' >&2; exit 127 ;;
esac
[ -n "$AGE_MODE" ] || exit 0
echo "$AGE_MODE" >> "$CALLS"
case "$FAIL" in
  latepty) echo "age: failed to read passphrase: /dev/tty" >&2; exit 1 ;;
  prompt) echo 'age: failed to read passphrase: private-marker' >&2; exit 1 ;;
  confirm) echo "age: error: passphrases didn't match" >&2; exit 1 ;;
  latetimeout) exit 124 ;;
  write) echo 'no space left on device' >&2; exit 1 ;;
  empty) exit 0 ;;
  mismatch) echo 'mismatch' > "$AGE_OUT"; exit 0 ;;
esac
if [ "$AGE_MODE" = -p ]; then sed 's/^/sealed:/' "$AGE_IN" > "$AGE_OUT"
else sed 's/^sealed://' "$AGE_IN" > "$AGE_OUT"; fi
MOCK
CALLS="$root/calls"; export CALLS FAIL
expect_error ERR_CRYPTO_EXEC
chmod +x "$bin/age"
expect_error ERR_CRYPTO_EXEC
chmod +x "$bin/script"
for tool in age script; do
  mv "$bin/$tool" "$bin/$tool.saved"
  expect_error ERR_CRYPTO_MISSING
  : > "$bin/$tool"
  chmod +x "$bin/$tool"
  expect_error ERR_CRYPTO_EXEC
  mv "$bin/$tool.saved" "$bin/$tool"
done
FAIL='exec'; expect_error ERR_CRYPTO_EXEC
FAIL=abi; expect_error ERR_CRYPTO_EXEC
FAIL=enoexec; expect_error ERR_CRYPTO_EXEC
FAIL='link'; expect_error ERR_CRYPTO_LINK
FAIL=lib; expect_error ERR_CRYPTO_LINK
FAIL=shell; expect_error ERR_CRYPTO_EXEC
FAIL=pty; expect_error ERR_CRYPTO_PTY
FAIL=hang; expect_error ERR_CRYPTO_TIMEOUT
FAIL=hungpty; expect_error ERR_CRYPTO_TIMEOUT
FAIL=prompt
helper ping '' | jq -e '.crypto_ok and .crypto_code == "ERR_NONE"' >/dev/null
[ ! -e "$CALLS" ] # Startup must not run the expensive password probe.
FAIL='link'
for toggle in encrypt_data encrypt_apk; do
  check_backup "$toggle-link" "{\"$toggle\":true,\"password\":\"marker-password\"}" ERR_CRYPTO_LINK
  check_backup "$toggle-pass" "{\"$toggle\":true}" ERR_CRYPTO_PASS
done
# A literal string is a user-supplied passphrase, JSON null is missing.
check_backup null-string '{"encrypt_data":true,"password":"null"}' ERR_CRYPTO_LINK
check_backup null-value '{"encrypt_data":true,"password":null}' ERR_CRYPTO_PASS
FAIL=latepty; check_probe ERR_CRYPTO_PTY
FAIL=prompt; check_probe ERR_CRYPTO_PROMPT
FAIL=confirm; check_probe ERR_CRYPTO_PROMPT
FAIL=latetimeout; check_probe ERR_CRYPTO_TIMEOUT
FAIL='write'; check_probe ERR_CRYPTO_WRITE
FAIL=empty; check_probe ERR_CRYPTO_WRITE
FAIL=mismatch; check_probe ERR_CRYPTO_CHECK
# Mock success, then reuse the cached round trip with a changed runtime condition.
FAIL=ok
check_backup cache '{"encrypt_apk":true,"password":"marker-password"}' ERR_NONE
n="$(wc -l < "$CALLS")"
FAIL=prompt
check_backup cached '{"encrypt_apk":true,"password":"marker-password"}' ERR_NONE
[ "$n" = "$(wc -l < "$CALLS")" ]
echo '# changed' >> "$bin/script"
check_backup changed '{"encrypt_apk":true,"password":"marker-password"}' ERR_CRYPTO_PROMPT
[ -z "$(find "$state/staging" -type d -name 'crypto.*')" ]
jq -se '[.[]|select(.op=="crypto_available")]|length>0 and all(.[]; .opid and .stage and .code and (.rc|type=="number"))' "$logs/audit.jsonl" >/dev/null
echo 'Crypto error classes, helper ping, worker toggles and cache passed'

if [ -n "$real_age" ] && [ -n "$real_script" ] && command -v zstd >/dev/null; then
  # Supply a disposable APK and real age/PTY tools. Check the same paths the
  # app uses to seal a backup and reveal the encrypted manifest on demand.
  rm -f "$bin/age" "$bin/script"
  ln -s "$real_age" "$bin/age"; ln -s "$real_script" "$bin/script"
  printf 'fixture apk\n' > "$root/base.apk"
  cat >> "$scripts/common.sh" <<'SH'
fw() { if [ "$1 $2 $3 $4" = "pm path --user 0" ]; then echo "package:$MODDIR/base.apk"; fi; }
SH
  cat > "$bin/app_process" <<'SH'
#!/bin/sh
[ "$4" = apk-info ] && [ "$6" = 0 ] || exit 1
printf '{"ok":true,"package":"com.example.fixture","versionCode":1,"signers":"%064d","count":1,"paths":["%s/base.apk"]}\n' 0 "${0%/bin/*}"
SH
  chmod +x "$bin/app_process"
  mv "$backups/$pkg" "$root/cache-backups"
  check_backup encrypted '{"items":["apk","data"],"encrypt_data":true,"encrypt_apk":true,"password":"marker-password"}' ERR_NONE
  set -- "$backups/$pkg/"*; dir="$1"
  jq -e '.encrypted' "$dir/manifest.json" >/dev/null
  helper backup-info "{\"ref\":\"$dir\",\"password\":\"wrong\"}" | jq -e '.code=="ERR_CRYPTO_PASS"' >/dev/null
  helper backup-info "{\"ref\":\"$dir\",\"password\":\"marker-password\"}" |
    jq -e '.ok and .encrypted and .unlocked and .items[0].archive=="data.tar.gz.age" and .package.apk.files==["base.apk.zst.age"]' >/dev/null
  [ -z "$(find "$state/staging" -name 'reveal.*')" ]
  decrypt() {
    # shellcheck disable=SC2016 # AGE_IN and AGE_OUT expand under script.
    printf 'marker-password\n' | SHELL=/bin/sh AGE_IN="$dir/$1" AGE_OUT="$root/$2" \
      timeout 15 "$real_script" -qec 'exec age -d -o "$AGE_OUT" "$AGE_IN"' /dev/null >/dev/null 2>&1
  }
  decrypt data.tar.gz.age data.tar.gz
  tar -xOzf "$root/data.tar.gz" "$pkg/input" | cmp - "$src/input"
  decrypt base.apk.zst.age apk.zst
  zstd -qdc "$root/apk.zst" | cmp - "$root/base.apk"
  echo 'Real age + script: encrypted data and APK, byte checks, manifest reveal and wrong passphrase passed'
else echo 'Skipping real PTY tests (requires age, util-linux script and zstd)'; fi

if grep -ERq 'private-marker|marker-password|vd-probe' "$logs"; then echo 'Unexpected probe data in logs'; exit 1; fi
echo 'Redaction passed'
