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

# Keep the user's data: config, jobs, destinations and the audit trail (under /data/adb),
# the credentials, age keypair and rclone config (under credential-encrypted
# /data/misc_ce/0/vdbackup) and the backups themselves are NOT removed on uninstall, so a
# reinstall finds the same setup. The CE secrets are left untouched on purpose (permanent).
# Remove only transient runtime state (staging, per-op logs, icon cache).
STATE_DIR=/data/adb/vdbackup
# stop the detached scheduler heartbeat first, so it does not keep spinning every 900s
# against a helper.sh that uninstall is about to remove (harmless but noisy until reboot).
_lp="$(cat "$STATE_DIR/logs/scheduler.loop.pid" 2>/dev/null)"
# only signal the pid when it was recorded in this boot (scheduler.loop.boot == boot_id): the pid file
# survives a reboot and Android reuses pids, so a stale pid could belong to an unrelated process.
_lb="$(cat "$STATE_DIR/logs/scheduler.loop.boot" 2>/dev/null)"
_bid="$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
# -9: the sh of Android only answers a plain kill when the sleep it waits for ends, up to 15 minutes later
case "$_lp" in ''|*[!0-9]*) : ;; *) [ "$_lb" = "$_bid" ] && kill -9 "$_lp" 2>/dev/null ;; esac
# An operation cut short leaves its work folder outside the state dir, and the sweep that drops it at boot goes away
# with the module: drop every folder the register names, here and in a staging folder set by an older version.
STAGEREG="$STATE_DIR/.staging"
_sd="$(sed -n 's/.*"staging_dir"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$STATE_DIR/config.json" 2>/dev/null | head -n 1)"
case "$_sd" in /*) : ;; *) _sd=/data/local/tmp ;; esac
case "$_sd" in *..*) _sd=/data/local/tmp ;; esac
for _m in "$STAGEREG"/*; do
  [ -e "$_m" ] || continue
  rm -rf "/data/local/tmp/.${_m##*/}" "$_sd/.${_m##*/}" "$_m" 2>/dev/null
done
rmdir "$STAGEREG" 2>/dev/null
# A KeyStore restore waiting for its reboot goes too: applied by a later reinstall, it would put old keys over new ones.
rm -f "$STATE_DIR/ksvault.pending"; rm -rf /data/misc/.vdks_staged.* /data/misc/.vdks_prev.* /data/adb/teesim/*.vdks_prev /data/adb/tricky_store/*.vdks_prev 2>/dev/null
# An operation killed halfway may have left the Play Protect verifier off, and what puts it back at boot goes away with
# the module. Done here once Android is up (its settings are out of reach this early), unless another tool holds it.
MODDIR=${0%/*}; [ -f "$MODDIR/scripts/common.sh" ] || MODDIR=/data/adb/modules/vdbackup   # run by a bare name
if [ -s /data/adb/.vdverifier/snap ] && [ -f "$MODDIR/scripts/common.sh" ]; then
  . "$MODDIR/scripts/common.sh"   # read now: the files are gone by the time the wait ends
  # a lock from before this boot has no living owner, and would make the attempts below give up
  _bt="$(sed -n 's/^btime //p' /proc/stat)"; _lt="$(stat -c %Y "$VFDIR.lock" 2>/dev/null)"
  [ -n "$_lt" ] && [ "$_lt" -lt "${_bt:-0}" ] && rm -f "$VFDIR.lock/pid" && rmdir "$VFDIR.lock" 2>/dev/null
  ( _n=0; until [ "$(getprop sys.boot_completed)" = 1 ] || [ "$_n" -ge 120 ]; do sleep 5; _n=$((_n+1)); done
    sleep 20; _n=0   # a few tries: Android may still refuse, or another tool may be about to let go
    while [ -s "$VFDIR/snap" ] && [ "$_n" -lt 6 ]; do verifier_release && break; sleep 10; _n=$((_n+1)); done
  ) </dev/null >/dev/null 2>&1 &
fi
rm -rf "$STATE_DIR/staging" "$STATE_DIR/iconcache" 2>/dev/null
rm -f "$STATE_DIR/logs"/*.pid "$STATE_DIR/logs"/*.start "$STATE_DIR/logs"/scheduler.loop.boot "$STATE_DIR/logs"/*.out "$STATE_DIR/logs"/progress-*.json 2>/dev/null
VDLU_DIR=/data/adb/vdbackup/vdlu
# >>> vdlu-uninstall >>>  (uninstall-lint: byte-identical to the canonical uninstall.sh)
# The update state belongs to this install, not to the user. Left behind, it keeps the rollback copies and the
# download cache on the device for good and hands a later install a transaction that is not its own. `config`
# holds the user's choices and stays.
# A state dir that is a link is left alone: what it points to is not this module's to empty.
case "${VDLU_DIR:-}" in
  /data/adb/?*/vdlu)
    if [ -d "$VDLU_DIR" ] && [ ! -L "$VDLU_DIR" ]; then
      for _v in "$VDLU_DIR"/* "$VDLU_DIR"/.[!.]* "$VDLU_DIR"/..?*; do
        [ -e "$_v" ] || [ -L "$_v" ] || continue
        [ "${_v##*/}" = config ] || rm -rf "$_v"
      done
    fi ;;
esac
# <<< vdlu-uninstall <<<
exit 0
