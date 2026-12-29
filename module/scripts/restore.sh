#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Work on private copies. Never feed a second read of a shared archive to tar.
restore_tmp() {
  [ -n "${RESTORE_TMP:-}" ] && [ -d "$RESTORE_TMP" ] && return 0
  RESTORE_TMP="$(mktemp -d "$STAGING/restore.$OPID.XXXXXXXX")" &&
    chmod 700 "$RESTORE_TMP" || return 1
  # One subshell per batch item. Reclaim its extracted data before the
  # next app's space check. The worker also cleans up after interrupted jobs.
  if [ "${IN_BATCH:-0}" = 1 ]; then trap 'rm -rf "$RESTORE_TMP"' EXIT; fi
}

canonical_existing() {
  case "$1" in /*) ;; *) return 1 ;; esac
  [ -e "$1" ] && [ ! -L "$1" ] && [ "$(exec_ns realpath "$1" 2>/dev/null)" = "$1" ] &&
    [ "$(realpath "$1" 2>/dev/null)" = "$1" ]
}
regular_input() { canonical_existing "$1" && [ -f "$1" ] && [ -s "$1" ]; }

# Android also supports /data/user/0 as an alias for the legacy /data/data
# directory. Return only that exact physical directory, in both namespaces.
app_data_parent() {
  if [ "$U" = 0 ] && [ "$(realpath /data/user/0 2>/dev/null)" = /data/data ] &&
    [ "$(exec_ns realpath /data/user/0 2>/dev/null)" = /data/data ]; then
    printf '%s' /data/data
  else
    printf '/data/user/%s' "$U"
  fi
}

file_hash() {
  _fh="$(sha256sum < "$1")" || return 1
  _fh="${_fh%% *}"
  [ "${#_fh}" = 64 ] && printf '%s' "$_fh"
}

archive_decode() { # file, digest, private tar, encryption, optional external format flag
  regular_input "$1" && cp "$1" "$RESTORE_TMP/input" || return 1
  if [ "${5:-}" != external ] || [ "$2" != - ]; then
    [ "${#2}" = 64 ] && [ "$(file_hash "$RESTORE_TMP/input")" = "$2" ] || return 1
  fi
  case "${4:-none}" in
    age|age-scrypt) [ -n "$PW" ] && dec_age "$RESTORE_TMP/input" > "$RESTORE_TMP/packed" || return 1 ;;
    none) mv -f "$RESTORE_TMP/input" "$RESTORE_TMP/packed" || return 1 ;;
    *) return 1 ;;
  esac
  case "${1%.age}" in
    *.tar.gz) "$GZIP" -dc ;;
    *.tar.lz4) "$ZSTD" -dq --format=lz4 -c ;;
    *.tar.zst) "$ZSTD" -dqc ;;
    *.tar) cat ;;
    *) return 1 ;;
  esac < "$RESTORE_TMP/packed" > "$3" || return 1
  rm -f "$RESTORE_TMP/input" "$RESTORE_TMP/packed"
  [ -s "$3" ]
}

# Use the same GNU tar parser for listing and extraction. Escape quoting makes
# newlines and backslashes unambiguous. Unsupported tar variants fail closed.
inspect_tar() { # tar file, allowed subtree(s), "." for a private container
  [ -n "$2" ] && [ -s "$1" ] || return 1
  # GNU tar can accept an archive ending immediately after the last file.
  # Require two full, zero-filled end blocks even for uncompressed input.
  dd if=/dev/zero of="$RESTORE_TMP/end" bs=1024 count=1 2>/dev/null &&
    tail -c 1024 "$1" > "$RESTORE_TMP/tail" &&
    cmp -s "$RESTORE_TMP/end" "$RESTORE_TMP/tail" || return 1
  # In the C locale tar also escapes printable UTF-8 bytes as octal. Keep
  # international filenames literal while still rejecting escaped controls.
  LC_ALL=C.UTF-8 exec_ns "$TAR" --quoting-style=escape -tf "$1" > "$RESTORE_TMP/names" 2>"$RESTORE_TMP/warnings" &&
    [ ! -s "$RESTORE_TMP/warnings" ] && [ -s "$RESTORE_TMP/names" ] &&
    LC_ALL=C.UTF-8 exec_ns "$TAR" --numeric-owner --quoting-style=escape -tvf "$1" > "$RESTORE_TMP/types" 2>/dev/null || return 1
  # Reject links, devices, sockets, FIFOs, set-id files and unknown types.
  # Android sets group inheritance on some data directories. GNU tar with
  # --no-same-permissions drops that bit when extracting to the private tree.
  while IFS= read -r _line; do
    case "$_line" in [-d]??[sS]*|-?????[sS]*) return 1 ;; [-d]*) ;; *) return 1 ;; esac
  done < "$RESTORE_TMP/types"
  [ -s "$RESTORE_TMP/types" ] || return 1
  shift
  while IFS= read -r _member; do
    case "$_member" in /*|*//*|*\\*|*[[:cntrl:]]*) return 1 ;; esac
    _member="${_member%/}"; _member="${_member#./}"
    [ "$_member" = . ] && [ "$1" = . ] && continue
    case "/$_member/" in *//*|*/./*|*/../*) return 1 ;; esac
    _allowed=0
    for _prefix in "$@"; do
      [ -n "$_prefix" ] || continue
      case "$_member" in "$_prefix"|"$_prefix"/*) _allowed=1 ;; esac
      [ "$_prefix" = . ] && _allowed=1
    done
    [ "$_allowed" = 1 ] || return 1
  done < "$RESTORE_TMP/names"
}

unpack_checked() {
  _tarfile="$1"; _outdir="$2"; shift 2
  inspect_tar "$_tarfile" "$@" && mkdir -m 700 "$_outdir" &&
    exec_ns "$TAR" --no-same-owner --no-same-permissions -xf "$_tarfile" -C "$_outdir" 2>/dev/null
}

# Only the selected leaf crosses into the live tree. Copy under a private
# sibling first (Android storage policies can prevent cross-directory renames).
# Pin the physical parent in init's namespace. Block cancellation only for the
# two renames. On rollback failure keep the old copy for manual recovery.
replace_leaf() { # private source, absolute target
  [ -e "$1" ] && [ ! -L "$1" ] && [ -n "${2##*/}" ] || return 1
  exec_ns sh -c '
    umask 077
    cd -P "$2" && [ "$(pwd -P)" = "$2" ] || exit 1
    dst="./$3"
    [ ! -L "$dst" ] || exit 1
    work=$(mktemp -d ./.vdrestore.XXXXXXXX) || exit 1
    cp -a "$1" "$work/new" || { rm -rf "$work"; exit 1; }
    trap "" TERM HUP INT
    [ ! -L "$dst" ] || exit 1
    if [ -e "$dst" ]; then
      mv -T "$dst" "$work/old" || { rm -rf "$work/new"; exit 1; }
    fi
    if ! mv -T "$work/new" "$dst"; then
      if [ -e "$work/old" ]; then mv -T "$work/old" "$dst" || exit 1; fi
      rm -rf "$work"
      exit 1
    fi
    rm -rf "$work"
  ' sh "$1" "${2%/*}" "${2##*/}"
}

