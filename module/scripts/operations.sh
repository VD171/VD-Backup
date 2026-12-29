#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Detached worker identity and progress, shared by helper.sh and worker.sh.
op_stat() {
  case "$1" in ''|0*|1|*[!0-9]*) return 1 ;; esac
  IFS= read -r _os_line 2>/dev/null < "/proc/$1/stat" || return 1
  # comm can contain spaces and ')'. The remaining fields start at state (#3).
  set -- ${_os_line##*) }
  case "$1" in Z|X|x) return 1 ;; esac
  OP_GROUP="$3"; OP_SESSION="$4"; OP_TICK="${20}"
  case "$OP_TICK" in ''|*[!0-9]*) return 1 ;; esac
}

# Register from the worker itself, after setsid (which can fork). Never write
# the launcher's $! over a worker that already finished or changed PID.
op_register() {
  op_stat "$$" || return 1
  printf '%s %s %s\n' "$$" "$OP_TICK" "$1" > "$LOGS/$1.pid.tmp" &&
    mv -f "$LOGS/$1.pid.tmp" "$LOGS/$1.pid"
}

# Verify argv positions without saving/logging the base64 arguments. Only
# cancel and legacy PID-only registrations need a /proc/cmdline read.
op_argv_matches() {
  timeout -s KILL 2 tr '\000' '\n' 2>/dev/null < "/proc/$OP_PID/cmdline" | {
    IFS= read -r _oa_shell && IFS= read -r _oa_path &&
    IFS= read -r _oa_verb && IFS= read -r _oa_id &&
    [ "$_oa_path" = "$MODDIR/scripts/worker.sh" ] && [ "$_oa_id" = "$1" ]
  }
}

op_live() {
  read -r OP_PID OP_START OP_ID 2>/dev/null < "$LOGS/$1.pid" || return 1
  if [ "$OP_PID" = starting ]; then
    case "$OP_START" in ''|*[!0-9]*) return 1 ;; esac
    _ol_age=$(( $(date +%s) - OP_START ))
    [ "$_ol_age" -ge 0 ] && [ "$_ol_age" -lt 5 ]; return
  fi
  op_stat "$OP_PID" || return 1
  if [ -z "$OP_START" ]; then op_argv_matches "$1"; return; fi
  [ "$OP_ID" = "$1" ] && [ "$OP_TICK" = "$OP_START" ]
}

op_signal() {
  # Recheck identity immediately before signalling. Only a verified session
  # leader owns the entire group (including tar and the compressor).
  [ "$OP_PID" != starting ] && op_argv_matches "$1" && op_stat "$OP_PID" || return 1
  [ -z "$OP_START" ] || [ "$OP_TICK" = "$OP_START" ] || return 1
  [ "$OP_GROUP" = "$OP_PID" ] && [ "$OP_SESSION" = "$OP_PID" ] || return 1
  kill -TERM -"$OP_PID" 2>/dev/null
}

op_terminal() {
  # A legacy worker could die mid-write, even after printing "done":true.
  # Only a single complete response can safely be returned to the WebUI.
  [ -s "$1" ] && "$JQ" -se 'length == 1 and .[0].done == true' "$1" >/dev/null 2>&1
}

# Called only after the worker is known to have exited, or by its own EXIT
# trap. Recheck AFTER checking liveness: finish may have won the race.
op_ended() {
  _oe_file="$LOGS/progress-$1.json"
  if op_terminal "$_oe_file"; then cat "$_oe_file"; return; fi
  _oe_json="{\"opid\":\"$1\",\"percent\":100,\"phase\":\"finished\",\"done\":true,\"ok\":false,\"code\":\"$2\"}"
  printf '%s\n' "$_oe_json" > "$_oe_file.$$.tmp" && mv -f "$_oe_file.$$.tmp" "$_oe_file"
  printf '%s\n' "$_oe_json"
}

op_forget() {
  rm -f "$LOGS/$1.pid" "$LOGS/$1.pid.tmp" "$LOGS/progress-$1.json.tmp"
  # Keep the updater deferred until the last sibling finishes.
  for _of_file in "$LOGS"/*.pid; do
    [ -f "$_of_file" ] || continue
    _of_id="${_of_file##*/}"; _of_id="${_of_id%.pid}"
    [ "$_of_id" = scheduler.loop ] && continue
    op_live "$_of_id" && return 0
  done
  rm -f "$STATE/apply.busy"
}
