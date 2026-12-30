#!/bin/sh
# One real restic repository, the same app across Android users and metadata layouts.
# shellcheck source=tests/worker-fixture.sh
. "$(dirname "$0")/worker-fixture.sh"
command -v restic >/dev/null || { echo 'SKIP snapshot list fixture needs restic'; exit 0; }
ln -s "$(command -v restic)" "$bin/restic"
echo 'getprop() { [ "$1" != sys.user.0.ce_available ] || echo true; }' >> "$scripts/common.sh"
secrets="$root/data/misc_ce/0/vdbackup"
mkdir -p "$secrets/creds"
echo fixture > "$secrets/creds/snap.pass"
jq -nc --arg repo "$root/repo" '{type:"restic",repo:$repo,id:"snap"}' > "$state/dests/snap.json"
export XDG_CACHE_HOME="$root/.cache"
repo_tool() { RESTIC_PASSWORD_FILE="$secrets/creds/snap.pass" "$bin/restic" -r "$root/repo" "$@"; }
repo_tool init >/dev/null
snapshot() {
  label=$1; shift
  repo_tool backup --quiet --host "$label" --tag "vdbackup,$pkg" -- "$@"
}

meta="$state/snapmeta"
current="$meta/$(repo_tool cat config | jq -er .id)"
legacy="$meta/$pkg.json"
clone="$root/data/user_de/999/$pkg"
media="$root/data/media/10/Android/obb/$pkg"
mkdir -p "$current/0" "$current/999" "$meta/11" "$clone" "$media" "$root/data/user/0/com.example.other"
touch "$current/0/$pkg.json" "$current/999/$pkg.json" "$meta/11/$pkg.json" "$legacy"
snapshot owner "$current/0/$pkg.json" "$src"
snapshot clone "$current/999/$pkg.json"
snapshot previous "$meta/11/$pkg.json"
snapshot old_de "$legacy" "$clone"
snapshot old_media "$legacy" "$media"
snapshot unknown "$legacy" "$root/data/user/0/com.example.other"
snapshot conflict "$current/0/$pkg.json" "$clone"
# An earlier test build recorded allocated bytes. Ignore that tag regardless
# of its position, and keep legitimate packages starting with "vdbackup".
legacy_pkg=vdbackup.fixture
mkdir "$root/data/user/0/$legacy_pkg"
repo_tool backup --quiet --host old_size --tag "size-4096,vdbackup,$legacy_pkg" -- "$root/data/user/0/$legacy_pkg"
repo_tool backup --quiet --host zero --tag "vdsize:0,vdbackup,$legacy_pkg" -- "$root/data/user/0/$legacy_pkg"

repo_tool snapshots --json > "$root/raw.json"
helper snapshot-list '{"dest":"snap"}' | jq -e --slurpfile raw "$root/raw.json" --arg pkg "$pkg" --arg legacy "$legacy_pkg" '
  .ok and (.backups | length)==9 and
  (.backups | map({key:.host,value:.user}) | from_entries)==
    {owner:0,clone:999,previous:11,old_de:999,old_media:10,unknown:null,conflict:null,old_size:0,zero:0} and
  all(.backups[] | select(.host=="old_size" or .host=="zero"); .package==$legacy) and
  all(.backups[] | select(.host!="old_size" and .host!="zero"); .package==$pkg) and
  all(.backups[]; .dest=="snap" and has("user") and (has("paths")|not) and
    (.tsvc|length)>0 and (.time|length)>0) and
    (.backups | map(select(.host=="old_size" or .host=="zero")) | map({key:.host,value:.size}) | from_entries)
      =={old_size:null,zero:0} and
    ([.backups[] | [.snapshot,.time]] | sort)==([$raw[0][] | [.short_id,.time]] | sort)' >/dev/null
old_id=$(helper snapshot-list '{"dest":"snap"}' | jq -er '.backups[] | select(.host=="owner" and .size==null) | .snapshot')
helper snapshot-size "$(jq -nc --arg id "$old_id" '{dest:"snap",snapshot:$id}')" | jq -e '.ok and (.size|type=="number" and .>0)' >/dev/null
helper snapshot-size '{"dest":"snap","snapshot":"ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff"}' |
  jq -e '.ok==false and (has("size")|not)' >/dev/null
echo 'Restic listing preserved timestamps and distinguished owner, clone, legacy and ambiguous users'
