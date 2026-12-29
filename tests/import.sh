#!/bin/sh
# No app or device is touched. Stage genuine Neo and DataBackup archives
# against a mocked live package in the worker fixture.
. "$(dirname "$0")/worker-fixture.sh"
cat >> "$scripts/common.sh" <<'MOCK'
fw() { printf '%s\n' "$*" >> "$MODDIR/framework.log"; }
chown() { :; }
restorecon() {
  if [ "${TEST_LABEL_FAIL:-}" = yes ]; then
    case "$2" in */Android/obb/*) return 1 ;; esac
  fi
  return 0
}
MOCK
cat >> "$scripts/import.sh" <<'MOCK'
live_app() {
  [ "$PKG" = com.example.fixture ] && [ "$U" = 0 ] || return 1
  LIVEU=10003; LIVEG=10003; LIVECTX=""
}
MOCK
run() {
  id="op-$1"; : > "$root/framework.log"
  "$scripts/worker.sh" import "$id" "$(b64 "$2")" >"$logs/$id.out" 2>&1 || :
  jq -e --arg c "$3" '.done and .code==$c and .ok==($c=="ERR_NONE")' "$logs/progress-$id.json" >/dev/null ||
    { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
  test -z "$(find "$state/staging" -name 'restore.*')"
  if grep -Eq 'install-|settings|appops|deviceidle|pm grant|pm revoke' "$root/framework.log"; then
    cat "$root/framework.log"; exit 1
  fi
  test "$(cat "$src/input")" = "${4:-sample}"
  echo "$id $3"
}
neo="$root/NeoBackup/$pkg/backup"
db="$root/DataBackup/apps/$pkg/user_0"
mkdir -p "$neo" "$db" "$root/content/$pkg"
echo restored > "$root/content/$pkg/input"
args=$(jq -nc --arg p "$pkg" --arg d "$neo" '{package:$p,user:0,ref:$d,from:"neo"}')
dbargs=$(echo "$args" | jq -c --arg d "$db" '.+{from:"databackup",ref:$d}')
run root-neo "$(echo "$args" | jq '.package="com.topjohnwu.magisk"')" ERR_ROOT_MANAGER
run root-db "$(echo "$dbargs" | jq '.package="me.weishu.kernelsu"')" ERR_ROOT_MANAGER
echo '{"packageName":"com.other"}' > "$neo.properties"
run wrong-package "$args" ERR_UNSAFE_ARCHIVE
jq -n --arg p "$pkg" '{packageName:$p,userId:0,hasAppData:true,permissions:["android.permission.CAMERA"]}' > "$neo.properties"
run wrong-user "$(echo "$args" | jq '.user=10')" ERR_UNSAFE_ARCHIVE
tar -C "$root/content/$pkg" -cf "$root/valid.tar" .
head -c 1024 "$root/valid.tar" > "$neo/data.tar"
run short-neo "$args" ERR_UNSAFE_ARCHIVE
rm "$neo/data.tar"
gzip -c "$root/valid.tar" > "$root/valid.tar.gz"
head -c -4 "$root/valid.tar.gz" > "$neo/data.tar.gz"
run short-gzip "$args" ERR_UNSAFE_ARCHIVE
mv "$root/valid.tar.gz" "$neo/data.tar.gz"
echo corrupt > "$neo/obb_files.tar"
run last-damaged "$args" ERR_UNSAFE_ARCHIVE
rm "$neo/obb_files.tar"
# A late failure must undo all applied trees, including a previously
# non-existent directory. No old sibling should survive a successful undo.
cp "$root/valid.tar" "$neo/obb_files.tar"
TEST_LABEL_FAIL=yes run failed-label "$args" ERR_RESTORE
test ! -e "$root/data/media/0/Android/obb/$pkg"
test -z "$(find "$root/data" -name '.vdrestore.*')"
run valid-neo "$args" ERR_NONE restored
test "$(cat "$root/data/media/0/Android/obb/$pkg/input")" = restored
test -z "$(find "$root/data" -name '.vdrestore.*')"

if command -v zstd >/dev/null; then
  echo sample > "$src/input"
  echo '{"packageInfo":{"packageName":"com.other"}}' > "$db/package_restore_config.json"
  run wrong-db "$dbargs" ERR_UNSAFE_ARCHIVE
  jq -n --arg p "$pkg" '{packageInfo:{packageName:$p}, permissions:[{isGranted:true,name:"android.permission.CAMERA"}],appops:[{op:"CAMERA",mode:0}]}' > "$db/package_restore_config.json"
  tar -C "$root/content" -cf - "$pkg" | zstd -qc > "$db/user.tar.zst"
  run valid-db "$dbargs" ERR_NONE restored
fi
