#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# A version belongs to this operation only while it is in its private work
# directory. Never put a public backup path into the EXIT cleanup variable.
version_timestamp() {
  _vs_stamp="$(date -u +%Y%m%dT%H%M%SZ)" || return 1
  _vs_nonce="$(head -c 6 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  [ "${#_vs_nonce}" = 12 ] || return 1
  TS="$_vs_stamp-$_vs_nonce"
}

private_staging() {
  [ "$STAGING" = "$STATE/staging" ] && [ ! -L "$STAGING" ] &&
    [ "$(realpath "$STAGING")" = "$STAGING" ] &&
    [ "$(stat -c %u "$STAGING")" = "$(id -u)" ] && chmod 700 "$STAGING" &&
    [ "$(stat -c %a "$STAGING")" = 700 ]
}

version_begin() {   # backup root, group, version
  private_staging || return 1
  BK_FAIL="$(mktemp -d "$STAGING/version.$OPID.XXXXXXXX")" || return 1
  DEST="$BK_FAIL/$3"
  VERSION_ROOT="$1"; VERSION_GROUP="$2"
  mkdir -m 700 "$DEST"
}

# Verify both the set of entries (including hidden files) and their bytes.
# No links, sockets or other special files are eligible for publication.
version_tree_equal() (
  [ ! -L "$1" ] && [ ! -L "$2" ] || exit 1
  if [ -f "$1" ]; then
    [ -f "$2" ] || exit 1
    _vt_a="$(sha256sum < "$1")" && _vt_b="$(sha256sum < "$2")" &&
      [ -n "$_vt_a" ] && [ "$_vt_a" = "$_vt_b" ]
    exit $?
  fi
  [ -d "$1" ] && [ -d "$2" ] && ls -A "$1" >/dev/null && ls -A "$2" >/dev/null || exit 1
  for _vt_ent in "$1"/* "$1"/.[!.]* "$1"/..?*; do
    [ -e "$_vt_ent" ] || [ -L "$_vt_ent" ] || continue
    version_tree_equal "$_vt_ent" "$2/${_vt_ent##*/}" || exit 1
  done
  for _vt_ent in "$2"/* "$2"/.[!.]* "$2"/..?*; do
    [ -e "$_vt_ent" ] || [ -L "$_vt_ent" ] || continue
    if [ "${3:-}" = keep-pin ] && [ "${_vt_ent##*/}" = .pinned ] && [ -f "$_vt_ent" ] && [ ! -L "$_vt_ent" ]; then continue; fi
    [ -e "$1/${_vt_ent##*/}" ] || exit 1
  done
  exit 0
)

# The incoming directory and the final version must be on one filesystem.
# mv -n can return zero when it skips a conflict, so check its source too.
# Pin the physical parent before creating any work files or running cleanup.
version_copy() (
  _vc_leaf="${1##*/}"
  case "$_vc_leaf" in ''|.|..) exit 1 ;; esac
  cd -P "$2" && [ "$(pwd -P)" = "$2" ] || exit 1
  [ ! -e "./$_vc_leaf" ] && [ ! -L "./$_vc_leaf" ] || exit 1
  umask 077
  _vc_work="$(mktemp -d ./.incoming.XXXXXXXX)" || exit 1
  trap 'rm -rf "$_vc_work"' EXIT
  trap 'exit 1' HUP TERM INT
  cp -a "$1" "$_vc_work/$_vc_leaf" &&
    version_tree_equal "$1" "$_vc_work/$_vc_leaf" &&
    mv -n "$_vc_work/$_vc_leaf" ./ && [ ! -e "$_vc_work/$_vc_leaf" ] &&
    [ -d "./$_vc_leaf" ] && [ ! -L "./$_vc_leaf" ]
)

# Allow the public /sdcard alias only at the root. Reject redirected subtrees.
version_mkdir() {
  case "$1" in /*) ;; *) return 1 ;; esac
  case "/${1#/}/" in *//*|*/./*|*/../*|*[[:cntrl:]]*) return 1 ;; esac
  _vm_dir="$1"
  while [ ! -e "$_vm_dir" ]; do
    [ ! -L "$_vm_dir" ] || return 1
    _vm_dir="${_vm_dir%/*}"
    [ -n "$_vm_dir" ] || return 1
  done
  [ "$(realpath "$_vm_dir")" = "$_vm_dir" ] &&
    mkdir -p "$1" && [ "$(realpath "$1")" = "$1" ]
}

version_publish() {
  _vp_parent="$VERSION_ROOT/$VERSION_GROUP"
  version_mkdir "$_vp_parent" && version_copy "$DEST" "$_vp_parent" || return 1
  DEST="$_vp_parent/${DEST##*/}"
  media_own "$VERSION_ROOT"; media_own "$_vp_parent"; media_own -R "$DEST"
  return 0
}

# During upgrade only migrate complete legacy package/group versions. Leave
# unknown layout, conflicts, read errors and failed copies for a later retry.
migrate_backups() (
  [ -d "$1" ] && [ "$(realpath "$1")" = "$1" ] && ls -A "$1" >/dev/null || exit 1
  for _mg in "$1"/* "$1"/.[!.]* "$1"/..?*; do
    [ -d "$_mg" ] && [ ! -L "$_mg" ] && ls -A "$_mg" >/dev/null || continue
    case "${_mg##*/}" in .keystore_rollback|.adb_rollback) continue ;; esac
    _md="$2/${_mg##*/}"
    for _mv in "$_mg"/*; do
      [ -d "$_mv" ] && [ ! -L "$_mv" ] && [ -s "$_mv/manifest.json" ] || continue
      version_mkdir "$_md" && version_copy "$_mv" "$_md" &&
        version_tree_equal "$_mv" "$_md/${_mv##*/}" && rm -rf "$_mv"
    done
    rmdir "$_mg" 2>/dev/null || :
  done
  # rmdir cannot lose unlisted/unknown entries, including dotfiles.
  rmdir "$1" 2>/dev/null
)
