#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
set -eu
cd "$(dirname "$0")/.."
fixture=$(mktemp -d)
trap 'if [ -n "${worker:-}" ]; then kill "$worker" 2>/dev/null || :; fi; touch "$fixture/stop"; rm -r "$fixture"' EXIT
shell=$(command -v "${WORKER_SHELL:-sh}")
export STATE="$fixture/state"
mkdir -p "$STATE" "$fixture/repo:with-colon"
ln -s "$fixture/repo:with-colon" "$fixture/alias"
cat > "$fixture/wrapper" <<'SH'
set -eu
exec_ns() { "$@"; }
. module/scripts/repository.sh
. module/scripts/flock.sh
. module/scripts/snapshot-lock.sh
case "$1" in
  hold)
    snapshot_lock_acquire "$2"
    snapshot_lock_acquire id:fixture
    # Keep a command alive after the parent worker is killed. It must inherit
    # the locks under mksh, which sets close-on-exec on FDs opened by exec.
    snapshot_lock_exec sh -c '
      : > "$1/ready"
      while [ ! -f "$1/stop" ] && [ -d "$1" ]; do sleep 0.05; done
    ' -- "$3" ;;
  claim)
    snapshot_lock_acquire "$2" || exit "$?"
    snapshot_lock_acquire "$2"  # The same caller can reuse its lock.
    snapshot_lock_release
    snapshot_lock_release ;;
  flock-error)
    snapshot_flock_command() { printf '%s\n' 'fixture: flock failed' >&2; return 1; }
    snapshot_lock_acquire "$2" || exit "$?" ;;
  replace-second)
    shell="$2"; repo="$3"
    expect_busy() {
      if "$shell" "$0" claim "$1"; then return 1; else [ "$?" = 1 ]; fi
    }
    snapshot_lock_acquire "$repo"
    snapshot_lock_acquire init:fixture
    expect_busy "$repo"
    expect_busy init:fixture
    snapshot_lock_release_second
    snapshot_lock_release_second
    expect_busy "$repo"
    "$shell" "$0" claim init:fixture
    snapshot_lock_acquire id:fixture
    expect_busy "$repo"
    expect_busy id:fixture
    snapshot_lock_release
    "$shell" "$0" claim "$repo"
    "$shell" "$0" claim id:fixture ;;
esac
SH
claim() { "$shell" "$fixture/wrapper" claim "$1"; }
busy() {
  if claim "$1"; then return 1; else [ "$?" = 1 ]; fi
}

"$shell" "$fixture/wrapper" hold "$fixture/repo:with-colon" "$fixture" &
worker=$!
i=0
until [ -f "$fixture/ready" ]; do
  i=$((i+1)); [ "$i" -lt 100 ]; sleep 0.05
done
busy "$fixture/alias"
busy id:fixture
claim "$fixture/independent"
if "$shell" "$fixture/wrapper" flock-error "$fixture/independent" 2> "$fixture/flock.err"; then exit 1
else [ "$?" = 2 ] && grep -q 'fixture: flock failed' "$fixture/flock.err"; fi
kill -KILL "$worker"
wait "$worker" 2>/dev/null || :
worker=""
# Killing the worker alone must not let a competing batch start while
# its repository command still runs.
busy "$fixture/alias"
busy id:fixture
touch "$fixture/stop"
i=0
until claim "$fixture/alias" && claim id:fixture; do
  i=$((i+1)); [ "$i" -lt 100 ]; sleep 0.05
done
"$shell" "$fixture/wrapper" replace-second "$shell" "$fixture/alias"
printf '%s\n' 'Repository mutex and descriptor inheritance passed'
