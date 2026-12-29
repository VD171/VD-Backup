#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Plaintext for portable settings (including keys) stays on CE storage.
# Only flat regular files in the documented groups can enter a transaction.
config_tree_ok() (
  regular_input "$1/config.json" &&
    "$JQ" -se 'length==1 and (.[0]|type=="object" and (.format_version // 1)==1
      and (has("password")|not) and (has("batch_password")|not))' "$1/config.json" >/dev/null || exit 1
  if [ -e "$1/rclone.conf" ]; then [ -f "$1/rclone.conf" ] && [ ! -L "$1/rclone.conf" ] || exit 1; fi
  for name in jobs dests creds keys; do
    dir="$1/$name"
    [ ! -L "$dir" ] && mkdir -p "$dir" && chmod 700 "$dir" || exit 1
    for f in "$dir"/* "$dir"/.[!.]* "$dir"/..?*; do
      [ -e "$f" ] || [ -L "$f" ] || continue
      regular_input "$f" && chmod 600 "$f" || exit 1
      case "${f##*/}" in .*|*[[:cntrl:]]*) exit 1 ;; esac
      case "$name/${f##*/}" in
        jobs/*.json|dests/*.json)
          id="${f##*/}"; id="${id%.json}"
          dest_id_ok "$id" && "$JQ" -se --arg id "$id" --arg g "$name" '
            length==1 and (.[0]|type=="object" and (.id // $id)==$id and
            (if $g=="jobs" then (has("password")|not) and (has("batch_password")|not)
             else (.type//"local"|IN("local","rclone","gdrive","telegram","restic")) end))' "$f" >/dev/null || exit 1 ;;
        creds/*|keys/age.key|keys/age.pub) ;;
        *) exit 1 ;;
      esac
    done
  done
  migrate_destinations "$1/dests" "$1/creds" || exit 1
  # Check imported descriptors against the imported credentials before
  # merging. Missing references must not silently use this device's files.
  for f in "$1/dests"/*.json; do
    [ -f "$f" ] || continue
    id="${f##*/}"; id="${id%.json}"
    kind="$("$JQ" -er '.type // "local"' "$f")" || exit 1
    case "$kind" in
      local)
        path="$("$JQ" -er '(.path // "") | strings' "$f")" || exit 1
        [ -z "$path" ] || safe_local_dest "$path" || exit 1 ;;
      restic)
        ( SECRETS="$1" SECRETS_READY=1 restic_repo "$f" "$id" ) || exit 1 ;;
      rclone)
        if "$JQ" -e 'has("pass_file")' "$f" >/dev/null; then
          ( SECRETS="$1" SECRETS_READY=1 restic_repo "$f" "$id" ) || exit 1
        fi ;;
    esac
  done
  exit 0
)

config_root() {
  case "$1" in keys|creds|rclone.conf) root="$SECRETS" ;; *) root="$STATE" ;; esac
  live="$root/$1"; work="$root/.config-import"
}
# The journal is removed only after all renames, or a verified rollback.
# After a killed import, secrets_init recovers it before using the CE tree.
config_recover() (
  [ ! -L "$STATE/.config-pending" ] && [ ! -L "$STATE/.config-import" ] &&
    [ ! -L "$SECRETS/.config-import" ] || exit 1
  if [ -f "$STATE/.config-pending" ]; then
    for name in config.json jobs dests rclone.conf keys creds; do
      config_root "$name"
      if [ -e "$work/old/$name" ]; then
        if [ -e "$live" ]; then mv -T "$live" "$work/discard/$name" || exit 1; fi
        mv -T "$work/old/$name" "$live" && [ -e "$live" ] || exit 1
      elif [ -f "$work/absent/$name" ] && [ -e "$live" ]; then
        mv -T "$live" "$work/discard/$name" || exit 1
      fi
    done
    rm -f "$STATE/.config-pending" || exit 1
  fi
  rm -rf "$STATE/.config-import" "$SECRETS/.config-import"
)

config_apply() (
  for root in "$SECRETS" "$STATE"; do
    for sub in new old absent discard; do mkdir -p "$root/.config-import/$sub" || exit 1; done
  done
  for name in creds keys rclone.conf dests jobs config.json; do
    config_root "$name"
    [ -e "$1/$name" ] || continue
    [ ! -L "$live" ] || exit 1
    next="$work/new/$name"
    if [ -e "$live" ]; then
      case "$name" in
        config.json|rclone.conf) [ -f "$live" ] || exit 1 ;;
        *) [ -d "$live" ] || exit 1 ;;
      esac
      cp -a "$live" "$next" && version_tree_equal "$live" "$next" || exit 1
    else
      : > "$work/absent/$name" || exit 1
    fi
    case "$name" in
      config.json)
        if [ ! -e "$live" ]; then
          live="$work/empty.json"
          printf '{}\n' > "$live" || exit 1
        fi
        "$JQ" -se 'select(length==2 and all(.[]; type=="object")) |
          .[0] * .[1] | .format_version=1 | del(.staging_dir,.password,.batch_password)' "$live" "$1/$name" > "$next" &&
          regular_input "$next" && chmod 600 "$next" || exit 1 ;;
      rclone.conf)
        cp "$1/$name" "$next" && chmod 600 "$next" && cmp -s "$1/$name" "$next" || exit 1 ;;
      *)
        mkdir -p "$next" && chmod 700 "$next" || exit 1
        for f in "$1/$name"/*; do
          [ -f "$f" ] || continue
          target="$next/${f##*/}"
          cp "$f" "$target" && chmod 600 "$target" && cmp -s "$f" "$target" || exit 1
        done ;;
    esac
  done
  trap '' TERM INT HUP
  : > "$STATE/.config-pending" || exit 1
  for name in creds keys rclone.conf dests jobs config.json; do
    config_root "$name"
    [ -e "$work/new/$name" ] || continue
    if [ -e "$live" ]; then mv -T "$live" "$work/old/$name" || exit 1; fi
    mv -T "$work/new/$name" "$live" && [ -e "$live" ] || exit 1
  done
  rm -f "$STATE/.config-pending"
)

