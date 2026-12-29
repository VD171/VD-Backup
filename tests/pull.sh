#!/bin/sh
# Isolated downloads. Never contact an account or install apps.
. "$(dirname "$0")/worker-fixture.sh"
export REMOTE="$root/cloud"
ver=20261225T120000Z_42
ref="$pkg/$ver"; srcdir="$REMOTE/$ref"; localdir="$root/data/media/10/VDBackup/$ref"
mkdir -p "$srcdir" "$root/data/media/10"
echo payload > "$srcdir/data.tar.gz"
hash="$(sha256sum < "$srcdir/data.tar.gz" | cut -d' ' -f1)"
jq -n --arg p "$pkg" --arg h "$hash" '{format_version:1,mode:"full",package:{name:$p,versionCode:42},user_id:10,items:[{type:"data",archive:"data.tar.gz",sha256:$h}]}' > "$srcdir/manifest.json"
sha256sum < "$srcdir/manifest.json" | cut -d' ' -f1 > "$srcdir/manifest.json.sha256"
printf '{"type":"rclone","remote":"fixture"}\n' > "$state/dests/cloud.json"
cat > "$bin/rclone" <<'MOCK'
#!/bin/sh
while [ $# -gt 2 ]; do shift; done
cp -a "$REMOTE/${1#fixture:vdbackup/}/." "$2/" || exit 1
[ "${OFFLINE:-}" != 1 ]
MOCK
chmod +x "$bin/rclone"
args="$(jq -nc --arg r "$ref" '{user:10,dest:"cloud",rref:$r}')"
run() {
  "$scripts/worker.sh" "${4:-rclone-pull}" "op-$1" "$(b64 "$2")" >"$logs/$1.out" 2>&1 || :
  jq -e --arg c "$3" '.done and .code==$c and .ok==($c=="ERR_NONE")' "$logs/progress-op-$1.json" >/dev/null ||
    { cat "$logs/$1.out" "$logs/progress-op-$1.json"; exit 1; }
  test ! -e "$backups/$ref"
  test -z "$(find "$state/staging" -name 'version.*')"
}
run missing "$(echo "$args" | jq 'del(.user)')" ERR_INVALID_REF
run wrong "$(echo "$args" | jq '.user=0')" ERR_VERIFY
run invalid "$(echo "$args" | jq '.rref+="/"')" ERR_INVALID_REF
cp "$srcdir/manifest.json" "$root/legacy"
jq '.version="20261224T120000Z_42"' "$root/legacy" > "$srcdir/manifest.json"
sha256sum < "$srcdir/manifest.json" | cut -d' ' -f1 > "$srcdir/manifest.json.sha256"
run foreign "$args" ERR_VERIFY
cp "$root/legacy" "$srcdir/manifest.json"
sha256sum < "$srcdir/manifest.json" | cut -d' ' -f1 > "$srcdir/manifest.json.sha256"
echo unlisted > "$srcdir/other.tar.gz"
run unlisted "$args" ERR_VERIFY
rm "$srcdir/other.tar.gz"
test ! -e "$localdir"
run first "$args" ERR_NONE
test -s "$localdir/manifest.json"
touch "$localdir/.pinned"
run repeat "$args" ERR_NONE
echo original > "$localdir/data.tar.gz"
OFFLINE=1 run disconnect "$args" ERR_DOWNLOAD
run conflict "$args" ERR_BACKUP_EXISTS
echo damaged > "$srcdir/data.tar.gz"
run damaged "$args" ERR_VERIFY
test -f "$localdir/.pinned" && test "$(cat "$localdir/data.tar.gz")" = original
echo "Download identity, active user, retry, pin, conflict, checksum and interrupted copy passed"
# Exercise the other adapters using only a local tar and a local companion sandbox.
echo payload > "$srcdir/data.tar.gz"
export SRC_DIR="$srcdir"
cat >> "$scripts/pull.sh" <<'MOCK'
TGBIN="$BIN/rclone"
tg_authed() { return 0; }
tg_cmd() { tar -cf - -C "$SRC_DIR" .; }
companion_ensure() { return 0; }
companion_resdir() { echo "$MODDIR"; }
companion_own() { return 0; }
drive_cmd() {
  case "$1" in
    list-folder) echo '{"ok":true,"data":{"files":[{"id":"data","name":"data.tar.gz"},{"id":"manifest","name":"manifest.json"},{"id":"sha","name":"manifest.json.sha256"}]}}'; return ;;
    download)
      case "$4" in data) f=data.tar.gz ;; manifest) f=manifest.json ;; sha) f=manifest.json.sha256 ;; esac
      cp "$SRC_DIR/$f" "$7" || return 1 ;;
  esac
  echo '{"ok":true}'
}
MOCK
printf '{"type":"gdrive"}\n' > "$state/dests/cloud.json"
drive="$(echo "$args" | jq '.folder="id"')"
tg="$(jq -nc --arg name "${pkg}__${ver}.vdb.tar" '{name:$name,message_id:123,user:10}')"
run driveConflict "$drive" ERR_BACKUP_EXISTS gdrive-pull
run telegramConflict "$tg" ERR_BACKUP_EXISTS telegram-pull
test -f "$localdir/.pinned" && test "$(cat "$localdir/data.tar.gz")" = original
mv "$localdir" "$root/original"
run drive "$drive" ERR_NONE gdrive-pull
mv "$localdir" "$root/drive"
run telegram "$tg" ERR_NONE telegram-pull
diff -r "$localdir" "$root/drive"
echo 'Drive and Telegram staged publication passed'

