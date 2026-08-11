#!/usr/bin/env bash
# Stop the `caffeinate` process that was started for THIS session.
# Only touches the PID this session started — other sessions / apps keep theirs.
set -u

input=$(cat 2>/dev/null || true)

# Background work — subagents, workflows, background shells — keeps the Mac awake.
# `Stop` fires the moment the main agent yields its turn, which happens while that
# work is still running; releasing the display there would sleep the Mac mid-task.
# The harness fires another `Stop` once the work finishes, and that one sees an
# empty list and releases. `SessionEnd` carries no `background_tasks`, so it always
# releases — that is the safety net if the final `Stop` never arrives.
bg=$(printf '%s' "$input" | jq -r '(.background_tasks // []) | length' 2>/dev/null || true)
if [ -n "${bg:-}" ]; then
  [ "$bg" = "0" ] || exit 0
elif printf '%s' "$input" | grep -q '"background_tasks"[[:space:]]*:[[:space:]]*\[[[:space:]]*{'; then
  # No jq: a `[` followed by `{` means the list holds at least one task.
  exit 0
fi

sid=$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null || true)
[ -z "${sid:-}" ] && sid=$(printf '%s' "$input" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
[ -z "${sid:-}" ] && sid="default"

pidfile="${TMPDIR:-/tmp}/claude-caffeinate-${sid}.pid"

[ -f "$pidfile" ] || exit 0
pid=$(cat "$pidfile" 2>/dev/null || true)
[ -n "${pid:-}" ] && kill "$pid" 2>/dev/null || true
rm -f "$pidfile"
exit 0
