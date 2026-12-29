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
MODDIR="${0%/*}"; [ "$MODDIR" = "$0" ] && MODDIR=.
sh "$MODDIR/scripts/scheduler-service.sh" stop >/dev/null 2>&1
# Reuse the boot sweep's ownership and inode checks for abandoned APK stages.
if [ -f "$MODDIR/scripts/common.sh" ]; then
  . "$MODDIR/scripts/common.sh"
  for _m in "$STAGEREG"/*; do
    [ -f "$_m" ] || continue
    _stage_free "/data/local/tmp/.${_m##*/}" || continue
  done
  rmdir "$STAGEREG" 2>/dev/null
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
