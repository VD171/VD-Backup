#!/bin/sh
. "$(dirname "$0")/worker-fixture.sh"
# Actual worker in an isolated CE sandbox. The PTY substitute can return a
# prefix and a failing exit status, even with nonempty output.
echo 'ce_ready() { return 0; }' >> "$scripts/secrets.sh"
sed -i "s/0:0/$(id -u):$(id -g)/g" "$scripts/secrets.sh"
secrets="$root/data/misc_ce/0/vdbackup"
mkdir -p "$state/jobs" "$secrets/creds" "$secrets/keys"
echo '{"language":"zh"}' > "$state/config.json"
echo '{"id":"daily"}' > "$state/jobs/daily.json"
echo '{"id":"cloud","type":"restic","repo":"https://demo:private@example.test/repo","password":"repo-password"}' > "$state/dests/cloud.json"
echo 'old-key' > "$secrets/keys/age.key"
echo 'private' > "$secrets/creds/pass.global"
cat > "$bin/age" <<'MOCK'
#!/bin/sh
echo v1
MOCK
cat > "$bin/script" <<'MOCK'
#!/bin/sh
[ -n "$AGE_MODE" ] || exit 0
cp "$AGE_IN" "$AGE_OUT" || exit 1
if [ "$AGE_MODE" = -d ] && [ "${BROKEN:-}" = yes ]; then exit 1; fi
MOCK
cat > "$bin/mv" <<'MOCK'
#!/bin/sh
case "${BREAK_RENAME:-}:$*" in yes:*'/.config-import/new/jobs '*) exit 1 ;; esac
exec /bin/mv "$@"
MOCK
chmod +x "$bin/age" "$bin/script" "$bin/mv"
run() {
  args="$(jq -nc --arg ref "${out:-}" '{password:"example",ref:$ref}')"
  "$scripts/worker.sh" "$1" "op-$2" "$(b64 "$args")" >"$logs/$2.out" 2>&1 || :
  jq -e --arg c "$3" '.done and .code==$c' "$logs/progress-op-$2.json" >/dev/null ||
    { cat "$logs/$2.out" "$logs/progress-op-$2.json"; exit 1; }
}
helper dest-add '{"id":"phone","type":"rclone","remote":"fixture","path":"folder","password":"snapshot-password"}' | jq -e .ok >/dev/null
run config-export create ERR_NONE
out=$(jq -r .path "$logs/progress-op-create.json")
test -s "$out"
rm "$state/dests/phone.json" "$secrets/creds/phone.pass."*
echo '{"language":"en","custom":true}' > "$state/config.json"
echo 'current-key' > "$secrets/keys/age.key"
BROKEN=yes run config-import prefix ERR_CRYPTO_PASS
BREAK_RENAME=yes run config-import rollback ERR_RESTORE
grep -q '"en"' "$state/config.json"
test "$(cat "$secrets/keys/age.key")" = current-key
test ! -e "$state/.config-pending"
run config-import success ERR_NONE
helper dests-list '{}' | jq -e '.dests[] | select(.id=="phone") | .snapshot_ready' >/dev/null
test "$(cat "$secrets/creds/$(jq -r .pass_file "$state/dests/phone.json")")" = snapshot-password
jq -e '.custom and .language=="zh"' "$state/config.json" >/dev/null
descriptor="$state/dests/cloud.json"
jq -e '.repo=="rest:https://example.test/repo" and .login_file and .pass_file' "$descriptor" >/dev/null
test "$(cat "$secrets/creds/$(jq -r .pass_file "$descriptor")")" = repo-password
test "$(cat "$secrets/keys/age.key")" = old-key
test "$(stat -c %a "$secrets/keys/age.key")" = 600
rm "$state/config.json"
run config-import missing ERR_NONE
jq -e '.format_version==1 and .language=="zh"' "$state/config.json" >/dev/null
cp "$state/config.json" "$root/before"
echo 'Checked export, failed decrypt, transactional rollback and merge passed'
mkdir "$root/bad"
echo '{"language":"corrupt"}' > "$root/bad/config.json"
ln -s "$state" "$root/bad/jobs"
tar -C "$root/bad" -cf - config.json jobs | zstd -q > "$out"
run config-import link ERR_RESTORE
echo '[]' > "$root/bad/config.json"
tar -C "$root/bad" -cf - config.json | zstd -q > "$out"
run config-import shape ERR_RESTORE
echo '{"language":"corrupt"}' > "$root/bad/config.json"
mkdir "$root/bad/dests"
echo '{"id":"local","type":"local","path":"/data/adb"}' > "$root/bad/dests/local.json"
tar -C "$root/bad" -cf - config.json dests | zstd -q > "$out"
run config-import invalid-path ERR_RESTORE
rm "$root/bad/dests/local.json"
cp "$descriptor" "$root/bad/dests/cloud.json"
tar -C "$root/bad" -cf - config.json dests | zstd -q > "$out"
run config-import missing-credentials ERR_RESTORE
cmp "$descriptor" "$root/bad/dests/cloud.json"
rm "$root/bad/dests/cloud.json"
cp "$state/dests/phone.json" "$root/bad/dests/phone.json"
tar -C "$root/bad" -cf - config.json dests | zstd -q > "$out"
run config-import missing-rclone-credentials ERR_RESTORE
cmp "$state/config.json" "$root/before"
if command -v age >/dev/null && command -v script >/dev/null; then
  ln -sf "$(command -v age)" "$bin/age"
  ln -sf "$(command -v script)" "$bin/script"
  run config-export encrypted ERR_NONE
  out=$(jq -r .path "$logs/progress-op-encrypted.json")
  test "$(head -n 1 "$out")" = age-encryption.org/v1
  echo changed > "$secrets/creds/pass.global"
  run config-import decrypted ERR_NONE
  test "$(cat "$secrets/creds/pass.global")" = private
  echo 'Real age and PTY encrypted settings round trip passed'
fi
test -z "$(find "$secrets" -name '.transfer.*')"
# A failed encryption can neither remove nor truncate a pre-existing file.
. "$scripts/payload.sh"
PW=test; STAGING="$state/staging"; OPID=op-enc
echo retained > "$root/prior"
if echo replacement | enc_age "$root/prior"; then exit 1; fi
test "$(cat "$root/prior")" = retained
echo 'Unsafe settings, malformed config and existing ciphertext guards passed'
