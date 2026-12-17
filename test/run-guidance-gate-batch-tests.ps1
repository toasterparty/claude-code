# Asserts guidance-gate.ps1 against test/guidance-gate-batch-cases.tsv: several calls of one response,
# marker expiry and pruning, and reads passed with context, in a Claude home of its own. Run
# run-guidance-gate-batch-tests.sh for the .sh twin.
$ErrorActionPreference = 'Stop'

$TopDir = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'hook-process.ps1')
$Racers = 8

$total = 0
$failed = 0

function Test-Case($expected, $actual, $label) {
    $script:total++
    if ($actual -cne $expected) {
        $script:failed++
        "FAIL expected=$expected actual=$actual : $label"
    }
}

$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
$claudeHome = Join-Path $tmpDir 'home'
[void](New-Item -ItemType Directory -Path $claudeHome)
try {
    foreach ($name in 'hooks', 'languages', 'practices') {
        Copy-Item -Recurse -LiteralPath (Join-Path $TopDir "claude-code/$name") -Destination $claudeHome
    }
    [System.IO.File]::AppendAllText((Join-Path $claudeHome 'hooks/guidance-triggers.tsv'), "Read`t\.big$`t-`tpractices/agenda.md`n")
    $hook = Join-Path $claudeHome 'hooks/guidance-gate.ps1'
    $state = Join-Path $claudeHome 'guidance-gate'

    [void](New-Item -ItemType Directory -Path (Join-Path $tmpDir 'plain/subagents'))
    $plainLine = '{"type":"user","message":{"content":"hi"}}' + "`n"
    [System.IO.File]::WriteAllText((Join-Path $tmpDir 'plain.jsonl'), $plainLine)
    [System.IO.File]::WriteAllText((Join-Path $tmpDir 'plain/subagents/agent-a1.jsonl'), $plainLine)
    [System.IO.File]::WriteAllText((Join-Path $tmpDir 'common.jsonl'),
        '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"/x/languages/common.md"}}]}}' + "`n")

    function Get-Request($tool, $path, $session, $agent, $transcript) {
        $request = [ordered]@{
            tool_name       = $tool
            tool_input      = @{ file_path = $path }
            session_id      = $session
            transcript_path = (Join-Path $tmpDir "$transcript.jsonl")
        }
        if ($agent -ne '-') { $request.agent_id = $agent }
        return ConvertTo-Json $request -Compress
    }

    # The outcome, the files carried, and the files named as carried elsewhere, tab-separated.
    function Get-Description($output) {
        if (-not $output) { return "pass`t-`t-" }
        $hookOutput = ($output | ConvertFrom-Json).hookSpecificOutput
        $outcome = if ($hookOutput.permissionDecision) { $hookOutput.permissionDecision } elseif ($hookOutput.additionalContext) { 'context' } else { 'unknown' }
        $text = if ($hookOutput.permissionDecisionReason) { $hookOutput.permissionDecisionReason } else { $hookOutput.additionalContext }
        $carried = @()
        $elsewhere = '-'
        foreach ($line in $text -split "`n") {
            if ($line.StartsWith('File: ')) {
                $carried += $line.Substring(6)
            }
            elseif ($line -cmatch '^The text of (.+) came with another call') {
                $elsewhere = $Matches[1] -replace ', ', ','
            }
        }
        $carriedText = if ($carried.Count -gt 0) { $carried -join ',' } else { '-' }
        return "$outcome`t$carriedText`t$elsewhere"
    }

    # Sets every marker, directory, and prune time under the state directory to seconds ago.
    function Set-StateAge([long]$seconds) {
        if (-not [System.IO.Directory]::Exists($state)) { return }
        $then = [System.DateTimeOffset]::UtcNow.AddSeconds(-$seconds)
        $prunedPath = Join-Path $state 'pruned_at'
        if ([System.IO.File]::Exists($prunedPath)) {
            [System.IO.File]::WriteAllText($prunedPath, "$($then.ToUnixTimeSeconds())`n")
        }
        foreach ($entry in [System.IO.DirectoryInfo]::new($state).GetFileSystemInfos('*', 'AllDirectories')) {
            $entry.LastWriteTimeUtc = $then.UtcDateTime
        }
        [System.IO.Directory]::SetLastWriteTimeUtc($state, $then.UtcDateTime)
    }

    function Get-SessionList {
        $sessionsDir = Join-Path $state 'sessions'
        if (-not [System.IO.Directory]::Exists($sessionsDir)) { return '-' }
        $names = @([System.IO.DirectoryInfo]::new($sessionsDir).GetDirectories() | ForEach-Object Name | Sort-Object)
        if ($names.Count -eq 0) { return '-' }
        return $names -join ','
    }

    foreach ($line in Get-Content (Join-Path $PSScriptRoot 'guidance-gate-batch-cases.tsv')) {
        if (-not $line.Trim() -or $line.StartsWith('#')) { continue }
        $outcome, $carried, $elsewhere, $tool, $path, $session, $agent, $transcript = $line.TrimEnd("`r") -split "`t"
        switch -CaseSensitive ($tool) {
            '@age' { Set-StateAge ([long]$path) }
            '@sessions' { Test-Case $path (Get-SessionList) 'session directories after pruning' }
            default {
                $actual = Get-Description (Invoke-Hook $hook (Get-Request $tool $path $session $agent $transcript))
                Test-Case "$outcome`t$carried`t$elsewhere" $actual "$tool $path in $session/$agent"
            }
        }
    }

    # Calls racing for one file: exactly one carries it, and every other names it. Each file of a call
    # is raced for on its own, so a path triggering one file keeps the count exact.
    $request = Get-Request 'Edit' '/repo/Cargo.toml' 'race' '-' 'plain'
    $processes = @(1..$Racers | ForEach-Object { Start-Hook $hook $request })
    $carriers = 0
    $namers = 0
    foreach ($process in $processes) {
        switch -CaseSensitive (Get-Description (Receive-Hook $process)) {
            "deny`tlanguages/rust.md`t-" { $carriers++ }
            "deny`t-`tlanguages/rust.md" { $namers++ }
        }
    }
    Test-Case '1' "$carriers" 'of racing calls, one carries the file'
    Test-Case "$($Racers - 1)" "$namers" 'of racing calls, the rest name it'
}
finally {
    Remove-Item -Recurse -Force -LiteralPath $tmpDir
}

"$($total - $failed)/$total passed"
if ($failed -gt 0) { exit 1 }