# Path backups may be read from many places. Only a confirmed user media
# leaf can be replaced by this generic restore operation. Application and
# system trees have their own restore flows.
path_restore_ok() {
  repo_user "$U" || return 1
  case "$1" in *//*|*/|*/./*|*/.|*/../*|*/..|*[[:cntrl:]]*) return 1 ;; esac
  _media="/data/media/$U"
  case "$1" in
    "$_media"/*) _rel="${1#"$_media"/}" ;;
    "/storage/emulated/$U/"*) _rel="${1#"/storage/emulated/$U/"}" ;;
    /sdcard/*) [ "$U" = 0 ] || return 1; _rel="${1#/sdcard/}" ;;
    *) return 1 ;;
  esac
  case "${_rel%%/*}" in ''|.*|[Aa][Nn][Dd][Rr][Oo][Ii][Dd]|[Vv][Dd][Bb][Aa][Cc][Kk][Uu][Pp]) return 1 ;; esac
  PATH_TARGET="$_media/$_rel"
  canonical_existing "${PATH_TARGET%/*}" && [ ! -L "$PATH_TARGET" ] || return 1
  if [ -e "$PATH_TARGET" ]; then canonical_existing "$PATH_TARGET" || return 1; fi
  # A bind mount can resolve to a lexical path identical to the input.
  exec_ns sh -c '
    [ -r /proc/self/mountinfo ] || exit 1
    while read -r id parent dev root mount rest; do
      case "$mount" in "$1"/*) mount=$(printf "%b" "$mount")
        case "$2/" in "$mount/"*) exit 1 ;; esac
        case "$mount/" in "$2/"*) exit 1 ;; esac ;;
      esac
    done < /proc/self/mountinfo
  ' sh "$_media" "$PATH_TARGET"
}

# Only direct children of a typed repository are valid. Pin both the
# displayed source and a digest of the exact (possibly encrypted) manifest.
typed_ref() {
  repo_user "$U" || return 1
  if [ "$1" = .special ] && [ "${REF%/*}" != "/data/media/$U/VDBackup/$1" ]; then
    _known=0
    while IFS= read -r _path; do
      [ "${REF%/*}" != "$(direct_root "$_path")/$1" ] || { _known=1; break; }
    done <<EOF
$(local_dest_roots)
EOF
    [ "$_known" = 1 ] && repo_stamp "${REF##*/}" || return 1
  else
    [ "${REF%/*}" = "/data/media/$U/VDBackup/$1" ] || return 1
  fi
  canonical_existing "$REF" &&
    regular_input "$REF/manifest.json"
}
path_manifest() {
  PATH_MANIFEST="$REF/manifest.json"
  if [ -e "$REF/manifest.full.age" ]; then PATH_MANIFEST="$REF/manifest.full.age"; fi
  regular_input "$PATH_MANIFEST" && PATH_HASH="$(file_hash "$PATH_MANIFEST")"
}

