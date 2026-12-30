#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later

# Temporary packs can be much bigger than the cache. Give restic and its
# rclone child a private directory on /data, independent of the launcher's
# TMPDIR. The worker EXIT trap also covers interrupted batches.
snapshot_prepare() {
  [ -z "${SNAP_TMP:-}" ] || return 0
  mkdir -p "$STATE/cache" || return 1
  SNAP_TMP="$(mktemp -d "$STAGING/restic.$OPID.XXXXXXXX")"
}

restic_run() { # subcommand, arguments
  _rs_cmd="$1"; shift
  # Bound outstanding packs and simultaneous uploads on phone/cloud links.
  case "$DREPO" in
    rclone:*) set -- -o rclone.connections=5 --pack-size=8 "$@" ;;
    rest:*)   set -- -o rest.connections=5 --pack-size=8 "$@" ;;
  esac
  # Backup commands use restic's default of no lock retries. A lock acquired
  # after preflight must fail promptly, even in the middle of a batch.
  # Preserve restore's existing wait on versions that support it.
  if [ "$_rs_cmd" = restore ] && exec_ns "$RESTIC" help 2>/dev/null | grep -q -- '--retry-lock'; then
    set -- --retry-lock=2m "$@"
  fi
  # Keep stderr separate from progress and snapshot listings. check also
  # reports integrity errors on stdout.
  if TMPDIR="$SNAP_TMP" XDG_CACHE_HOME="$STATE/cache" GOMAXPROCS=2 RESTIC_READ_CONCURRENCY=1 \
    snapshot_lock_exec "$RESTIC" -r "$DREPO" "$_rs_cmd" "$@" \
      >"$SNAP_TMP/$_rs_cmd.out" 2>"$SNAP_TMP/$_rs_cmd.err"; then
    case "$_rs_cmd" in
      backup|check|cat|restore)
        # A successful command can still leave a lock in the backend if
        # restic's deferred cleanup fails. Capture that warning alone.
        if grep -i 'error while unlocking:' "$SNAP_TMP/$_rs_cmd.err" > "$SNAP_TMP/unlock.warn"; then
          restic_failure "$_rs_cmd" 0 WARN_RESTIC_UNLOCK "$SNAP_TMP/unlock.warn" || :
        fi
        ;;
    esac
    return 0
  else
    return "$?"
  fi
}

# Preserve the actual diagnostic, including the first source error and the
# final fatal line. Never forward unfiltered tool output to the shareable
# op log. The private log can contain identifying app and file names.
restic_failure() { # subcommand, exit status, application error code, optional diagnostic file
  _rs_err="${4:-$SNAP_TMP/$1.err}"
  # Repository config is data and must never fall back into diagnostics.
  if [ -z "${4:-}" ] && [ "$1" != cat ] && { [ ! -s "$_rs_err" ] || [ "$1" = check ]; }; then
    cat "$SNAP_TMP/$1.out" >> "$_rs_err"
  fi
  _rs_fields="\"op\":\"$VERB\",\"opid\":\"$OPID\",\"mode\":\"snapshot\",\"code\":\"$3\",\"stage\":\"$1\",\"rc\":$2,\"user\":$U"
  [ "${IN_BATCH:-0}" != 1 ] || [ "${BATCH_I:-0}" = 0 ] || _rs_fields="$_rs_fields,\"batch_index\":$BATCH_I"
  if [ "$1:$2" = backup:3 ]; then _rs_fields="$_rs_fields,\"reason\":\"incomplete_snapshot\""; fi
  _rs_log="$LOGS/$OPID.restic.jsonl"
  # Read the password inside jq, never on the command line. Strip server
  # logins, signed URLs and authorization headers even from the private log.
  {
    if [ "$(wc -c < "$_rs_err")" -gt 16384 ]; then
      head -c 8192 "$_rs_err"; printf '\n[truncated]\n'; tail -c 8192 "$_rs_err"
    else cat "$_rs_err"; fi
  } | "$JQ" -Rsc --rawfile pass "$RESTIC_PASSWORD_FILE" --arg pkg "$PKG" \
      --argjson fields "{$_rs_fields}" '
      sub("[\\r\\n]+$";"") |
      gsub("(?i)(https?|sftp)://[^\\s\\\"]+";"[url]") |
      gsub("(?i)(authorization:|bearer |(password|passwd|token|secret|api[-_]?key)\"?\\s*[=:])[^\\n]*";"[secret]") |
      reduce ([($pass | sub("[\\r\\n]+$";"")), env.RESTIC_REST_PASSWORD, env.RESTIC_REST_USERNAME][]
        | strings | select(length>0)) as $secret (.; split($secret)|join("[secret]")) |
      $fields + {ts:(now|todate),package:$pkg,restic_error:(if length==0 then "[no output]" else . end)}
    ' > "$SNAP_TMP/failure.json" 2>/dev/null &&
    cat "$SNAP_TMP/failure.json" >> "$_rs_log" &&
    _rs_public="$("$JQ" -ec --arg repo "$DREPO" '
      .package as $pkg | .restic_error | split($repo) | join("[repo]") |
      (if $pkg != "" then split($pkg) | join("[app]") else . end) |
      # A slash in an HTTP status line or an I/O error is not a path.
      gsub("(?<literal>\\bHTTP/[0-9.]+(?= +[0-9]{3}\\b)|\\b(read/write|I/O)\\b)|" +
           "(?<host>[a-zA-Z0-9_-]+(\\.[a-zA-Z0-9_-]+)+)|" +
           "(?<path>(rclone:[^\\n ]|/)[^\\n]*?)(?=: |\\n|$)";
        if .literal then .literal
        elif .host then "[host]"
        elif .path|contains("/restic-temp-pack-") then "[temporary pack]"
        elif .path|test("/Android/data/\\[app\\]/cache(/|$)") then "[external cache]"
        elif .path|test("/user(_de)?/[0-9]+/\\[app\\]/(code_)?cache(/|$)") then "[app cache]"
        else "[path]" end) |
      gsub("by PID [0-9]+ on [^\\n]+";"by [owner]") |
      gsub("\"[^\"\\n]+\"";"[target]") |
      if length>768 then .[:512]+" ... "+.[-240:] else . end
    ' "$SNAP_TMP/failure.json" 2>/dev/null)" || _rs_public='"[diagnostic unavailable]"'
  audit_line "$_rs_fields,\"package\":\"$PKG\",\"restic_error\":$_rs_public"
  printf 'restic %s rc=%s batch_index=%s %s\n' "$1" "$2" "${BATCH_I:-0}" "$_rs_public" >&2
}

