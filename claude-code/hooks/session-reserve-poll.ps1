# Session reserve poll (Windows): the async PostToolUse registration, which keeps the up to $PollTimeoutS
# `claude -p /usage` call off the tool call. Refreshes the usage cache when a poll is due, as in a headless
# run, which has no status line to keep it fresh, and prunes stale session directories. A script apart
# from session-reserve.ps1, so it never parses its input, which costs every tool call 90 ms under Windows
# PowerShell. It runs after every tool, reads and edits included, so a session that mostly reads or
# edits still keeps the cache fresh.
#
# Every change here is mirrored in session-reserve-poll.sh, and test/run-session-reserve-tests.* assert both.
$ErrorActionPreference = 'Stop'
. ([System.IO.Path]::Combine($PSScriptRoot, 'session-reserve.ps1')) -LibraryOnly

# Drained unread, so Claude Code's write of the hook input never fails.
[void][Console]::In.ReadToEnd()
$now = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
Update-UsageCache $ReserveStateDir $now
Remove-StaleSessions $ReserveStateDir $now
