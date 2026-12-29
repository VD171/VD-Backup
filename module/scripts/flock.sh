#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later

# Acquire a nonblocking lock on an inherited fd. Older Android Toybox builds
# omit flock, even though the multicall binary itself is always present.
# Prefer the device tool and fall through on a missing applet only.
flock_fd() (
  unset LD_LIBRARY_PATH LD_PRELOAD
  _fl_fd="$1"
  for _fl_tool in /system/bin/flock /system/bin/toybox \
      /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox flock; do
    [ "$_fl_tool" = flock ] || [ -x "$_fl_tool" ] || continue
    case "$_fl_tool" in
      */busybox|*/toybox) set -- "$_fl_tool" flock ;;
      *)                  set -- "$_fl_tool" ;;
    esac
    if _fl_error="$(command "$@" -n "$_fl_fd" 2>&1)"; then exit 0; else _fl_rc=$?; fi
    [ "$_fl_rc" != 127 ] || continue
    [ "$_fl_rc" != 1 ] || [ -n "$_fl_error" ] || exit 1
    [ -z "$_fl_error" ] || printf '%s\n' "$_fl_error" >&2
    exit 2
  done
  exit 127
)
