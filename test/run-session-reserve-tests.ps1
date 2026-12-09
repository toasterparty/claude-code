# Asserts session-reserve.ps1 and session-reserve-poll.ps1 against test/session-reserve-cases.tsv and the
# fixtures below, and checks that the hook reads the state skills/hibernate/hibernate.sh writes. Run
# run-session-reserve-tests.sh for the .sh twins and the rest of hibernate.sh.
$ErrorActionPreference = 'Stop'

$TopDir = Split-Path -Parent $PSScriptRoot
$Hook = Join-Path $TopDir 'claude-code\hooks\session-reserve.ps1'
. $Hook -LibraryOnly
. (Join-Path $PSScriptRoot 'hook-process.ps1')

# The parse cases are in US Pacific time, as /usage prints its reset in the machine's zone.
$Pacific = [System.TimeZoneInfo]::FindSystemTimeZoneById('Pacific Standard Time')
$MiddleDot = [string][char]0x00B7

$total = 0
$failed = 0

function Test-Case($expected, $actual, $label) {
    $script:total++
    if ([string]$actual -cne [string]$expected) {
        $script:failed++
        "FAIL expected=$expected actual=$actual : $label"
    }
}

function ConvertFrom-Dash($field) {
    if ($field -eq '-') { return '' }
    return $field
}

foreach ($caseLine in Get-Content (Join-Path $PSScriptRoot 'session-reserve-cases.tsv')) {
    if (-not $caseLine.Trim() -or $caseLine.StartsWith('#')) { continue }

    $fields = $caseLine -split "`t"
    switch -CaseSensitive ($fields[0]) {
        'pause' {
            Test-Case (ConvertFrom-Dash $fields[5]) `
                (Get-Pause $fields[1] (ConvertFrom-Dash $fields[2]) (ConvertFrom-Dash $fields[3]) (ConvertFrom-Dash $fields[4])) `
                "pause at $($fields[1]) with hibernate=$($fields[2]) exempt=$($fields[3]) usage='$($fields[4])'"
        }
        'consent' {
            Test-Case $fields[4] (Get-ConsentDecision (ConvertFrom-Dash $fields[1]) ($fields[2] -eq '1') $fields[3]) `
                "consent in pause '$($fields[1])' headless=$($fields[2]) to '$($fields[3])'"
        }
        'poll' {
            $decision = if (Test-PollDue $fields[1] (ConvertFrom-Dash $fields[2]) (ConvertFrom-Dash $fields[3])) { 'due' } else { 'skip' }
            Test-Case $fields[4] $decision "poll at $($fields[1]) with usage='$($fields[2])' polled_at=$($fields[3])"
        }
        'merge' {
            Test-Case $fields[3] (Get-MergedUsage (ConvertFrom-Dash $fields[1]) $fields[2]) `
                "merge of '$($fields[2])' into '$($fields[1])'"
        }
        'prune' {
            $decision = if (Test-SessionStale $fields[1] $fields[2] (ConvertFrom-Dash $fields[3]) (ConvertFrom-Dash $fields[4])) { 'stale' } else { 'keep' }
            Test-Case $fields[5] $decision `
                "prune at $($fields[1]) of a directory changed at $($fields[2]) with hibernate=$($fields[3]) exempt=$($fields[4])"
        }
        'parse' {
            $label = @{ session = $SessionReportLabel; week = $WeekReportLabel }[$fields[1]]
            Test-Case (ConvertFrom-Dash $fields[4]) (Get-UsageFromReport $fields[3].Replace('{middot}', $MiddleDot) $fields[2] $label $Pacific) `
                "parse of the $($fields[1]) window at $($fields[2]) from '$($fields[3])'"
        }
        default {
            Test-Case 'a known case kind' $fields[0] 'case kind'
        }
    }
}

$fixtureDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $fixtureDir | Out-Null
$savedEnv = @{}
foreach ($name in 'PATH', 'CLAUDE_CODE_ENTRYPOINT', 'CLAUDE_CODE_SESSION_ID', 'CLAUDE_CONFIG_DIR') {
    $savedEnv[$name] = [System.Environment]::GetEnvironmentVariable($name)
}
try {
    function Write-StateLine($path, $line) {
        [void][System.IO.Directory]::CreateDirectory((Split-Path -Parent $path))
        [System.IO.File]::WriteAllText($path, "$line`n")
    }

    # The refresh, with the claude call replaced by a fake that counts its calls and returns $report. The
    # real report of 2026-11-30, trimmed. The refresh reads it in this machine's own zone.
    $report = "You are currently using your subscription to power your Claude Code usage`n`n" +
        "Current session: 27% used $MiddleDot resets Nov 30, 6:30pm (America/Los_Angeles)`n" +
        "Current week (all models): 4% used $MiddleDot resets Dec 7, 6am (America/Los_Angeles)"
    $localResetsAt = [System.DateTimeOffset]::new([datetime]::new(2026, 11, 30, 18, 30, 0, [System.DateTimeKind]::Local)).ToUnixTimeSeconds()
    $localWeekResetsAt = [System.DateTimeOffset]::new([datetime]::new(2026, 12, 7, 6, 0, 0, [System.DateTimeKind]::Local)).ToUnixTimeSeconds()
    $pollCount = 0
    function Get-UsageReport {
        $script:pollCount++
        return $script:report
    }

    $state = Join-Path $fixtureDir 'stale'
    Write-StateLine (Join-Path $state 'usage') '1796079000 20 1796092200'
    Update-UsageCache $state 1796079600
    Update-UsageCache $state 1796079610
    Test-Case 1 $pollCount 'a stale cache polls once, and the poll holds off the next'
    Test-Case "1796079600 27 $localResetsAt" (Get-FileLine (Join-Path $state 'usage')) 'a poll caches the Current session line'
    Test-Case "1796079600 4 $localWeekResetsAt" (Get-FileLine (Join-Path $state 'usage-week')) 'a poll caches the Current week line beside it'
    Test-Case 1796079600 (Get-FileLine (Join-Path $state 'polled_at')) 'a poll records when it ran'
    Test-Case $false (Test-Path (Join-Path $state 'poll.lock')) 'a poll gives its lock back'
    # Counts the lines of a state directory's log that match a pattern.
    function Get-LogCount($stateDir, $pattern) {
        $log = Join-Path $stateDir 'log'
        if (-not (Test-Path $log)) { return 0 }
        return @(Get-Content -LiteralPath $log | Where-Object { $_ -cmatch $pattern }).Count
    }
    Test-Case 1 (Get-LogCount $state ' usage poll 1796079600 27 \d+$') 'a poll that moves the percentage logs its reading'
    Test-Case 1 (Get-LogCount $state ' usage-week poll 1796079600 4 \d+$') 'a poll logs its week reading apart'

    $state = Join-Path $fixtureDir 'locked'
    Write-StateLine (Join-Path $state 'poll.lock') 1796079590
    Update-UsageCache $state 1796079600
    Test-Case 1 $pollCount 'a poll lock another process holds skips the poll'
    Write-StateLine (Join-Path $state 'poll.lock') 1796079480
    Update-UsageCache $state 1796079600
    Test-Case 2 $pollCount 'a poll lock older than a poll can run is taken over'

    $report = 'Usage is not available for this account'
    $state = Join-Path $fixtureDir 'no-limit'
    Update-UsageCache $state 1796079600
    Test-Case 3 $pollCount 'a missing cache polls'
    Test-Case '1796079600 none' (Get-FileLine (Join-Path $state 'usage')) 'a report without a Current session line caches no limit'
    Test-Case '1796079600 none' (Get-FileLine (Join-Path $state 'usage-week')) 'a report without a Current week line caches no weekly limit'
    Update-UsageCache $state 1796083100
    Test-Case 3 $pollCount 'no limit is not polled again within the hour'

    function Get-UsageReport {
        $script:pollCount++
        return $null
    }
    $state = Join-Path $fixtureDir 'timeout'
    Write-StateLine (Join-Path $state 'usage') '1796079000 20 1796092200'
    Update-UsageCache $state 1796079600
    Test-Case '1796079000 20 1796092200' (Get-FileLine (Join-Path $state 'usage')) 'a poll that times out leaves the cache as it was'
    Update-UsageCache $state 1796079660
    Test-Case 4 $pollCount 'a poll that timed out waits out the interval'

    function Get-UsageReport {
        return "Current session: 27% used $MiddleDot resets Nov 30, 6:30pm (America/Los_Angeles)"
    }
    $state = Join-Path $fixtureDir 'stored-higher'
    Write-StateLine (Join-Path $state 'usage') "1796079000 30 $localResetsAt"
    Update-UsageCache $state 1796079600
    Test-Case "1796079600 30 $localResetsAt" (Get-FileLine (Join-Path $state 'usage')) 'a poll reading lower than the cache in its window keeps the cache'
    Test-Case 0 (Get-LogCount $state ' usage ') 'a reading that leaves the percentage and reset as they were is not logged'

    $state = Join-Path $fixtureDir 'log-rotation'
    [void][System.IO.Directory]::CreateDirectory($state)
    [System.IO.File]::WriteAllText((Join-Path $state 'log'), ('x' * 100001))
    Save-LogEntry $state 'notice s1 main reserve'
    Test-Case 1 (Get-LogCount $state ' notice s1 main reserve$') 'a log past its size limit starts a new file'
    Test-Case 100001 ([System.IO.FileInfo]::new((Join-Path $state 'log.old')).Length) 'the full log is kept as log.old'

    # Returns the names of the session directories under a state directory.
    function Get-SessionNames($stateDir) {
        $dir = Join-Path $stateDir 'sessions'
        return (@([System.IO.Directory]::GetDirectories($dir) | ForEach-Object { Split-Path -Leaf $_ } | Sort-Object -CaseSensitive) -join ' ')
    }

    function Set-ModifiedAt($path, $epoch) {
        $time = [System.DateTimeOffset]::FromUnixTimeSeconds($epoch).UtcDateTime
        if ([System.IO.Directory]::Exists($path)) { [System.IO.Directory]::SetLastWriteTimeUtc($path, $time) }
        else { [System.IO.File]::SetLastWriteTimeUtc($path, $time) }
    }

    $state = Join-Path $fixtureDir 'prune'
    $sessions = Join-Path $state 'sessions'
    $pruneNow = 1796079600
    $staleAt = $pruneNow - 90000
    Write-StateLine (Join-Path $sessions 'old\main.notice') 'reserve'
    Write-StateLine (Join-Path $sessions 'prompt\hibernate') 'prompt'
    Write-StateLine (Join-Path $sessions 'rewritten\main.notice') 'reserve'
    foreach ($path in 'old\main.notice', 'old', 'prompt\hibernate', 'prompt', 'rewritten') {
        Set-ModifiedAt (Join-Path $sessions $path) $staleAt
    }
    Set-ModifiedAt (Join-Path $sessions 'rewritten\main.notice') ($pruneNow - 3600)
    Remove-StaleSessions $state $pruneNow
    Test-Case 'prompt rewritten' (Get-SessionNames $state) 'prune: removes a stale directory, keeps a pause to come and a file rewritten in place'
    Test-Case $pruneNow (Get-FileLine (Join-Path $state 'pruned_at')) 'prune: records when it ran'
    New-Item -ItemType Directory -Path (Join-Path $sessions 'later') | Out-Null
    Set-ModifiedAt (Join-Path $sessions 'later') $staleAt
    Remove-StaleSessions $state ($pruneNow + 60)
    Test-Case 'later prompt rewritten' (Get-SessionNames $state) 'prune: runs at most once per interval'
    Remove-StaleSessions $state ($pruneNow + 86400)
    Test-Case 'prompt' (Get-SessionNames $state) 'prune: runs again once the interval passes'

    # The hook end to end under Windows PowerShell, as install.ps1 registers it, deployed into a Claude
    # home of its own with hibernate.sh and the .sh twin it sources, on the real clock.
    $fixtureHome = Join-Path $fixtureDir 'home'
    $fakeBin = Join-Path $fixtureDir 'bin'
    New-Item -ItemType Directory -Path (Join-Path $fixtureHome 'hooks'), (Join-Path $fixtureHome 'skills\hibernate'), $fakeBin | Out-Null
    $hookDir = Join-Path $TopDir 'claude-code\hooks'
    Copy-Item $Hook, (Join-Path $hookDir 'session-reserve-poll.ps1'), (Join-Path $hookDir 'session-reserve.sh') (Join-Path $fixtureHome 'hooks')
    Copy-Item (Join-Path $TopDir 'claude-code\skills\hibernate\hibernate.sh') (Join-Path $fixtureHome 'skills\hibernate')
    $deployedHook = Join-Path $fixtureHome 'hooks\session-reserve.ps1'
    $deployedPoll = Join-Path $fixtureHome 'hooks\session-reserve-poll.ps1'
    $hibernate = Join-Path $fixtureHome 'skills\hibernate\hibernate.sh'
    $state = Join-Path $fixtureHome 'session-reserve'
    $sessions = Join-Path $state 'sessions'

    # Returns the additionalContext the hook gives for a request, or ''. entrypoint is the
    # CLAUDE_CODE_ENTRYPOINT Claude Code gives the hook: cli in an interactive session, sdk-cli under -p.
    function Get-HookContext($request, $entrypoint = 'cli') {
        $env:CLAUDE_CODE_ENTRYPOINT = $entrypoint
        $output = Invoke-Hook $deployedHook $request
        if (-not $output) { return '' }
        return ($output | ConvertFrom-Json).hookSpecificOutput.additionalContext
    }

    function New-ToolCall($sessionId, $agentId = '') {
        @{ hook_event_name = 'PreToolUse'; session_id = $sessionId; agent_id = $agentId; tool_name = 'Bash' } | ConvertTo-Json -Compress
    }

    function New-Prompt($sessionId, $prompt) {
        @{ hook_event_name = 'UserPromptSubmit'; session_id = $sessionId; prompt = $prompt } | ConvertTo-Json -Compress
    }

    $now = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $resetsAt = $now + 3600
    $subagentNote = "A subagent sets no timer: it ends its turn with a result saying it paused, so its parent can resume it. A subagent's report does not end the pause, but a prompt from the user does."
    $reserveNotice = "Session reserve: this account has used 92% of its 5-hour usage window, so the rest stays free for the user's own tasks until the window resets in 60 minutes.`n" +
        "Wrap up now: save your progress where a later turn will find it, start the timer sleep `$(( $($resetsAt + 60) - `$(date +%s) )) with the Bash tool's run_in_background parameter, never as a foreground sleep, and end your turn. The timer's completion resumes you.`n" +
        $subagentNote
    $consentContext = "Session reserve: the user's prompt resumed this session and its subagents. If a pause timer is running, stop it."

    Write-StateLine (Join-Path $state 'usage') "$now 50 $resetsAt"
    Test-Case '' (Get-HookContext (New-ToolCall 's1')) 'end to end: below the threshold a tool call hears nothing'

    Write-StateLine (Join-Path $state 'usage') "$now 92 $resetsAt"
    Test-Case $reserveNotice (Get-HookContext (New-ToolCall 's1')) 'end to end: at the threshold a tool call hears the notice'
    Test-Case '' (Get-HookContext (New-ToolCall 's1')) 'end to end: the session hears the notice once'
    Test-Case $reserveNotice (Get-HookContext (New-ToolCall 's1' 'a1')) 'end to end: a subagent hears the notice too'
    Test-Case '' (Get-HookContext (New-ToolCall 's1' 'a1')) 'end to end: the subagent hears it once'

    Test-Case '' (Get-HookContext (New-Prompt 's1' 'carry on') 'sdk-cli') 'end to end: a headless prompt does not consent'
    Test-Case '' (Get-HookContext (New-Prompt 's1' "<task-notification>`n<status>completed</status>")) 'end to end: a task notification does not consent'
    Test-Case '' (Get-HookContext (New-Prompt 's1' '/hibernate until window')) 'end to end: the /hibernate command does not consent'
    Test-Case $reserveNotice (Get-HookContext (New-ToolCall 's1' 'a2')) 'end to end: after prompts that do not consent, the session is still paused'

    Test-Case $consentContext (Get-HookContext (New-Prompt 's1' 'carry on')) 'end to end: a typed prompt lifts the pause'
    Test-Case $resetsAt (Get-FileLine (Join-Path $sessions 's1\exempt')) 'end to end: the prompt exempts the session until the window resets'
    Test-Case '' (Get-HookContext (New-ToolCall 's1')) 'end to end: the exempt session hears nothing'
    Test-Case '' (Get-HookContext (New-ToolCall 's1' 'a3')) 'end to end: its new subagents hear nothing'
    Test-Case '' (Get-HookContext (New-Prompt 's1' 'and another thing')) 'end to end: a prompt to an exempt session adds nothing'

    Write-StateLine (Join-Path $sessions 's1\exempt') ($now - 1)
    Test-Case $reserveNotice (Get-HookContext (New-ToolCall 's1')) 'end to end: once the exemption ends, a window past the threshold pauses the session again'

    Test-Case 2 (Get-LogCount $state ' notice s1 main reserve$') 'end to end: each notice is logged with its session, agent, and pause'
    Test-Case 1 (Get-LogCount $state ' consent s1 reserve$') 'end to end: a consent is logged'

    # The early warning is told once, is no pause a prompt can lift, and gives way to the reserve notice.
    $earlyNotice = "Session reserve: this account has used 85% of its 5-hour usage window, which resets in 60 minutes. The last 10% stays free for the user's own tasks, so start no new subagents or large tasks, finish the unit of work you are on, and expect a wrap-up notice at 90%."
    Write-StateLine (Join-Path $state 'usage') "$now 85 $resetsAt"
    Test-Case $earlyNotice (Get-HookContext (New-ToolCall 's10')) 'end to end: at the early warning a tool call hears it'
    Test-Case '' (Get-HookContext (New-ToolCall 's10')) 'end to end: the session hears the early warning once'
    Test-Case '' (Get-HookContext (New-Prompt 's10' 'carry on')) 'end to end: a prompt does not lift the early warning'
    Test-Case $false (Test-Path (Join-Path $sessions 's10\exempt')) 'end to end: a prompt does not exempt a session from the reserve to come'
    Write-StateLine (Join-Path $state 'usage') "$now 92 $resetsAt"
    Test-Case $reserveNotice (Get-HookContext (New-ToolCall 's10')) 'end to end: the reserve notice follows the early warning'

    # A batch of read-only Bash calls runs at once, so the hooks of several calls by one agent may each
    # find its marker absent. Every call starts before any is waited for.
    $calls = foreach ($i in 1..8) { Start-Hook $deployedHook (New-ToolCall 's7') }
    $notices = @(foreach ($call in $calls) { Receive-Hook $call }) | Where-Object { $_ }
    Test-Case 1 @($notices).Count 'end to end: of concurrent tool calls by one agent, one hears the notice'
    Write-StateLine (Join-Path $sessions 's8\main.notice') 'hibernate 1000'
    Test-Case $reserveNotice (Get-HookContext (New-ToolCall 's8')) 'end to end: an agent told of an earlier pause hears of the next one'

    Write-StateLine (Join-Path $state 'usage') "$now none"
    Test-Case '' (Get-HookContext (New-ToolCall 's9')) 'end to end: an account without a limit hears nothing'
    Test-Case '' (Get-HookContext (New-ToolCall '../s1')) 'end to end: a session id that is not a safe file name is ignored'

    # Pauses that hibernate.sh sets and lifts, as this twin reads them.
    Write-StateLine (Join-Path $state 'usage') "$now 50 $resetsAt"
    bash $hibernate --session s2 --until "@$($now + 1800)" | Out-Null
    Test-Case ("Hibernate: the user paused this session, its subagents included, for 30 more minutes.`n" +
        "Wrap up now: save your progress where a later turn will find it, start the timer sleep `$(( $($now + 1860) - `$(date +%s) )) with the Bash tool's run_in_background parameter, never as a foreground sleep, and end your turn. The timer's completion resumes you.`n" +
        $subagentNote) (Get-HookContext (New-ToolCall 's2')) 'hibernate: a session paused until a time hears so below the threshold'
    bash $hibernate --session s2 --off --until '@4102444800' | Out-Null
    Test-Case '' (Get-HookContext (New-ToolCall 's2')) 'hibernate: a resumed session hears nothing'
    Test-Case 4102444800 (Get-FileLine (Join-Path $sessions 's2\exempt')) 'hibernate: off exempts the session until its time'

    bash $hibernate --session s3 | Out-Null
    Test-Case ("Hibernate: the user paused this session, its subagents included, until their next prompt.`n" +
        "Wrap up now: save your progress where a later turn will find it, and end your turn.`n" +
        $subagentNote) (Get-HookContext (New-ToolCall 's3' 'a1')) 'hibernate: a session paused until a prompt hears so, with no timer'
    Test-Case $consentContext (Get-HookContext (New-Prompt 's3' 'wake up')) 'hibernate: a typed prompt lifts a pause set by hand'
    Test-Case $false (Test-Path (Join-Path $sessions 's3\hibernate')) 'hibernate: the prompt removes the pause'

    # The async refresh end to end through the poll entry point, with a fake claude first on PATH that
    # logs its arguments and the session variables it was handed.
    # Windows runs a .cmd, which logs the command line as it came, with its quotes. Elsewhere the stub is
    # an executable shell script named claude, which logs the arguments after the runtime has split them.
    $claudeLog = Join-Path $fixtureDir 'claude.log'
    if ($IsWindowsHost) {
        $fakeClaude = Join-Path $fakeBin 'claude.cmd'
        [System.IO.File]::WriteAllText($fakeClaude, (
            "@echo off`r`n" +
            "echo args=%* session=%CLAUDE_CODE_SESSION_ID% config=%CLAUDE_CONFIG_DIR%>>`"$claudeLog`"`r`n" +
            "echo Current session: 27%% used - resets Nov 30, 6:30pm (America/Los_Angeles)`r`n" +
            "echo Current week (all models): 4%% used - resets Dec 7, 6am (America/Los_Angeles)`r`n"))
        $expectedClaudeArgs = 'args=--model haiku --settings "{\"disableAllHooks\":true}" --no-session-persistence -p /usage session= config=C:\fixture\home'
    }
    else {
        $fakeClaude = Join-Path $fakeBin 'claude'
        [System.IO.File]::WriteAllText($fakeClaude, (
            "#!/bin/sh`n" +
            "printf 'args=%s session=%s config=%s\n' `"`$*`" `"`${CLAUDE_CODE_SESSION_ID:-}`" `"`${CLAUDE_CONFIG_DIR:-}`" >> `"$claudeLog`"`n" +
            "echo 'Current session: 27% used - resets Nov 30, 6:30pm (America/Los_Angeles)'`n" +
            "echo 'Current week (all models): 4% used - resets Dec 7, 6am (America/Los_Angeles)'`n"))
        [System.IO.File]::SetUnixFileMode($fakeClaude, [System.IO.UnixFileMode]'UserRead, UserWrite, UserExecute')
        $expectedClaudeArgs = 'args=--model haiku --settings {"disableAllHooks":true} --no-session-persistence -p /usage session= config=C:\fixture\home'
    }
    $env:PATH = $fakeBin + [System.IO.Path]::PathSeparator + $savedEnv['PATH']
    $resolvedClaude = (Get-Command claude -CommandType Application | Select-Object -First 1).Source
    if ($resolvedClaude -ne $fakeClaude) { throw "claude resolves to $resolvedClaude, not the stub $fakeClaude" }
    $env:CLAUDE_CODE_SESSION_ID = 's6'
    $env:CLAUDE_CONFIG_DIR = 'C:\fixture\home'
    Write-StateLine (Join-Path $state 'usage') "$($now - 600) 20 $resetsAt"
    Remove-Item -LiteralPath (Join-Path $state 'polled_at') -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Path (Join-Path $sessions 'stale') | Out-Null
    Set-ModifiedAt (Join-Path $sessions 'stale') ($now - 90000)
    $refresh ='{"hook_event_name":"PostToolUse","session_id":"s6","tool_name":"Bash"}'
    Test-Case '' (Invoke-Hook $deployedPoll $refresh) 'refresh: prints nothing'
    Test-Case '' (Invoke-Hook $deployedPoll $refresh) 'refresh: prints nothing the second time'
    Test-Case $expectedClaudeArgs `
        ((Get-Content -LiteralPath $claudeLog) -join "`n") 'refresh: a stale cache runs claude once, with no hooks or saved transcript, keeping only CLAUDE_CONFIG_DIR'
    Test-Case 27 (Split-UsageLine (Get-FileLine (Join-Path $state 'usage'))).Pct 'refresh: the report lands in the cache'
    Test-Case 4 (Split-UsageLine (Get-FileLine (Join-Path $state 'usage-week'))).Pct 'refresh: the week lands in its own cache'
    Test-Case 1 (Get-LogCount $state ' usage poll \d+ 27 \d+$') 'refresh: the reading is logged with its source'
    Test-Case $false (Test-Path (Join-Path $sessions 'stale')) 'refresh: prunes a stale session directory'
    Test-Case $true (Test-Path (Join-Path $sessions 's1')) 'refresh: keeps a live session directory'
}
finally {
    foreach ($name in $savedEnv.Keys) {
        [System.Environment]::SetEnvironmentVariable($name, $savedEnv[$name])
    }
    Remove-Item -Recurse -Force $fixtureDir
}

"$($total - $failed)/$total passed"
if ($failed -gt 0) { exit 1 }
