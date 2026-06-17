#!/usr/bin/env bash
# Start `caffeinate` so the Mac display stays awake while Claude Code is working.
# Idempotent per session: calling this again while already caffeinated is a no-op.
set -u

# `caffeinate` is macOS-only. No-op on any other OS so the plugin stays harmless.
command -v caffeinate >/dev/null 2>&1 || exit 0

input=$(cat 2>/dev/null || true)

# Pull session_id out of the hook's stdin JSON (jq when present, sed as fallback).
sid=$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null || true)
[ -z "${sid:-}" ] && sid=$(printf '%s' "$input" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
[ -z "${sid:-}" ] && sid="default"

pidfile="${TMPDIR:-/tmp}/claude-caffeinate-${sid}.pid"

# Already caffeinated for this session? Nothing to do.
if [ -f "$pidfile" ]; then
  oldpid=$(cat "$pidfile" 2>/dev/null || true)
  if [ -n "${oldpid:-}" ] && kill -0 "$oldpid" 2>/dev/null; then
    exit 0
  fi
fi

# -d: prevent the display from sleeping   -i: prevent idle system sleep
nohup caffeinate -di >/dev/null 2>&1 &
echo $! > "$pidfile"
exit 0
