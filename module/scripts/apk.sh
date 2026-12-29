#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Keep the v1 package.apk.files array for older readers. payloads binds the
# same ordered set (including all splits) to stored lengths and SHA-256.
verify_payloads() (
  app_manifest_ok "$2" || exit 1
  rows="$("$JQ" -r '
    (.items[] | [.archive,.sha256,(.stored_bytes//"-")]),
    (if .package.apk.payloads!=null then (.package.apk.payloads[]|[.file,.sha256,.bytes])
     else (.package.apk.files[]?|[.,"-","-"]) end) | @tsv' "$2")" || exit 1
  while read -r f sha bytes; do
    regular_input "$1/$f" &&
      { [ "$sha" = - ] || [ "$(file_hash "$1/$f")" = "$sha" ]; } &&
      { [ "$bytes" = - ] || [ "$(stat -c %s "$1/$f")" = "$bytes" ]; } || exit 1
  done <<EOF
$rows
EOF
)

# Only fixed tokens, counters and allowlisted stderr fragments go to the log.
apk_fail() { # stage reason [command rc] [part number] [safe stderr summary]
  case "$VERB" in backup|backup-batch) ;; *) return 1 ;; esac
  case "$MODE" in full|differential|mirror|snapshot) _af_mode="$MODE" ;; *) _af_mode=full ;; esac
  [ "$DRY" != true ] || _af_mode=plan
  APK_ERROR="\"stage\":\"$1\",\"reason\":\"$2\",\"rc\":${3:-0},\"mode\":\"$_af_mode\""
  [ -z "$4" ] || APK_ERROR="$APK_ERROR,\"part\":$4"
  [ -z "$5" ] || APK_ERROR="$APK_ERROR,\"stderr_summary\":\"$5\""
  [ "${IN_BATCH:-0}" != 1 ] || APK_ERROR="$APK_ERROR,\"batch_index\":$BATCH_I"
  [ "${APK_DEFER_ERROR:-0}" != 1 ] || return 1
  apk_diagnostic ERR_BACKUP_APK
  return 1
}

apk_diagnostic() { # fixed error or warning code
  audit_line "\"op\":\"$VERB\",\"opid\":\"$OPID\",\"code\":\"$1\",$APK_ERROR"
  printf '%s %s %s\n' "$1" "$OPID" "$APK_ERROR" >&2
}

apk_tool_error() { # stage, exit status, private diagnostic, optional part
  case "$2" in
    126|127) _why=exec_failed ;;
    124|137|143) _why=killed ;;
    *) _why=command_failed ;;
  esac
  case "$3" in
    *'Permission denied'*|*'Permission Denial'*|*'SecurityException'*|*'Operation not permitted'*) _why=permission_denied ;;
    *'Failure calling service'*|*'Failed transaction'*|*"Can't find service"*) _why=package_service ;;
    *'No space left'*|*'Disk quota exceeded'*) _why=no_space ;;
    *'No such file'*|*'not found'*) _why=missing_file ;;
    *'CANNOT LINK EXECUTABLE'*|*'cannot locate symbol'*) _why=link_failed ;;
    *'Read-only file system'*) _why=read_only ;;
  esac
  apk_fail "$1" "$_why" "$2" "$4"
}

apk_info_exec() (
  # As with fw, get Android's framework view and keep module/manager libraries
  # away from ART. Use absolute system tools even if the manager supplies PATH.
  unset LD_LIBRARY_PATH LD_PRELOAD
  exec_ns /system/bin/env PATH=/system/bin:/system_ext/bin:/vendor/bin:/product/bin \
    /system/bin/timeout -v -s KILL 45 /system/bin/app_process \
    -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" /system/bin \
    ru.vd171.vdbackup.Helper apk-info "$1" "$U" "$2"
)