# Resolve a reference from its approved repository, package and user. The
# manifest cannot redirect the operation to a different installed package.
app_reference() {
  U="$(jget "$ARGS" '.user // 0')"
  case "$U" in ''|*[!0-9]*) return 1 ;; esac
  _parent="${REF%/*}"; PKG="${_parent##*/}"; _root="${_parent%/*}"
  repo_app_ref "$PKG/${REF##*/}" || return 1
  _requested="$(jget "$ARGS" '.package // empty')"
  [ -z "$_requested" ] || [ "$_requested" = "$PKG" ] || return 1
  if [ "$_root" != "$(backups_dir "$U")" ]; then
    _known=0
    while IFS= read -r _path; do
      [ "$_root" != "$_path" ] || { _known=1; break; }
    done <<EOF
$(local_dest_roots)
EOF
    [ "$_known" = 1 ] || return 1
    case "$REF" in /sdcard/*) REF="/data/media/0/${REF#/sdcard/}" ;; esac
  fi
  canonical_existing "$REF" && [ -d "$REF" ] && regular_input "$REF/manifest.json" &&
    { [ ! -e "$REF/manifest.full.age" ] || regular_input "$REF/manifest.full.age"; }
}

copy_manifest() {
  regular_input "$1/manifest.json" && cp "$1/manifest.json" "$2" &&
    "$JQ" -se 'length==1 and (.[0]|type=="object")' "$2" >/dev/null || return 1
  if [ -e "$1/manifest.json.sha256" ]; then
    regular_input "$1/manifest.json.sha256" &&
      [ "$(file_hash "$2")" = "$(cat "$1/manifest.json.sha256")" ] || return 1
  fi
}

# Differential versions name their full base within the same package.
# Never proceed with a manual delete if that check cannot be completed.
dependent_versions() (
  parent="${1%/*}"
  valid_pkg "${parent##*/}" || exit 0
  ls -A "$parent" >/dev/null || exit 1
  for ver in "$parent"/*; do
    [ "$ver" != "$1" ] && [ -d "$ver" ] && [ ! -L "$ver" ] &&
      [ -e "$ver/manifest.json" ] || continue
    regular_input "$ver/manifest.json" || exit 1
    "$JQ" -rs --arg b "${1##*/}" --arg name "${ver##*/}" '
      .[] | select(.mode=="differential" and .base==$b) | $name' "$ver/manifest.json" || exit 1
  done
  exit 0
)

