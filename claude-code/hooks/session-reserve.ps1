# Session reserve hook (Windows): keeps the last 10% of the account's 5-hour usage window free for the
# user's own tasks. Once the window is 80% used, every session and subagent is told once to start no new
# subagents or large tasks. Once it is 90% used, each is told once to save its progress, start a timer for
# the reset, and end its turn. Both are notices only and never block a call.
# A prompt the user types into a paused session lifts the pause until the window resets, since by taking
# part the user consents. /hibernate (skills/hibernate/) pauses or resumes a session by hand.
#
# Two registrations in settings.json run this script, told apart by hook_event_name:
#   UserPromptSubmit  a typed prompt lifts its session's pause
#   PreToolUse        tells the calling agent, once per pause, that its session is paused
# The async PostToolUse registration runs session-reserve-poll.ps1, which refreshes the usage cache and
# prunes stale session directories.
#
# State lives in <claude home>\session-reserve\, times in epoch seconds:
#   usage                          "<fetched_at> <used_pct> <resets_at>", or "<fetched_at> none" for an
#                                  account without a 5-hour limit, from the refresh.
#                                  Within one window the highest reading stands
#   usage-week                     the 7-day window in the same format, from the same refresh. Only
#                                  agent-dashboard reads it, for display
#   polled_at, poll.lock           when the refresh last ran claude, and the lock held while it runs
#   pruned_at                      when the poll last pruned sessions\
#   log, log.old                   "<epoch> <cache file> <source> <usage line>" when a reading moves the
#                                  percentage or the reset, "<epoch> notice <session> <agent> <pause>" when
#                                  an agent is told, "<epoch> consent <session> <pause>" when a prompt
#                                  lifts a pause. log becomes log.old past $LogMaxBytes
#   sessions\<id>\hibernate        "<until>" or "prompt", from /hibernate
#   sessions\<id>\exempt           "<until>": no reserve pause before then
#   sessions\<id>\<agent>.notice   the pause <agent>, "main" or an agent_id, was last told of
# A session directory goes once nothing in it changed for $SessionStaleS and it holds no pause or
# exemption still to come. Its hooks recreate it when they next need it.
#
# Every change here is mirrored in session-reserve.sh, and test/session-reserve-cases.tsv must pass on both.
param(
    # Load the policy without reading stdin, which is how the tests and the poll use it.
    [switch]$LibraryOnly
)

$ErrorActionPreference = 'Stop'

$ReserveStateDir = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($PSScriptRoot), 'session-reserve')

$ThresholdPct = 90
$EarlyWarningPct = 80
# Usage grows about a point a minute under several busy sessions, so a reading in this range is refreshed
# every $FastPollIntervalS, where a 5-minute poll lets the window overshoot the threshold by 5 points.
$FastPollPct = 75
$PollIntervalS = 300
$FastPollIntervalS = 60
$NoLimitRecheckS = 3600
$LogMaxBytes = 100000
$PollTimeoutS = 60
$LockStaleS = 120
$WakeMarginS = 60
# A reset parsed from a month and day that lands further back than this belongs to the next year.
$NextYearAfterS = 86400
# Two windows' resets lie at least 5 hours apart, so resets closer than half that are one window,
# whatever rounding the /usage report adds.
$SameWindowS = 9000
$PruneIntervalS = 86400
# Far longer than a window, so every notice in a session directory left this long is of a window reset.
$SessionStaleS = 86400

$IdPattern = '^[A-Za-z0-9_-]+$'
$EpochPattern = '^[0-9]+$'
$TaskNotificationPattern = '^\s*<task-notification>'
$HibernateCommandPattern = '^\s*/hibernate(\s|$)'
# The /usage report's lines for the 5-hour and 7-day windows, each followed by $UsageFiguresPattern.
$SessionReportLabel = 'Current session:'
$WeekReportLabel = 'Current week (all models):'
$UsageFiguresPattern = '^ ([0-9]+)% used.* resets ([A-Z][a-z]{2}) ([0-9]{1,2}), ([0-9]{1,2})(:([0-9]{2}))?(am|pm)'

