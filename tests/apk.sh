#!/bin/sh
# Exercise a complete application backup and the PackageInstaller flow on an
# isolated tree. Android is simulated, while tar, jq, zstd and SHA-256 are real.
. "$(dirname "$0")/worker-fixture.sh"
command -v zstd >/dev/null || { echo 'SKIP APK fixture needs zstd'; exit 0; }
printf 'base exact bytes\n' > "$root/base.apk"
printf 'split exact bytes\n' > "$root/split.en.apk"
printf 'second split\n' > "$root/split.fr.apk"
mkdir -p "$root/etc"
touch "$root/etc/vdbackup_helper.dex"
cat >> "$scripts/common.sh" <<'MOCK'
fw() {
  printf '%s\n' "$*" >> "$MODDIR/framework.log"
  case "$1 $2" in
    'pm path')
      [ "$3 $4 $5" = '--user 0 com.example.fixture' ] || return 1
      # Simulate a ROM where system_server may write to a pipe but not a private file.
      [ ! -f /proc/self/fd/1 ] || return 13
      case "${TEST_PM:-}" in
        pm_empty) return 0 ;;
        denied) echo "Permission denied: private-marker $5" >&2; return 13 ;;
        reordered)
          echo "Warning: private-marker" >&2
          printf 'package:%s/base.apk\r\n\r\npackage:%s/split.fr.apk\r\npackage:%s/split.en.apk\r\n' \
            "$MODDIR" "$MODDIR" "$MODDIR"; return 0 ;;
        wrong_base) printf 'package:%s/split.en.apk\npackage:%s/base.apk\n' "$MODDIR" "$MODDIR"; return 0 ;;
      esac
      [ "${TEST_PM:-}" = no_base ] || echo "package:$MODDIR/base.apk"
      case "${TEST_PM:-}" in
        no_split) ;;
        wrong_split) echo "package:$MODDIR/split.fr.apk" ;;
        duplicate) echo "package:$MODDIR/base.apk" ;;
        *) echo "package:$MODDIR/split.en.apk" ;;
      esac
      if [ "${TEST_PM:-}" = pm_error ]; then
        echo "private-marker $MODDIR $5" >&2; return 17
      fi
      return 0 ;;
    'pm install-create')
      [ "$3" != --help ] || return 0
      if [ "${TEST_PM:-}" = create ]; then echo Failure; return 1; fi
      echo 'Success: created install session [21]' ;;
    'pm install-write')
      [ "$3" = 21 ] && cmp -s "$MODDIR/$4" "$5" || return 1
      if [ "${TEST_PM:-}" = write ]; then echo Failure; else echo Success; fi ;;
    'pm install-commit')
      [ "$3" = 21 ] || return 1
      if [ "${TEST_PM:-}" = commit ]; then echo Failure; return 1; fi
      touch "$MODDIR/committed"; echo Success ;;
  esac
}
# Model the UID of the installed app even when the fixture is run by root.
stat() {
  case "$1 $2 $3" in
    "-c %u $MODDIR/data/user/0/com.example.fixture"|"-c %u $MODDIR/data/data/com.example.fixture") echo 10003 ;;
    *) command stat "$@" ;;
  esac
}
restorecon() { :; }
chown() { :; }
MOCK
cat > "$bin/app_process" <<'MOCK'
#!/bin/sh
[ "$4" = apk-info ] && [ "$6" = 0 ] || exit 1
root=${0%/bin/*}
vc=11; signer=0
case "$5" in
  archive)
    [ -s "$7/base.apk" ] && [ -s "$7/split.en.apk" ] || exit 1
    [ "${TEST_PM:-}" != wrong_signer ] || signer=1 ;;
  installed)
    [ "$7" = com.example.fixture ] || exit 1
    [ "${TEST_PM:-}" != other_installed ] || signer=1
    if [ "${TEST_PM:-}" = stale ] && [ -e "$root/committed" ]; then vc=10; fi ;;
  *) exit 1 ;;
esac
info=$(printf '{"ok":true,"package":"com.example.fixture","uid":10003,"versionCode":%s,"signers":"%064d","count":2,"paths":["%s/base.apk","%s/split.en.apk"]}\n' "$vc" "$signer" "$root" "$root")
case "${TEST_PM:-}" in
  reordered) echo "$info" | jq -c --arg path "$root/split.fr.apk" '.count=3 | .paths+=[$path]' ;;
  dex_error) echo '{"ok":false,"code":"ERR_DEX","reason":"private-marker","message":"java.lang.SecurityException: private-marker"}' ;;
  stale_dex) echo '{"ok":false,"code":"ERR_UNKNOWN_VERB"}' ;;
  no_signer) echo '{"ok":false,"code":"ERR_DEX","reason":"missing_signer"}' ;;
  wrong_package) echo "$info" | jq -c '.package="com.private.marker"' ;;
  bad_signer) echo "$info" | jq -c '.signers="invalid"' ;;
  changed)
    if [ -f "$root/info-read" ]; then echo "$info" | jq -c '.versionCode+=1'
    else touch "$root/info-read"; echo "$info"; fi ;;
  *) echo "$info" ;;
esac
MOCK
chmod +x "$bin/app_process"
run() {
  id="op-$1"; rm -f "$root/committed"; : > "$root/framework.log"
  "$scripts/worker.sh" "$2" "$id" "$(b64 "$3")" >"$logs/$id.out" 2>&1 || :
  jq -e --arg c "$4" '.done and .code==$c and .ok==($c=="ERR_NONE")' "$logs/progress-$id.json" >/dev/null ||
    { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
  test -z "$(find "$root/data/local/tmp" -mindepth 1)"
  test -z "$(find "$state/staging" -name 'restore.*')"
  echo "$id $4"
}
a=$(jq -nc --arg p "$pkg" '{package:$p,items:["apk"],user:0,compression:"gzip"}')
# Same base and splits in a different order. Persist the framework order.
TEST_PM=reordered run reordered backup "$a" ERR_NONE
set -- "$backups/$pkg/"*
jq -e '.package.apk.files==["base.apk.zst","split.en.apk.zst","split.fr.apk.zst"]' "$1/manifest.json" >/dev/null
zstd -qdc "$1/base.apk.zst" | cmp - "$root/base.apk"
mv "$1" "$root/reordered"

apk_failure() { # mock, stage, reason, optional command exit status
  TEST_PM=$1 run "$1" backup "$a" ERR_BACKUP_APK
  jq -se --arg id "$id" --arg stage "$2" --arg reason "$3" --arg rc "${4:-}" '
    def matches: .opid==$id and .code=="ERR_BACKUP_APK" and .stage==$stage and .reason==$reason and
      .mode=="full" and (.rc|type=="number") and ($rc=="" or (.rc|tostring)==$rc);
    (.[0]|matches) and any(.[1:][]; matches)' "$logs/progress-$id.json" "$logs/audit.jsonl" >/dev/null ||
    { tail -2 "$logs/audit.jsonl"; exit 1; }
}
apk_failure pm_error pm_path command_failed 17
apk_failure denied pm_path permission_denied 13
apk_failure pm_empty pm_path empty
apk_failure no_base apk_sources count_mismatch
apk_failure no_split apk_sources count_mismatch
apk_failure wrong_base apk_sources base_mismatch
apk_failure wrong_split apk_sources paths_mismatch
apk_failure duplicate apk_sources duplicate_path
apk_failure dex_error apk_info dex_error
apk_failure stale_dex apk_info outdated_dex
apk_failure no_signer apk_info missing_signer
apk_failure wrong_package apk_info package_mismatch
apk_failure bad_signer apk_info invalid_signers
apk_failure changed apk_recheck identity_changed
printf '#!/bin/sh\necho "private-marker $*" >&2\nexit 19\n' > "$bin/zstd"
chmod +x "$bin/zstd"
apk_failure compress apk_compress command_failed 19
printf '#!/bin/sh\necho "private-marker No space left on device" >&2\nexit 1\n' > "$bin/zstd"
apk_failure full_disk apk_compress no_space 1
rm "$bin/zstd"
test -z "$(find "$backups/$pkg" -mindepth 1)"

TEST_PM=pm_error run batch backup-batch "$(echo "$a" | jq '.packages=[.package]')" ERR_BATCH_PARTIAL
jq -e --arg pkg "$pkg" '.fails.ERR_BACKUP_APK==1 and .failed[0].pkg==$pkg' "$logs/progress-op-batch.json" >/dev/null
report=$(helper log-export '{"user":0}' | jq -er 'select(.ok).path')
grep '^{' "$report" | jq -se 'any(.[]; .opid=="op-batch" and .stage=="pm_path" and
  .code=="ERR_BACKUP_APK" and .rc==17 and .reason=="command_failed" and .batch_index==1)' >/dev/null
if grep -F -e "$pkg" -e "$root" -e private-marker -e com.private.marker "$report"; then exit 1; fi

# No selected data trees exist. Reject the empty inventory before starting a sync.
ln -s /bin/false "$bin/rsync"
run empty-mirror backup "$(echo "$a" | jq '.mode="mirror"|.items=["obb"]')" ERR_BACKUP_INCOMPLETE

run full backup "$a" ERR_NONE
set -- "$backups/$pkg/"*; dir=$1
jq -e '.package.apk | .files==["base.apk.zst","split.en.apk.zst"] and (.payloads|length)==2 and
  all(.payloads[]; .bytes>0 and (.sha256|length)==64)' "$dir/manifest.json" >/dev/null
r=$(echo "$a" | jq -c --arg d "$dir" '.+{ref:$d,test:true}')
run test restore "$r" ERR_NONE
jq -e '.restore_test and .archives==2' "$logs/progress-op-test.json" >/dev/null
! grep -q 'pm install-' "$root/framework.log"
mv "$dir/split.en.apk.zst" "$root/split"
run missing restore "$r" ERR_INSTALL
run sweep integrity-sweep '{"user":0}' ERR_NONE
jq -e '.checked==1 and .ok==0 and .failed[0].problem=="payload"' "$state/sweep_result.json" >/dev/null
echo truncated > "$dir/split.en.apk.zst"
run damaged restore "$r" ERR_INSTALL
mv "$root/split" "$dir/split.en.apk.zst"
run sweep2 integrity-sweep '{"user":0}' ERR_NONE
jq -e '.checked==1 and .ok==1 and .limited==0' "$state/sweep_result.json" >/dev/null
run mixed backup "$(echo "$a" | jq '.items+=["data"]')" ERR_NONE
for leaf in "$backups/$pkg/"*; do
  if [ "$leaf" != "$dir" ]; then mixed=$leaf; fi
done
echo live > "$src/input"
live=$(echo "$a" | jq -c --arg d "$mixed" '.+{ref:$d,items:["apk","data"]}')
TEST_PM=other_installed run data-test-signer restore "$(echo "$live" | jq '.items=["data"]|.test=true')" ERR_INSTALL
TEST_PM=other_installed run data-live-signer restore "$(echo "$live" | jq '.items=["data"]')" ERR_INSTALL
test "$(cat "$src/input")" = live
for phase in wrong_signer create write commit stale; do
  TEST_PM=$phase run "$phase" restore "$live" ERR_INSTALL
  test "$(cat "$src/input")" = live
  case "$phase" in
    wrong_signer) ! grep -q 'pm install-' "$root/framework.log" ;;
    write|commit) grep -q '^pm install-abandon 21$' "$root/framework.log" ;;
  esac
done
run install restore "$(echo "$r" | jq '.test=false')" ERR_NONE
test "$(grep -c '^pm install-write 21 ' "$root/framework.log")" = 2
test -f "$root/committed"
! grep -q 'pm install-abandon' "$root/framework.log"
test "$(cat "$src/input")" = live
# Old backups have no signer or individual APK hashes. They still go through
# the framework parser, install session and post-install verification.
jq 'del(.package.apk.payloads)' "$dir/manifest.json" > "$dir/new"
mv "$dir/new" "$dir/manifest.json"
sha256sum < "$dir/manifest.json" | cut -d' ' -f1 > "$dir/manifest.json.sha256"
run missing-inventory restore "$r" ERR_BAD_REF
jq 'del(.version,.package.signers,.package.apk.payloads)' "$dir/manifest.json" > "$dir/legacy"
mv "$dir/legacy" "$dir/manifest.json"
sha256sum < "$dir/manifest.json" | cut -d' ' -f1 > "$dir/manifest.json.sha256"
run legacy-test restore "$r" ERR_NONE
run legacy-sweep integrity-sweep '{"user":0}' ERR_NONE
jq -e '.checked==2 and .ok==2 and .limited==1' "$state/sweep_result.json" >/dev/null
run legacy-install restore "$(echo "$r" | jq '.test=false')" ERR_NONE
test -f "$root/committed"
# Restoring data alone never grants permissions, enables services, or installs.
jq 'del(.version,.package.signers,.package.apk.payloads) |
    .permissions += {notification_listeners:["com.other/.Service"],
      accessibility_services:["com.other/.Reader"],doze_whitelisted:true}' "$mixed/manifest.json" > "$mixed/new"
mv "$mixed/new" "$mixed/manifest.json"
sha256sum < "$mixed/manifest.json" | cut -d' ' -f1 > "$mixed/manifest.json.sha256"
run data-only restore "$(echo "$live" | jq '.items=["data"]')" ERR_NONE
test "$(cat "$src/input")" = sample
if grep -Eq 'install-|settings|appops|deviceidle|pm grant|pm revoke' "$root/framework.log"; then
  cat "$root/framework.log"; exit 1
fi

# A custom repository may have spaces and a public /sdcard alias. Check the
# APK inventory there even when the default repository is also populated.
custom="/sdcard/My Backups///"
jq -nc --arg path "$custom" '{type:"local",path:$path}' > "$state/dests/custom.json"
run custom backup "$(echo "$a" | jq '.dest="custom"')" ERR_NONE
set -- "$root/data/media/0/My Backups/vdbackup/$pkg/"*
test -s "$1/split.en.apk.zst"
helper overview '{"user":0}' | jq -e '.ok and .instances==3' >/dev/null
custom_ref=$(helper list-backups '{"user":0}' | jq -er '.backups[].ref | select(startswith("/sdcard/My Backups/vdbackup/"))')
run custom-test restore "$(echo "$r" | jq --arg ref "$custom_ref" '.ref=$ref')" ERR_NONE
run custom-sweep integrity-sweep '{"user":0}' ERR_NONE
jq -e '.checked==3 and .ok==3' "$state/sweep_result.json" >/dev/null
rm "$1/split.en.apk.zst"
run custom-missing integrity-sweep '{"user":0}' ERR_NONE
jq -e --arg v "${1##*/}" '.checked==3 and .ok==2 and (.failed|length)==1 and
  .failed[0].backup==$v and .failed[0].problem=="payload"' "$state/sweep_result.json" >/dev/null

# AOSP also supports the primary user's CE directory as /data/data, with
# /data/user/0 pointing to it. Restore must accept that exact alias only.
mv "$root/data/user/0" "$root/data/data"
ln -s ../data "$root/data/user/0"
echo live > "$src/input"
legacy_owner=$(echo "$live" | jq -c '.items=["data"]')
run legacy-owner restore "$legacy_owner" ERR_NONE
test "$(cat "$root/data/data/$pkg/input")" = sample
mv "$root/data/data" "$root/data/redirect"
rm "$root/data/user/0"
ln -s ../redirect "$root/data/user/0"
echo live > "$src/input"
run redirected-owner restore "$legacy_owner" ERR_INSTALL
test "$(cat "$src/input")" = live
