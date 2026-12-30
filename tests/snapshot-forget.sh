#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Real Restic repositories on the host, including an rclone local alias.
# jq filters and nested shell code expand their own variable references.
# shellcheck disable=SC2016
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
for tool in restic rclone; do
  command -v "$tool" >/dev/null || { echo "SKIP snapshot forget fixture needs $tool"; exit 0; }
done

TEST_RESTIC=$(command -v restic)
TEST_BOX="$root"
export TEST_RESTIC TEST_BOX GOMAXPROCS=2 XDG_CACHE_HOME="$root/.cache"
ln -s "$(command -v rclone)" "$bin/rclone"
cat > "$bin/restic" <<'MOCK'
#!/bin/sh
set -eu
case " $* " in
  *' --prune '*|*' --remove-all '*|*' --unsafe-allow-remove-all '*|*' --retry-lock'*|*' --keep-'*|*' prune '*|*' init '*)
    : > "$TEST_BOX/unsafe"
    exit 91 ;;
esac
if [ "$3" = cat ] && [ -e "$TEST_BOX/no-identity" ]; then exit 1; fi
if [ "$3" = forget ]; then
  case " $* " in *' --no-lock '*)
    : > "$TEST_BOX/unsafe"
    exit 92 ;;
  esac
  target=
  for arg do
    case "$arg" in
      *[!0-9a-f]*) ;;
      *) if [ "${#arg}" = 64 ]; then
        [ -z "$target" ] || { : > "$TEST_BOX/unsafe"; exit 93; }
        target=$arg
      fi ;;
    esac
  done
  [ -n "$target" ] || { : > "$TEST_BOX/unsafe"; exit 94; }
  printf '%s\n' "$target" >> "$TEST_BOX/forget.trace"
  if [ -f "$TEST_BOX/deny-id" ] && [ "$target" = "$(cat "$TEST_BOX/deny-id")" ]; then
    # Inject one per-snapshot write error. All other calls run native Restic.
    # The canary verifies failing tool output cannot leak credentials.
    printf 'Fatal: permission denied for %s using %s\n' "$target" "$(cat "$RESTIC_PASSWORD_FILE")" >&2
    exit 1
  fi
fi
exec "$TEST_RESTIC" "$@"
MOCK
chmod +x "$bin/restic"
echo 'getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }' >> "$scripts/common.sh"

secrets="$root/data/misc_ce/0/vdbackup"
repo="$root/cloud/Backups Space/vdbackup-restic"
pass="$secrets/creds/direct.pass"
marker='fixture-仓库-delete-password'
wrong='fixture-delete-wrong-password'
mkdir -p "$secrets/creds" "$(dirname "$repo")"
printf '%s\n' "$marker" > "$pass"
cp "$pass" "$secrets/creds/cloud.pass.fixture0"
printf '[fixture]\ntype = alias\nremote = %s/cloud\n' "$root" > "$secrets/rclone.conf"
jq -nc --arg repo "$repo" '{type:"restic",repo:$repo}' > "$state/dests/direct.json"
printf '%s\n' '{"type":"rclone","remote":"fixture","path":"Backups Space","pass_file":"cloud.pass.fixture0"}' > "$state/dests/cloud.json"