app_manifest_ok() {
  "$JQ" -se --arg p "$PKG" --arg u "$U" '
    length==1 and (.[0] |
      (.format_version//1)==1 and .kind==null and .package.name==$p and ((.user_id//0)|tostring)==$u and
      ((.package.signers // "") | test("^([a-f0-9]{64}(,[a-f0-9]{64})*)?\\z")) and
      ((.mode//"full")=="full" or .mode=="differential") and
      (.items|type=="array") and
      ([.items[].type]|unique|length)==(.items|length) and
      ((.package.apk.files // []) as $files | ($files | type=="array") and
        (($files|length)+(.items|length)>0) and
        (.package.apk.payloads==null or ($files|length)==0 or any($files[]; IN("base.apk.zst","base.apk.zst.age"))) and
        all($files[]; test("^[a-zA-Z0-9_][a-zA-Z0-9_.-]*[.]apk[.]zst([.]age)?\\z")) and
        ($files|map(sub("[.]age$";""))|unique|length)==($files|length) and
        (if .package.apk.payloads==null then .version==null or ($files|length)==0 else
          (.package.apk.payloads|type=="array") and (.package.apk.payloads|map(.file))==$files and
          all(.package.apk.payloads[]; (.bytes|type=="number" and .>0) and
            (.sha256|test("^[a-f0-9]{64}\\z"))) end)) and
      all(.items[]; (.type|IN("data","data_de","external","obb","media","profiles")) and
        (.snapshot_sha256==null or (.snapshot_sha256|test("^[a-f0-9]{64}\\z"))) and
        (.archive|test("^[a-z_]+[.]tar([.](gz|zst|lz4))?([.]age)?\\z")) and
        (.type==(.archive|split(".")[0])) and
        (if .archive|endswith(".age") then (.encryption//"age"|IN("age","age-scrypt"))
         else (.encryption//"none")=="none" end) and
        (.sha256|test("^[a-f0-9]{64}\\z"))))' "$1" >/dev/null
}

# A legacy v1 backup has only the package version code. Newer manifests
# also bind the exact timestamp and nonce of the selected version.
app_version_ok() {
  repo_app_ref "$PKG/$2" &&
    "$JQ" -e --arg v "$2" --arg vc "${2##*_}" '
      (.package.versionCode|tostring)==$vc and ((has("version")|not) or .version==$v)' "$1" >/dev/null
}

# Decode once and list/extract only this private copy. Never give tar a
# shared package parent. Apply incremental operations only in the sandbox.
stage_archive() { # ref manifest item-type output-dir
  _record="$("$JQ" -ce --arg t "$3" '.items[]|select(.type==$t)' "$2")" || return 1
  _name="$(jget "$_record" .archive)"; _digest="$(jget "$_record" .sha256)"
  case "$_name" in *.age) _codec=age ;; *) _codec=none ;; esac
  _tar="$RESTORE_TMP/decoded.tar"
  archive_decode "$1/$_name" "$_digest" "$_tar" "$_codec" || return 1
  if [ "$3" = profiles ]; then
    unpack_checked "$_tar" "$4" "ref/$PKG" "cur/$U/$PKG" || return 1
    [ -d "$4/ref/$PKG" ] || [ -d "$4/cur/$U/$PKG" ] || return 1
  elif [ -d "$4" ]; then
    inspect_tar "$_tar" "$PKG" && incremental_safe "$_tar" &&
      exec_ns "$TAR" --no-same-owner --no-same-permissions --listed-incremental=/dev/null -xf "$_tar" -C "$4" &&
      [ -d "$4/$PKG" ] || return 1
  else
    unpack_checked "$_tar" "$4" "$PKG" && [ -d "$4/$PKG" ] || return 1
  fi
  rm -f "$_tar"
}

# A malformed list must never turn into an unrestricted restore.
restore_selection() {
  RITEMS="$(jget "$ARGS" '
    if .items==null then ""
    else .items |
      if type=="array" and length>0 and all(.[]; IN("apk","data","data_de","external","obb","media","profiles"))
      then join(" ") else error("invalid items") end
    end')"
}

# APK-only encryption and legacy plaintext manifests. Probe only a selected
# payload from the validated inventory, never an arbitrary sidecar.
restore_password() {
  _protected="$("$JQ" -r --arg wanted "$RITEMS" --arg data "${DATAONLY:-}" '
    def selected($t): $wanted=="" or ($wanted|split(" ")|index($t))!=null;
    [.items[] | select(selected(.type)) | .archive] +
      [ .package.apk.files[]? | select($data!="true" and selected("apk")) ] |
    map(select(endswith(".age"))) | .[0] // empty' "$M")" ||
    { finish false ERR_BAD_REF; return 1; }
  [ -n "$_protected" ] || return 0
  regular_input "$REF/$_protected" || { finish false ERR_UNSAFE_ARCHIVE; return 1; }
  [ -n "$PW" ] || PW="$(default_pass "$PKG")"
  [ -n "$PW" ] || PW="$1"
  [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return 1; }
  crypto_available || { finish false "$CRYPTO_CODE"; return 1; }
  dec_age "$REF/$_protected" >/dev/null 2>&1 && return 0
  if [ -n "$1" ] && [ "$PW" != "$1" ]; then
    PW="$1"
    dec_age "$REF/$_protected" >/dev/null 2>&1 && return 0
  fi
  finish false ERR_CRYPTO_PASS
  return 1
}

# GNU dump directories can request renames. Accept ordinary immediate
# child records only. Unsupported incremental metadata is a hard failure.
incremental_safe() {
  LC_ALL=C.UTF-8 exec_ns "$TAR" --incremental --numeric-owner --quoting-style=escape -tvvf "$1" > "$RESTORE_TMP/incr" || return 1
  while IFS= read -r _row; do
    case "$_row" in
      ''|[-d]?????????\ *) ;;
      [DYN]\ *) case "${_row#??}" in ''|.|..|*/*|*\\*) return 1 ;; esac ;;
      *) return 1 ;;
    esac
  done < "$RESTORE_TMP/incr"
}

stage_items() {
  _mode="$("$JQ" -r '.mode // "full"' "$M")"
  if [ "$_mode" = differential ]; then
    _bn="$("$JQ" -r '.base // empty' "$M")"
    case "$_bn" in ''|.*|*[!A-Za-z0-9._-]*) return 1 ;; esac
    RBASE="${REF%/*}/$_bn"
    BM="$RESTORE_TMP/base.json"
    canonical_existing "$RBASE" && copy_manifest "$RBASE" "$BM" &&
      app_manifest_ok "$BM" && "$JQ" -e '(.mode//"full")=="full"' "$BM" >/dev/null || return 1
    app_version_ok "$BM" "$_bn" || return 1
    _expected_base="$("$JQ" -r '.base_sha256 // empty' "$M")" || return 1
    if [ -n "$_expected_base" ]; then
      [ "$(file_hash "$BM")" = "$_expected_base" ] || return 1
    else
      # Only legacy differential manifests predate base digests.
      "$JQ" -e '.version==null' "$M" >/dev/null || return 1
    fi
  fi
  # A batch shares a union of types. Single restores must match every
  # explicit selection. A batch item with an empty intersection also fails.
  "$JQ" -ne --arg selected "$RITEMS" --arg batch "${IN_BATCH:-0}" --slurpfile m "$M" '
    ($selected | split(" ") | map(select(length>0))) as $want |
    ([$m[0].items[].type] + (if ($m[0].package.apk.files|length)>0 then ["apk"] else [] end)) as $have |
    ($batch=="1" or ($want-$have|length)==0)' >/dev/null || return 1
  TTOTAL=0
  for _type in data data_de external obb media profiles; do
    want_item "$_type" || continue
    _present="$("$JQ" -r --arg t "$_type" 'any(.items[]; .type==$t)' "$M")" || return 1
    [ "$_present" = true ] || continue
    _dst="$RESTORE_TMP/$_type"
    if [ "$_mode" = differential ] && [ "$_type" != profiles ]; then
      stage_archive "$RBASE" "$BM" "$_type" "$_dst" || return 1
    fi
    stage_archive "$REF" "$M" "$_type" "$_dst" || return 1
    TTOTAL=$((TTOTAL+1))
  done
  return 0
}

# All of an app's data trees belong to the same operation. Keep their old
# versions until the last rename, ownership and labeling step has succeeded.
# Each work directory is a private sibling on the target's own volume. The
# package and all parent paths here come from a fixed set, never the archive.
apply_items() (
  _pending=""; _applied=0
  prepare_tree() {
    version_mkdir "$2" && canonical_existing "$2" && [ ! -L "$2/$PKG" ] || return 1
    _work="$(exec_ns mktemp -d "$2/.vdrestore.XXXXXXXX")" || return 1
    _pending="$_pending $1:$_work"
    exec_ns cp -a "$3" "$_work/new"
  }
  close_trees() {
    trap '' TERM HUP INT
    for _entry in $_pending; do
      _work="${_entry#*:}"
      exec_ns sh -c '
        cd -P "$1" && [ "$(pwd -P)" = "$1" ] || exit 1
        work="./$2"; dst="./$3"
        [ -d "$work" ] && [ ! -L "$work" ] || exit 1
        if [ "$4" != 1 ] && { [ -e "$work/old" ] || [ -f "$work/absent" ]; }; then
          if [ ! -e "$work/new" ]; then mv -T "$dst" "$work/new" || exit 1; fi
          if [ -e "$work/old" ]; then mv -T "$work/old" "$dst" || exit 1; fi
        fi
        rm -rf "$work"
      ' sh "${_work%/*}" "${_work##*/}" "$PKG" "$_applied" || audit "restore retained $_work for manual recovery"
    done
  }
  trap close_trees EXIT
  trap 'exit 1' TERM HUP INT
  for typ in data data_de external obb media profiles; do
    _tree="$RESTORE_TMP/$typ"
    [ -d "$_tree" ] || continue
    case "$typ" in
      data) parent="$(app_data_parent)" ;;
      data_de) parent="/data/user_de/$U" ;;
      external) parent="/data/media/$U/Android/data" ;;
      obb|media) parent="/data/media/$U/Android/$typ" ;;
      profiles)
        for _rel in "ref/$PKG" "cur/$U/$PKG"; do
          [ -d "$_tree/$_rel" ] || continue
          _owner="$LIVEU:$LIVEU"
          case "$_rel" in ref/*) _owner="1000:$(( LIVEU - U * 100000 + 40000 ))" ;; esac
          prepare_tree profiles "/data/misc/profiles/${_rel%/*}" "$_tree/$_rel" &&
            exec_ns chown -R "$_owner" "$_work/new" || exit 1
        done
        continue ;;
    esac
    prepare_tree "$typ" "$parent" "$_tree/$PKG" || exit 1
  done
  for _entry in $_pending; do
    _work="${_entry#*:}"
    parent="${_work%/*}"
    exec_ns sh -c '
      cd -P "$1" && [ "$(pwd -P)" = "$1" ] || exit 1
      work="./$2"; dst="./$3"
      [ -d "$work/new" ] && [ ! -L "$work" ] && [ ! -L "$dst" ] || exit 1
      trap "" TERM HUP INT
      if [ -e "$dst" ]; then mv -T "$dst" "$work/old" || exit 1
      else : > "$work/absent" || exit 1; fi
      mv -T "$work/new" "$dst"
    ' sh "$parent" "${_work##*/}" "$PKG" || exit 1
    remap_restored "${_entry%%:*}" "$parent/$PKG" || exit 1
  done
  _applied=1
)