$EarlyNotice = "Session reserve: this account has used {0}% of its 5-hour usage window, which resets in {1} minutes. The last 10% stays free for the user's own tasks, so start no new subagents or large tasks, finish the unit of work you are on, and expect a wrap-up notice at $ThresholdPct%."
$ReserveReason = "Session reserve: this account has used {0}% of its 5-hour usage window, so the rest stays free for the user's own tasks until the window resets in {1} minutes."
$HibernateTimedReason = 'Hibernate: the user paused this session, its subagents included, for {0} more minutes.'
$HibernatePromptReason = 'Hibernate: the user paused this session, its subagents included, until their next prompt.'
$WrapUpTimed = 'Wrap up now: save your progress where a later turn will find it, start the timer sleep $(( {0} - $(date +%s) )) with the Bash tool''s run_in_background parameter, never as a foreground sleep, and end your turn. The timer''s completion resumes you.'
$WrapUpUntimed = 'Wrap up now: save your progress where a later turn will find it, and end your turn.'
$SubagentNote = "A subagent sets no timer: it ends its turn with a result saying it paused, so its parent can resume it. A subagent's report does not end the pause, but a prompt from the user does."
$ConsentContext = "Session reserve: the user's prompt resumed this session and its subagents. If a pause timer is running, stop it."

# Returns a file's first line without its line end, or '' when the file is absent.
function Get-FileLine([string]$path) {
    if (-not [System.IO.File]::Exists($path)) { return '' }
    # The file may go between the check and the open, as when a consent clears it.
    try {
        $reader = [System.IO.StreamReader]::new($path)
    }
    catch [System.IO.IOException] {
        return ''
    }
    try { $line = $reader.ReadLine() } finally { $reader.Dispose() }
    if ($null -eq $line) { return '' }
    return $line
}

# Splits a usage cache line the way the .sh twin's read does, the last field taking the rest.
function Split-UsageLine([string]$usage) {
    $parts = @($usage.Trim() -split '\s+', 3) + @('', '', '')
    return @{ FetchedAt = $parts[0]; Pct = $parts[1]; ResetsAt = $parts[2] }
}

# Returns the pause a session is in at now: "hibernate <until>" or "hibernate prompt" while /hibernate
# holds it, "reserve" while the usage window is at or past the threshold and no exemption holds, "early"
# while it is at or past the early warning but short of the threshold, or ''. A reading at or past a line
# holds however old it is, since usage only grows within a window. hibernate, exempt, and usage are the
# contents of those state files, '' where absent.
function Get-Pause([long]$now, [string]$hibernate, [string]$exempt, [string]$usage) {
    if ($hibernate -ceq 'prompt' -or ($hibernate -cmatch $EpochPattern -and $now -lt [long]$hibernate)) {
        return "hibernate $hibernate"
    }
    if ($exempt -cmatch $EpochPattern -and $now -lt [long]$exempt) { return '' }
    $fields = Split-UsageLine $usage
    if ($fields.Pct -cnotmatch $EpochPattern -or $fields.ResetsAt -cnotmatch $EpochPattern -or $now -ge [long]$fields.ResetsAt) {
        return ''
    }
    if ([long]$fields.Pct -ge $ThresholdPct) { return 'reserve' }
    if ([long]$fields.Pct -ge $EarlyWarningPct) { return 'early' }
    return ''
}

# Returns the epoch the open usage window resets at, or '' when the cache shows no open window.
function Get-WindowEnd([long]$now, [string]$usage) {
    $fields = Split-UsageLine $usage
    if ($fields.Pct -cmatch $EpochPattern -and $fields.ResetsAt -cmatch $EpochPattern -and $now -lt [long]$fields.ResetsAt) {
        return $fields.ResetsAt
    }
    return ''
}

