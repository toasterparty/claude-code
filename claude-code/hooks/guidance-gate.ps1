# PreToolUse hook (Windows): deny a file tool call whose path triggers a guidance file not yet in the
# calling context, per guidance-triggers.tsv. A model busy with the work misses a "read X before Y"
# precondition often enough to need enforcing. The denial carries each file's full text, so the retry
# passes without a separate read, and the rules apply before the first write rather than after it.
#
# Every change here is mirrored in guidance-gate.sh, and test/guidance-gate-cases.tsv must pass on both.
param(
    # Load the policy without reading stdin, which is how the tests drive it.
    [switch]$LibraryOnly
)

$ErrorActionPreference = 'Stop'

$ClaudeHome = Join-Path $PSScriptRoot '..'
$TriggerTable = Join-Path $PSScriptRoot 'guidance-triggers.tsv'

# Claude Code runs the hook of each call in a response as the response streams in, before the result
# of a sibling call reaches the transcript, so the transcript cannot show that a sibling already
# carries a file. A marker per session, agent, and file stands in for it: the call that makes the
# marker carries the text, and a call finding it made names the file in one line. A marker counts for
# $MarkerTtlS only, so a file that a compaction later drops is delivered again.
$MarkerStateDir = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($PSScriptRoot), 'guidance-gate')
$MarkerTtlS = 60
# A session directory goes once nothing in it changed for $SessionStaleS, checked at most once per
# $PruneIntervalS. Its markers expired long before.
$PruneIntervalS = 3600
$SessionStaleS = 3600
$IdPattern = '^[A-Za-z0-9_-]+$'
$EpochPattern = '^[0-9]+$'

# A read breaks no rule, so it passes with the text as context, unless the text would reach the model
# cut short: Claude Code shows only a preview of a hook's context of $HookContextMaxChars or more.
$ContextTool = 'Read'
$HookContextMaxChars = 10000

$ReasonHeader = 'This call triggers guidance not yet in context. The full text of each file follows (paths relative to the Claude home directory, beside CLAUDE.md), so no separate read is needed: apply it, then retry this call.'
$ContextHeader = 'This call triggers guidance not yet in context. The full text of each file follows (paths relative to the Claude home directory, beside CLAUDE.md): apply it.'
$ReasonElsewhere = 'The text of {0} came with another call of this response, in its denial or as its context: apply it, then retry this call.'