config_transfer() (
  config_recover || exit 1
  STAGING="$(mktemp -d "$SECRETS/.transfer.XXXXXXXX")" || exit 1
  trap 'rm -rf "$STAGING"' EXIT
  trap 'exit 1' TERM INT HUP
  # shellcheck disable=SC2034 # used by unpack_checked in restore.sh
  RESTORE_TMP="$STAGING"
  if [ "$VERB" = config-export ]; then
    set -- -c -C "$STATE" config.json
    for group in jobs dests; do
      [ ! -L "$STATE/$group" ] || exit 1
      [ ! -e "$STATE/$group" ] || set -- "$@" "$group"
    done
    set -- "$@" -C "$SECRETS" creds keys
    if [ -f "$SECRETS/rclone.conf" ]; then set -- "$@" rclone.conf; fi
    pack_checked "$STAGING/export.age" zstd:19 - "$@" || exit 1
    dir="${out%/*}"
    version_mkdir "$dir" && cd -P "$dir" && [ "$(pwd -P)" = "$dir" ] || exit 1
    out="./${out##*/}"
    [ ! -e "$out" ] && [ ! -L "$out" ] && incoming="$(mktemp ./.incoming.XXXXXXXX)" || exit 1
    trap 'rm -f "$incoming"; rm -rf "$STAGING"' EXIT
    cp "$STAGING/export.age" "$incoming" && cmp -s "$STAGING/export.age" "$incoming" &&
      mv -nT "$incoming" "$out" && [ ! -e "$incoming" ] && [ -s "$out" ] && [ ! -L "$out" ]
    exit $?
  fi
  regular_input "$IREF" && dec_age "$IREF" > "$STAGING/archive.zst" || exit 2
  "$ZSTD" -dqc "$STAGING/archive.zst" > "$STAGING/archive.tar" &&
    unpack_checked "$STAGING/archive.tar" "$STAGING/input" config.json jobs dests creds keys rclone.conf &&
    config_tree_ok "$STAGING/input" || exit 1
  prog 70 importing ""
  trap '' TERM INT HUP
  config_apply "$STAGING/input"; rc=$?
  config_recover || { audit "config recovery pending"; exit 1; }
  exit "$rc"
)

config_start() {
  PW="$(jget "$ARGS" '.password // empty')"
  [ -n "$PW" ] || { finish false ERR_CRYPTO_PASS; return 1; }
  crypto_available || { finish false "$CRYPTO_CODE"; return 1; }
  ce_ready || { finish false ERR_LOCKED; return 1; }
  secrets_init || { finish false ERR_CREDENTIAL_WRITE; return 1; }
}
config_export() {
  config_start || return
  prog 20 exporting ""
  # shellcheck disable=SC2034 # media_own uses the selected Android user
  U=0
  version_timestamp || { finish false ERR_TRANSFER; return; }
  folder="$(local_store "$(jget "$ARGS" '.dest // empty')" "$(backups_dir 0)")" && dest_ready "$folder" ||
    { finish false ERR_DEST_AUTH; return; }
  out="$folder/.export/vdbackup-config-$TS.tar.zst.age"
  locked_operation config config_transfer || { finish false ERR_TRANSFER; return; }
  media_own "${out%/*}"; media_own "$out"
  printf '{"opid":"%s","percent":100,"phase":"finished","done":true,"ok":true,"code":"ERR_NONE","path":"%s"}\n' \
    "$OPID" "$(jstr "$out")" > "$PROG.tmp" && mv -f "$PROG.tmp" "$PROG"
}
config_import() {
  config_start || return
  IREF="$(jget "$ARGS" .ref)"
  safe_local_dest "$IREF" && regular_input "$IREF" || { finish false ERR_NO_REF; return; }
  prog 30 importing ""
  locked_operation config config_transfer
  case "$?" in
    0) finish true ERR_NONE ;;
    2) finish false ERR_CRYPTO_PASS ;;
    *) finish false ERR_RESTORE ;;
  esac
}
