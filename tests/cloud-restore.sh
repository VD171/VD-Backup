#!/bin/sh
# Real rclone, tar, helper and detached worker. Android package identities and
# data trees are local fixtures. The alias never contacts a network service.
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
command -v rclone >/dev/null || { echo 'SKIP cloud batch fixture needs rclone'; exit 0; }
ln -s "$(command -v rclone)" "$bin/rclone"
secrets="$root/data/misc_ce/0/vdbackup"
remote="$root/cloud/手机 test/vdbackup"
live="$root/data/user/10"
version=20261225T090102Z_42
mkdir -p "$secrets" "$remote" "$root/data/media/10"
printf '[fixture]\ntype = alias\nremote = %s/cloud\n' "$root" > "$secrets/rclone.conf"
printf '{"id":"云端","type":"rclone","remote":"fixture","path":"手机 test///"}\n' > "$state/dests/云端.json"

# Check that package and UID queries use the selected profile. Ownership and
# SELinux operations are recorded instead of changing the host's settings.
cat >> "$scripts/common.sh" <<'MOCK'
fw() {
  case "$*" in
    'pm path --user 10 com.example.a'|'pm path --user 10 com.example.b') return 0 ;;
    *) return 1 ;;
  esac
}
stat() {
  case "$*" in
    "-c %u:%g:%a "*) shift 2; command stat -c '0:0:%a' "$@" ;;
    "-c %u $MODDIR/data/user/10/com.example.a") echo 1010001 ;;
    "-c %u $MODDIR/data/user/10/com.example.b") echo 1010002 ;;
    *) command stat "$@" ;;
  esac
}
chown() { echo "chown $*" >> "$MODDIR/changes"; }
restorecon() { echo "restorecon $*" >> "$MODDIR/changes"; }
MOCK
cat > "$bin/app_process" <<'MOCK'
#!/bin/sh
[ "$4 $5 $6" = 'apk-info installed 10' ] || exit 1
case "$7" in com.example.a) uid=1010001 ;; com.example.b) uid=1010002 ;; *) exit 1 ;; esac
[ "$7" != com.example.a ] || [ ! -e "$(dirname "$0")/missing-a" ] || exit 1
printf '{"ok":true,"package":"%s","uid":%s,"versionCode":42,"signers":"%064d","count":1}\n' "$7" "$uid" 1
MOCK
chmod +x "$bin/app_process"

for p in com.example.a com.example.b; do
  d="$remote/$p/$version"
  mkdir -p "$d" "$root/source/$p" "$live/$p" "$root/data/user/0/$p"
  echo "cloud $p" > "$root/source/$p/input"
  echo "live $p" > "$live/$p/input"
  echo untouched > "$root/data/user/0/$p/input"
  tar -czf "$d/data.tar.gz" -C "$root/source" "$p"
  jq -n --arg p "$p" --arg v "$version" --arg signer "$(printf '%064d' 1)" \
    --arg hash "$(sha256sum < "$d/data.tar.gz" | cut -d' ' -f1)" \
    '{format_version:1,mode:"full",user_id:10,version:$v,package:{name:$p,versionCode:42,signers:$signer},
      items:[{type:"data",archive:"data.tar.gz",sha256:$hash}]}' > "$d/manifest.json"
  sha256sum < "$d/manifest.json" | cut -d' ' -f1 > "$d/manifest.json.sha256"
done

