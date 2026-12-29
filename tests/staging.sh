#!/bin/sh
# Private working directories, PackageManager staging and metadata publication.
. "$(dirname "$0")/worker-fixture.sh"
cat > "$root/stage-test" <<'SH'
set -eu
MODDIR="$1"
. "$MODDIR/scripts/common.sh"
. "$MODDIR/scripts/versions.sh"
OPID=op-space
private_staging
test "$(stat -c %a "$STAGING")" = 700
_stage_new
one=$STAGE_NEW
test "$(stat -c %a "$one")" = 700
test -s "$STAGEREG/${one##*/.}"
_stage_new
two=$STAGE_NEW
test "$one" != "$two"
# The registered inode must still match before cleaning up an APK stage.
mv "$one" "$one.saved"
mkdir "$one"
if _stage_free "$one"; then exit 1; fi
test -d "$one"
rmdir "$one"; mv "$one.saved" "$one"
_stage_free "$one"
echo app > "$two/base.apk"
_stage_free_all
test ! -e "$one" && test ! -e "$two"
test -z "$(ls -A "$STAGEREG")"
rmdir "$STAGING"; mkdir "$MODDIR/other"; ln -s "$MODDIR/other" "$STAGING"
if version_begin "$MODDIR/store" com.example.test sample; then exit 1; fi
test -z "$(ls -A "$MODDIR/other")"
unlink "$STAGING"
SH
"$shell" "$root/stage-test" "$root"
echo "Private staging scope, APK registration and cleanup passed"

# Transparent transport substitute. The real age round trip is in crypto.sh.
cat > "$bin/age" <<'SH'
#!/bin/sh
echo v1
SH
cat > "$bin/script" <<'SH'
#!/bin/sh
[ -n "$AGE_MODE" ] || exit 0
if [ "$AGE_MODE" = -p ]; then
  base64 < "$AGE_IN" > "$AGE_OUT"
else
  base64 -d < "$AGE_IN" > "$AGE_OUT"
fi
SH
cat > "$bin/mv" <<'SH'
#!/bin/sh
case "${FAIL_MARKER:-}:$*" in yes:*'/marker '*'manifest.json') exit 1 ;; esac
exec /bin/mv "$@"
SH
chmod +x "$bin/age" "$bin/script" "$bin/mv"
run() {
  "$scripts/worker.sh" "$1" "op-$2" "$(b64 "$3")" > "$logs/$2.out" 2>&1 || :
  jq -e --arg c "$4" '.done and .code==$c and .ok==($c=="ERR_NONE")' "$logs/progress-op-$2.json" >/dev/null ||
    { cat "$logs/$2.out" "$logs/progress-op-$2.json"; exit 1; }
  test -z "$(find "$state/staging" -name "*op-$2*")"
}
private="$root/data/media/0/family photos"
mkdir "$private"
echo example > "$private/image"
args="$(jq -cn --arg p "$private" '{path:$p,encrypt_data:true,password:"fixture",compression:"gzip"}')"
FAIL_MARKER=yes run path-backup fail "$args" ERR_META_ENC
test ! -e "$backups/.paths"
run path-backup ok "$args" ERR_NONE
set -- "$backups"/.paths/*
jq -e '.encrypted and .source==null and .items==null and any(.payloads[]; .file=="data.tar.gz.age")' "$1/manifest.json" >/dev/null
! grep -rF 'family photos' "$backups"
run special-backup special '{"categories":["dns"],"password":"fixture"}' ERR_NONE
set -- "$backups"/.special/*
test -s "$1/dns.json.age" && test ! -e "$1/dns.json" && test ! -e "$1/.items.jsonl"
mkdir -p "$root/data/adb/example module"
echo example > "$root/data/adb/example module/file"
run adb-backup adb '{"paths":["example module"],"encrypt_data":true,"password":"fixture"}' ERR_NONE
set -- "$backups"/.adb/*
test -s "$1/index.txt.gz.age" && test ! -e "$1/index.txt.gz"
! grep -rF 'example module' "$backups"
run adb-backup invalid '{"paths":["-unknown"]}' ERR_BAD_PATH
echo 'Metadata failure, private indices and literal names passed'
