#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Foreign backups are data sources only. Never consume their runtime permission,
# AppOps, service, installer or global settings. Stage every input before install.

foreign_metadata() {
  regular_input "$1" && cp "$1" "$RESTORE_TMP/foreign.json" &&
    "$JQ" -se --arg p "$PKG" --arg u "$U" --arg source "$FROM" '
      length==1 and (.[0] | type=="object" and
      (if $source=="neo" then .packageName==$p else
        (.packageName // $p)==$p and (.packageInfo.packageName // $p)==$p end) and
      ((.userId // $u)|tostring)==$u)' "$RESTORE_TMP/foreign.json" >/dev/null
}

databackup_stage() {
  [ "${REF##*/}" = "user_$U" ] && [ "${REF%/*}" = "${REF%/*/*}/$PKG" ] &&
    foreign_metadata "$REF/package_restore_config.json" || return 1
  for _key in apk user user_de data obb media; do
    _file="$REF/$_key.tar.zst"
    [ -e "$_file" ] || [ -L "$_file" ] || continue
    archive_decode "$_file" - "$RESTORE_TMP/item.tar" none external || return 1
    case "$_key" in
      apk)
        APK_DIR="$RESTORE_TMP/apks"
        unpack_checked "$RESTORE_TMP/item.tar" "$APK_DIR" . || return 1
        continue ;;
      user) _type=data ;;
      user_de) _type=data_de ;;
      data) _type=external ;;
      *) _type="$_key" ;;
    esac
    unpack_checked "$RESTORE_TMP/item.tar" "$RESTORE_TMP/$_type" "$PKG" &&
      [ -d "$RESTORE_TMP/$_type/$PKG" ] || return 1
    TTOTAL=$((TTOTAL+1))
  done
  return 0
}

neo_read() {
  regular_input "$1" && [ ! -e "$2" ] || return 1
  case "$1" in
    *.enc)
      IMPORT_ERR=ERR_IMPORT_ENCRYPTED
      [ -n "$PASS" ] && [ -n "$IV" ] && [ -f "$MODDIR/etc/vdbackup_helper.dex" ] &&
        _result="$(VDB_NEO_PASS="$PASS" LD_LIBRARY_PATH= app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" \
          /system/bin ru.vd171.vdbackup.Helper neo-decrypt "$1" "$2" - "$SALT" "$IV" 2>/dev/null)" &&
        [ "$(jget "$_result" .ok)" = true ] && regular_input "$2" || return 1
      IMPORT_ERR=ERR_UNSAFE_ARCHIVE ;;
    *) cp "$1" "$2" ;;
  esac
}

neo_stage() {
  foreign_metadata "$REF.properties" || return 1
  PASS="$(jget "$ARGS" '.password // empty')"
  SALT="$(jget "$ARGS" '.salt // "oandbackupx"')"
  IV="$("$JQ" -c '.iv // empty' "$RESTORE_TMP/foreign.json")"
  for _file in "$REF"/*.apk "$REF"/*.apk.enc; do
    [ -e "$_file" ] || [ -L "$_file" ] || continue
    _name="${_file##*/}"; _name="${_name%.enc}"
    case "$_name" in [.-]*|*[!a-zA-Z0-9_.-]*) return 1 ;; esac
    if [ -z "$APK_DIR" ]; then APK_DIR="$RESTORE_TMP/apks"; mkdir -m 700 "$APK_DIR" || return 1; fi
    neo_read "$_file" "$APK_DIR/$_name" || return 1
  done
  for _key in data device_protected_files external_files obb_files media_files; do
    case "$_key" in
      data) _type=data ;;
      device_protected_files) _type=data_de ;;
      external_files) _type=external ;;
      obb_files) _type=obb ;;
      media_files) _type=media ;;
    esac
    for _file in "$REF/$_key.tar" "$REF/$_key.tar."*; do
      [ -e "$_file" ] || [ -L "$_file" ] || continue
      _name="${_file##*/}"; _name="${_name%.enc}"
      _tmp="$RESTORE_TMP/$_name"
      # Neo stores the contents of the package directory, relative to ./.
      neo_read "$_file" "$_tmp" && archive_decode "$_tmp" - "$RESTORE_TMP/item.tar" none external &&
        mkdir -m 700 "$RESTORE_TMP/$_type" &&
        unpack_checked "$RESTORE_TMP/item.tar" "$RESTORE_TMP/$_type/$PKG" . || return 1
      rm -f "$_tmp"
      TTOTAL=$((TTOTAL+1))
    done
  done
  "$JQ" -e --arg dir "$APK_DIR" --argjson count "$TTOTAL" '
    (.hasApk!=true or $dir!="") and (.hasAppData!=true or $count>0)' "$RESTORE_TMP/foreign.json" >/dev/null
}

do_import() {
  FROM="$(jget "$ARGS" '.from')"; REF="$(jget "$ARGS" '.ref')"
  PKG="$(jget "$ARGS" '.package')"; U="$(jget "$ARGS" '.user // 0')"
  valid_pkg "$PKG" || { finish false ERR_NO_PACKAGE; return; }
  is_root_manager "$PKG" && { finish false ERR_ROOT_MANAGER; return; }
  repo_user "$U" && canonical_existing "$REF" && [ -d "$REF" ] && restore_tmp ||
    { finish false ERR_BAD_REF; return; }
  prog 5 testing "$PKG"
  IMPORT_ERR=ERR_UNSAFE_ARCHIVE; TTOTAL=0; APK_DIR=""; EXPECTED_SIGNERS=""
  case "$FROM" in
    neo) neo_stage ;;
    databackup) databackup_stage ;;
    *) finish false ERR_IMPORT_FROM; return ;;
  esac || { finish false "$IMPORT_ERR"; return; }
  _vc="$("$JQ" -r '.versionCode // .packageInfo.versionCode // empty' "$RESTORE_TMP/foreign.json")"
  restore_staged_app "$_vc"
}
