#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Scheduler supervision shared by boot, live installation and schedule saves.
d="${0%/*}"; [ "$d" = "$0" ] && d=.
MODDIR="$(cd "$d/.." 2>/dev/null && pwd)" || exit 1
SERVICE="$MODDIR/scripts/scheduler-service.sh"
HELPER="$MODDIR/scripts/helper.sh"
LOGS=/data/adb/vdbackup/logs
LOOPPID="$LOGS/scheduler.loop.pid"
# Keep the supervisor out of the worker *.pid namespace and log-prune.
WATCHPID="$LOGS/scheduler.watch"
STOPPED="$LOGS/scheduler.stopped"
HEARTBEAT="$LOGS/scheduler-heartbeat.jsonl"
LEGACYBOOT="$LOGS/scheduler.loop.boot"
INTERVAL=30
BOOTID="$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
SERVICE_REV=vd16
umask 077
. "$MODDIR/scripts/operations.sh" # op_stat reads PID start time, session and process group
. "$MODDIR/scripts/flock.sh"

scheduler_enabled() {
  [ -f "$SERVICE" ] && [ -f "$HELPER" ] && [ ! -e "$MODDIR/disable" ] && [ ! -e "$MODDIR/remove" ] && [ ! -f "$MODDIR/.scheduler.skip" ]
}

service_wanted() { scheduler_enabled && [ ! -e "$STOPPED" ]; }

scheduler_audit() {
  printf '{"ts":"%s",%s}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" >> "$LOGS/audit.jsonl" 2>/dev/null
}

scheduler_heartbeat() {
  # The loop is the only writer. Rotate by size and keep checks out of the
  # activity log so they cannot evict backup and gate events from an export.
  _hb_size="$(stat -c %s "$HEARTBEAT" 2>/dev/null)"
  case "$_hb_size" in ''|*[!0-9]*) _hb_size=0 ;; esac
  if [ "$_hb_size" -ge 524288 ]; then mv -f "$HEARTBEAT" "$HEARTBEAT.1" || return 1; fi
  _hb_uptime=
  read -r _hb_uptime _hb_idle < /proc/uptime || :
  _hb_uptime="${_hb_uptime%%.*}"
  case "$_hb_uptime" in ''|*[!0-9]*) _hb_uptime=null ;; esac
  printf '{"ts":"%s","op":"scheduler-heartbeat","pid":%s,"uptime_seconds":%s,%s}\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$$" "$_hb_uptime" "$1" >> "$HEARTBEAT"
}

service_live() {
  [ -r "$1" ] && IFS=' ' read -r service_pid service_start service_boot service_rev 2>/dev/null < "$1" &&
    [ -n "$BOOTID" ] && [ "$BOOTID" = "$service_boot" ] && op_stat "$service_pid" &&
    [ "$OP_TICK" = "$service_start" ] && [ "$OP_GROUP" = "$service_pid" ] && [ "$OP_SESSION" = "$service_pid" ]
}

stop_legacy_loop() {
  # VD9 recorded only the PID and boot ID. Check its original argv and session
  # so a PID reused in this boot cannot cause us to signal an unrelated process.
  [ -n "$BOOTID" ] && [ "$(cat "$LEGACYBOOT" 2>/dev/null)" = "$BOOTID" ] &&
    IFS= read -r legacy_pid 2>/dev/null < "$LOOPPID" && op_stat "$legacy_pid" &&
    [ "$OP_GROUP" = "$legacy_pid" ] && [ "$OP_SESSION" = "$legacy_pid" ] || return 0
  legacy_start="$OP_TICK"
  tr '\000' '\n' 2>/dev/null < "/proc/$legacy_pid/cmdline" | grep -qxF -- "$LOOPPID" &&
    tr '\000' '\n' 2>/dev/null < "/proc/$legacy_pid/cmdline" | grep -qxF -- "$HELPER" &&
    tr '\000' '\n' 2>/dev/null < "/proc/$legacy_pid/cmdline" | grep -qxF -- '    "$2" scheduler-tick >/dev/null 2>&1' &&
    op_stat "$legacy_pid" && [ "$OP_TICK" = "$legacy_start" ] && kill -TERM -"$legacy_pid" 2>/dev/null
  return 0
}