# Returns resume when a prompt lifts its session's pause, else skip. Only a person typing consents: a
# headless run's prompt comes from whatever launched it, a <task-notification> from a finished
# background task, and a /hibernate command sets the pause itself. The early warning is no pause, so a
# prompt neither lifts it nor exempts the session from the reserve to come.
function Get-ConsentDecision([string]$pause, [bool]$isHeadless, [string]$prompt) {
    if (-not $pause -or $pause -ceq 'early' -or $isHeadless -or $prompt -cmatch $TaskNotificationPattern -or $prompt -cmatch $HibernateCommandPattern) {
        return 'skip'
    }
    return 'resume'
}

function Get-MinutesUntil([long]$now, [long]$until) {
    return [long][math]::Floor(($until - $now + 59) / 60)
}

# Returns the notice for a pause from Get-Pause. usage is the cache line behind a reserve pause.
function Get-Notice([string]$pause, [long]$now, [string]$usage) {
    if ($pause -ceq 'early') {
        $fields = Split-UsageLine $usage
        return $EarlyNotice -f $fields.Pct, (Get-MinutesUntil $now $fields.ResetsAt)
    }
    $lines = if ($pause -ceq 'reserve') {
        $fields = Split-UsageLine $usage
        $ReserveReason -f $fields.Pct, (Get-MinutesUntil $now $fields.ResetsAt)
        $WrapUpTimed -f ([long]$fields.ResetsAt + $WakeMarginS)
    }
    elseif ($pause -ceq 'hibernate prompt') {
        $HibernatePromptReason
        $WrapUpUntimed
    }
    else {
        $until = [long]$pause.Substring('hibernate '.Length)
        $HibernateTimedReason -f (Get-MinutesUntil $now $until)
        $WrapUpTimed -f ($until + $WakeMarginS)
    }
    return (@($lines) + $SubagentNote) -join "`n"
}

# Lifts a session's pause and, given an epoch, exempts it from the reserve until then. Every agent of the
# session is told of its next pause afresh.
function Save-Resumed([string]$sessionDir, [string]$exemptUntil) {
    if ([System.IO.Directory]::Exists($sessionDir)) {
        [System.IO.File]::Delete([System.IO.Path]::Combine($sessionDir, 'hibernate'))
        foreach ($marker in [System.IO.Directory]::GetFiles($sessionDir, '*.notice')) {
            [System.IO.File]::Delete($marker)
        }
    }
    if (-not $exemptUntil) { return }
    [void][System.IO.Directory]::CreateDirectory($sessionDir)
    [System.IO.File]::WriteAllText([System.IO.Path]::Combine($sessionDir, 'exempt'), "$exemptUntil`n")
}

# Writes a one-line file only where none exists, and returns whether it did, so of concurrent callers
# exactly one writes it.
function Save-NewFile([string]$path, [string]$line) {
    try {
        $stream = [System.IO.File]::Open($path, [System.IO.FileMode]::CreateNew)
    }
    catch [System.IO.IOException] {
        return $false
    }
    try {
        $bytes = [System.Text.Encoding]::ASCII.GetBytes("$line`n")
        $stream.Write($bytes, 0, $bytes.Length)
    }
    finally {
        $stream.Dispose()
    }
    return $true
}

# Returns the usage cache line to store when a new reading meets the stored one. Within one window the
# higher percentage stands, since a reading that lags behind must not lift a pause, so no agent
# hears one pause twice. A no-limit verdict, likelier a failed /usage run, never displaces an open
# window. The line always takes the new fetched_at.
function Get-MergedUsage([string]$stored, [string]$new) {
    $old = Split-UsageLine $stored
    if ($old.Pct -cnotmatch $EpochPattern -or $old.ResetsAt -cnotmatch $EpochPattern) { return $new }
    $fields = Split-UsageLine $new
    $kept = '{0} {1} {2}' -f $fields.FetchedAt, $old.Pct, $old.ResetsAt
    if ($fields.Pct -ceq 'none') {
        if ([long]$fields.FetchedAt -lt [long]$old.ResetsAt) { return $kept }
        return $new
    }
    $gap = [long]$fields.ResetsAt - [long]$old.ResetsAt
    if ([long]$old.Pct -gt [long]$fields.Pct -and [math]::Abs($gap) -lt $SameWindowS) { return $kept }
    return $new
}