# A new sealed inventory can be checked before prompting for a password.
# Keep the encrypted manifest opaque. Its bound scope, count and hashes
# must still match the selected Android user and the downloaded files.
mv "$localdir" "$root/telegram"
printf '{"type":"rclone","remote":"fixture"}\n' > "$state/dests/cloud.json"
mv "$srcdir/data.tar.gz" "$srcdir/data.tar.gz.age"
echo private > "$srcdir/manifest.full.age"
echo sealed > "$srcdir/stub.pass.age"
scope=$(printf '%s' "10/$pkg" | sha256sum | cut -d' ' -f1)
for file in "$srcdir"/*.age; do
  jq -n --arg f "${file##*/}" --arg h "$(sha256sum < "$file" | cut -d' ' -f1)" \
    --argjson b "$(stat -c %s "$file")" '{file:$f,sha256:$h,bytes:$b}'
done | jq -s --arg s "$scope" --arg v "$ver" \
  '{format_version:1,mode:"full",encrypted:true,scope:$s,version:$v,payloads:.}' > "$srcdir/manifest.json"
sha256sum < "$srcdir/manifest.json" | cut -d' ' -f1 > "$srcdir/manifest.json.sha256"
run sealedWrongUser "$(echo "$args" | jq '.user=0')" ERR_VERIFY
run sealed "$args" ERR_NONE
rm "$srcdir/data.tar.gz.age"
run sealedMissing "$args" ERR_VERIFY
test -s "$localdir/data.tar.gz.age"
echo 'Sealed inventory checked before publication'

# Differential pulls resolve the named full beside the requested version.
# Never publish a delta with a missing, substituted, or incomplete base.
mv "$localdir" "$root/sealed"
mv "$srcdir" "$root/sealed-remote"
basever=20261224T120000Z-012345abcdef_42
basecloud="$REMOTE/$pkg/$basever"; baselocal="${localdir%/*}/$basever"
mkdir "$srcdir" "$basecloud"
echo payload > "$basecloud/data.tar.gz"
echo snapshot > "$basecloud/data.snar"
echo payload > "$srcdir/data.tar.gz"
make_base() {
  jq --arg v "$basever" --arg s "$(sha256sum < "$basecloud/data.snar" | cut -d' ' -f1)" \
    '.version=$v | .items[0].snapshot_sha256=$s | '"$1" "$root/legacy" > "$basecloud/manifest.json"
  sha256sum < "$basecloud/manifest.json" | cut -d' ' -f1 > "$basecloud/manifest.json.sha256"
}
make_delta() {
  jq --arg v "$ver" --arg b "$basever" --arg h "$(cat "$basecloud/manifest.json.sha256")" \
    '.version=$v | .mode="differential" | .base=$b | .base_sha256=$h | '"$1" "$root/legacy" > "$srcdir/manifest.json"
  sha256sum < "$srcdir/manifest.json" | cut -d' ' -f1 > "$srcdir/manifest.json.sha256"
}
reject_delta() {
  run "$1" "$args" "${2:-ERR_VERIFY}"
  test ! -e "$localdir" && test ! -e "$baselocal"
}
make_base .
make_delta 'del(.base_sha256)'; reject_delta unbound
make_delta '.base="../"+$b'; reject_delta traversal
make_delta '.base=$v'; reject_delta self
make_delta '.base_sha256=("0"*64)'; reject_delta swapped
make_base '.mode="differential"'; make_delta .; reject_delta recursive
make_base '.user_id=0'; make_delta .; reject_delta foreignBase
make_base .; make_delta .
mv "$basecloud" "$root/absent"; reject_delta missingBase ERR_DOWNLOAD
mv "$root/absent" "$basecloud"
echo corrupt > "$basecloud/data.snar"; reject_delta corruptSnapshot
echo snapshot > "$basecloud/data.snar"
run withBase "$args" ERR_NONE
diff -r "$srcdir" "$localdir"
diff -r "$basecloud" "$baselocal"
test ! -e "$backups/$pkg/$basever"
# A valid pinned copy can be reused offline. A damaged one cannot be
# overwritten, and a failed dependency must count as a failed batch item.
mv "$basecloud" "$root/offline"; mv "$localdir" "$root/delta"
touch "$baselocal/.pinned"
run reuseBase "$args" ERR_NONE
test -f "$baselocal/.pinned"
mv "$root/offline" "$basecloud"; mv "$localdir" "$root/delta2"
echo corrupt > "$baselocal/data.tar.gz"
run conflictingBase "$args" ERR_BACKUP_EXISTS
batch=$(echo "$args" | jq -c --arg p "$pkg" '{user,confirm:true,test:true,cloud:[{dtype:"rclone",package:$p,dest,rref}]}')
run conflictingBatch "$batch" ERR_BATCH_PARTIAL restore-batch
jq -e '.n==0 and .fails.ERR_BACKUP_EXISTS==1' "$logs/progress-op-conflictingBatch.json" >/dev/null
test ! -e "$localdir"
test -f "$baselocal/.pinned" && test "$(cat "$baselocal/data.tar.gz")" = corrupt
echo 'Differential base fetch, verification, pinned reuse and batch conflict handling passed'
