#!/bin/bash
# Start the Hermes gateway if it isn't already running. Safe to run on every attach.
LOG=/tmp/bot-start.log
log() { echo "[$(date +%T)] $*" >> "$LOG"; }

log "bot-start invoked"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WATCHDOG="$REPO_ROOT/deploy/keep-gateway.sh"
if [ -x "$WATCHDOG" ]; then
  if "$WATCHDOG" start >> /tmp/bot-start.log 2>&1; then
    log "gateway watchdog started/already running"
    exit 0
  fi
  log "gateway watchdog failed; falling back to direct start"
fi
# Fallback for environments without the watchdog. Match the gateway process
# specifically; an interactive CLI session must not count as the gateway.
if pgrep -f 'hermes_cli\.main .*[[:space:]]gateway run' >/dev/null 2>&1; then
  log "gateway already running, skip"
  exit 0
fi
nohup /home/vscode/.local/bin/hermes gateway > ~/gateway.log 2>&1 &
log "hermes gateway started (pid $!)"
