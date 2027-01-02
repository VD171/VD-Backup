#!/system/bin/sh
# ======================================================================
#  VD BACKUP  ::  root backup & restore, no grant prompt
#  Full app/data backup & restore as root: KernelSU/APatch/Magisk WebUI.
#
#  Copyright (C) 2026  VD171
#  SPDX-License-Identifier: AGPL-3.0-or-later
#
#  Free software under the GNU AGPL v3 or later. NETWORK COPYLEFT: run a
#  modified version, even as a service, and you MUST offer its source.
#
#  Site           : https://vd171.ru
#  Site           : https://vd.priv8.ru
#  Site           : https://vd171.github.io/VD-Modules/
#  Source         : https://github.com/VD171/VD-Backup
#  GitHub         : @VD171 https://github.com/VD171
#  XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
#  XDA thread     : https://xdaforums.com/t/VD-Backup.4807267/
#  Telegram       : @VD_Priv8 https://t.me/VD_Priv8
#  Channel        : @Priv8_VD https://t.me/Priv8_VD
#  Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
#  E-mail         : vd.priv8@pm.me
# ======================================================================

umask 022   # the root manager starts module scripts with umask 0: nothing we create may be writable by everyone
d="${0%/*}"; [ "$d" = "$0" ] && d="."; MODDIR="$(cd "$d" 2>/dev/null && pwd || echo "$d")"
STATE_DIR=/data/adb/vdbackup
LOGS="$STATE_DIR/logs"
LOOPPID="$LOGS/scheduler.loop.pid"
LOOPBOOT="$LOGS/scheduler.loop.boot"
BOOTID="$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
INTERVAL=900

# wait for boot to complete before touching the framework
mkdir -p "$LOGS"
# --live: called right after an install, only to start the schedules. The rest is for a boot: it clears what an
# operation left behind, and one may be running now.
if [ "$1" != --live ]; then
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
sleep 5

# close what earlier versions created under that umask (our own folders and the two shared
# with the sibling tools, never the backups)
find "$STATE_DIR" "$MODDIR" /data/adb/.vdverifier /data/adb/modules/vdsysmount \( -type f -o -type d \) -perm /022 -exec chmod go-w {} + 2>/dev/null

# self-heal backup-folder perms every boot (independent of the scheduler), so
# folders stay openable by a file manager under /sdcard/VDBackup.
sh "$MODDIR/scripts/helper.sh" sanitize >/dev/null 2>&1

# keep the state dir bounded: prune long-finished op logs, cap the audit trail, evict
# stale icons (never touches config/jobs/dests/creds/keys or the backups).
sh "$MODDIR/scripts/helper.sh" log-prune >/dev/null 2>&1

# reap backup leftovers from an uncatchable kill (watchdog/LMK), boot-only, so it
# never races a running backup. The in-process EXIT trap covers every catchable failure/cancel.
sh "$MODDIR/scripts/helper.sh" boot-sweep >/dev/null 2>&1

# migrate any legacy per-tool mount module into the shared fleet module, then self-destruct
# the mount container if it holds no mounts (the user may have deleted the mounted apps by
# hand via the manager), so no empty orphan module lingers.
sh "$MODDIR/scripts/helper.sh" sysmount-migrate >/dev/null 2>&1
sh "$MODDIR/scripts/helper.sh" sysmount-gc >/dev/null 2>&1
sh "$MODDIR/scripts/helper.sh" sysrestore-sweep >/dev/null 2>&1

# proactive KeyStore safeguard: a known-good snapshot of the device keystore (+ active backend crypto)
# so a mistake made OUTSIDE VDBackup (a KeyMint backend switch, a bad config) is undoable. Opt-out via
# config .keystore_safeguard=false; deduped by sha (no new copy when unchanged) + keep-last-N, so it is
# light. Backgrounded so it never delays the boot heartbeat.
sh "$MODDIR/scripts/helper.sh" keystore-safeguard >/dev/null 2>&1 &
fi

