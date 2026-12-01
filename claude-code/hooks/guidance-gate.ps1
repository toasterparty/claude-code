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

$ReasonHeader = 'This call triggers guidance not yet in context. The full text of each file follows (paths relative to the Claude home directory, beside CLAUDE.md), so no separate read is needed: apply it, then retry this call.'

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

# The denial reason for the triggered files not yet in context, or '' when every one is, or is missing
# from the Claude home.
function Get-DenialReason($contextText, $triggered) {
    $body = ''
    foreach ($relative in $triggered) {
        $guidancePath = Join-Path $ClaudeHome $relative
        if (-not (Test-Path -LiteralPath $guidancePath)) { continue }
        $text = (Get-Content -LiteralPath $guidancePath -Raw).TrimEnd("`r", "`n")
        if (Test-GuidanceInContext $contextText (Get-Sentinel $text) (Get-ReadPattern $relative)) { continue }
        $body += "`n`nFile: $relative`n`n$text"
    }
    if (-not $body) { return '' }
    return "$ReasonHeader$body"
}

function Invoke-GuidanceGate {
    # Claude Code exchanges hook JSON as UTF-8, but starts a hook on the OEM code page (437 in the US).
    [Console]::InputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $request = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $toolInput = $request.tool_input
    $path = if ($toolInput) { @($toolInput.file_path, $toolInput.notebook_path, $toolInput.path) -ne $null | Select-Object -First 1 }
    $triggered = @(Find-TriggeredGuidance ([string]$request.tool_name) $path)
    if ($triggered.Count -eq 0) { return }

    $reason = Get-DenialReason (Get-ContextText ([string]$request.transcript_path) ([string]$request.agent_id)) $triggered
    # Only the denial is a decision. Staying silent otherwise leaves the call to the permission flow it
    # would have gone through anyway, rather than making this hook a second approval authority.
    if (-not $reason) { return }

    $payload = @{
        hookSpecificOutput = @{
            hookEventName            = 'PreToolUse'
            permissionDecision       = 'deny'
            permissionDecisionReason = $reason
        }
    }
    [Console]::Out.Write((ConvertTo-Json $payload -Depth 5 -Compress))
}

if (-not $LibraryOnly) {
    Invoke-GuidanceGate
}
