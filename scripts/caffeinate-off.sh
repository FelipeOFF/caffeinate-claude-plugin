#!/usr/bin/env bash
# Stop the `caffeinate` process that was started for THIS session.
# Only touches the PID this session started — other sessions / apps keep theirs.
set -u

input=$(cat 2>/dev/null || true)

sid=$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null || true)
[ -z "${sid:-}" ] && sid=$(printf '%s' "$input" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
[ -z "${sid:-}" ] && sid="default"

pidfile="${TMPDIR:-/tmp}/claude-caffeinate-${sid}.pid"

[ -f "$pidfile" ] || exit 0
pid=$(cat "$pidfile" 2>/dev/null || true)
[ -n "${pid:-}" ] && kill "$pid" 2>/dev/null || true
rm -f "$pidfile"
exit 0
