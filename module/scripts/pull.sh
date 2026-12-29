#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# All transports download into a unique private version. Publication has the
# same verified, same-volume, no-replace rename as a local backup.
pull_begin() {
  U="$(jget "$ARGS" '.user')"
  repo_user "$U" && repo_app_ref "$1" || { finish false ERR_INVALID_REF; return 1; }
  PKG="${1%%/*}"; PULL_VERSION="${1#*/}"
  if [ -n "${CLOUD_PACKAGE:-}" ] && [ "$PKG" != "$CLOUD_PACKAGE" ]; then
    finish false ERR_INVALID_REF; return 1
  fi
  BACKUPS="$(backups_dir "$U")"
  canonical_existing "${BACKUPS%/*}" && version_begin "$BACKUPS" "$PKG" "$PULL_VERSION" ||
    { finish false ERR_BAD_REF; return 1; }
  if [ "${IN_BATCH:-0}" = 1 ]; then trap 'rm -rf "$BK_FAIL"' EXIT; fi
  PULL_REF="$BACKUPS/$1"
  prog 10 fetching "$PKG"
}

# A transfer is complete only when every downloaded payload is accounted
# for. Old manifests lack a version field and some also lack APK digests.
# Keep those readable, but never accept a foreign version or stray data.
pull_inventory() (
  "$JQ" -er --arg v "$PULL_VERSION" '
    select(.version==null or .version==$v) |
    if .encrypted then .payloads[].file
    else (.items[].archive, .package.apk.files[]?,
          (.items[] | select(.snapshot_sha256!=null) | .type+".snar")) end
  ' "$1" > "$BK_FAIL/inventory" || exit 1
  for file in "$DEST"/*; do
    case "${file##*/}" in
      manifest.json|manifest.json.sha256|RECOVERY.md) continue ;;
      manifest.full.age.sha256) [ -f "$DEST/manifest.full.age" ] && continue ;;
      manifest.full.age|stub.dev.age|stub.pass.age) [ "$1" = "$BK_FAIL/full" ] && continue ;;
    esac
    grep -Fxq -- "${file##*/}" "$BK_FAIL/inventory" || exit 1
  done
  verify_tar_indices "$DEST" "$1"
)

# An unusable index for any item would invalidate a subsequent full pull,
# even when the next differential selects only a subset of that full.
verify_tar_indices() ( # directory, manifest
  "$JQ" -r '.items[]? | select(.snapshot_sha256!=null) |
    [.type+".snar", .snapshot_sha256] | @tsv' "$2" > "$BK_FAIL/snapshots" || exit 1
  while read -r name sha; do
    regular_input "$1/$name" && [ "$(file_hash "$1/$name")" = "$sha" ] || exit 1
  done < "$BK_FAIL/snapshots"
)