service_lock() {
  # Keep a single inode across installs. A killed loop releases its lock. The
  # explicit FD redirection is needed by mksh, which closes retained FDs on exec.
  command exec 9>>"$LOGS/scheduler.$1.lock" || return 2
  flock_fd 6 6>&9
}

register_service() {
  service_wanted && [ -n "$BOOTID" ] && mkdir -p "$LOGS" || exit 1
  if service_lock "$1"; then :; else
    [ "$?" = 1 ] || scheduler_audit '"op":"scheduler-error","reason":"lock"'
    exit 1
  fi
  # Match worker.sh's best-effort move out of the manager's app freezer.
  # setsid alone leaves the process in the caller's cgroup.
  moved=false
  echo "$$" 2>/dev/null > /sys/fs/cgroup/cgroup.procs && moved=true
  [ "$1" != loop ] || stop_legacy_loop
  op_stat "$$" && [ "$OP_GROUP" = "$$" ] && [ "$OP_SESSION" = "$$" ] || exit 1
  registration="$2"
  printf '%s %s %s %s\n' "$$" "$OP_TICK" "$BOOTID" "$SERVICE_REV" > "$registration.$$.tmp" &&
    mv -f "$registration.$$.tmp" "$registration" || exit 1
  trap 'rm -f "$registration"' EXIT
  trap 'exit 0' TERM INT
  service_wanted || exit 0
}

launch_service() {
  # Keep wait attached to the service even if setsid needs to fork first.
  setsid -w nohup sh "$SERVICE" "$1" 9>&- </dev/null >/dev/null 2>&1 &
}

stop_service() {
  service_live "$1" || return 0
  [ -z "${2:-}" ] || [ "$service_rev" != "$2" ] || return 0
  target_pid="$service_pid"; target_start="$service_start"
  kill -TERM -"$service_pid" 2>/dev/null || ! service_live "$1" || return 1
  attempts=0
  while service_live "$1" && [ "$service_pid:$service_start" = "$target_pid:$target_start" ]; do
    attempts=$((attempts + 1))
    [ "$attempts" -lt 10 ] || return 1
    sleep 0.1
  done
}

loop_tick() {
  # Keep only fixed failure labels in the audit log, since subprocess output
  # is not scrubbed. Callers close the daemon's lock before invoking a tick.
  if tick_json="$("$@" 2>/dev/null)"; then
    case "$tick_json" in '{"ok":true,'*|'{"ok":true}') return 0 ;; esac
  fi
  return 1
}

jobs_tick() (
  # A PID-only kill can leave a check in progress. Let it finish and prevent
  # the replacement loop from running another check at the same time. Neither
  # the helper nor any backup worker inherits this temporary lock.
  if service_lock tick; then
    loop_tick sh "$HELPER" scheduler-jobs-tick 9>&-
  else
    [ "$?" != 1 ] || return 2
    return 1
  fi
)