# Returns each guidance file the call triggers, once, in table order.
function Find-TriggeredGuidance($tool, $path) {
    # The table's patterns use / as the separator.
    $normalized = ([string]$path).Replace('\', '/')
    if (-not $tool -or -not $normalized) { return @() }

    $found = [System.Collections.Generic.List[string]]::new()
    foreach ($line in Get-Content -LiteralPath $TriggerTable) {
        if (-not $line -or $line.StartsWith('#')) { continue }
        $tools, $pattern, $exempt, $files = $line -split "`t", 4
        if (($tools -split ',') -cnotcontains $tool) { continue }
        if ($normalized -notmatch $pattern) { continue }
        if ($exempt -ne '-' -and $normalized -match $exempt) { continue }
        foreach ($file in $files.Trim() -split ',') {
            if (-not $found.Contains($file)) { $found.Add($file) }
        }
    }
    return $found.ToArray()
}

# The first body line of a guidance file, cut before any character JSON escapes, so it appears
# verbatim in the transcript wherever the file's text does: a Read result, a Get-Content result, or
# this hook's own denial.
function Get-Sentinel($text) {
    foreach ($line in ([string]$text -split "`r?`n")) {
        if (-not $line -or $line.StartsWith('#')) { continue }
        return ($line -split '["\\]', 2)[0]
    }
    return ''
}

# A file tool call on the guidance file, matched by its directory and name, since a project may hold
# its own agenda.md or testing.md. JSON escapes a Windows separator as two backslashes.
function Get-ReadPattern($relative) {
    $dir, $name = $relative -split '/', 2
    return '"file_path":"[^"]*' + $dir + '(/|\\\\)' + [regex]::Escape($name) + '"'
}

# The parent transcript up to the end of the line a fork branched at, which is the context the fork
# inherited without copying it into its own sidechain. Empty unless the sidechain is a fork's.
function Get-ForkInheritedText($sidechainPath, $transcriptPath) {
    $ref = try { Get-Content -LiteralPath $sidechainPath -TotalCount 1 | ConvertFrom-Json } catch { $null }
    if (-not $ref -or $ref.type -ne 'fork-context-ref' -or -not $ref.parentLastUuid) { return '' }

    $text = [System.IO.File]::ReadAllText($transcriptPath)
    $branchPoint = $text.IndexOf('"uuid":"' + $ref.parentLastUuid + '"')
    $lineEnd = if ($branchPoint -ge 0) { $text.IndexOf("`n", $branchPoint) } else { -1 }
    if ($lineEnd -lt 0) { return $text }
    return $text.Substring(0, $lineEnd + 1)
}

# The text of the calling context, or $null when its transcript cannot be read. A subagent's call
# carries its parent's transcript_path plus its agent_id, and its own messages land in a sidechain
# transcript beside the parent's, after any context a fork inherited. Read as one string: by line, a call
# on a 34 MB transcript took 1.9 s under Windows PowerShell 5.1 rather than 1.4 s.
function Get-ContextText($transcriptPath, $agentId) {
    if (-not $transcriptPath -or -not (Test-Path -LiteralPath $transcriptPath -PathType Leaf)) { return $null }
    if (-not $agentId) { return [System.IO.File]::ReadAllText($transcriptPath) }

    $sidechain = ($transcriptPath -replace '\.jsonl$', '') + "/subagents/agent-$agentId.jsonl"
    if (-not (Test-Path -LiteralPath $sidechain -PathType Leaf)) { return $null }
    return (Get-ForkInheritedText $sidechain $transcriptPath) + [System.IO.File]::ReadAllText($sidechain)
}

# True when the context holds the guidance file's text or a file tool call on it. An unreadable
# transcript counts as holding every file: failing open costs a missed file, where failing closed
# would deny every triggering call for the rest of the session.
function Test-GuidanceInContext($contextText, $sentinel, $pattern) {
    if ($null -eq $contextText) { return $true }
    if ($sentinel -and $contextText.IndexOf($sentinel, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true }
    return [regex]::IsMatch($contextText, $pattern, 'IgnoreCase')
}

# Makes the marker where none stands, or where one stands expired, and returns $false where another
# call made it within $MarkerTtlS, so of concurrent calls exactly one carries the file. A marker that
# cannot be made at all counts as taken: delivering a file twice costs less than never delivering it.
function Enter-GuidanceMarker([string]$path, [long]$now) {
    try {
        if ([System.IO.File]::Exists($path)) {
            $madeAt = [System.DateTimeOffset]::new([System.IO.File]::GetLastWriteTimeUtc($path)).ToUnixTimeSeconds()
            if ($now - $madeAt -ge $MarkerTtlS) { [System.IO.File]::Delete($path) }
        }
    }
    catch [System.IO.IOException], [System.UnauthorizedAccessException] {
    }
    try {
        [System.IO.File]::Open($path, [System.IO.FileMode]::CreateNew).Dispose()
        return $true
    }
    catch [System.IO.IOException] {
        return -not [System.IO.File]::Exists($path)
    }
    catch [System.UnauthorizedAccessException] {
        return $true
    }
}

# Removes stale session directories, at most once per $PruneIntervalS. A directory's last change is the
# newest time of it and its agent directories, which change as markers come and go. A directory
# another process removes or holds open meanwhile is skipped.
function Remove-StaleSessions([long]$now) {
    $prunedPath = [System.IO.Path]::Combine($MarkerStateDir, 'pruned_at')
    $prunedAt = try { [System.IO.File]::ReadAllText($prunedPath).Trim() } catch { '' }
    if ($prunedAt -cmatch $EpochPattern -and $now - [long]$prunedAt -lt $PruneIntervalS) { return }
    $sessionsDir = [System.IO.Path]::Combine($MarkerStateDir, 'sessions')
    if (-not [System.IO.Directory]::Exists($sessionsDir)) { return }
    try { [System.IO.File]::WriteAllText($prunedPath, "$now`n") }
    catch [System.IO.IOException], [System.UnauthorizedAccessException] { return }
    foreach ($dir in [System.IO.DirectoryInfo]::new($sessionsDir).GetDirectories()) {
        if ($dir.Name -cnotmatch $IdPattern) { continue }
        try {
            $newest = $dir.LastWriteTimeUtc
            foreach ($entry in $dir.GetFileSystemInfos()) {
                if ($entry.LastWriteTimeUtc -gt $newest) { $newest = $entry.LastWriteTimeUtc }
            }
            if ($now - [System.DateTimeOffset]::new($newest).ToUnixTimeSeconds() -lt $SessionStaleS) { continue }
            $dir.Delete($true)
        }
        catch [System.IO.IOException], [System.UnauthorizedAccessException] {
            continue
        }
    }
}

# The directory of the calling context's markers, made if absent, or '' where the request names no
# usable session, which leaves every call to carry its files.
function Get-MarkerDir([string]$sessionId, [string]$agentId, [long]$now) {
    if (-not $agentId) { $agentId = 'main' }
    if ($sessionId -cnotmatch $IdPattern -or $agentId -cnotmatch $IdPattern) { return '' }
    Remove-StaleSessions $now
    $dir = [System.IO.Path]::Combine($MarkerStateDir, 'sessions', $sessionId, $agentId)
    try { [void][System.IO.Directory]::CreateDirectory($dir) }
    catch [System.IO.IOException], [System.UnauthorizedAccessException] { }
    return $dir
}

# The text of each triggered file not yet in context that this call carries, as body, and each such
# file another call of the response carries, as elsewhere. A file missing from the Claude home is skipped.
function Get-Guidance($contextText, [string]$markerDir, [long]$now, $triggered) {
    $body = ''
    $elsewhere = [System.Collections.Generic.List[string]]::new()
    foreach ($relative in $triggered) {
        $guidancePath = Join-Path $ClaudeHome $relative
        if (-not (Test-Path -LiteralPath $guidancePath)) { continue }
        $text = (Get-Content -LiteralPath $guidancePath -Raw).TrimEnd("`r", "`n")
        if (Test-GuidanceInContext $contextText (Get-Sentinel $text) (Get-ReadPattern $relative)) { continue }
        $marker = [System.IO.Path]::Combine($markerDir, $relative.Replace('/', '--'))
        if ($markerDir -and -not (Enter-GuidanceMarker $marker $now)) {
            $elsewhere.Add($relative)
            continue
        }
        $body += "`n`nFile: $relative`n`n$text"
    }
    return @{ body = $body; elsewhere = $elsewhere.ToArray() }
}

# The denial reason for what Get-Guidance found, or '' when it found nothing.
function Get-DenialReason($guidance) {
    $parts = @()
    if ($guidance.body) { $parts += "$ReasonHeader$($guidance.body)" }
    if ($guidance.elsewhere.Count -gt 0) { $parts += $ReasonElsewhere -f ($guidance.elsewhere -join ', ') }
    return $parts -join "`n`n"
}

function Send-Output($hookSpecificOutput) {
    $hookSpecificOutput.hookEventName = 'PreToolUse'
    [Console]::Out.Write((ConvertTo-Json @{ hookSpecificOutput = $hookSpecificOutput } -Depth 5 -Compress))
}

function Invoke-GuidanceGate {
    # Claude Code exchanges hook JSON as UTF-8, but starts a hook on the OEM code page (437 in the US).
    [Console]::InputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $request = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $toolInput = $request.tool_input
    $tool = [string]$request.tool_name
    $path = if ($toolInput) { @($toolInput.file_path, $toolInput.notebook_path, $toolInput.path) -ne $null | Select-Object -First 1 }
    $triggered = @(Find-TriggeredGuidance $tool $path)
    if ($triggered.Count -eq 0) { return }

    $now = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $markerDir = Get-MarkerDir ([string]$request.session_id) ([string]$request.agent_id) $now
    $contextText = Get-ContextText ([string]$request.transcript_path) ([string]$request.agent_id)
    $guidance = Get-Guidance $contextText $markerDir $now $triggered

    # Only the denial is a decision. Staying silent otherwise, or giving context without a decision,
    # leaves the call to the permission flow it would have gone through anyway, rather than making this
    # hook a second approval authority.
    if ($tool -ceq $ContextTool) {
        if (-not $guidance.body) { return }
        $context = "$ContextHeader$($guidance.body)"
        if ($context.Length -lt $HookContextMaxChars) {
            Send-Output @{ additionalContext = $context }
            return
        }
    }

    $reason = Get-DenialReason $guidance
    if (-not $reason) { return }
    Send-Output @{ permissionDecision = 'deny'; permissionDecisionReason = $reason }
}

if (-not $LibraryOnly) {
    Invoke-GuidanceGate
}
