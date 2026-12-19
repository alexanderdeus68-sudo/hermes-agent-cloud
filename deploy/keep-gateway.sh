#!/usr/bin/env bash
# keep-gateway.sh - keep the Hermes messaging gateway running.
#
# Why this exists: a manually started gateway, or one started by a chat client
# with --idle-exit, exits when idle or when something restarts it, and nothing
# brings it back. This supervises a persistent gateway (no --idle-exit) and
# restarts it if it exits. It is meant for Codespaces, which do not run systemd.
#
# Usage:
#   keep-gateway.sh start      # start the watchdog (one-time switch if needed)
#   keep-gateway.sh stop       # stop the watchdog and its gateway
#   keep-gateway.sh status     # show watchdog and gateway state
#   keep-gateway.sh check      # read-only diagnostics
#   keep-gateway.sh run        # foreground supervision loop
#
# Env overrides: HERMES, HERMES_PROFILE, HERMES_HOME.

set -u

HERMES="${HERMES:-/home/vscode/.local/bin/hermes}"
PROFILE="${HERMES_PROFILE:-default}"
HERMES_HOME="${HERMES_HOME:-$HOME/.hermes}"
LOG="$HERMES_HOME/gateway-watchdog.log"
GATEWAY_LOG="$HERMES_HOME/gateway-watchdog-gateway.log"
RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
PIDFILE="$RUNTIME/hermes-gateway-watchdog.pid"
LOCKFILE="$RUNTIME/hermes-gateway-watchdog.lock"
DAEMON_OUT="$RUNTIME/hermes-gateway-watchdog.out"
SELF="$(readlink -f "$0" 2>/dev/null || echo "$0")"

log() {
  printf '[%s] %s\n' "$(date -Is)" "$*" >>"$LOG" 2>/dev/null || true
}

watchdog_pid() {
  [ -f "$PIDFILE" ] || return 1
  local pid
  pid=$(cat "$PIDFILE" 2>/dev/null) || return 1
  [ -n "${pid:-}" ] || return 1
  kill -0 "$pid" 2>/dev/null || return 1
  tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null | grep -q 'keep-gateway.sh run' || return 1
  printf '%s\n' "$pid"
}

gateway_pid() {
  local pid=""
  if [ -f "$HERMES_HOME/gateway_state.json" ]; then
    pid=$(sed -n 's/.*"pid":[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$HERMES_HOME/gateway_state.json" 2>/dev/null | head -1)
  fi
  if [ -z "${pid:-}" ] || ! kill -0 "$pid" 2>/dev/null; then
    pid=$(pgrep -f 'hermes_cli\.main .*[[:space:]]gateway run' 2>/dev/null | head -1)
  fi
  [ -n "${pid:-}" ] && printf '%s\n' "$pid"
}

child=""
on_term() {
  log "watchdog signal received; stopping gateway"
  if [ -n "${child:-}" ]; then
    kill -TERM "$child" 2>/dev/null || true
    wait "$child" 2>/dev/null || true
  fi
  rm -f "$PIDFILE" 2>/dev/null || true
  exit 0
}

run() {
  exec 9>"$LOCKFILE"
  if ! flock -n 9; then
    log "another watchdog holds $LOCKFILE; exiting"
    exit 0
  fi
  printf '%s\n' "$$" >"$PIDFILE"
  trap on_term TERM INT
  log "watchdog started (pid $$, profile $PROFILE)"
  local delay=5 start_epoch rc uptime
  while true; do
    start_epoch=$(date +%s)
    log "starting persistent gateway (no --idle-exit)"
    "$HERMES" --profile "$PROFILE" gateway run --quiet --external-supervisor --replace >>"$GATEWAY_LOG" 2>&1 &
    child=$!
    wait "$child"
    rc=$?
    child=""
    uptime=$(( $(date +%s) - start_epoch ))
    log "gateway exited (rc=$rc) after ${uptime}s"
    if [ "$uptime" -ge 300 ]; then
      delay=5
    else
      delay=$(( delay * 2 ))
      [ "$delay" -gt 60 ] && delay=60
    fi
    log "restarting gateway in ${delay}s"
    sleep "$delay"
  done
}

start() {
  local pid i
  if pid=$(watchdog_pid); then
    echo "watchdog already running (pid $pid)"
    return 0
  fi
  rm -f "$PIDFILE" 2>/dev/null || true
  nohup setsid "$SELF" run >>"$DAEMON_OUT" 2>&1 < /dev/null &
  for i in $(seq 1 50); do
    if pid=$(watchdog_pid); then
      echo "watchdog started (pid $pid)"
      return 0
    fi
    sleep 0.1
  done
  echo "failed to start watchdog; see $LOG" >&2
  tail -20 "$LOG" >&2 2>/dev/null || true
  return 1
}

stop() {
  local pid i
  if pid=$(watchdog_pid); then
    kill -TERM "$pid" 2>/dev/null || true
    for i in $(seq 1 50); do
      kill -0 "$pid" 2>/dev/null || break
      sleep 0.1
    done
    kill -KILL "$pid" 2>/dev/null || true
    echo "watchdog stopped"
  else
    echo "watchdog not running"
  fi
  rm -f "$PIDFILE" 2>/dev/null || true
}

status() {
  local pid gpid
  if pid=$(watchdog_pid); then
    echo "watchdog: running (pid $pid)"
  else
    echo "watchdog: not running"
  fi
  echo "gateway:"
  "$HERMES" gateway status 2>&1 | head -20
  if gpid=$(gateway_pid); then
    echo "gateway pid: $gpid"
    printf 'gateway cmd: '
    tr '\0' ' ' <"/proc/$gpid/cmdline" 2>/dev/null
    echo
  fi
}

check() {
  local pid gpid cmd
  echo "hermes: $HERMES"
  echo "profile: $PROFILE"
  if pid=$(watchdog_pid); then
    echo "watchdog: running (pid $pid)"
  else
    echo "watchdog: not running"
  fi
  if gpid=$(gateway_pid); then
    echo "gateway: running (pid $gpid)"
    cmd=$(tr '\0' ' ' <"/proc/$gpid/cmdline" 2>/dev/null)
    echo "gateway cmd: $cmd"
    case "$cmd" in
      *--idle-exit*) echo "NOTE: gateway uses --idle-exit and can exit when idle; run 'start' to switch to supervised persistent mode" ;;
      *) echo "OK: gateway is not in idle-exit mode" ;;
    esac
  else
    echo "gateway: not running"
  fi
  echo "gateway status:"
  "$HERMES" gateway status 2>&1 | head -20
}

case "${1:-run}" in
  start) start ;;
  stop) stop ;;
  status) status ;;
  check) check ;;
  run) run ;;
  *) echo "usage: $0 {start|stop|status|check|run}" >&2; exit 2 ;;
esac