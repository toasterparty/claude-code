# Asserts guidance-gate.ps1 against test/guidance-gate-cases.tsv and the transcript fixtures below.
# Run run-guidance-gate-tests.sh for the .sh twin.
$ErrorActionPreference = 'Stop'

$TopDir = Split-Path -Parent $PSScriptRoot
$Hook = Join-Path $TopDir 'claude-code\hooks\guidance-gate.ps1'
. $Hook -LibraryOnly
. (Join-Path $PSScriptRoot 'hook-process.ps1')

$total = 0
$failed = 0

function Test-Case($expected, $actual, $label) {
    $script:total++
    if ($actual -ne $expected) {
        $script:failed++
        "FAIL expected=$expected actual=$actual : $label"
    }
}

foreach ($line in Get-Content (Join-Path $PSScriptRoot 'guidance-gate-cases.tsv')) {
    if (-not $line.Trim() -or $line.StartsWith('#')) { continue }

    $fields = $line -split "`t", 3
    $expected = $fields[0].Trim()
    $tool = $fields[1]
    $path = if ($fields.Count -gt 2) { $fields[2] } else { '' }

    $actual = @(Find-TriggeredGuidance $tool $path) -join ','
    if (-not $actual) { $actual = '-' }
    Test-Case $expected $actual "$tool $(if ($path) { $path } else { '<no path>' })"
}

function Get-SentinelOf($relative) {
    return Get-Sentinel (Get-Content -LiteralPath (Join-Path $ClaudeHome $relative) -Raw)
}

# Every file the table names exists and opens on a line no other guidance file shares.
$guidanceFiles = Get-Content -LiteralPath $TriggerTable |
    Where-Object { $_ -and -not $_.StartsWith('#') } |
    ForEach-Object { ($_ -split "`t")[3] -split ',' } |
    Sort-Object -Unique
$seenSentinels = @{}
foreach ($relative in $guidanceFiles) {
    $sentinel = Get-SentinelOf $relative
    Test-Case $true ($sentinel.Length -ge 25 -and -not $seenSentinels.ContainsKey($sentinel)) "$relative opens on a distinctive line"
    $seenSentinels[$sentinel] = $true
}

$fixtureDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $fixtureDir | Out-Null
try {
    $commonSentinel = Get-SentinelOf 'languages/common.md'
    $cSentinel = Get-SentinelOf 'languages/c.md'
    $commonPattern = Get-ReadPattern 'languages/common.md'
    $agendaPattern = Get-ReadPattern 'practices/agenda.md'

    function Write-Fixture($name, $content) {
        $path = Join-Path $fixtureDir $name
        Set-Content -LiteralPath $path -Value $content
        return $path
    }
    $read = Write-Fixture 'read.jsonl' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"C:\\Users\\x\\.claude\\languages\\common.md"}}]}}'
    $projectAgenda = Write-Fixture 'project-agenda.jsonl' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"/repo/.agent/doc/agenda.md"}}]}}'
    # The name appears in prose and as a search target, neither of which puts the content in context.
    $mention = Write-Fixture 'mention.jsonl' @(
        '{"type":"user","message":{"content":"did you read common.md before the fix?"}}'
        '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"/repo/src/main.c"}}]}}'
        '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Grep","input":{"path":"/repo/languages","pattern":"common.md"}}]}}'
    )
    # A shell read leaves the file's text in a tool_result, never a file_path. Windows PowerShell 5.1
    # escapes ' < > & where Claude Code writes them verbatim, which would hide a sentinel holding one.
    function ConvertTo-ToolResultLine($text) {
        $line = ConvertTo-Json @{ type = 'user'; message = @{ content = @(@{ type = 'tool_result'; content = $text }) } } -Depth 5 -Compress
        return [regex]::Replace($line, '\\u00(27|3c|3e|26)', { [string][char][Convert]::ToInt32($args[0].Groups[1].Value, 16) })
    }
    $cat = Write-Fixture 'cat.jsonl' (ConvertTo-ToolResultLine (Get-Content -LiteralPath (Join-Path $ClaudeHome 'languages/common.md') -Raw))

    function Test-InContext($transcript, $sentinel, $pattern, $agentId = '') {
        return Test-GuidanceInContext (Get-ContextText $transcript $agentId) $sentinel $pattern
    }
    Test-Case $true (Test-InContext $read $commonSentinel $commonPattern) 'a Windows read of common.md'
    Test-Case $true (Test-InContext $cat $commonSentinel $commonPattern) 'common.md read through a shell'
    Test-Case $false (Test-InContext $mention $commonSentinel $commonPattern) 'a transcript that only names common.md'
    Test-Case $false (Test-InContext $mention '' $commonPattern) 'a missing file leaves no empty sentinel matching everything'
    Test-Case $false (Test-InContext $projectAgenda '' $agendaPattern) 'reading the project agenda is not reading the agenda practice'
    Test-Case $true (Test-InContext (Join-Path $fixtureDir 'absent.jsonl') $commonSentinel $commonPattern) 'an unreadable transcript fails open'
    Test-Case $true (Test-InContext $fixtureDir $commonSentinel $commonPattern) 'a directory as transcript fails open'

    $readCased = Write-Fixture 'read-cased.jsonl' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"C:\\Users\\x\\.claude\\Languages\\Common.md"}}]}}'
    Test-Case $true (Test-InContext $readCased $commonSentinel $commonPattern) 'a read of common.md under other casing'

    function Invoke-Gate($tool, $path, $transcript, $agentId = '', $field = 'file_path') {
        $request = ConvertTo-Json @{ tool_name = $tool; tool_input = @{ $field = $path }; transcript_path = $transcript; agent_id = $agentId } -Compress
        return Invoke-Hook $Hook $request
    }
    function Test-DenialHolds($output, $sentinel) {
        if (-not $output) { return $false }
        return ($output | ConvertFrom-Json).hookSpecificOutput.permissionDecisionReason.Contains($sentinel)
    }

    $denial = Invoke-Gate 'Edit' '/repo/src/main.c' $mention
    Test-Case $true (Test-DenialHolds $denial $commonSentinel) 'a first C edit is denied with common.md'
    Test-Case $true (Test-DenialHolds $denial $cSentinel) 'a first C edit is denied with c.md'
    $denial = Invoke-Gate 'Edit' '/repo/src/main.c' $read
    Test-Case $false (Test-DenialHolds $denial $commonSentinel) 'a C edit after reading common.md leaves it out'
    Test-Case $true (Test-DenialHolds $denial $cSentinel) 'a C edit after reading common.md still carries c.md'

    # The denial itself puts each file in context, so the retry passes.
    $reason = (Invoke-Gate 'Edit' '/repo/src/main.c' $mention | ConvertFrom-Json).hookSpecificOutput.permissionDecisionReason
    $denied = Write-Fixture 'denial.jsonl' (ConvertTo-ToolResultLine "PreToolUse:Edit hook error: $reason")
    Test-Case '' (Invoke-Gate 'Edit' '/repo/src/main.c' $denied) 'the retry after a denial passes'
    Test-Case '' (Invoke-Gate 'Read' '/repo/src/main.c' $mention) 'a call triggering nothing passes'
    Test-Case $true (Test-DenialHolds (Invoke-Gate 'NotebookEdit' '/repo/a.py' $mention '' 'notebook_path') $commonSentinel) 'a notebook edit triggers by notebook_path'
    Test-Case $true (Test-DenialHolds (Invoke-Gate 'Grep' '/repo/.agent' $mention '' 'path') (Get-SentinelOf 'practices/agent-dir.md')) 'a search triggers by path'

    # A subagent's call names its parent's transcript; only the subagent's own sidechain counts.
    foreach ($pair in @(@('mention', 'read'), @('read', 'mention'))) {
        $subagentDir = Join-Path $fixtureDir "$($pair[0])\subagents"
        New-Item -ItemType Directory -Path $subagentDir | Out-Null
        Copy-Item (Join-Path $fixtureDir "$($pair[1]).jsonl") (Join-Path $subagentDir 'agent-sub.jsonl')
    }
    Test-Case $false (Test-DenialHolds (Invoke-Gate 'Edit' '/repo/app.ts' $mention 'sub') $commonSentinel) 'a subagent that read common.md under an unread parent'
    Test-Case $true (Test-DenialHolds (Invoke-Gate 'Edit' '/repo/app.ts' $read 'sub') $commonSentinel) 'a subagent that never read common.md under a read parent'

    # A main session's start loads the guidance its repo triggers, as session-start's parts recorded
    # the way Claude Code records a SessionStart hook's context, so a later triggering call passes.
    $guidedRepo = Join-Path $fixtureDir 'guided-repo'
    New-Item -ItemType Directory -Path $guidedRepo | Out-Null
    New-Item -ItemType File -Path (Join-Path $guidedRepo 'install.sh') | Out-Null
    $sessionStart = Join-Path $TopDir 'claude-code\hooks\session-start.ps1'
    function ConvertTo-StartPartLine($part) {
        $request = ConvertTo-Json @{ source = 'startup'; cwd = $guidedRepo } -Compress
        $output = Invoke-Hook $sessionStart $request "--context-part $part"
        if (-not $output) { return }
        $context = ($output | ConvertFrom-Json).hookSpecificOutput.additionalContext
        $line = ConvertTo-Json @{ type = 'attachment'; attachment = @{ type = 'hook_additional_context'; hookName = 'SessionStart'; hookEvent = 'SessionStart'; content = @($context) } } -Depth 5 -Compress
        return [regex]::Replace($line, '\\u00(27|3c|3e|26)', { [string][char][Convert]::ToInt32($args[0].Groups[1].Value, 16) })
    }
    $partPrefix = '{{SESSION_START}} --context-part '
    $settings = Get-Content -Raw (Join-Path $TopDir 'claude-code/settings.json') | ConvertFrom-Json
    $parts = @($settings.hooks.SessionStart.hooks.command | Where-Object { $_.StartsWith($partPrefix) } | ForEach-Object { $_.Substring($partPrefix.Length) })
    $started = Write-Fixture 'started.jsonl' @($parts | ForEach-Object { ConvertTo-StartPartLine $_ })
    $startedPart1 = Write-Fixture 'started-part-1.jsonl' (ConvertTo-StartPartLine 1)
    $guidedScript = Join-Path $guidedRepo 'install.sh'
    Test-Case '' (Invoke-Gate 'Edit' $guidedScript $started) 'an edit whose guidance the session start loaded passes'
    $denial = Invoke-Gate 'Edit' $guidedScript $startedPart1
    Test-Case $false (Test-DenialHolds $denial $commonSentinel) 'a file a loaded part holds is left out of the denial'
    Test-Case $true (Test-DenialHolds $denial (Get-SentinelOf 'languages/bash.md')) 'a file no loaded part holds is still denied'

    # A transcript the hook cannot find fails open, so a garbled non-ASCII path would allow this call.
    $accentedDir = Join-Path $fixtureDir "caf$([char]0xE9)"
    New-Item -ItemType Directory -Path $accentedDir | Out-Null
    Copy-Item -LiteralPath $mention (Join-Path $accentedDir 'mention.jsonl')
    Test-Case $true (Test-DenialHolds (Invoke-Gate 'Edit' '/repo/app.ts' (Join-Path $accentedDir 'mention.jsonl')) $commonSentinel) 'a transcript under a non-ASCII path is read'

    # A fork inherits the parent's transcript up to its branch point without copying it, and the
    # parent reads common.md at u2.
    $forkParent = Write-Fixture 'fork.jsonl' @(
        '{"uuid":"u1","type":"user","message":{"content":"hi"}}'
        '{"uuid":"u2","type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"/x/languages/common.md"}}]}}'
        '{"uuid":"u3","type":"user","message":{"content":"bye"}}'
    )
    New-Item -ItemType Directory -Path (Join-Path $fixtureDir 'fork\subagents') | Out-Null
    foreach ($branch in 'u1', 'u2') {
        Set-Content -LiteralPath (Join-Path $fixtureDir "fork\subagents\agent-$branch.jsonl") -Value @(
            "{`"type`":`"fork-context-ref`",`"parentLastUuid`":`"$branch`"}"
            '{"type":"user","message":{"content":"probe"}}'
        )
    }
    Test-Case $true (Test-InContext $forkParent $commonSentinel $commonPattern 'u2') 'a fork branched after the parent read common.md'
    Test-Case $false (Test-InContext $forkParent $commonSentinel $commonPattern 'u1') 'a fork branched before the parent read common.md'
}
finally {
    Remove-Item -Recurse -Force $fixtureDir
}

"$($total - $failed)/$total passed"
if ($failed -gt 0) { exit 1 }