apk_info_stderr() {
  # Keep literal diagnostic fragments. Paths, exception messages, package names,
  # fault addresses and all unrecognized text stay out of logs and exports.
  LC_ALL=C head -c 8192 "$1" | LC_ALL=C awk '
    function add(s) { out = out (length(out) ? "; " : "") s }
    /^[[:space:]]*([^[:space:]]*\/)?timeout: (sending signal KILL |pid [0-9]+ signal 9([[:space:]]|$))/ { timed=1 }
    /Fatal signal 11([^0-9]|$)/ { fatal=1 }
    /SEGV_MAPERR/ { maperr=1 }
    /SEGV_ACCERR/ { accerr=1 }
    /SEGV_MTEAERR/ { mtea=1 }
    /SEGV_MTESERR/ { mtes=1 }
    /SI_USER/ { user=1 }
    /SI_TKILL/ { tkill=1 }
    /SI_QUEUE/ { queue=1 }
    /Segmentation fault/ { segv=1 }
    /CANNOT LINK EXECUTABLE/ { link=1 }
    /cannot locate symbol/ { symbol=1 }
    /java\.lang\.SecurityException/ { security=1 }
    /Permission denied/ { denied=1 }
    /No such file or directory/ { missing=1 }
    END {
      if (timed) add("timeout sent KILL")
      if (fatal) add("Fatal signal 11")
      if (maperr) add("SEGV_MAPERR")
      if (accerr) add("SEGV_ACCERR")
      if (mtea) add("SEGV_MTEAERR")
      if (mtes) add("SEGV_MTESERR")
      if (user) add("SI_USER")
      if (tkill) add("SI_TKILL")
      if (queue) add("SI_QUEUE")
      if (segv) add("Segmentation fault")
      if (link) add("CANNOT LINK EXECUTABLE")
      if (symbol) add("cannot locate symbol")
      if (security) add("java.lang.SecurityException")
      if (denied) add("Permission denied")
      if (missing) add("No such file or directory")
      if (!length(out)) out = NR ? "unrecognized stderr" : "empty stderr"
      print out
    }'
}

apk_info_reason() { # wrapper status, safe stderr summary
  case "$2:$1" in
    *'timeout sent KILL'*:137) printf '%s' timeout ;;
    *SEGV_*:139) printf '%s' native_fault ;;
    *SI_USER*:139|*SI_TKILL*:139|*SI_QUEUE*:139) printf '%s' segv_signal ;;
    *'Fatal signal 11'*:139|*'Segmentation fault'*:139) printf '%s' segv_reported ;;
    *:139) printf '%s' exit_139 ;;
    *'CANNOT LINK EXECUTABLE'*|*'cannot locate symbol'*) printf '%s' link_failed ;;
    *'Permission denied'*|*'java.lang.SecurityException'*) printf '%s' permission_denied ;;
    *:126|*:127) printf '%s' exec_failed ;;
    *:137|*:143) printf '%s' termination_status ;;
    *) printf '%s' command_failed ;;
  esac
}

# Keep the validated object in this shell so a failed lookup also reaches the
# terminal progress record. Restore callers use apk_info's stdout interface.
apk_read_info() { # installed|archive target [stage]
  _ai_stage="${3:-apk_info}"
  APK_RESULT=""
  _ai_err="$(mktemp "$STAGING/apk-info.$OPID.XXXXXXXX" 2>/dev/null)" || {
    apk_fail "$_ai_stage" capture_failed "$?"; return 1;
  }
  _ai_rc=0
  _ai="$(apk_info_exec "$1" "$2" </dev/null 2>"$_ai_err")" || _ai_rc=$?
  _ai_summary=""
  if [ "$_ai_rc" -ne 0 ] || [ -s "$_ai_err" ]; then
    _ai_summary="$(apk_info_stderr "$_ai_err")"
  fi
  rm -f "$_ai_err"
  if [ "$_ai_rc" -ne 0 ]; then
    _ai_why="$(apk_info_reason "$_ai_rc" "$_ai_summary")"
    [ -f "$MODDIR/etc/vdbackup_helper.dex" ] || _ai_why=missing_dex
    apk_fail "$_ai_stage" "$_ai_why" "$_ai_rc" "" "$_ai_summary"; return 1
  fi
  APK_RESULT="$(secret_out "$_ai" | "$JQ" -src --arg p "$PKG" '
    if length!=1 or (.[0]|type)!="object" then "invalid_response" else .[0] |
      if .ok!=true then
        if .code=="ERR_UNKNOWN_VERB" then "outdated_dex"
        elif .reason | IN("missing_signer","missing_package","wrong_user","missing_source",
                          "package_service","binder","archive","exception") then .reason
        else "dex_error" end
      elif .package!=$p then "package_mismatch"
      elif (.signers|type)!="string" or (.signers|test("^[a-f0-9]{64}(,[a-f0-9]{64})*\\z")|not) then "invalid_signers"
      elif (.versionCode|type)!="number" or (.count|type)!="number" or .count<1 then "invalid_identity"
      else . end
    end' 2>/dev/null)" || { apk_fail "$_ai_stage" invalid_response "$?" "" "$_ai_summary"; return 1; }
  case "$APK_RESULT" in '{'*) return 0 ;; *) apk_fail "$_ai_stage" "$APK_RESULT" 0 "" "$_ai_summary" ;; esac
}

