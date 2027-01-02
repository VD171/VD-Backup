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

SKIPUNZIP=0
STATE_DIR=/data/adb/vdbackup

ui_print ""
ui_print "  VD BACKUP: root backup & restore"
ui_print "  https://github.com/VD171/VD-Backup"
ui_print ""

# --- environment guards -------------------------------------------------
if [ "$BOOTMODE" != "true" ]; then
  ui_print "! Install from KernelSU / APatch / Magisk manager (not recovery)."
  abort   "! Aborting."
fi

API="$(getprop ro.build.version.sdk)"
if [ "$API" -lt 26 ]; then
  ui_print "! Android 8.0 (API 26) or newer is required (found API $API)."
  abort   "! Aborting."
fi

case "$ARCH" in
  arm64) ABIDIR=arm64-v8a ;;
  arm)   ABIDIR=armeabi-v7a ;;
  x86)   ABIDIR=x86 ;;
  x64)   ABIDIR=x86_64 ;;
  *) ui_print "! Unsupported architecture: $ARCH" ; abort "! Aborting." ;;
esac
ui_print "- Architecture: $ARCH ($ABIDIR)"

# --- keep only this device's ABI (frees ~470M of unused binaries) -------
if [ -d "$MODPATH/bin" ]; then
  for d in "$MODPATH"/bin/*/; do
    [ -d "$d" ] || continue
    [ "$(basename "$d")" = "$ABIDIR" ] || rm -rf "$d"
  done
  ui_print "- Keeping binaries for $ABIDIR only"
fi

# --- VDLU verifier: keep only this device's ed25519-mini ABI --------------
if [ -d "$MODPATH/vdlu/verify" ]; then
  for d in "$MODPATH"/vdlu/verify/*/; do
    [ -d "$d" ] || continue
    [ "$(basename "$d")" = "$ABIDIR" ] || rm -rf "$d"
  done
fi

# --- integrity: flash-time .sha256 gate: ABORT on mismatch ---
# Vendored byte-identical from the shared tooling sha256-gate.sh (guarded by vendor-parity.sh).
# Sourcing it runs the gate on $MODPATH, after the per-ABI pruning, so it checks the files that
# stay, and aborts the flash if any shipped file does not match its .sha256 companion. It skips
# safely when the environment has no `sha256sum -c`. The VDLU manifest signature stays the tamper layer.
[ -f "$MODPATH/.vd/sha256-gate.sh" ] || abort "! The integrity gate is missing from this zip (cut short?). Flash aborted, re-download the zip."
. "$MODPATH/.vd/sha256-gate.sh"

# --- one-time migration (old layout) -----------------------------------
# Backups used to live under $STATE_DIR/backups; the engine now writes to
# /data/media/<user>/VDBackup. Move any leftovers there and drop the old dir.
OLD_BK="$STATE_DIR/backups"
if [ -d "$OLD_BK" ]; then
  if [ -n "$(ls -A "$OLD_BK" 2>/dev/null)" ]; then
    ui_print "- Migrating old backups to /data/media/0/VDBackup"
    mkdir -p /data/media/0/VDBackup
    cp -a "$OLD_BK"/. /data/media/0/VDBackup/ 2>/dev/null || { ui_print "! Could not copy all of them (no space?). The originals stay in $OLD_BK"; OLD_BK="$STATE_DIR/.none"; }
    restorecon -R /data/media/0/VDBackup 2>/dev/null   # sanitize (below) heals ownership
  fi
  rm -rf "$OLD_BK"
fi

# --- secrets to credential-encrypted storage (one-time, permanent) ------
# Credentials, the age keypair and the rclone config used to live under /data/adb
# (device-encrypted, readable before first unlock). Move them, permanently, to
# credential-encrypted storage, which stays locked until the user unlocks once. Needs CE
# unlocked: flashing from the root manager (screen on) is unlocked; a recovery flash is
# not, and then the module migrates them at runtime on the first unlock (secrets_init).
SECRETS_DIR=/data/misc_ce/0/vdbackup
if [ "$(getprop sys.user.0.ce_available)" = true ]; then
  ( SECRETS="$SECRETS_DIR"; ce_ready() { return 0; }; . "$MODPATH/scripts/common.sh"; secrets_init )
fi