# The updater config: seeded if missing, and complete. Before the exits below, which an update installed from a .zip takes.
VDLU_DIR="$STATE_DIR/vdlu"
if [ -f "$MODDIR/vdlu/update.sh" ]; then
  if [ ! -s "$VDLU_DIR/config" ] && [ -f "$MODDIR/vdlu/config.default" ]; then
    mkdir -p "$VDLU_DIR"; cp -f "$MODDIR/vdlu/config.default" "$VDLU_DIR/config"; chmod 600 "$VDLU_DIR/config"
  fi
  # The config is created once, so a key added later never reaches an existing install: add the missing ones,
  # never touching a value the user already has. The values are written here, not read from config.default,
  # because an update from the feed is not allowed to replace that file.
  if [ -s "$VDLU_DIR/config" ]; then
    [ -n "$(tail -c 1 "$VDLU_DIR/config" 2>/dev/null)" ] && echo >> "$VDLU_DIR/config"
    for _kv in "source=https://vd171.github.io/VD-Modules/VD-Backup" "channel=stable" \
               "apply_busy_file=$STATE_DIR/apply.busy" "boot_retry_minutes=1440" "net_policy=any"; do
      grep -q "^${_kv%%=*}=" "$VDLU_DIR/config" 2>/dev/null || printf '%s\n' "$_kv" >> "$VDLU_DIR/config"
    done
  fi
fi

# honour the skip flag
[ -f "$MODDIR/.scheduler.skip" ] && exit 0

# single-instance guard: bail out if a scheduler loop is already alive. The pid file survives a
# reboot and Android reuses pids quickly, so a bare kill -0 can match an unrelated process and make
# this script exit before the scheduler and the VDLU boot update; only trust a pid recorded in the
# current boot (boot_id).
if [ -f "$LOOPPID" ] && [ "$(cat "$LOOPBOOT" 2>/dev/null)" = "$BOOTID" ] && kill -0 "$(cat "$LOOPPID" 2>/dev/null)" 2>/dev/null; then exit 0; fi

# recurring, detached heartbeat (survives boot, never blocks it): the loop
# records its own pid for the guard, then runs scheduler-tick every INTERVAL.
echo "$BOOTID" > "$LOOPBOOT"
# Started by an install or by the WebUI it is born in the process group of the root manager, and Android freezes or kills
# that group with the app: it leaves the group first, and low memory picks something else.
setsid nohup sh -c '
  echo $$ > /sys/fs/cgroup/cgroup.procs
  echo -1000 > /proc/$$/oom_score_adj
  echo "$$" > "$1"
  while :; do
    sh "$2" scheduler-tick >/dev/null 2>&1
    sleep "$3"
  done
' sh "$LOOPPID" "$MODDIR/scripts/helper.sh" "$INTERVAL" >/dev/null 2>&1 &
[ "$1" = --live ] && exit 0

# VDLU flashless update on boot (detached, no-op without a reachable feed).
# auto_on_reboot=0 means "do not look for updates at boot". A file that an update already staged (sepolicy.rule is
# swapped only at boot) is always put in place, or it would wait forever with the WebUI asking for a reboot. A failed
# update waits for the user. No Zygisk library and no system overlay here, so late_start is early enough. Fail-safe:
# it runs detached so a slow or unreachable source never blocks boot. The engine finds
# its bundled curl/zstd in the per-ABI bin dir.
if [ -f "$MODDIR/vdlu/update.sh" ]; then
  if grep '"reboot_pending":true' "$VDLU_DIR/journal.json" 2>/dev/null | grep -qv '"state":"ERROR"' \
     || grep -q '^auto_on_reboot=1' "$VDLU_DIR/config" 2>/dev/null; then
    case "$(getprop ro.product.cpu.abi)" in
      arm64-v8a) VBINABI=arm64-v8a ;; armeabi-v7a) VBINABI=armeabi-v7a ;;
      x86_64) VBINABI=x86_64 ;; x86) VBINABI=x86 ;; *) VBINABI=arm64-v8a ;;
    esac
    setsid nohup sh -c '
      BA="$3"
      export PATH="$1/bin/$BA:/system/bin:/system/xbin:$PATH"
      export LD_LIBRARY_PATH="$1/bin/$BA/lib:${LD_LIBRARY_PATH:-}"
      export VDLU_DIR="$2" MODULE_DIR="$1" MODID=vdbackup
      sh "$1/vdlu/update.sh" boot
    ' sh "$MODDIR" "$VDLU_DIR" "$VBINABI" >>"$VDLU_DIR/boot.log" 2>&1 &
  fi
fi

exit 0