apk_info() {
  apk_read_info "$@" && secret_out "$APK_RESULT"
}

apk_sources() {
  APK_LIST="$STAGING/apks.$OPID"
  # cmd package passes stdout to system_server over Binder. Give it a pipe,
  # never a descriptor for a root-private staging file. Preserve pm's status.
  _pm_paths="$(fw pm path --user "$U" "$PKG" </dev/null 2>&1)" ||
    { apk_tool_error pm_path "$?" "$_pm_paths"; return 1; }
  [ -n "$_pm_paths" ] || { apk_fail pm_path empty; return 1; }
  apk_read_info installed "$PKG" || return 1
  APK_INFO="$APK_RESULT"
  # Compare the base explicitly and require the exact unique set of splits.
  # Use the framework order for every consumer, including the base.apk rename.
  _paths_check="$(secret_line "$_pm_paths" | "$JQ" -Rrs --argjson info "$APK_INFO" '
    split("\n") | map(rtrimstr("\r") | select(startswith("package:"))) |
    if length==0 or any(.[]; (startswith("package:/") and endswith(".apk"))|not) then "invalid_path"
    else map(ltrimstr("package:")) |
      if ($info.paths|type)!="array" then "missing_paths"
      elif length!=$info.count or length!=($info.paths|length) then "count_mismatch"
      elif (unique|length)!=length then "duplicate_path"
      elif .[0]!=$info.paths[0] then "base_mismatch"
      elif sort!=($info.paths|sort) then "paths_mismatch"
      else "ok" end
    end' 2>/dev/null)" || { apk_fail apk_sources invalid_response "$?"; return 1; }
  case "$_paths_check" in
    ok) ;;
    invalid_path) apk_fail pm_path invalid_path; return 1 ;;
    *) apk_fail apk_sources "$_paths_check"; return 1 ;;
  esac
  secret_out "$APK_INFO" | "$JQ" -r '.paths[]' 2>/dev/null > "$APK_LIST" ||
    { apk_fail apk_sources write_failed "$?"; return 1; }
  APK_COUNT=0; APK_SIZE=0
  while IFS= read -r _ap; do
    APK_COUNT=$((APK_COUNT+1))
    case "$_ap" in *[[:space:]]*|*[\*\?\[]*) apk_fail apk_sources invalid_path 0 "$APK_COUNT"; return 1 ;; esac
    [ -s "$_ap" ] && [ -f "$_ap" ] && [ -r "$_ap" ] ||
      { apk_fail apk_sources unreadable 0 "$APK_COUNT"; return 1; }
    _size="$(stat -c %s "$_ap" 2>/dev/null)" || { apk_fail apk_sources stat_failed "$?" "$APK_COUNT"; return 1; }
    APK_SIZE="$(nsum "$APK_SIZE" "$_size")"
  done < "$APK_LIST"
  [ "$APK_COUNT" = "$(jget "$APK_INFO" .count)" ] || { apk_fail apk_sources count_mismatch; return 1; }
  SIGNERS="$(jget "$APK_INFO" .signers)" && VC="$(jget "$APK_INFO" .versionCode)" ||
    { apk_fail apk_sources invalid_identity "$?"; return 1; }
}

apk_payload() { # path, stored name, part number
  _sha="$(file_hash "$1" 2>/dev/null)" || { apk_fail apk_payload hash_failed "$?" "$3"; return 1; }
  _bytes="$(stat -c %s "$1" 2>/dev/null)" || { apk_fail apk_payload stat_failed "$?" "$3"; return 1; }
  PAYLOADS="$("$JQ" -cn --argjson a "$PAYLOADS" --arg f "$2" --arg h "$_sha" --argjson b "$_bytes" \
    '$a + [{file:$f,sha256:$h,bytes:$b}]' 2>/dev/null)" || { apk_fail apk_payload inventory_failed "$?" "$3"; return 1; }
}

