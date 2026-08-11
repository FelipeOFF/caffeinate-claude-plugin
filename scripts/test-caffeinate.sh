#!/usr/bin/env bash
# Self-check for the on/off scripts. Run: bash scripts/test-caffeinate.sh
# Uses a throwaway session id, so it never touches a real session's caffeinate.
set -u

command -v caffeinate >/dev/null 2>&1 || { echo "SKIP: not macOS (no caffeinate)"; exit 0; }

here=$(cd "$(dirname "$0")" && pwd)
sid="test-$$"
pidfile="${TMPDIR:-/tmp}/claude-caffeinate-${sid}.pid"
fails=0

on()  { printf '%s' "$1" | bash "$here/caffeinate-on.sh"; }
off() { printf '%s' "$1" | bash "$here/caffeinate-off.sh"; }
alive() { [ -f "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null; }
check() { if [ "$2" = "$3" ]; then echo "ok   — $1"; else echo "FAIL — $1 (want $3, got $2)"; fails=$((fails+1)); fi; }
cleanup() { [ -f "$pidfile" ] && kill "$(cat "$pidfile")" 2>/dev/null; rm -f "$pidfile"; }
trap cleanup EXIT

prompt="{\"session_id\":\"$sid\",\"hook_event_name\":\"UserPromptSubmit\"}"
idle="{\"session_id\":\"$sid\",\"hook_event_name\":\"Stop\",\"background_tasks\":[]}"
busy="{\"session_id\":\"$sid\",\"hook_event_name\":\"Stop\",\"background_tasks\":[{\"id\":\"w1\",\"type\":\"workflow\",\"status\":\"running\"}]}"
ending="{\"session_id\":\"$sid\",\"hook_event_name\":\"SessionEnd\",\"reason\":\"other\"}"

on "$prompt"
alive; check "prompt starts caffeinate" "$?" "0"
first=$(cat "$pidfile")

on "$prompt"
check "second prompt is idempotent" "$(cat "$pidfile")" "$first"

off "$busy"
alive; check "Stop with a running workflow keeps it awake" "$?" "0"

PATH=/usr/bin:/bin off "$busy"
alive; check "same, without jq on PATH" "$?" "0"

off "$idle"
alive; check "Stop with nothing running releases it" "$?" "1"

# SessionEnd carries no background_tasks — it must always release.
on "$prompt"; off "$ending"
alive; check "SessionEnd always releases" "$?" "1"

[ "$fails" -eq 0 ] && echo "all passed" || echo "$fails failed"
exit "$fails"