# Appends "<epoch> <entry>" to the state directory's log, which answers after the fact how late a pause
# came. The log is best effort and never fails its caller. A log past $LogMaxBytes becomes log.old.
function Save-LogEntry([string]$stateDir, [string]$entry) {
    try {
        [void][System.IO.Directory]::CreateDirectory($stateDir)
        $log = [System.IO.Path]::Combine($stateDir, 'log')
        if ([System.IO.File]::Exists($log) -and [System.IO.FileInfo]::new($log).Length -gt $LogMaxBytes) {
            [System.IO.File]::Delete("$log.old")
            [System.IO.File]::Move($log, "$log.old")
        }
        $now = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        [System.IO.File]::AppendAllText($log, "$now $entry`n")
    }
    catch {
        return
    }
}

# Merges a reading into a usage cache file, usage unless named, and replaces the file in one rename, so a
# reader never sees half a line. A writer racing another may still lose the higher reading, which costs
# one repeated notice. A reading that moves the percentage or the reset goes in the log, as
# "<file> <source> <line>", where source names the writer, as "poll".
function Save-UsageCache([string]$stateDir, [string]$line, [string]$source, [string]$file = 'usage') {
    [void][System.IO.Directory]::CreateDirectory($stateDir)
    $path = [System.IO.Path]::Combine($stateDir, $file)
    $storedLine = Get-FileLine $path
    $merged = Get-MergedUsage $storedLine $line
    $temp = "$path.$PID"
    [System.IO.File]::WriteAllText($temp, "$merged`n")
    Move-Item -LiteralPath $temp -Destination $path -Force
    $before = Split-UsageLine $storedLine
    $after = Split-UsageLine $merged
    if ($before.Pct -cne $after.Pct -or $before.ResetsAt -cne $after.ResetsAt) {
        Save-LogEntry $stateDir "$file $source $merged"
    }
}

# True when a session directory last changed at modifiedAt holds nothing that can still matter at now:
# no pause or exemption still to come, and notices only of windows long reset.
function Test-SessionStale([long]$now, [long]$modifiedAt, [string]$hibernate, [string]$exempt) {
    if ($now - $modifiedAt -lt $SessionStaleS) { return $false }
    if ($hibernate -ceq 'prompt') { return $false }
    if ($hibernate -cmatch $EpochPattern -and $now -lt [long]$hibernate) { return $false }
    return -not ($exempt -cmatch $EpochPattern -and $now -lt [long]$exempt)
}

# Returns the epoch of the newest change to a session directory or its files, since rewriting a file in
# place leaves the directory's own time alone.
function Get-SessionModifiedAt([System.IO.DirectoryInfo]$dir) {
    $newest = $dir.LastWriteTimeUtc
    foreach ($entry in $dir.GetFileSystemInfos()) {
        if ($entry.LastWriteTimeUtc -gt $newest) { $newest = $entry.LastWriteTimeUtc }
    }
    return [System.DateTimeOffset]::new($newest).ToUnixTimeSeconds()
}