case "$1" in
  ensure)
    scheduler_enabled || exit 0
    mkdir -p "$LOGS" && rm -f "$STOPPED" || exit 1
    # A watcher waiting for its own child cannot discover an updated script.
    # Replace the watcher first. The loop is in a different session and the
    # new watcher will let its current tick finish before replacing it.
    stop_service "$WATCHPID" "$SERVICE_REV" || exit 1
    attempts=0
    until service_live "$WATCHPID" && service_live "$LOOPPID"; do
      service_wanted || exit 0
      case "$attempts" in
        0|3|6) service_live "$WATCHPID" || launch_service watch ;;
      esac
      # Still honour a save during supervisor restart backoff.
      if [ "$attempts" = 6 ] && ! service_live "$LOOPPID"; then launch_service run; fi
      attempts=$((attempts + 1))
      if [ "$attempts" -ge 10 ]; then
        scheduler_audit '"op":"scheduler-error","reason":"startup"'
        exit 1
      fi
      sleep 0.1
    done ;;
  watch)
    register_service watch "$WATCHPID"
    scheduler_audit "\"op\":\"scheduler-watch\",\"pid\":$$,\"cgroup_moved\":$moved"
    delay=1; upgrade_sent=
    while service_wanted; do
      if service_live "$LOOPPID"; then
        # Adopt a current loop after supervisor loss. An older loop needs to
        # reload the service code. Signal only its shell, leaving any running
        # tick or detached backup alone. Wait for the loop lock to be released.
        if [ "$service_rev" != "$SERVICE_REV" ] && [ "$upgrade_sent" != "$service_pid:$service_start" ]; then
          if kill -TERM "$service_pid" 2>/dev/null; then
            upgrade_sent="$service_pid:$service_start"
            scheduler_audit "\"op\":\"scheduler-restart\",\"reason\":\"service_upgrade\",\"pid\":$service_pid"
          fi
        fi
        delay=1
        sleep 10 9>&-
        continue
      fi
      # Normally wait for the child without adding another periodic wakeup.
      # It owns a separate session so losing either group leaves the other up.
      started=$(date +%s)
      launch_service run
      wait "$!"; rc=$?
      service_wanted || break
      service_live "$LOOPPID" && continue
      [ "$(($(date +%s) - started))" -lt 60 ] || delay=1
      scheduler_audit "\"op\":\"scheduler-restart\",\"reason\":\"loop_exit\",\"rc\":$rc,\"delay_seconds\":$delay"
      sleep "$delay" 9>&-
      [ "$delay" -ge 60 ] || delay=$((delay * 2))
      [ "$delay" -le 60 ] || delay=60
    done ;;
  run)
    register_service loop "$LOOPPID"
    rm -f "$LEGACYBOOT"
    scheduler_audit "\"op\":\"scheduler-start\",\"interval_seconds\":$INTERVAL,\"pid\":$$,\"cgroup_moved\":$moved"
    failures=0; auto_in=0
    while service_wanted; do
      service_live "$WATCHPID" || launch_service watch
      if [ "$auto_in" -eq 0 ]; then
        # Keep the package observer's previous 15-minute cadence and run it
        # separately so a slow inventory cannot delay scheduled backups.
        (loop_tick timeout -s KILL 120 sh "$HELPER" scheduler-auto-tick ||
          scheduler_audit '"op":"scheduler-error","reason":"auto_tick"') 9>&- &
        auto_in=$((900 / INTERVAL))
      fi
      # A jobs tick can legitimately take longer with large package sets. It
      # must finish dispatching after claiming a slot, so don't kill it midway.
      scheduler_heartbeat '"phase":"start"'
      jobs_tick 9>&-; tick_rc=$?
      case "$tick_rc" in
        0) tick_result=ok ;;
        2) tick_result=previous_check_running ;;
        *) tick_result=error ;;
      esac
      scheduler_heartbeat "\"phase\":\"end\",\"result\":\"$tick_result\""
      if [ "$tick_rc" = 0 ]; then
        [ "$failures" = 0 ] || scheduler_audit '"op":"scheduler-recovered"'
        failures=0
      elif [ "$tick_rc" = 1 ]; then
        [ "$failures" = 1 ] || scheduler_audit '"op":"scheduler-error","reason":"jobs_tick"'
        failures=1
      fi
      sleep "$INTERVAL" 9>&-
      auto_in=$((auto_in - 1))
    done ;;
  stop)
    # Publish intent before signalling either peer, including during startup.
    [ -d "$LOGS" ] || exit 0
    touch "$STOPPED" || exit 1
    result=0
    stop_service "$WATCHPID" || result=1
    stop_service "$LOOPPID" || result=1
    stop_legacy_loop
    exit "$result" ;;
  status|watch-status)
    target="$LOOPPID"; [ "$1" != watch-status ] || target="$WATCHPID"
    if ! scheduler_enabled; then echo disabled
    elif service_live "$target"; then echo running
    else echo stopped; fi ;;
  *) exit 1 ;;
esac