pull_verify() ( # optional SHA-256 of the required full manifest
  for f in "$DEST"/* "$DEST"/.[!.]* "$DEST"/..?*; do
    [ -e "$f" ] || [ -L "$f" ] || continue
    case "${f##*/}" in .pinned) [ -f "$f" ] && [ ! -L "$f" ] || exit 1; continue ;;
      [.-]*|*[!a-zA-Z0-9._-]*) exit 1 ;; esac
    regular_input "$f" || exit 1
  done
  m="$BK_FAIL/marker"
  copy_manifest "$DEST" "$m" &&
    "$JQ" -e '.format_version==1 and .kind==null and (.mode=="full" or .mode=="differential")' "$m" >/dev/null || exit 1
  if [ -n "${1:-}" ]; then
    [ "$(file_hash "$m")" = "$1" ] && app_version_ok "$m" "$PULL_VERSION" &&
      "$JQ" -e '.mode=="full" and .encrypted!=true' "$m" >/dev/null || exit 1
  fi
  if "$JQ" -e '.encrypted==true' "$m" >/dev/null; then
    if "$JQ" -e 'has("payloads")' "$m" >/dev/null; then
      scope="$(repo_scope "$U" "$PKG")" && verify_sealed "$DEST" &&
        "$JQ" -e --arg s "$scope" --arg v "$PULL_VERSION" '.scope==$s and .version==$v and .items==null' "$m" >/dev/null &&
        pull_inventory "$m"
      exit $?
    fi
    # Legacy thin markers contain neither identity nor file inventory.
    PW="$(jget "$ARGS" '.password // empty')"
    [ -n "$PW" ] || PW="$(default_pass "$PKG")"
    fallback="$(jget "$ARGS" '.batch_password // empty')"
    [ -n "$PW" ] || PW="$fallback"
    [ -n "$PW" ] && crypto_available || exit 2
    reveal_mani "$DEST" "$BK_FAIL/full"; rc=$?
    if [ "$rc" = 1 ] && [ -n "$fallback" ] && [ "$fallback" != "$PW" ]; then
      PW="$fallback"; reveal_mani "$DEST" "$BK_FAIL/full"; rc=$?
    fi
    case "$rc" in 0) ;; 1) exit 2 ;; *) exit 1 ;; esac
    m="$BK_FAIL/full"
  else
    [ ! -e "$DEST/manifest.full.age" ] || exit 1
  fi
  "$JQ" -e --arg vc "${PULL_VERSION##*_}" '(.package.versionCode|tostring)==$vc' "$m" >/dev/null &&
    verify_payloads "$DEST" "$m" && pull_inventory "$m"
)

rclone_copy_version() {
  rclone_live fetching 90 copy --max-depth 1 "$DREMOTE:$(remote_pfx)/$PKG/$PULL_VERSION" "$DEST"
}

# A differential depends on exactly one full in the same package folder.
# Keep all temporary state inside the caller's private operation directory.
# The outer backup or pull alone owns the final progress record.
rclone_ensure_base() { # version, manifest SHA-256
  (
    repo_app_ref "$PKG/$1" && [ "${#2}" = 64 ] || exit 1
    case "$2" in *[!a-f0-9]*) exit 1 ;; esac
    [ -d "$BK_FAIL" ] && BK_FAIL="$(mktemp -d "$BK_FAIL/base.XXXXXXXX")" || exit 4
    trap 'rm -rf "$BK_FAIL"' EXIT
    PULL_VERSION="$1"; DEST="$BACKUPS/$PKG/$1"
    if [ -e "$DEST" ] || [ -L "$DEST" ]; then
      canonical_existing "$DEST" && [ -d "$DEST" ] && pull_verify "$2" || exit 2
    else
      DEST="$BK_FAIL/$1"
      mkdir -m 700 "$DEST" || exit 4
      rclone_copy_version || exit 3
      pull_verify "$2" || exit 1
      VERSION_ROOT="$BACKUPS" VERSION_GROUP="$PKG" version_publish || exit 4
    fi
  )
  case "$?" in
    0) BASE_ERROR=""; return 0 ;;
    2) BASE_ERROR=ERR_BACKUP_EXISTS ;;
    3) BASE_ERROR=ERR_DOWNLOAD ;;
    4) BASE_ERROR=ERR_TRANSFER ;;
    *) BASE_ERROR=ERR_VERIFY ;;
  esac
  return 1
}