# Removes stale session directories, at most once per $PruneIntervalS. A directory another process removes
# or holds open meanwhile is skipped.
function Remove-StaleSessions([string]$stateDir, [long]$now) {
    $prunedPath = [System.IO.Path]::Combine($stateDir, 'pruned_at')
    $prunedAt = Get-FileLine $prunedPath
    if ($prunedAt -cmatch $EpochPattern -and $now - [long]$prunedAt -lt $PruneIntervalS) { return }
    $sessionsDir = [System.IO.Path]::Combine($stateDir, 'sessions')
    if (-not [System.IO.Directory]::Exists($sessionsDir)) { return }
    try { [System.IO.File]::WriteAllText($prunedPath, "$now`n") }
    catch [System.IO.IOException] { return }
    foreach ($dir in [System.IO.DirectoryInfo]::new($sessionsDir).GetDirectories()) {
        if ($dir.Name -cnotmatch $IdPattern) { continue }
        try {
            $hibernate = Get-FileLine ([System.IO.Path]::Combine($dir.FullName, 'hibernate'))
            $exempt = Get-FileLine ([System.IO.Path]::Combine($dir.FullName, 'exempt'))
            if (-not (Test-SessionStale $now (Get-SessionModifiedAt $dir) $hibernate $exempt)) { continue }
            $dir.Delete($true)
        }
        catch [System.IO.IOException], [System.UnauthorizedAccessException] {
            continue
        }
    }
}