check_pid=
cleanup() {
  if [ -n "$check_pid" ]; then
    kill -KILL "$check_pid" 2>/dev/null || :
    wait "$check_pid" 2>/dev/null || :
  fi
  rm -rf "$root"
}
trap cleanup EXIT
native() { "$TEST_RESTIC" -r "$repo" -p "$pass" "$@"; }
assert_json() {
  actual=$1; shift
  case "$actual" in
    *"$marker"*|*"$wrong"*) echo 'Credential in helper response' >&2; exit 1 ;;
  esac
  if ! printf '%s\n' "$actual" | jq -es 'length==1 and (.[0]|type=="object")' >/dev/null ||
     ! printf '%s\n' "$actual" | jq -e "$@" >/dev/null; then
    printf 'Unexpected fixture response for %s\n%s\n' "$*" "$actual" >&2
    exit 1
  fi
}
# Capture the real helper's response and stderr separately for the canary check.
forget() {
  request=$(jq -nc --arg dest "$1" --arg id "$2" --arg repo "${3:-$repo_id}" '
    {dest:$dest,snapshot:$id,repo_id:$repo}')
  helper snapshot-forget "$request" > "$root/response" 2>> "$root/helper.err" || return 1
  cat "$root/response"
}
bad() { assert_json "$(forget "$1" "$2")" --arg code "$3" '.ok==false and .code==$code'; }
gone() { assert_json "$(forget "$1" "$2")" --arg id "$2" '.ok and .deleted==$id'; }
listed() { helper snapshot-list "$(jq -nc --arg d "$1" '{dest:$d}')"; }
snapshot() { # host, datetime, tag, path
  native backup --quiet --host "$1" --time "$2" --tag "$3" -- "$4"
}
expect_ids() {
  expected=$(printf '%s\n' "$@" | LC_ALL=C sort)
  actual=$(native snapshots --no-lock --json | jq -r '.[].id' | LC_ALL=C sort)
  [ "$actual" = "$expected" ] || { printf 'Expected snapshots\n%s\nActual snapshots\n%s\n' "$expected" "$actual" >&2; exit 1; }
}

native init >/dev/null
repo_id=$(native cat config | jq -er '.id')
clone="$root/data/user/999/$pkg"
second="$root/data/user/0/com.example.second"
mkdir -p "$clone" "$second"
echo persistent > "$clone/input"
echo second > "$second/input"
snapshot old '2026-12-21 01:02:03' "vdbackup,$pkg" "$src"
snapshot middle '2026-12-22 01:02:03' "vdbackup,$pkg,vdsize:7" "$src"
snapshot latest '2026-12-23 01:02:03' "vdbackup,$pkg,vdsize:7" "$src"
snapshot clone '2026-12-24 01:02:03' "vdbackup,$pkg" "$clone"
snapshot second '2026-12-25 01:02:03' 'vdbackup,com.example.second' "$second"
snapshot retry '2026-12-26 01:02:03' "vdbackup,$pkg" "$clone"
snapshot outsider '2026-12-27 01:02:03' "external,$pkg" "$src"
native snapshots --json > "$root/raw.json"
by_host() { jq -er --arg h "$1" '.[] | select(.hostname==$h) | .id' "$root/raw.json"; }
old=$(by_host old); middle=$(by_host middle); latest=$(by_host latest)
clone_id=$(by_host clone); second_id=$(by_host second); retry=$(by_host retry); outsider=$(by_host outsider)
unknown=$(printf '%064d' 0)
for dest in direct cloud; do
  assert_json "$(listed "$dest")" --arg dest "$dest" --arg repo "$repo_id" --slurpfile raw "$root/raw.json" '
    .ok and (.backups | length)==6 and
    all(.backups[]; .dest==$dest and .repo_id==$repo and
      (.snapshot_id|test("^[a-f0-9]{64}$")) and .snapshot==.snapshot_id[:8]) and
    ([.backups[] | [.snapshot_id,.snapshot,.time]] | sort) ==
      ([$raw[0][] | select(.tags | index("vdbackup")) | [.id,.short_id,.time]] | sort) and
    ([.backups[] | select(.host=="clone" or .host=="retry") | .user] == [999,999]) and
    ([.backups[] | select(.host=="middle" or .host=="latest") | .size] == [7,7])'
done
# Listing can still restore when the optional config ID probe fails.
touch "$root/no-identity"
assert_json "$(listed direct)" '
  .ok and (.backups|length)==6 and all(.backups[]; .repo_id==null and (.snapshot|length)==8)'
rm "$root/no-identity"
valid=$(jq -nc --arg id "$latest" --arg repo "$repo_id" '{dest:"direct",snapshot:$id,repo_id:$repo}')
for filter in 'del(.repo_id)' '.snapshot=[.snapshot]' '.repo_id=null' '.,.'; do
  invalid=$(printf '%s' "$valid" | jq -c "$filter")
  assert_json "$(helper snapshot-forget "$invalid")" '.ok==false and .code=="ERR_BAD_REF"'
done
for invalid in '' latest "$pkg" "$(printf '%.8s' "$latest")" "$(printf '%s' "$latest" | tr 'a-f' 'A-F')" "--prune" "$latest
"; do
  bad direct "$invalid" ERR_BAD_REF
done
bad direct "$unknown" ERR_SNAPSHOT_NOT_FOUND
bad direct "$outsider" ERR_SNAPSHOT_NOT_FOUND
assert_json "$(forget direct "$latest" latest)" '.ok==false and .code=="ERR_BAD_REF"'
assert_json "$(forget direct "$latest" "$unknown")" '.ok==false and .code=="ERR_SNAPSHOT_REPO_CHANGED"'
(
  exec 8>>"$state/.config.lock"
  flock -n 6 6>&8
  bad cloud "$latest" ERR_SNAPSHOT_CONFIG_LOCK
)
test ! -f "$root/forget.trace"
expect_ids "$old" "$middle" "$latest" "$clone_id" "$second_id" "$retry" "$outsider"
echo 'Full ID, VD Backup membership and repository identity guards passed for native Restic'

# Removing a latest snapshot exposes the previous latest without touching it.
find "$repo/data" -type f | LC_ALL=C sort > "$root/packs.before"
gone direct "$latest"
bad direct "$latest" ERR_SNAPSHOT_NOT_FOUND
expect_ids "$old" "$middle" "$clone_id" "$second_id" "$retry" "$outsider"
assert_json "$(listed direct)" --arg id "$middle" --arg p "$pkg" '
  [.backups[] | select(.user==0 and .package==$p)] | sort_by(.time) | last |
  .snapshot_id==$id and .size==7'
# Remove history through the actual rclone transport to the same repo.
gone cloud "$old"
expect_ids "$middle" "$clone_id" "$second_id" "$retry" "$outsider"
echo 'Single deletion of latest and historical snapshots passed over direct and rclone destinations'

# Model the per-item calls of a WebUI batch. The denial does not stop the loop
# and the failed clone snapshot stays selected for a successful retry.
printf '%s\n' "$retry" > "$root/deny-id"
gone cloud "$clone_id"
bad cloud "$retry" ERR_SNAPSHOT_DENIED
gone cloud "$second_id"
expect_ids "$middle" "$retry" "$outsider"
rm "$root/deny-id"
gone cloud "$retry"
expect_ids "$middle" "$outsider"
echo 'Mixed batch continued after an injected item failure; retry removed only the requested clone snapshot'

# A second locator of the same repository must respect its shared device mutex.
test -d "$state/snapshot-locks" || mkdir -m 700 "$state/snapshot-locks"
lock_key=$(printf 'id:%s' "$repo_id" | sha256sum)
lock_key=${lock_key%% *}
(
  exec 8>>"$state/snapshot-locks/$lock_key"
  # mksh marks exec-opened descriptors close-on-exec.
  flock -n 6 6>&8
  bad direct "$middle" ERR_SNAPSHOT_BUSY
  bad cloud "$middle" ERR_SNAPSHOT_BUSY
)
expect_ids "$middle" "$outsider"

# Restic itself holds a live exclusive lock while checking actual data.
# Bound the wait for the lock, then deliberately kill its owner to test
# Restic's ordinary stale lock cleanup on the retry.
dd if=/dev/urandom of="$root/seed" bs=1048576 count=2 2>/dev/null
snapshot lockseed '2026-12-28 01:02:03' 'external' "$root/seed"
seed=$(native snapshots --json | jq -er '.[] | select(.hostname=="lockseed") | .id')
"$TEST_RESTIC" -r "$repo" -p "$pass" check --read-data --limit-download=32 > "$root/check.out" 2>&1 &
check_pid=$!
get_lock() {
  set -- "$repo"/locks/*
  [ "$#" = 1 ] && [ -s "$1" ] || return 1
  lock_path=$1
  lock_id=${1##*/}
  case "$lock_id" in *[!0-9a-f]*) return 1 ;; esac
  [ "${#lock_id}" = 64 ] || return 1
  native cat --no-lock lock "$lock_id" |
    jq -e --argjson pid "$check_pid" '.exclusive and .pid==$pid' >/dev/null
}
ticks=0
until get_lock; do
  ticks=$((ticks + 1))
  [ "$ticks" -lt 100 ] || { cat "$root/check.out" >&2; exit 1; }
  sleep 0.05
