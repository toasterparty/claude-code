#!/usr/bin/env bash
# Session reserve poll (Linux/MacOS): the async PostToolUse registration, which keeps the up to
# POLL_TIMEOUT_S `claude -p /usage` call off the tool call. Refreshes the 5-hour and 7-day usage caches
# when a poll is due, and prunes stale session directories. agent-dashboard's runner also runs it every
# few minutes, with no input, so a host with no session open keeps its readings fresh.
# A script apart from session-reserve.sh, so it never parses its input, which costs every tool call 90 ms
# under Windows PowerShell. It runs after every tool, reads and edits included, so a session that mostly
# reads or edits still keeps the cache fresh.
#
# Every change here is mirrored in session-reserve-poll.ps1, and test/run-session-reserve-tests.* assert both.
set -euo pipefail
shopt -s nullglob
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
source "$SCRIPT_DIR/session-reserve.sh"

# Drained unread, so Claude Code's write of the hook input never fails.
cat > /dev/null
now="$(date +%s)"
refresh_usage "$RESERVE_STATE_DIR" "$now"
remove_stale_sessions "$RESERVE_STATE_DIR" "$now"
