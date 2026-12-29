#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Use the same boundaries for total and selective copies. Keep legacy
# credentials, automatic KeyStore safeguards and in-flight transactions
# out of the public ADB archive, including when its parent is selected.
ADB_PRIVATE='staging .staging logs ksvault.pending ksvault.switch keystore_safeguards
creds keys rclone.conf .config-import .config-pending backups'
adb_name() {
  case "$1" in ''|/*|*\\*|*[[:cntrl:]]*) return 1 ;; esac
  case "/$1/" in *//*|*/./*|*/../*|*/-*|*/[[:space:]]*|*[[:space:]]/*) return 1 ;; esac
  for _ad in $ADB_PRIVATE; do
    case "$1/" in "vdbackup/$_ad/"*) return 1 ;; esac
  done
  return 0
}
adb_excludes() {
  for _ad in $ADB_PRIVATE iconcache; do printf 'vdbackup/%s\n' "$_ad" || return 1; done
  secret_out "$ARGS" | "$JQ" -r '
    (.exclude // []) | if type=="array" and all(.[]; type=="string" and
      (test("^/|[.][.]|[[:cntrl:]]")|not)) then .[] | select(length>0)
    else error("invalid exclusion") end'
}
adb_selection() (
  secret_out "$ARGS" | "$JQ" -r '
    (if has("paths") then (.paths | select(type=="array" and length>0) // error("empty selection")) else [] end) |
    if type=="array" and all(.[]; type=="string" and (test("[[:cntrl:]]")|not))
    then unique[] else error("invalid selection") end' > "$1" || exit 1
  while IFS= read -r item; do
    adb_name "$item" || exit 1
    [ "$2" != backup ] || canonical_existing "/data/adb/$item" || exit 1
  done < "$1"
)

# An overlay must preserve unrelated modules and their data. Walk the private
# tree, refuse redirected parents, and publish only complete changed leaves.
adb_overlay() (
  [ ! -L "$2" ] || exit 1
  if [ ! -e "$2" ] || [ -f "$1" ]; then
    [ ! -d "$2" ] && replace_leaf "$1" "$2"
    exit $?
  fi
  [ -d "$1" ] && [ -d "$2" ] && canonical_existing "$2" || exit 1
  for file in "$1"/* "$1"/.[!.]* "$1"/..?*; do
    [ -e "$file" ] || continue
    adb_overlay "$file" "$2/${file##*/}" || exit 1
  done
  exit 0
)

do_adb_restore() {
  U=0; REF="$(jget "$ARGS" .ref)"
  [ "$(jget "$ARGS" .confirm)" = true ] || { finish false ERR_CONFIRM; return; }
  typed_ref .adb && restore_tmp && copy_manifest "$REF" "$RESTORE_TMP/marker" ||
    { finish false ERR_BAD_REF; return; }
  M="$RESTORE_TMP/marker"
  PW="$(jget "$ARGS" '.password // empty')"
  if [ -f "$REF/manifest.full.age" ]; then
    crypto_available || { finish false "$CRYPTO_CODE"; return; }
    M="$RESTORE_TMP/full"
    reveal_mani "$REF" "$M" || { finish false ERR_CRYPTO_PASS; return; }
  fi
  "$JQ" -e '.kind=="adb" and (.archive|test("^data[.]tar([.](gz|lz4|zst))?([.]age)?\\z"))' "$M" >/dev/null ||
    { finish false ERR_NO_BACKUP; return; }
  arc="$("$JQ" -r .archive "$M")"; enc="$("$JQ" -r '.encryption // "none"' "$M")"
  want="$("$JQ" -r '.sha256 // empty' "$M")"
  stage="$RESTORE_TMP/adb"
  sel="$RESTORE_TMP/selected"
  adb_selection "$sel" restore || { finish false ERR_BAD_PATH; return; }
  prog 5 preparing adb; notify restore_start adb
  archive_decode "$REF/$arc" "$want" "$stage.tar" "$enc" &&
    inspect_tar "$stage.tar" . && mkdir -m 700 "$stage" ||
    { finish false ERR_UNSAFE_ARCHIVE; return; }
  while IFS= read -r path; do
    path="${path%/}"; [ "$path" != . ] || continue
    adb_name "${path#./}" || { finish false ERR_BAD_PATH; return; }
  done < "$RESTORE_TMP/names"
  # Expand the requested names against the private copy. Total backups use
  # ./ prefixes, selective ones do not. Never feed untrusted names to tar -T.
  exec_ns "$TAR" $TARX -xf "$stage.tar" -C "$stage" ||
    { finish false ERR_RESTORE; return; }
  if [ ! -s "$sel" ]; then
    for path in "$stage"/* "$stage"/.[!.]* "$stage"/..?*; do
      [ -e "$path" ] || continue
      printf '%s\n' "${path##*/}" >> "$sel" || { finish false ERR_RESTORE; return; }
    done
  fi
  [ -s "$sel" ] && : > "$stage.existing" || { finish false ERR_NO_BACKUP; return; }
  while IFS= read -r path; do
    adb_name "$path" && canonical_existing "$stage/$path" ||
      { finish false ERR_BAD_PATH; return; }
    dst="/data/adb/$path"
    if [ -e "$dst" ] || [ -L "$dst" ]; then
      canonical_existing "$dst" && printf '%s\n' "$path" >> "$stage.existing" ||
        { finish false ERR_BAD_PATH; return; }
    fi
  done < "$sel"
  if [ -s "$stage.existing" ]; then
    rollback_snapshot adb "$OPID" /data/adb "$stage.existing" ||
      { audit "adb-restore: rollback verification failed"; finish false ERR_RESTORE; return; }
  fi
  prog 40 extracting adb
  while IFS= read -r path; do
    dst="/data/adb/$path"
    version_mkdir "${dst%/*}" && adb_overlay "$stage/$path" "$dst" || { finish false ERR_RESTORE; return; }
  done < "$sel"
  notify restore_done adb
  finish true ERR_NONE
}