apk_recheck() {
  [ "$_idx" = "$APK_COUNT" ] || { apk_fail apk_recheck count_mismatch; return 1; }
  apk_read_info installed "$PKG" apk_recheck || return 1
  [ "$APK_RESULT" = "$APK_INFO" ] || apk_fail apk_recheck identity_changed
}

save_apks() { # destination
  _idx=0; PAYLOADS='[]'; APKS='[]'
  while IFS= read -r _ap; do
    _idx=$((_idx+1))
    if [ "$_idx" = 1 ]; then _name=base.apk.zst
    else _name="${_ap##*/}.zst"; fi
    case "$_name" in [.-]*|*[!a-zA-Z0-9_.-]*) apk_fail apk_sources invalid_name 0 "$_idx"; return 1 ;; esac
    _tmp="$STAGING/apk.$OPID"
    _diag="$("$ZSTD" -q -T0 "-$APKLEVEL" -c "$_ap" 2>&1 > "$_tmp")" ||
      { apk_tool_error apk_compress "$?" "$_diag" "$_idx"; return 1; }
    [ -s "$_tmp" ] || { apk_fail apk_compress empty 0 "$_idx"; return 1; }
    if use_apk_age; then
      _name="$_name.age"
      enc_age "$1/$_name" 2>/dev/null < "$_tmp" || { apk_fail apk_encrypt command_failed "$?" "$_idx"; return 1; }
      dec_age "$1/$_name" 2>/dev/null > "$_tmp" || { apk_fail apk_decrypt command_failed "$?" "$_idx"; return 1; }
      _packed="$_tmp"
    else
      _packed="$1/$_name"
      [ ! -e "$_packed" ] || { apk_fail apk_copy duplicate_name 0 "$_idx"; return 1; }
      _diag="$(cp "$_tmp" "$_packed" 2>&1)" || { apk_tool_error apk_copy "$?" "$_diag" "$_idx"; return 1; }
    fi
    _diag="$("$ZSTD" -dqc "$_packed" 2>&1 > "$_tmp.check")" ||
      { apk_tool_error apk_decompress "$?" "$_diag" "$_idx"; return 1; }
    cmp -s "$_ap" "$_tmp.check" || { apk_fail apk_verify content_mismatch "$?" "$_idx"; return 1; }
    rm -f "$_tmp" "$_tmp.check"
    apk_payload "$1/$_name" "$_name" "$_idx" || return 1
  done < "$APK_LIST"
  apk_recheck || return 1
  APKS="$("$JQ" -cn --argjson p "$PAYLOADS" '$p | map(.file)' 2>/dev/null)" || apk_fail apk_payload inventory_failed "$?"
}

# Snapshot stores uncompressed APKs. Mirror uses the same compressed
# inventory as a Full backup. Both also look up data-only package identity.
transport_apk_inventory() {
  case " $ITEMS " in
    *" apk "*)
      apk_sources || return 1
      if [ "$1" = snapshot ]; then
        _idx=0
        while IFS= read -r _ap; do
          _idx=$((_idx+1))
          apk_payload "$_ap" "${_ap##*/}" "$_idx" || return 1
        done < "$APK_LIST"
        apk_recheck || return 1
      fi ;;
    *)
      if [ -f "$MODDIR/etc/vdbackup_helper.dex" ]; then
        apk_read_info installed "$PKG" || return 1
        APK_INFO="$APK_RESULT"
      fi ;;
  esac
}

