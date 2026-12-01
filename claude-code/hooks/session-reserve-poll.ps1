# Session reserve poll (Windows): the async PostToolUse registration, which keeps the up to $PollTimeoutS
# `claude -p /usage` call off the tool call. Refreshes the usage cache when a poll is due, as in a headless
# run, which has no status line to keep it fresh. A script apart from session-reserve.ps1, so it never
# parses its input, which costs every tool call 90 ms under Windows PowerShell.
#
# Every change here is mirrored in session-reserve-poll.sh, and test/run-session-reserve-tests.* assert both.
$ErrorActionPreference = 'Stop'
. ([System.IO.Path]::Combine($PSScriptRoot, 'session-reserve.ps1')) -LibraryOnly

# Drained unread, so Claude Code's write of the hook input never fails.
[void][Console]::In.ReadToEnd()
Update-UsageCache $ReserveStateDir ([System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds())