pull_publish() {
  prog 95 verify "$PKG"
  pull_verify
  case "$?" in
    0) ;;
    2) finish false ERR_CRYPTO_PASS; return 1 ;;
    *) finish false ERR_VERIFY; return 1 ;;
  esac
  _reuse_pull=false
  if [ -e "$PULL_REF" ] || [ -L "$PULL_REF" ]; then
    # Repeating a successful pull is harmless. Reuse only identical content,
    # allowing a local pin. Never replace, unpin or delete a conflicting copy.
    canonical_existing "$PULL_REF" && [ -d "$PULL_REF" ] &&
      version_tree_equal "$DEST" "$PULL_REF" keep-pin ||
      { finish false ERR_BACKUP_EXISTS; return 1; }
    _reuse_pull=true
  fi
  if [ "${1:-}" = rclone ]; then
    _base_ver="$("$JQ" -er 'if .mode=="full" then "" else
      .base | strings | select(length>0 and (test("[[:cntrl:]]")|not)) end' "$BK_FAIL/marker")" ||
      { finish false ERR_VERIFY; return 1; }
    if [ -n "$_base_ver" ]; then
      [ "$_base_ver" != "$PULL_VERSION" ] &&
        _base_hash="$("$JQ" -er '.base_sha256 | strings | select(test("^[a-f0-9]{64}\\z"))' "$BK_FAIL/marker")" ||
        { finish false ERR_VERIFY; return 1; }
      rclone_ensure_base "$_base_ver" "$_base_hash" || { finish false "$BASE_ERROR"; return 1; }
    fi
  fi
  if [ "$_reuse_pull" = false ]; then
    version_publish || { finish false ERR_TRANSFER; return 1; }
  fi
  audit "download verified $PKG"
  finish true ERR_NONE
}