# Returns the epoch of a "MMM d yyyy h:mm tt" time in a time zone, or '' when the text does not parse.
function ConvertTo-ZoneEpoch([string]$text, [System.TimeZoneInfo]$zone) {
    $parsed = [datetime]::MinValue
    $culture = [System.Globalization.CultureInfo]::InvariantCulture
    if (-not [datetime]::TryParseExact($text, 'MMM d yyyy h:mm tt', $culture, [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) {
        return ''
    }
    return [System.DateTimeOffset]::new($parsed, $zone.GetUtcOffset($parsed)).ToUnixTimeSeconds()
}

# Returns "<used_pct> <resets_at>" from the line of a /usage report that starts with label,
# $SessionReportLabel or $WeekReportLabel, "none" when the report has no such line, as for an account
# without that limit, or '' when the line does not parse. The report gives a month and day in the
# machine's time zone, which takes the year of now. The tests pass a zone, since they cannot set this
# process's own.
function Get-UsageFromReport([string]$report, [long]$now, [string]$label, [System.TimeZoneInfo]$zone = [System.TimeZoneInfo]::Local) {
    $line = $report -split "`r?`n" | Where-Object { $_.StartsWith($label, [System.StringComparison]::Ordinal) } | Select-Object -First 1
    if (-not $line) { return 'none' }
    if ($line.Substring($label.Length) -cnotmatch $UsageFiguresPattern) { return '' }
    $pct = $Matches[1]
    $date = '{0} {1}' -f $Matches[2], $Matches[3]
    $minute = if ($Matches[6]) { $Matches[6] } else { '00' }
    $clock = '{0}:{1} {2}' -f $Matches[4], $minute, $Matches[7]
    $year = [System.TimeZoneInfo]::ConvertTime([System.DateTimeOffset]::FromUnixTimeSeconds($now), $zone).Year
    $resetsAt = ConvertTo-ZoneEpoch "$date $year $clock" $zone
    if ($resetsAt -eq '') { return '' }
    if ($resetsAt -lt $now - $NextYearAfterS) {
        $resetsAt = ConvertTo-ZoneEpoch "$date $($year + 1) $clock" $zone
        if ($resetsAt -eq '') { return '' }
    }
    return "$pct $resetsAt"
}

# Returns the seconds a reading and a poll stay fresh: $FastPollIntervalS while an open window's reading
# is at or past $FastPollPct, else $PollIntervalS.
function Get-PollInterval([long]$now, [string]$usage) {
    $fields = Split-UsageLine $usage
    if ($fields.Pct -cmatch $EpochPattern -and $fields.ResetsAt -cmatch $EpochPattern -and
        [long]$fields.Pct -ge $FastPollPct -and $now -lt [long]$fields.ResetsAt) {
        return $FastPollIntervalS
    }
    return $PollIntervalS
}

# True when the refresh should run claude, given the usage cache line. A 5-hour reading
# at or past the threshold needs no refresh before its reset, since usage only grows. Otherwise the
# 5-hour reading's age decides, since a poll writes the 7-day reading beside it.
function Test-PollDue([long]$now, [string]$usage, [string]$polledAt) {
    $interval = Get-PollInterval $now $usage
    if ($polledAt -cmatch $EpochPattern -and $now - [long]$polledAt -lt $interval) { return $false }
    $fields = Split-UsageLine $usage
    if ($fields.FetchedAt -cnotmatch $EpochPattern) { return $true }
    if ($fields.Pct -ceq 'none') { return $now - [long]$fields.FetchedAt -ge $NoLimitRecheckS }
    if ((Get-Pause $now '' '' $usage) -ceq 'reserve') { return $false }
    return $now - [long]$fields.FetchedAt -ge $interval
}

# Test-PollDue on the files of a state directory.
function Test-PollDueIn([string]$stateDir, [long]$now) {
    $usage = Get-FileLine ([System.IO.Path]::Combine($stateDir, 'usage'))
    $polledAt = Get-FileLine ([System.IO.Path]::Combine($stateDir, 'polled_at'))
    return Test-PollDue $now $usage $polledAt
}

# Takes the poll lock, a file created only where absent, holding the epoch it was taken at. A lock older
# than $LockStaleS, or unreadable, was left by a poll that was killed, since a poll ends within
# $PollTimeoutS, and is taken over.
function Enter-PollLock([string]$lock, [long]$now) {
    if ([System.IO.File]::Exists($lock)) {
        $takenAt = Get-FileLine $lock
        if ($takenAt -cnotmatch $EpochPattern -or $now - [long]$takenAt -ge $LockStaleS) {
            [System.IO.File]::Delete($lock)
        }
    }
    return Save-NewFile $lock "$now"
}

function Exit-PollLock([string]$lock) {
    [System.IO.File]::Delete($lock)
}

# Returns what `claude -p /usage` reports for this Claude home, or $null when claude is missing or runs
# past $PollTimeoutS. The child runs no hooks, so it cannot recurse into this one. It drops the calling
# session's CLAUDE* variables, which tie a process to that session, except CLAUDE_CONFIG_DIR, which
# names this home whenever the session was started with it. Setting it for the default home instead
# would move .claude.json from ~ into ~\.claude, where it is not.
function Get-UsageReport {
    $claude = Get-Command claude -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $claude) { return $null }
    $start = [System.Diagnostics.ProcessStartInfo]::new($claude.Source)
    $start.Arguments = '--model haiku --settings "{\"disableAllHooks\":true}" --no-session-persistence -p /usage'
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    foreach ($name in @($start.Environment.Keys)) {
        if ($name -like 'CLAUDE*' -and $name -ne 'CLAUDE_CONFIG_DIR') { [void]$start.Environment.Remove($name) }
    }
    try {
        $process = [System.Diagnostics.Process]::Start($start)
    }
    catch {
        return $null
    }
    $process.StandardInput.Close()
    $stdout = $process.StandardOutput.ReadToEndAsync()
    $stderr = $process.StandardError.ReadToEndAsync()
    if (-not $process.WaitForExit($PollTimeoutS * 1000)) {
        try { $process.Kill() } catch {}
        return $null
    }
    return $stdout.Result + $stderr.Result
}

# Runs claude for a /usage report and caches both windows it shows, when a poll is due and no other
# process holds the poll lock. A run that times out or fails to start leaves the cache as it was, as does
# a window's line this cannot parse for that window, and the next try waits Get-PollInterval seconds.
function Update-UsageCache([string]$stateDir, [long]$now) {
    $polledPath = [System.IO.Path]::Combine($stateDir, 'polled_at')
    $lock = [System.IO.Path]::Combine($stateDir, 'poll.lock')
    if (-not (Test-PollDueIn $stateDir $now)) { return }
    [void][System.IO.Directory]::CreateDirectory($stateDir)
    if (-not (Enter-PollLock $lock $now)) { return }
    try {
        # Another process may have polled between the check above and taking the lock.
        if (-not (Test-PollDueIn $stateDir $now)) { return }
        [System.IO.File]::WriteAllText($polledPath, "$now`n")
        $report = Get-UsageReport
        if ($null -eq $report) { return }
        $usage = Get-UsageFromReport $report $now $SessionReportLabel
        if ($usage) { Save-UsageCache $stateDir "$now $usage" 'poll' }
        $week = Get-UsageFromReport $report $now $WeekReportLabel
        if ($week) { Save-UsageCache $stateDir "$now $week" 'poll' 'usage-week' }
    }
    finally {
        Exit-PollLock $lock
    }
}

function Send-Context([string]$eventName, [string]$context) {
    $payload = @{
        hookSpecificOutput = @{
            hookEventName     = $eventName
            additionalContext = $context
        }
    }
    [Console]::Out.Write((ConvertTo-Json $payload -Depth 5 -Compress))
}

function Invoke-SessionReserve {
    # Claude Code exchanges hook JSON as UTF-8, but starts a hook on the OEM code page (437 in the US).
    [Console]::InputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $request = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $eventName = [string]$request.hook_event_name
    $now = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()

    $sessionId = [string]$request.session_id
    $agentId = [string]$request.agent_id
    if ($sessionId -cnotmatch $IdPattern) { return }
    if ($agentId -and $agentId -cnotmatch $IdPattern) { return }

    $sessionDir = [System.IO.Path]::Combine($ReserveStateDir, 'sessions', $sessionId)
    $usage = Get-FileLine ([System.IO.Path]::Combine($ReserveStateDir, 'usage'))
    $pause = Get-Pause $now (Get-FileLine ([System.IO.Path]::Combine($sessionDir, 'hibernate'))) (Get-FileLine ([System.IO.Path]::Combine($sessionDir, 'exempt'))) $usage

    if ($eventName -ceq 'UserPromptSubmit') {
        $prompt = ([string]$request.prompt -split "`n", 2)[0]
        $isHeadless = ([string]$env:CLAUDE_CODE_ENTRYPOINT) -clike 'sdk*'
        if ((Get-ConsentDecision $pause $isHeadless $prompt) -cne 'resume') { return }
        Save-Resumed $sessionDir (Get-WindowEnd $now $usage)
        Save-LogEntry $ReserveStateDir "consent $sessionId $pause"
        Send-Context 'UserPromptSubmit' $ConsentContext
        return
    }
    if ($eventName -cne 'PreToolUse') { return }

    # A marker that outlived its pause is cleared, so the agent hears of the next pause.
    $agent = if ($agentId) { $agentId } else { 'main' }
    $marker = [System.IO.Path]::Combine($sessionDir, "$agent.notice")
    if (-not $pause) {
        if ([System.IO.File]::Exists($marker)) { [System.IO.File]::Delete($marker) }
        return
    }
    if ([System.IO.File]::Exists($marker)) {
        $told = Get-FileLine $marker
        # A marker that reads empty, or that this call cannot write, is being written by another call,
        # which tells the agent.
        if (-not $told -or $told -ceq $pause) { return }
        try { [System.IO.File]::WriteAllText($marker, "$pause`n") }
        catch [System.IO.IOException] { return }
    }
    else {
        # A batch of read-only calls runs at once, and only the call that writes the marker tells the agent.
        [void][System.IO.Directory]::CreateDirectory($sessionDir)
        if (-not (Save-NewFile $marker $pause)) { return }
    }
    Save-LogEntry $ReserveStateDir "notice $sessionId $agent $pause"
    Send-Context 'PreToolUse' (Get-Notice $pause $now $usage)
}

if (-not $LibraryOnly) {
    Invoke-SessionReserve
}