# All application data targets live on /data. The private plan already
# contains the extracted payloads. Leave enough space for sibling copies
# and the additional APK copy in the PackageInstaller session.
plan_fits() {
  _available="$(fs_free "$STAGING")"
  _required=0
  for _part in data data_de external obb media profiles apks apks; do
    [ -d "$RESTORE_TMP/$_part" ] || continue
    _required="$(nsum "$_required" "$(du_bytes "$RESTORE_TMP/$_part")")"
  done
  ngt "$_available" 0 && ! ngt "$_required" "$_available"
}

# Imports, Mirrors and Restic snapshots share this checked installer and
# commit path. All decoding and integrity checks must finish beforehand.
restore_staged_app() {
  if [ -n "$APK_DIR" ]; then
    check_apks "$1" "$EXPECTED_SIGNERS" || { finish false ERR_INSTALL; return; }
  else
    [ "$TTOTAL" -gt 0 ] || { finish false ERR_NO_BACKUP; return; }
    live_app || { finish false ERR_INSTALL; return; }
  fi
  plan_fits || { finish false ERR_NO_SPACE; return; }
  [ "$(jget "$ARGS" .test)" != true ] || { finish true ERR_NONE; return; }
  freeze "$PKG"
  if [ -n "$APK_DIR" ]; then
    prog 55 installing "$PKG"
    install_apks "" && live_app || { finish false ERR_INSTALL; return; }
  fi
  prog 75 extracting "$PKG"
  apply_items || { finish false ERR_RESTORE; return; }
  audit "restore done $PKG"; notify restore_done "$PKG"
  finish true ERR_NONE
}