# --- seed persistent state (only if absent) -----------------------------
STATE_SUBDIRS="jobs dests logs staging"
if [ ! -f "$STATE_DIR/config.json" ]; then
  ui_print "- Seeding default configuration"
  mkdir -p "$STATE_DIR"
  for _d in $STATE_SUBDIRS; do mkdir -p "$STATE_DIR/$_d"; done
  cat > "$STATE_DIR/config.json" <<'EOF'
{
  "format_version": 1,
  "default_mode": "full",
  "compression": "zstd:10",
  "encrypt_data": false,
  "encrypt_apk": false,
  "preserve": { "selinux": true, "uid_gid": true, "xattr": true, "caps": true, "modes": true },
  "default_dest": "local",
  "network_policy": "any",
  "include_cache": false,
  "auto_backup": false,
  "auto_backup_keep": 5,
  "blocklist": [],
  "spoof_installer": true,
  "spoof_installer_pkg": "com.android.vending",
  "language": "auto"
}
EOF
  chmod 600 "$STATE_DIR/config.json"
else
  ui_print "- Keeping existing configuration"
  for _d in $STATE_SUBDIRS; do mkdir -p "$STATE_DIR/$_d"; done
fi
rm -f "$STATE_DIR/staging/authorize.pgid"   # stale transient from a previous run
# Lock the state tree: dests/jobs must never be world-readable (the KSU boot umask can
# otherwise leave freshly created dirs 0777). Secrets are chmod-ed under SECRETS_DIR above.
chmod 700 "$STATE_DIR"
for _d in $STATE_SUBDIRS; do chmod 700 "$STATE_DIR/$_d" 2>/dev/null; done

# --- seed the VDLU flashless-updater config (only if absent) ------------
# The engine keeps its mutable state in Tier-2 ($STATE_DIR/vdlu), never under the module
# dir it rewrites. Seed the hardened defaults on first install; never clobber an existing
# config (the user edits source/channel/toggles from the WebUI Updates tab).
if [ ! -f "$STATE_DIR/vdlu/config" ] && [ -f "$MODPATH/vdlu/config.default" ]; then
  ui_print "- Seeding update engine (VDLU) configuration"
  mkdir -p "$STATE_DIR/vdlu"
  cp -f "$MODPATH/vdlu/config.default" "$STATE_DIR/vdlu/config"
  chmod 600 "$STATE_DIR/vdlu/config"
fi

# --- permissions --------------------------------------------------------
ui_print "- Setting permissions"
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm_recursive "$MODPATH/bin" 0 0 0755 0755
set_perm "$MODPATH/scripts/helper.sh" 0 0 0755
set_perm "$MODPATH/scripts/worker.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
[ -f "$MODPATH/post-fs-data.sh" ] && set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
[ -f "$MODPATH/uninstall.sh" ] && set_perm "$MODPATH/uninstall.sh" 0 0 0755
[ -f "$MODPATH/vdlu/update.sh" ] && set_perm "$MODPATH/vdlu/update.sh" 0 0 0755
[ -f "$MODPATH/vdlu/vdlu-verify" ] && set_perm "$MODPATH/vdlu/vdlu-verify" 0 0 0755
# the ed25519-mini signature verifier is an ELF the verifier execs: it MUST be executable,
# or set_perm_recursive's 0644 leaves it unrunnable and every hardened VDLU update is rejected
[ -d "$MODPATH/vdlu/verify" ] && set_perm_recursive "$MODPATH/vdlu/verify" 0 0 0755 0755

# --- ready without a reboot --------------------------------------------
# Nothing here needs a boot: the WebUI opens now and the schedules start now.
. "$MODPATH/.vd/activate-now.sh"
ACTIVE="/data/adb/modules/${MODID:-vdbackup}"
ui_print ""
if vd_activate_now; then
  (setsid sh -c 'sh "$1/scripts/helper.sh" sanitize; [ -e "$1/disable" ] || sh "$1/service.sh" --live' vd "$ACTIVE" </dev/null >/dev/null 2>&1 &)
  ui_print "- Ready to use NOW, no reboot needed."
else
  sh "$MODPATH/scripts/helper.sh" sanitize >/dev/null 2>&1   # heal the modes of existing backups
  ui_print "- Reboot to use the module."
fi
ui_print "  Open the VDBackup WebUI from your root manager to run backups."
ui_print ""