snapshot_is_lock_error() { # subcommand, exit status
  [ "$2" = 11 ] || { [ "$2" = 1 ] &&
    grep -qiE 'repository (is )?already locked' "$SNAP_TMP/$1.err"; }
}

snapshot_missing_repo() { # subcommand, exit status
  # Older versions share rc=1 across locks, missing config and bad passwords.
  [ "$2" = 10 ] || { [ "$2" = 1 ] &&
    grep -qiE 'unable to open config file:.*(does not exist|no such file|not found)' "$SNAP_TMP/$1.err"; }
}

snapshot_open_error() { # subcommand, exit status
  SNAP_OPEN_ERROR=ERR_RESTIC
  if snapshot_is_lock_error "$1" "$2"; then SNAP_OPEN_ERROR=ERR_RESTIC_LOCKED; fi
  restic_failure "$1" "$2" "$SNAP_OPEN_ERROR"
  return 1
}

snapshot_config_id() {
  "$JQ" -ers 'select(length==1) | .[0].id | strings | select(test("\\A[0-9a-f]{64}\\z"))' "$1" 2>/dev/null
}

snapshot_read_id() {
  SNAP_REPO_ID="$(snapshot_config_id "$SNAP_TMP/cat.out")" || {
    printf '%s\n' 'restic repository config did not contain a valid ID' > "$SNAP_TMP/cat.err"
    snapshot_open_error cat 1
    return 1
  }
}

snapshot_identify() {
  SNAP_OPEN_ERROR=""; SNAP_REPO_ID=""
  # Read only the repository config here. Its ID allows destination aliases
  # to contend on the same device mutex even during an exclusive check.
  # snapshot_open still takes a restic read lock to verify repository access.
  if restic_run cat --no-lock config; then
    snapshot_read_id
  else
    _rs_identify=$?
    snapshot_missing_repo cat "$_rs_identify" || snapshot_open_error cat "$_rs_identify"
  fi
}

snapshot_init() {
  restic_run init || { snapshot_open_error init "$?"; return 1; }
  snapshot_identify
}

snapshot_open() {
  SNAP_OPEN_ERROR=""
  SNAP_REPO_ID=""
  # Plain unlock lets restic decide which locks are stale. Never use
  # --remove-all, which would remove locks still held by other processes.
  restic_run unlock || { snapshot_open_error unlock "$?"; return 1; }
  # cat config takes a read lock without enumerating all existing snapshots.
  if restic_run cat config; then
    snapshot_read_id
  else
    snapshot_open_error cat "$?"
  fi
}
