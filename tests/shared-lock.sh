#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
. "$(dirname "$0")/worker-fixture.sh"
export STATE="$state" LOCK_FIXTURE="$root"
worker=
cleanup() {
  touch "$root/continue"
  if [ -n "$worker" ]; then kill -KILL "-$worker" 2>/dev/null || :; fi
  rm -rf "$root"
}
trap cleanup EXIT

create_wrapper() {
  cat > "$root/wrapper" <<'SH'
set -eu
. "$LOCK_FIXTURE/scripts/flock.sh"
. "$LOCK_FIXTURE/scripts/vault.sh"
case "$1" in
  hold)
    locked_operation config sh -c '
      : > "$LOCK_FIXTURE/ready"
      while [ ! -f "$LOCK_FIXTURE/continue" ]; do sleep 0.02; done
    ' ;;
  try) locked_operation "$2" true ;;
  legacy)
    flock_fd() { return 127; }
    locked_operation "$2" true ;;
esac
SH
}
create_wrapper
try_lock() { "$shell" "$root/wrapper" try "$1"; }
legacy_lock="$state/.config.$(cat /proc/sys/kernel/random/boot_id).lock"

# Guard the live flash transition. A VD15 lock directory does not identify its owner.
mkdir "$legacy_lock"
if try_lock config; then exit 1; fi
rmdir "$legacy_lock"
try_lock config

# Confirm the fallback runs when no executable provides flock.
"$shell" "$root/wrapper" legacy config
[ ! -e "$legacy_lock" ]

# A still-running synchronous writer can hold the kernel lock after its
# wrapper dies, but terminating its whole operation must release the lock.
setsid "$shell" "$root/wrapper" hold &
worker=$!
i=0
until [ -f "$root/ready" ]; do
  i=$((i+1)); [ "$i" -lt 200 ]; sleep 0.02
done
if try_lock config; then exit 1; fi
try_lock vault
lock_inode=$(stat -c '%d:%i' "$state/.config.lock")
kill -KILL "$worker"
wait "$worker" 2>/dev/null || :
if try_lock config; then exit 1; fi
kill -KILL "-$worker"
worker=
i=0
until try_lock config; do
  i=$((i+1)); [ "$i" -lt 200 ]; sleep 0.02
done
[ "$(stat -c '%d:%i' "$state/.config.lock")" = "$lock_inode" ]

# Exercise the actual selector with a Toybox that omits flock, a manager
# BusyBox providing it, and a fallback that must not run while it is busy.
mkdir -p "$root/system/bin" "$root/data/adb/ksu/bin"
sed -i "s@/system/bin/@$root/system/bin/@g" "$scripts/flock.sh"
printf '#!/bin/sh\nexit 127\n' > "$root/system/bin/toybox"
if [ -n "${TEST_MANAGER_BUSYBOX:-}" ]; then
  ln -s "$TEST_MANAGER_BUSYBOX" "$root/data/adb/ksu/bin/busybox"
else
  printf '#!/bin/sh\nexec /usr/bin/"$@"\n' > "$root/data/adb/ksu/bin/busybox"
  chmod +x "$root/data/adb/ksu/bin/busybox"
fi
chmod +x "$root/system/bin/toybox"
printf '#!/bin/sh\nexit 99\n' > "$bin/flock"
chmod +x "$bin/flock"
PATH="$bin:$PATH"; export PATH
try_lock config
(
  exec 6>>"$state/.config.lock"
  "$root/data/adb/ksu/bin/busybox" flock -n 6
  if try_lock config; then exit 1; fi
)
printf '%s\n' 'Shared writer locks recover from SIGKILL and use the manager flock when Toybox lacks it'
