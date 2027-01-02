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
#
# Runs in the post-fs-data boot stage (synchronous, before most services and
# HALs start). It puts restored device IDs (SSAID) back, and applies a staged KeyStore vault swap
# BEFORE keystore2 opens /data/misc/keystore: overwriting that db once the
# daemon holds it open would corrupt it, so the swap must land this early.
# No-op unless a restore armed one of them ($STATE/ssaid.pending, $STATE/ksvault.pending). Everything else
# the module does at boot stays in service.sh (which runs much later).

umask 022   # the root manager starts module scripts with umask 0
d="${0%/*}"; [ "$d" = "$0" ] && d="."; MODDIR="$(cd "$d" 2>/dev/null && pwd || echo "$d")"

# fast path: nothing staged -> do not even source the helper
_ss=""; for _f in /data/adb/vdbackup/ssaid.pending/*; do [ -f "$_f" ] && { _ss=1; break; }; done
[ -n "$_ss" ] || [ -f /data/adb/vdbackup/ksvault.pending ] || exit 0

[ -f "$MODDIR/scripts/helper.sh" ] || exit 0
# the device IDs restored since the last boot: Android reads their list once, and may have written over it meanwhile
[ -n "$_ss" ] && timeout 15 sh "$MODDIR/scripts/helper.sh" ssaid-apply >/dev/null 2>&1
[ -f /data/adb/vdbackup/ksvault.pending ] && sh "$MODDIR/scripts/helper.sh" keystore-vault-apply >/dev/null 2>&1

exit 0