done
cp "$lock_path" "$root/live-lock"
bad direct "$middle" ERR_RESTIC_LOCKED
kill -0 "$check_pid"
cmp "$root/live-lock" "$lock_path"
kill -KILL "$check_pid"
wait "$check_pid" 2>/dev/null || :
check_pid=
test -f "$lock_path"
expect_ids "$middle" "$outsider" "$seed"

# Wrong credentials fail without writing or leaking the supplied password.
printf '%s\n' "$wrong" > "$secrets/creds/cloud.pass.fixture0"
bad cloud "$middle" ERR_DEST_AUTH
cp "$pass" "$secrets/creds/cloud.pass.fixture0"
expect_ids "$middle" "$outsider" "$seed"
gone cloud "$middle"
test ! -e "$lock_path"
expect_ids "$outsider" "$seed"
native check --read-data >/dev/null
echo 'Repository ID mutex and live Restic lock preserved; stale lock and credential failures retried safely'

test ! -e "$root/unsafe"
printf '%s\n' "$latest" "$old" "$clone_id" "$retry" "$second_id" "$retry" "$middle" > "$root/expected.trace"
cmp "$root/expected.trace" "$root/forget.trace"
find "$repo/data" -type f | LC_ALL=C sort > "$root/packs.after"
comm -23 "$root/packs.before" "$root/packs.after" > "$root/missing-packs"
test ! -s "$root/missing-packs"
if grep -R -F -q -e "$marker" -e "$wrong" "$state" "$root/helper.err"; then
  echo 'Repository credential leaked into helper output, state or logs' >&2
  exit 1
fi
echo 'No pruning, unsafe flags or credential leaks; unrelated snapshots survived'