# Convert directory-based transports to the same private tree layout as
# Full backups. A remote directory is never a destination for a live sync.
stage_directory() {
  canonical_existing "$1" && [ -d "$1" ] && mkdir "$RESTORE_TMP/$2" || return 1
  # Android package lib is an installer-owned link, excluded in Full too.
  _skip=""
  case "$2" in data|data_de) _skip="--exclude=./lib" ;; esac
  exec_ns "$TAR" -C "$1" $_skip -cf "$RESTORE_TMP/item.tar" -- . &&
    unpack_checked "$RESTORE_TMP/item.tar" "$RESTORE_TMP/$2/$PKG" . || return 1
  TTOTAL=$((TTOTAL+1))
}

# An explicit selection must exist for a single restore. A batch spans a union
# of types and must still stage at least one item for every successful version.
transport_type_optional() {
  [ -z "$RITEMS" ] || [ "${IN_BATCH:-0}" = 1 ]
}

stage_transport_trees() {
  for _kind in data data_de external obb media; do
    want_item "$_kind" || continue
    if [ "$1" = mirror ]; then
      _src="$2/$_kind"
    else
      case "$_kind" in
        data) _src="$2/data/user/$U/$PKG" ;;
        data_de) _src="$2/data/user_de/$U/$PKG" ;;
        external) _src="$2/data/media/$U/Android/data/$PKG" ;;
        obb|media) _src="$2/data/media/$U/Android/$_kind/$PKG" ;;
      esac
    fi
    # New metadata lists the backed-up trees. An incremental sync can
    # leave old components at the destination. Never restore those.
    case " $TRANSPORT_TYPES " in
      *" $_kind "*) ;;
      " legacy ") [ -e "$_src" ] || [ -L "$_src" ] || { transport_type_optional && continue; return 1; } ;;
      *) transport_type_optional && continue; return 1 ;;
    esac
    stage_directory "$_src" "$_kind" || return 1
  done
  return 0
}