transport_inventory() {
  APK_COUNT=0; PAYLOADS='[]'; APK_INFO='{}'; SNAPSHOT_APK_WARN=""
  TRANSPORT_TYPES=""; TRANSPORT_PATHS=""
  INVENTORY_ERROR=ERR_BACKUP_INCOMPLETE
  for _tree in $(item_paths); do
    exec_ns test -d "$_tree" || continue
    case "$_tree" in
      */user/*) _t=data ;;
      */user_de/*) _t=data_de ;;
      */Android/data/*) _t=external ;;
      */Android/obb/*) _t=obb ;;
      */Android/media/*) _t=media ;;
      *) return 1 ;;
    esac
    TRANSPORT_TYPES="${TRANSPORT_TYPES:+$TRANSPORT_TYPES }$_t"
    TRANSPORT_PATHS="${TRANSPORT_PATHS:+$TRANSPORT_PATHS }$_tree"
  done
  INVENTORY_ERROR=ERR_BACKUP_APK
  if [ "$1" = snapshot ] && [ -n "$TRANSPORT_PATHS" ]; then
    APK_DEFER_ERROR=1
    if ! transport_apk_inventory snapshot; then
      # The data is available. Do not attach unverified APKs or identity.
      apk_diagnostic WARN_SNAPSHOT_APK
      APK_COUNT=0; PAYLOADS='[]'; APK_INFO='{}'; APK_LIST=""
      SNAPSHOT_APK_WARN=WARN_SNAPSHOT_APK
    fi
    APK_DEFER_ERROR=0
  else
    transport_apk_inventory "$1" || return 1
  fi
  INVENTORY_ERROR=ERR_BACKUP_INCOMPLETE
  [ -n "$TRANSPORT_TYPES" ] || [ "$APK_COUNT" -gt 0 ]
}

transport_metadata() {
  fwstate_capture | "$JQ" -e --arg n "$PKG" --arg l "${1:-$PKG}" --arg i "${2:-}" \
    --argjson u "$U" --argjson identity "$APK_INFO" --argjson c "$APK_COUNT" \
    --argjson payloads "$PAYLOADS" --arg types "$TRANSPORT_TYPES" --arg warn "$SNAPSHOT_APK_WARN" '
    .user_id=$u | .types=($types|split(" ")) |
    (if $warn=="" then . else .backup_warning=$warn end) |
    .package += {name:$n, label:$l, icon:$i, signers:$identity.signers, versionCode:$identity.versionCode,
                 apk:{count:$c, payloads:$payloads}}'
}

# Check package name, signer set, version and split count BEFORE creating a
# session. Use the framework's cluster parser for split apps when available.
check_apks() { # expected version (optional), expected signers (optional)
  set -- "$1" "$2" "$APK_DIR"/*.apk
  _count=$(($#-2))
  for _apk in "$APK_DIR"/*.apk; do
    regular_input "$_apk" || return 1
    case "${_apk##*/}" in [.-]*|*[!A-Za-z0-9_.-]*) return 1 ;; esac
  done
  # System APKs and imported monolithic APKs may have a vendor filename.
  if [ "$_count" = 1 ]; then
    _info="$(apk_info archive "$3")" || return 1
    [ "$3" = "$APK_DIR/base.apk" ] || mv "$3" "$APK_DIR/base.apk" || return 1
  elif ! _info="$(apk_info archive "$APK_DIR")"; then
    # On ROMs which only accept a single file, require all members to
    # have the very same identity before opening an install session.
    _base="$(apk_info archive "$APK_DIR/base.apk")" || return 1
    for _one in "$APK_DIR"/*.apk; do
      [ "$_one" != "$APK_DIR/base.apk" ] || continue
      _part="$(apk_info archive "$_one")" && [ "$_part" = "$_base" ] || return 1
    done
    _info="$(printf '%s' "$_base" | "$JQ" -c --argjson n "$_count" '.count=$n')" || return 1
  fi
  [ "$(jget "$_info" .count)" = "$_count" ] || return 1
  [ -z "$1" ] || [ "$(jget "$_info" .versionCode)" = "$1" ] || return 1
  [ -z "$2" ] || [ "$(jget "$_info" .signers)" = "$2" ] || return 1
  EXPECTED="$_info"
  EXPECTED_SIGNERS="$(jget "$EXPECTED" .signers)"
  if fw pm path --user "$U" "$PKG" >/dev/null 2>&1; then
    _live="$(apk_info installed "$PKG")" && [ "$(jget "$_live" .signers)" = "$EXPECTED_SIGNERS" ] || return 1
  fi
}

stage_apks() {
  EXPECTED_SIGNERS="$("$JQ" -r '.package.signers // empty' "$M")" || return 1
  APK_DIR=""; EXPECTED=""
  [ "$DATAONLY" != true ] && want_item apk || return 0
  _apkrows="$("$JQ" -r '
    if .package.apk.payloads!=null then (.package.apk.payloads[]|[.file,.sha256,.bytes])
    else (.package.apk.files[]?|[.,"-","-"]) end | @tsv' "$M")" || return 1
  [ -n "$_apkrows" ] || return 0
  APK_DIR="$RESTORE_TMP/apks"; mkdir -m 700 "$APK_DIR" || return 1
  while read -r _name _hash _size; do
    _in="$RESTORE_TMP/packed"
    regular_input "$REF/$_name" && cp "$REF/$_name" "$_in" &&
      { [ "$_hash" = - ] || [ "$(file_hash "$_in")" = "$_hash" ]; } &&
      { [ "$_size" = - ] || [ "$(stat -c %s "$_in")" = "$_size" ]; } || return 1
    case "$_name" in
      *.age)
        dec_age "$_in" > "$RESTORE_TMP/decrypted" || return 1
        _in="$RESTORE_TMP/decrypted"; _name="${_name%.age}" ;;
    esac
    "$ZSTD" -dqc "$_in" > "$APK_DIR/${_name%.zst}" || return 1
    TTOTAL=$((TTOTAL+1))
  done <<EOF
$_apkrows
EOF
  check_apks "$("$JQ" -r '.package.versionCode // empty' "$M")" "$EXPECTED_SIGNERS"
}

# system_server needs shell_data_file. Copy only the verified APKs here, never
# application data. A pre-existing install cannot mask a failed session.
install_apks() (
  _stage_new || exit 1
  _pmroot="$STAGE_NEW"; _session=""
  trap 'if [ -n "$_session" ]; then fw pm install-abandon "$_session" >/dev/null 2>&1; fi; _stage_free "$_pmroot"' EXIT
  chmod 711 "$_pmroot" || exit 1
  for _apk in "$APK_DIR"/*.apk; do
    _copy="$_pmroot/${_apk##*/}"
    cp "$_apk" "$_copy" && chmod 644 "$_copy" && cmp -s "$_apk" "$_copy" || exit 1
  done
  exec_ns restorecon -R "$_pmroot" 2>/dev/null || exit 1
  _result="$(fw pm install-create $(pm_install_flags) $(installer_flag "$1") --user "$U" 2>&1)" || exit 1
  _session="$(printf '%s\n' "$_result" | sed -n 's/^Success.*\[\([0-9]*\)\].*/\1/p')"
  case "$_session" in ''|*[!0-9]*) _session=""; exit 1 ;; esac
  for _copy in "$_pmroot"/*.apk; do
    _split="${_copy##*/}"
    _result="$(fw pm install-write "$_session" "$_split" "$_copy" 2>&1)" || exit 1
    case "$_result" in Success*) ;; *) exit 1 ;; esac
  done
  _result="$(fw pm install-commit "$_session" 2>&1)" || exit 1
  case "$_result" in Success*) _session="" ;; *) exit 1 ;; esac
  _now="$(apk_info installed "$PKG")" &&
    "$JQ" -ne --argjson actual "$_now" --argjson expected "$EXPECTED" '
      def identity: {package,versionCode,signers,count};
      ($actual | identity)==($expected | identity)' >/dev/null
)

live_app() {
  fw pm path --user "$U" "$PKG" >/dev/null 2>&1 || return 1
  _live="$(apk_info installed "$PKG")" || return 1
  [ -z "${EXPECTED_SIGNERS:-}" ] || [ "$(jget "$_live" .signers)" = "$EXPECTED_SIGNERS" ] || return 1
  _data="/data/user/$U/$PKG"
  wait_datadir "$_data" || return 1
  _data="$(app_data_parent)/$PKG"
  canonical_existing "$_data" &&
    LIVEU="$(stat -c %u "$_data")" && LIVEG="$(stat -c %g "$_data")" &&
    [ "$LIVEU" -gt 0 ] && [ $(( LIVEU / 100000 )) = "$U" ] &&
    [ "$LIVEU" = "$(jget "$_live" .uid)" ] || return 1
  LIVECTX="$(exec_ns ls -Zd "$_data" 2>/dev/null | cut -d' ' -f1)"
}