# Use actual list results, with a single request and one terminal progress
# record per batch. All rejected requests must leave both profiles untouched.
args=$(helper rclone-list '{"dest":"云端"}' | jq -ce '
  select(.ok and .count==2) | {user:10,confirm:true,
    cloud:(.backups | sort_by(.package) | map({dtype:"rclone",dest,package,rref}))}')
run_request() {
  id=$(helper restore-batch "$1" | jq -er 'select(.ok) | .opid')
  attempts=0
  while [ -f "$logs/$id.pid" ]; do
    attempts=$((attempts+1))
    [ "$attempts" -le 600 ] || { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
    sleep 0.1
  done
  helper progress "$id" | jq -e --arg id "$id" ".opid==\$id and .done and ($2)" >/dev/null ||
    { cat "$logs/$id.out" "$logs/progress-$id.json" "$logs/audit.jsonl"; exit 1; }
  for p in com.example.a com.example.b; do
    test "$(cat "$root/data/user/0/$p/input")" = untouched
    test ! -e "$backups/$p"
  done
  test -z "$(find "$state/staging" -name 'restore.*' -o -name 'version.*' -o -name 'batch*')"
}
run_batch() { run_request "$1" ".operation==\"restore-batch\" and .of==2 and ($2)"; }
run_request "$(echo "$args" | jq -c 'del(.confirm)')" '.ok==false and .code=="ERR_CONFIRM"'
run_request "$(echo "$args" | jq -c 'del(.user)')" '.ok==false and .code=="ERR_INVALID_REF"'
run_request "$(echo "$args" | jq -c '.refs=["ignored"]')" '.ok==false and .code=="ERR_INVALID_REF"'
test ! -e "$root/data/media/10/VDBackup/com.example.a"
test ! -e "$root/data/media/10/VDBackup/com.example.b"
ok='.ok and .code=="ERR_NONE" and .n==2'
: > "$root/changes"
run_batch "$(echo "$args" | jq -c '.test=true')" "$ok"
if grep -Fq "$live/" "$root/changes"; then cat "$root/changes"; exit 1; fi
for p in com.example.a com.example.b; do
  test "$(cat "$live/$p/input")" = "live $p"
done
echo 'Cloud restore test checked both apps without replacing live data'

# Both downloads succeed. Only B may count as restored when A cannot be
# identified on the selected profile.
touch "$bin/missing-a"
run_batch "$args" '.ok==false and .n==1 and .fails.ERR_INSTALL==1 and
  .failed[0]=={pkg:"com.example.a",code:"ERR_INSTALL",index:1}'
test "$(cat "$live/com.example.a/input")" = 'live com.example.a'
cmp "$live/com.example.b/input" "$root/source/com.example.b/input"
rm "$bin/missing-a"
echo 'A successful transfer alone does not count as a successful restore'

run_batch "$(echo "$args" | jq -c '.items=["data","obb"] | .cloud[0] += {user:0,ref:"ignored",test:true}')" "$ok"
for p in com.example.a com.example.b; do
  cmp "$live/$p/input" "$root/source/$p/input"
  grep -Fqx "restorecon -R $live/$p" "$root/changes"
  echo "changed $p" > "$live/$p/input"
done
echo 'One detached cloud batch restored both apps to user 10'

# A second version of the same package must run in selection order.
other=20261224T090102Z-012345abcdef_42
dir="$remote/com.example.a/$other"
mkdir -p "$dir" "$root/older/com.example.a"
echo older > "$root/older/com.example.a/input"
tar -czf "$dir/data.tar.gz" -C "$root/older" com.example.a
jq --arg v "$other" --arg hash "$(sha256sum < "$dir/data.tar.gz" | cut -d' ' -f1)" \
  '.version=$v | .items[0].sha256=$hash' "$remote/com.example.a/$version/manifest.json" > "$dir/manifest.json"
sha256sum < "$dir/manifest.json" | cut -d' ' -f1 > "$dir/manifest.json.sha256"
run_batch "$(echo "$args" | jq -c --arg v "$other" '.cloud[1]=.cloud[0] | .cloud[1].rref="com.example.a/"+$v')" "$ok"
cmp "$live/com.example.a/input" "$root/older/com.example.a/input"
echo 'Two versions of one app restored in selection order'
echo 'changed com.example.a' > "$live/com.example.a/input"

echo damaged > "$remote/com.example.a/$version/data.tar.gz"
run_batch "$args" '(.ok==false) and .code=="ERR_BATCH_PARTIAL" and .n==1 and
  (.failed|length)==1 and .failed[0].pkg=="com.example.a"'
test "$(cat "$live/com.example.a/input")" = 'changed com.example.a'
cmp "$live/com.example.b/input" "$root/source/com.example.b/input"
echo 'A damaged first backup preserved its data and did not block the second restore'

# The same dispatcher must still accept ordinary local batch requests. The
# failed pull above must have retained the first verified local version.
refs=$(echo "$args" | jq -c --arg prefix "$root/data/media/10/VDBackup/" \
  '{user,refs:[.cloud[] | $prefix+.rref]}')
echo changed > "$live/com.example.b/input"
run_batch "$refs" "$ok"
for p in com.example.a com.example.b; do cmp "$live/$p/input" "$root/source/$p/input"; done
echo 'The local batch restored both verified versions after a failed remote retry'

# Exercise the direct snapshot path when a host restic binary is available.
command -v restic >/dev/null || { echo 'SKIP snapshot checks need restic'; exit 0; }
ln -s "$(command -v restic)" "$bin/restic"
echo 'getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }' >> "$scripts/common.sh"
mkdir -p "$secrets/creds" "$state/snapmeta"
echo fixture > "$secrets/creds/snap.pass"
jq -nc --arg repo "$root/repo" '{type:"restic",repo:$repo,id:"snap"}' > "$state/dests/snap.json"
export XDG_CACHE_HOME="$root/.cache"
repo_tool() { RESTIC_PASSWORD_FILE="$secrets/creds/snap.pass" "$bin/restic" -r "$root/repo" "$@"; }
repo_tool init
for p in com.example.a com.example.b; do
  jq -nc --arg p "$p" --arg signer "$(printf '%064d' 1)" \
    '{user_id:10,package:{name:$p,signers:$signer,versionCode:42,apk:{count:0}},types:["data"]}' > "$state/snapmeta/$p.json"
  echo "restic $p" > "$live/$p/input"
  repo_tool backup --tag "vdbackup,$p" -- "$state/snapmeta/$p.json" "$live/$p"
  echo overwritten > "$live/$p/input"
done
snaps=$(helper snapshot-list '{"dest":"snap"}' | jq -ce 'select(.ok and (.backups|length)==2) |
  {user:10,confirm:true,items:["apk","data","obb"],cloud:[.backups[] | {dtype:"restic",dest,package,snapshot}]}')
run_batch "$snaps" "$ok"
for p in com.example.a com.example.b; do test "$(cat "$live/$p/input")" = "restic $p"; done
echo 'Two Restic snapshots restored from one local repository in one operation'