transport_start() {
  PKG="$(jget "$ARGS" '.package')"; U="$(jget "$ARGS" '.user // 0')"
  valid_pkg "$PKG" || { finish false ERR_NO_PACKAGE; return 1; }
  is_root_manager "$PKG" && { finish false ERR_ROOT_MANAGER; return 1; }
  repo_user "$U" && restore_selection && restore_tmp || { finish false ERR_BAD_REF; return 1; }
  resolve_dest
  case "$1:$DTYPE" in
    snapshot:restic|snapshot:rclone|mirror:local) ;;
    mirror:rclone) case "$DREMOTE" in ''|-*|*:*|*/*) finish false ERR_BAD_REF; return 1 ;; esac ;;
    *) finish false ERR_DEST_INCOMPAT; return 1 ;;
  esac
  transport_guard "$1" || return 1
  TTOTAL=0; APK_DIR=""; EXPECTED_SIGNERS=""; TRANSPORT_VC=""
}

want_item() {
  [ -z "$RITEMS" ] && return 0
  case " $RITEMS " in *" $1 "*) return 0 ;; *) return 1 ;; esac
}

transport_info() {
  regular_input "$1" && cp "$1" "$RESTORE_TMP/meta.json" &&
    "$JQ" -se --arg p "$PKG" --arg u "$U" 'length==1 and
      (.[0] | (.package.name // $p)==$p and ((.user_id // 0)|tostring)==$u and
        (.types==null or (.types|type=="array" and all(.[]; IN("data","data_de","external","obb","media")))))' "$RESTORE_TMP/meta.json" >/dev/null || return 1
  EXPECTED_SIGNERS="$("$JQ" -r '.package.signers // empty' "$RESTORE_TMP/meta.json")"
  TRANSPORT_VC="$("$JQ" -r '.package.versionCode // empty' "$RESTORE_TMP/meta.json")"
  TRANSPORT_TYPES="$("$JQ" -r 'if .types==null then "legacy" else .types|join(" ") end' "$RESTORE_TMP/meta.json")"
}

# Stage mirror APKs and verify new-format checksums. A legacy directory
# has no payload inventory. Its APK set must still pass Android's parser.
mirror_apks() {
  _dir="$1/apk"
  _expect="$("$JQ" -r '.package.apk.payloads | if .==null then -1 else length end' "$RESTORE_TMP/meta.json")" || return 1
  if [ "$_expect" -eq 0 ]; then
    case " $RITEMS " in *" apk "*) return 1 ;; esac
    return 0
  fi
  [ -d "$_dir" ] || { [ "$_expect" = -1 ] && [ -z "$RITEMS" ]; return; }
  APK_DIR="$RESTORE_TMP/apks"
  mkdir -m 700 "$APK_DIR" || return 1
  _nr=0
  for _apk in "$_dir"/*.apk.zst; do
    _name="${_apk##*/}"
    case "$_name" in [.-]*|*[!A-Za-z0-9_.-]*) return 1 ;; esac
    regular_input "$_apk" && cp "$_apk" "$RESTORE_TMP/input" || return 1
    if [ "$_expect" -ge 0 ]; then
      _sha="$(file_hash "$RESTORE_TMP/input")" && _size="$(stat -c %s "$RESTORE_TMP/input")" &&
        "$JQ" -e --arg f "$_name" --arg h "$_sha" --argjson b "$_size" '
        any(.package.apk.payloads[]; .file==$f and .sha256==$h and .bytes==$b)' "$RESTORE_TMP/meta.json" >/dev/null || return 1
    fi
    "$ZSTD" -dqc "$RESTORE_TMP/input" > "$APK_DIR/${_name%.zst}" || return 1
    _nr=$((_nr+1))
  done
  [ "$_expect" = -1 ] || [ "$_nr" = "$_expect" ]
}