pull_destination() {
  _pull_dest="$(jget "$ARGS" '.dest | strings | select(test("[[:cntrl:]]")|not)')" &&
    dest_id_ok "$_pull_dest" && [ "$_pull_dest" != null ] &&
    regular_input "$STATE/dests/$_pull_dest.json" || return 1
  resolve_dest
  [ "$DTYPE" = "$1" ] || return 1
  if [ "$DTYPE" = rclone ]; then
    rclone_location_ok "$DREMOTE" "$DPATH" || return 1
  else
    case "/$DPATH/" in */../*) return 1 ;; esac
  fi
}

do_rclone_pull() {
  pull_begin "$(jget "$ARGS" .rref)" || return
  pull_destination rclone || { finish false ERR_INVALID_REF; return; }
  net_guard && need_cloud_bin rclone || return
  rclone_copy_version || { finish false ERR_DOWNLOAD; return; }
  pull_publish rclone
}

do_telegram_pull() {
  MID="$(jget "$ARGS" .message_id)"; NAME="$(jget "$ARGS" .name)"
  case "$MID" in ''|*[!0-9-]*|-|?*-*) finish false ERR_INVALID_REF; return ;; esac
  repo_telegram_name "$NAME" || { finish false ERR_INVALID_REF; return; }
  _tn="${NAME%.vdb.tar}"
  pull_begin "${_tn%__*}/${_tn##*__}" || return
  net_guard || return
  [ -x "$TGBIN" ] || { finish false ERR_TG_BIN; return; }
  tg_authed || { finish false ERR_TG_AUTH; return; }
  # Inspect the complete tar, including member types, before extracting it.
  RESTORE_TMP="$BK_FAIL"
  tg_cmd download --ref "$MID" --stdout --opid "$OPID" > "$BK_FAIL/cloud.tar" &&
    inspect_tar "$BK_FAIL/cloud.tar" . &&
    exec_ns "$TAR" --no-same-owner --no-same-permissions -xf "$BK_FAIL/cloud.tar" -C "$DEST" ||
    { finish false ERR_DOWNLOAD; return; }
  pull_publish
}

drive_download() (
  _lf="$(drive_cmd list-folder -e id "$1")"
  drive_ok "$_lf" && printf '%s' "$_lf" | "$JQ" -er '
    .data.files | select(type=="array" and length>0 and
      (map(.name)|unique|length)==length and
      all(.[]; (.id|test("^[A-Za-z0-9_-]+\\z")) and
        (.name|test("^[A-Za-z0-9_][A-Za-z0-9_.-]*\\z")))) |
      .[] | [.id,.name] | @tsv' > "$BK_FAIL/drive" || exit 1
  _dl="$(mktemp -d "$(companion_resdir)/dl.XXXXXXXX")" || exit 1
  trap 'exec_ns rm -rf "$_dl"' EXIT
  trap 'exit 1' HUP TERM INT
  companion_own "$_dl" 0700 || exit 1
  while read -r _fid _fnm; do
    drive_ok "$(drive_cmd download -e id "$_fid" -e dst "$_dl/part")" &&
      [ -f "$_dl/part" ] && [ ! -L "$_dl/part" ] &&
      exec_ns cp -P "$_dl/part" "$DEST/$_fnm" && exec_ns rm -f "$_dl/part" || exit 1
  done < "$BK_FAIL/drive"
)
do_gdrive_pull() {
  pull_begin "$(jget "$ARGS" .rref)" || return
  _gfolder="$(jget "$ARGS" .folder)"
  case "$_gfolder" in ''|*[!A-Za-z0-9_-]*) finish false ERR_INVALID_REF; return ;; esac
  pull_destination gdrive || { finish false ERR_INVALID_REF; return; }
  net_guard || return
  companion_ensure || { finish false ERR_COMPANION; return; }
  drive_ok "$(drive_cmd check)" || { finish false ERR_DRIVE_CONSENT; return; }
  drive_download "$_gfolder" || { finish false ERR_DOWNLOAD; return; }
  pull_publish
}

# The picker supplies transport identifiers only. Keep the Android user,
# password and restore options at the batch level. No item may override them
# or supply a local path. Write just the selection to the private work list.
cloud_selection() {
  secret_out "$ARGS" | "$JQ" -ce '
    def text: type=="string" and length>0 and (test("[[:cntrl:]]")|not);
    select(.refs==null and (.cloud|type=="array" and length>0)) |
    .cloud | map(
      if (.package|text|not) then error("missing package")
      elif .dtype=="rclone" and (.dest|text) and (.rref|text) then
        {dtype,package,dest,rref}
      elif .dtype=="gdrive" and (.dest|text) and (.rref|text) and (.folder|text) then
        {dtype,package,dest,rref,folder}
      elif .dtype=="telegram" and (.name|text) and (.message_id|tostring|test("^-?[0-9]+\\z")) then
        {dtype,package,message_id,name}
      elif .dtype=="restic" and (.dest|text) and (.snapshot|text and test("^[a-f0-9]+\\z")) then
        {dtype,package,dest,snapshot}
      else error("invalid cloud selection") end) | .[]'
}

# Called in the batch item's own process. A completed download is intermediate
# progress. Only the result of the regular restore (or test) counts as success.
cloud_restore_item() {
  CLOUD_PACKAGE="$(jget "$ARGS" .package)"
  valid_pkg "$CLOUD_PACKAGE" || { finish false ERR_INVALID_REF; return; }
  is_root_manager "$CLOUD_PACKAGE" && { finish false ERR_ROOT_MANAGER; return; }
  CLOUD_STEP=pull
  case "$(jget "$ARGS" .dtype)" in
    rclone) do_rclone_pull ;;
    gdrive) do_gdrive_pull ;;
    telegram) do_telegram_pull ;;
    restic)
      dest_id_ok "$(jget "$ARGS" .dest)" || { finish false ERR_INVALID_REF; return; }
      CLOUD_STEP=snapshot; do_restore_snapshot; return ;;
    *) finish false ERR_INVALID_REF; return ;;
  esac
  [ "$LAST_OK" = true ] || return
  LAST_OK=false; LAST_CODE=ERR_RESTORE
  # Telegram inspected its tar in the download directory. Restore must get
  # a fresh workspace and read only the exact verified published version.
  rm -rf "$BK_FAIL" || return
  BK_FAIL=""; RESTORE_TMP=""
  ARGS="$(secret_out "$ARGS" | "$JQ" -ce --arg ref "$PULL_REF" '. + {ref:$ref}')" || return
  CLOUD_STEP=restore
  restore
}