# Restic stores uncompressed APKs at their original paths. Older snapshots
# do not have a count. Still parse and verify every APK before installing.
snapshot_apks() {
  _expect="$("$JQ" -r '.package.apk.count // -1' "$RESTORE_TMP/meta.json")" || return 1
  if [ "$_expect" = 0 ]; then transport_type_optional; return; fi
  _nr=0
  for _app in "$1"/data/app "$1"/system "$1"/product "$1"/vendor "$1"/system_ext "$1"/odm; do
    [ -d "$_app" ] || continue
    find "$_app" -type f -name '*.apk' > "$RESTORE_TMP/apk-paths" || return 1
    while IFS= read -r _apk; do
      _name="${_apk##*/}"
      case "$_name" in [.-]*|*[!A-Za-z0-9_.-]*) return 1 ;; esac
      if [ -z "$APK_DIR" ]; then APK_DIR="$RESTORE_TMP/apks"; mkdir -m 700 "$APK_DIR" || return 1; fi
      case "$_apk" in "$_app"/*) ;; *) return 1 ;; esac
      regular_input "$_apk" && [ ! -e "$APK_DIR/$_name" ] && cp "$_apk" "$APK_DIR/$_name" || return 1
      if [ "$_expect" != -1 ]; then
        _sha="$(file_hash "$APK_DIR/$_name")" && _size="$(stat -c %s "$APK_DIR/$_name")" &&
          "$JQ" -e --arg f "$_name" --arg h "$_sha" --argjson b "$_size" '
          any(.package.apk.payloads[]; .file==$f and .sha256==$h and .bytes==$b)' "$RESTORE_TMP/meta.json" >/dev/null || return 1
      fi
      _nr=$((_nr+1))
    done < "$RESTORE_TMP/apk-paths"
  done
  [ "$_expect" = -1 ] || [ "$_nr" = "$_expect" ]
}
