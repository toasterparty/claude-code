# Asserts session-start.ps1 against test/session-start-cases.tsv and the cases below.
# Run run-session-start-tests.sh for the .sh twin.
$ErrorActionPreference = 'Stop'

$TopDir = Split-Path -Parent $PSScriptRoot
$Hook = Join-Path $TopDir 'claude-code\hooks\session-start.ps1'
. $Hook -LibraryOnly
. (Join-Path $PSScriptRoot 'hook-process.ps1')

$fixtureDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
$emptyBin = Join-Path $fixtureDir 'empty-bin'
New-Item -ItemType Directory -Path $emptyBin | Out-Null
$savedCeiling = $env:GIT_CEILING_DIRECTORIES
$originalPath = $env:PATH
$pathSeparator = [System.IO.Path]::PathSeparator

# Makes an agent-dashboard whose governance subcommand prints `levels` and exits with a code, as does
# every other subcommand with no output, and returns the directory holding it.
function New-DashboardStub($exitCode) {
    $bin = Join-Path $fixtureDir "exit-$exitCode-bin"
    New-Item -ItemType Directory -Force -Path $bin | Out-Null
    Set-Content -LiteralPath (Join-Path $bin 'agent-dashboard.ps1') -Value "if (`$args[0] -eq 'governance') { 'levels' }; exit $exitCode"
    $bin
}

# The fixtures are in no dashboard project, whatever the host's own dashboard answers.
$savedPath = "$(New-DashboardStub 4)$pathSeparator$originalPath"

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

function Test-BehindCase($fields) {
    $deployed, $latest, $expected = $fields -split "`t", 3
    Test-Case ($expected -eq '1') (Test-Behind (ConvertFrom-Dash $deployed) (ConvertFrom-Dash $latest)) "behind deployed=$deployed latest=$latest"
}

function Test-UpdateCase($fields) {
    $deployed, $latest, $failure, $expected = $fields -split "`t", 4
    Test-Case $expected (Get-UpdateMessage $deployed $latest (ConvertFrom-Dash $failure)) "update failure=$failure"
}

# Builds a repo root holding the files a context case lists, and returns its path.
function New-ContextFixture($files) {
    $root = Join-Path $fixtureDir $files
    New-Item -ItemType Directory -Force -Path $root | Out-Null
    if ($files -match 'memory') {
        New-Item -ItemType Directory -Force -Path (Join-Path $root '.agent') | Out-Null
        Set-Content -LiteralPath (Join-Path $root '.agent\AGENTS.md') -Value 'memory'
    }
    if ($files -match 'index') {
        New-Item -ItemType Directory -Force -Path (Join-Path $root '.agent\doc') | Out-Null
        Set-Content -LiteralPath (Join-Path $root '.agent\doc\index.md') -Value 'index'
    }
    if ($files -match 'governance') {
        New-Item -ItemType Directory -Force -Path (Join-Path $root 'doc\maintainer') | Out-Null
        Set-Content -LiteralPath (Join-Path $root 'doc\maintainer\governance.md') -Value 'governance'
    }
    if ($files -match 'personal') {
        New-Item -ItemType Directory -Force -Path (Join-Path $root '.agent') | Out-Null
        Set-Content -LiteralPath (Join-Path $root '.agent\governance.md') -Value 'personal'
    }
    $root
}

function Test-ContextCase($fields) {
    $exitCode, $files, $expected = $fields -split "`t", 3
    $root = New-ContextFixture $files
    $expected = (ConvertFrom-Dash $expected).Replace('\n', "`n")
    $expected = $expected.Replace('<memory>', (Join-Path $root '.agent/AGENTS.md'))
    $expected = $expected.Replace('<index>', (Join-Path $root '.agent/doc/index.md'))
    $expected = $expected.Replace('<governance>', (Join-Path $root 'doc/maintainer/governance.md'))
    $expected = $expected.Replace('<personal>', (Join-Path $root '.agent/governance.md'))
    $env:PATH = if ($exitCode -eq '127') { $emptyBin } else { "$(New-DashboardStub $exitCode)$pathSeparator$savedPath" }
    try { $sections = @(Get-OwnSections $root) }
    finally { $env:PATH = $savedPath }
    Test-Case $expected ($sections -join "`n`n") "context exit=$exitCode files=$files"
}

function Test-GuidanceCase($fields) {
    $paths, $expected = $fields -split "`t", 2
    $found = @(Find-RepoGuidance @((ConvertFrom-Dash $paths) -split ',' | Where-Object { $_ })) -join ','
    if (-not $found) { $found = '-' }
    Test-Case $expected $found "guidance paths=$paths"
}

# Returns section $number of a part case: its length in the letter of the alphabet at that number.
function New-PartSection($number, $len) {
    [string]::new([char](96 + $number), [int]$len)
}

function Test-PartCase($fields) {
    $wanted, $lens, $expected = $fields -split "`t", 3
    $lengths = @((ConvertFrom-Dash $lens) -split ',' | Where-Object { $_ })
    $sections = @(for ($i = 0; $i -lt $lengths.Count; $i++) { New-PartSection ($i + 1) $lengths[$i] })
    $expectedText = @((ConvertFrom-Dash $expected) -split ',' | Where-Object { $_ } | ForEach-Object {
            New-PartSection ([int]$_) $lengths[[int]$_ - 1]
        }) -join "`n`n"
    Test-Case $expectedText (Get-ContextPart ([int]$wanted) $sections) "part $wanted of $lens"
}

# Returns the body a chunk case's line lengths describe.
function New-ChunkBody($spec) {
    $lines = [System.Collections.Generic.List[string]]::new()
    foreach ($item in $spec -split ',') {
        $count, $len = if ($item -match 'x') { $item -split 'x' } else { 1, $item }
        for ($i = 0; $i -lt [int]$count; $i++) {
            $lines.Add([string]::new([char](97 + $lines.Count % 26), [int]$len))
        }
    }
    $lines -join "`n"
}

function Test-ChunkCase($fields) {
    $spec, $expected = $fields -split "`t", 2
    $body = New-ChunkBody $spec
    $section = "Section:`n`n$body"
    $chunks = @(Get-SectionChunks $section)
    $ranges = @(foreach ($chunk in $chunks) {
            if ($chunk -ceq $section) { '-'; continue }
            $header = $chunk.Substring(0, $chunk.IndexOf(":`n`n")).Substring('Section, lines '.Length)
            $header.Substring(0, $header.IndexOf(' of '))
        }) -join ','
    $bodies = @($chunks | ForEach-Object { $_.Substring($_.IndexOf(":`n`n") + 3) }) -join ''
    Test-Case $expected $ranges "chunk ranges of $spec"
    Test-Case 0 @($chunks | Where-Object { $_.Length -ge 10000 }).Count "chunks of $spec stay under the cap"
    Test-Case $body.Replace("`n", '') $bodies.Replace("`n", '') "chunks of $spec hold the body whole"
}

$partPrefix = '{{HOOK:session-start}} --context-part '
$settings = Get-Content -Raw (Join-Path $TopDir 'claude-code/settings.json') | ConvertFrom-Json
$configuredParts = @($settings.hooks.SessionStart.hooks.command | Where-Object { $_.StartsWith($partPrefix) } | ForEach-Object { $_.Substring($partPrefix.Length) })

# Returns the context every part settings.json runs loads for a request, one element per part.
function Get-EveryContextPart($request) {
    @($configuredParts | ForEach-Object { Invoke-ContextPart $request $_ })
}

# Returns the sections a context loads, as each file's path relative to $root or the Claude home, or
# the agent-dashboard command.
function Get-LoadedSections($context, $root) {
    $prefixes = @("$root/", "$ClaudeHome/") | ForEach-Object { $_.Replace('\', '/') }
    foreach ($line in ([string]$context -split "`r?`n")) {
        if (-not ($line -match '^(Contents|Output) of ')) { continue }
        $name = $line.Substring($Matches[0].Length)
        $name = $name.Substring(0, $name.IndexOf(' (')).Replace('\', '/')
        foreach ($prefix in $prefixes) {
            if ($name.StartsWith($prefix)) { $name = $name.Substring($prefix.Length) }
        }
        $name
    }
}

function Join-Sorted($names) {
    $sorted = [string[]]@($names)
    [Array]::Sort($sorted, [StringComparer]::Ordinal)
    $sorted -join ','
}

try {
    $env:PATH = $savedPath
    foreach ($line in Get-Content (Join-Path $PSScriptRoot 'session-start-cases.tsv')) {
        if (-not $line.Trim() -or $line.StartsWith('#')) { continue }

        $kind, $fields = $line -split "`t", 2
        switch ($kind) {
            'behind' { Test-BehindCase $fields }
            'update' { Test-UpdateCase $fields }
            'context' { Test-ContextCase $fields }
            'guidance' { Test-GuidanceCase $fields }
            'part' { Test-PartCase $fields }
            'chunk' { Test-ChunkCase $fields }
            default { throw "unknown case kind '$kind'" }
        }
    }

    # The ceiling keeps the fixture's non-repo directories from finding a repo above the temp dir.
    $env:GIT_CEILING_DIRECTORIES = $fixtureDir
    $repo = Join-Path $fixtureDir 'repo'
    $plain = Join-Path $fixtureDir 'plain'
    git init -q $repo
    New-Item -ItemType Directory -Path (Join-Path $repo 'sub\deeper'), $plain | Out-Null
    Test-Case $true (Test-Path -LiteralPath (Join-Path (Resolve-RepoRoot (Join-Path $repo 'sub\deeper')) '.git')) 'a subdirectory of a repo resolves to the root holding .git'
    Test-Case $plain (Resolve-RepoRoot $plain) 'a directory outside any repo resolves to itself'

    function Invoke-ContextPart($request, $part) {
        $output = Invoke-Hook $Hook ($request | ConvertTo-Json -Compress) "--context-part $part"
        if (-not $output) { return '' }
        [string]($output | ConvertFrom-Json).hookSpecificOutput.additionalContext
    }
    function Test-StartsWithSection($context, $section) {
        $context -ceq $section -or $context.StartsWith("$section`n`n", [System.StringComparison]::Ordinal)
    }
    $dir = Join-Path $plain "caf$([char]0xE9)"
    New-Item -ItemType Directory -Path (Join-Path $dir '.agent') | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $dir '.agent\AGENTS.md'), "memory caf$([char]0xE9)`n")
    $memoryPath = [System.IO.Path]::Combine($dir, '.agent', 'AGENTS.md')
    Test-Case $true (Test-StartsWithSection (Invoke-ContextPart @{ source = 'clear'; cwd = $dir } 1) "Contents of $memoryPath (project memory):`n`nmemory caf$([char]0xE9)") 'a non-ASCII directory and project memory pass through end to end'
    Test-Case '' (Invoke-Hook $Hook (@{ source = 'clear'; cwd = $dir } | ConvertTo-Json -Compress)) 'the run without a part loads no context'

    # A repo root reaches the hook as git output, which PowerShell decodes on the console's code page.
    $accentedRepo = Join-Path $fixtureDir "repo-caf$([char]0xE9)"
    git init -q $accentedRepo
    New-Item -ItemType Directory -Path (Join-Path $accentedRepo '.agent'), (Join-Path $accentedRepo 'sub') | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $accentedRepo '.agent\AGENTS.md'), "memory caf$([char]0xE9)`n")
    $context = Invoke-ContextPart @{ source = 'clear'; cwd = (Join-Path $accentedRepo 'sub') } 1
    $firstSection = ($context -split "`n`nContents of ", 2)[0]
    Test-Case $true $firstSection.EndsWith("`n`nmemory caf$([char]0xE9)") 'a subdirectory of a non-ASCII repo loads the root project memory end to end'

    # The dashboard's governance comes whole from `agent-dashboard governance`, run in the repo root.
    $stubBin = Join-Path $fixtureDir 'stub-bin'
    New-Item -ItemType Directory -Path $stubBin | Out-Null
    $stub = Join-Path $stubBin 'agent-dashboard.ps1'
    try {
        Set-Content -LiteralPath $stub -Value 'if ($args[0] -ne ''governance'') { exit 2 }; "| Domain | Level | Set by |"; "| $(Split-Path -Leaf (Get-Location).Path) |"'
        $env:PATH = "$stubBin$pathSeparator$savedPath"
        Test-Case "Output of agent-dashboard governance ($EffectiveGovernanceLabel):`n`n| Domain | Level | Set by |`n| plain |" `
            (Get-PersonalGovernanceSection $plain) 'the governance table is labeled and read from the repo root'
        Set-Content -LiteralPath $stub -Value 'Write-Error "error: unreachable"; exit 3'
        Test-Case $UnreadGovernanceLine (Get-PersonalGovernanceSection $plain) 'a failure written to stderr is read by its exit code'

        # The project settings follow the governance table end to end where `agent-dashboard settings`
        # prints any, and add nothing where it prints nothing, as for a project with neither copy.
        $settingsRepo = Join-Path $fixtureDir 'settings-repo'
        git init -q $settingsRepo
        Set-Content -LiteralPath $stub -Value 'switch ($args[0]) { ''governance'' { "| Domain |" } ''settings'' { if (Test-Path -LiteralPath .agent/settings.md) { "## Validation (personal)"; "- fac test" } } }'
        $request = @{ source = 'startup'; cwd = $settingsRepo }
        Test-Case "Output of agent-dashboard governance ($EffectiveGovernanceLabel):`n`n| Domain |" `
            (Invoke-ContextPart $request 1) 'a project with no settings adds none to the context'
        New-Item -ItemType Directory -Path (Join-Path $settingsRepo '.agent') | Out-Null
        New-Item -ItemType File -Path (Join-Path $settingsRepo '.agent/settings.md') | Out-Null
        Test-Case $true (Test-StartsWithSection (Invoke-ContextPart $request 1) "Output of agent-dashboard governance ($EffectiveGovernanceLabel):`n`n| Domain |`n`nOutput of agent-dashboard settings ($ProjectSettingsLabel):`n`n## Validation (personal)`n- fac test") `
            'the project settings follow the governance table'

        # A main session gets each guidance file its repo's paths trigger once, across parts that each
        # stay under the cap. A subagent's compaction and a resumed session get none.
        $env:PATH = $savedPath
        $guided = Join-Path $plain 'guided'
        New-Item -ItemType Directory -Path (Join-Path $guided '.agent') | Out-Null
        New-Item -ItemType File -Path (Join-Path $guided 'install.sh') | Out-Null
        $contexts = Get-EveryContextPart @{ source = 'startup'; cwd = $guided }
        Test-Case 0 @($contexts | Where-Object { $_.Length -ge 10000 }).Count 'every part stays under the cap'
        Test-Case 'languages/bash.md,languages/common.md,practices/agent-dir.md,practices/debugging.md,practices/failures.md,practices/testing.md' `
            (Join-Sorted (Get-LoadedSections ($contexts -join "`n") $guided)) 'a main session loads what its repo triggers, each file once'
        Test-Case 'languages/common.md' @(Get-LoadedSections (Invoke-ContextPart @{ source = 'compact'; cwd = $guided } 1) $guided)[0] 'a compacted main session loads its guidance again'
        Test-Case '' (Invoke-ContextPart @{ source = 'compact'; cwd = $guided; agent_id = 'a1' } 1) 'a compacted subagent loads no guidance'
        Test-Case '' (Invoke-ContextPart @{ source = 'resume'; cwd = $guided } 1) 'a resumed session loads nothing'

        # guidance-gate matches absolute paths, so a scratch clone's own location triggers guidance too.
        $cloned = Join-Path $plain '.agent/git/cloned'
        git init -q $cloned
        $contexts = Get-EveryContextPart @{ source = 'startup'; cwd = $cloned }
        Test-Case 'practices/agent-dir.md,practices/scratch-clones.md' `
            (Join-Sorted (Get-LoadedSections ($contexts -join "`n") $cloned)) 'a scratch clone loads what its location triggers'

        # An agent edits the untracked scripts, but not their data or what is in scratch.
        $scripted = Join-Path $plain 'scripted'
        New-Item -ItemType Directory -Path (Join-Path $scripted '.agent/scripts/data/tool'), (Join-Path $scripted '.agent/scratch') | Out-Null
        foreach ($file in 'scripts/tool.py', 'scripts/data/tool/input.rs', 'scratch/draft.c') {
            New-Item -ItemType File -Path (Join-Path $scripted ".agent/$file") | Out-Null
        }
        $contexts = Get-EveryContextPart @{ source = 'startup'; cwd = $scripted }
        Test-Case 'languages/common.md,languages/python.md,practices/agent-dir.md,practices/debugging.md,practices/failures.md,practices/testing.md' `
            (Join-Sorted (Get-LoadedSections ($contexts -join "`n") $scripted)) 'a main session loads what its .agent scripts trigger'

        $null = '{}' | & $HookShell -NoProfile -NonInteractive -File $Hook --context-part 0 2>$null
        Test-Case $true ($LASTEXITCODE -ne 0) 'part 0 is rejected'
        $null = '{}' | & $HookShell -NoProfile -NonInteractive -File $Hook --part 1 2>$null
        Test-Case $true ($LASTEXITCODE -ne 0) 'an unknown argument is rejected'

        # A repo's own sections each arrive once, an oversized doc index as chunks of its lines, the last
        # one filling part 1's room. They lead every part, so a subagent's part, which holds no guidance,
        # starts its main session's part of the same number.
        $env:PATH = "$stubBin$pathSeparator$savedPath"
        $ordered = Join-Path $plain 'ordered'
        New-Item -ItemType Directory -Path (Join-Path $ordered '.agent/doc'), (Join-Path $ordered 'doc/maintainer') | Out-Null
        Set-Content -LiteralPath (Join-Path $ordered '.agent/AGENTS.md') -Value 'memory'
        [System.IO.File]::WriteAllText((Join-Path $ordered '.agent/doc/index.md'), "$(New-ChunkBody '250x99')`n")
        Set-Content -LiteralPath (Join-Path $ordered 'doc/maintainer/governance.md') -Value 'governance'
        Set-Content -LiteralPath (Join-Path $ordered '.agent/governance.md') -Value 'personal'
        New-Item -ItemType File -Path (Join-Path $ordered 'install.sh') | Out-Null
        $mainRequest = @{ source = 'startup'; cwd = $ordered }
        $subagentRequest = @{ source = 'compact'; cwd = $ordered; agent_id = 'a1' }
        $subagentContexts = Get-EveryContextPart $subagentRequest
        Test-Case 0 @($subagentContexts | Where-Object { $_.Length -ge 10000 }).Count 'every part of a subagent with an oversized doc index stays under the cap'
        Test-Case '.agent/AGENTS.md,.agent/doc/index.md,doc/maintainer/governance.md,agent-dashboard governance,.agent/doc/index.md,.agent/doc/index.md' `
            (@(Get-LoadedSections ($subagentContexts -join "`n") $ordered) -join ',') 'a subagent loads its repo own sections, in order within each part'
        $mainContexts = Get-EveryContextPart $mainRequest
        Test-Case 0 @($mainContexts | Where-Object { $_.Length -ge 10000 }).Count 'every part of a main session with an oversized doc index stays under the cap'
        Test-Case '.agent/AGENTS.md,.agent/doc/index.md,.agent/doc/index.md,.agent/doc/index.md,agent-dashboard governance,doc/maintainer/governance.md,languages/bash.md,languages/common.md,practices/agent-dir.md,practices/debugging.md,practices/failures.md,practices/testing.md' `
            (Join-Sorted (Get-LoadedSections ($mainContexts -join "`n") $ordered)) 'a main session loads its own sections and guidance, each once'
        $leads = $true
        for ($i = 0; $i -lt $configuredParts.Count; $i++) {
            if (-not $subagentContexts[$i]) { continue }
            if (-not (Test-StartsWithSection $mainContexts[$i] $subagentContexts[$i])) { $leads = $false }
        }
        Test-Case $true $leads 'the own sections lead each part'
    }
    finally {
        $env:PATH = $savedPath
    }
}
finally {
    $env:GIT_CEILING_DIRECTORIES = $savedCeiling
    $env:PATH = $originalPath
}

# settings.json runs one context part per number from 1, as many as every guidance file fills after
# three near-full parts of a repo's own sections, 1.5 times the 18.7 KB agent-dashboard has.
$allGuidance = [System.Collections.Generic.List[string]]::new()
foreach ($line in Get-Content -LiteralPath $TriggerTable) {
    if (-not $line -or $line.StartsWith('#')) { continue }
    foreach ($file in ($line -split "`t", 4)[3].Trim() -split ',') {
        if (-not $allGuidance.Contains($file)) { $allGuidance.Add($file) }
    }
}
$ownSection = ' ' * 9000
$allSections = @($ownSection, $ownSection, $ownSection) + @($allGuidance | ForEach-Object { Get-FileSection (Join-Path $ClaudeHome $_) $GuidanceLabel })
$needed = 0
$packed = 0
while ($context = Get-ContextPart ($needed + 1) $allSections) {
    $needed++
    $packed += @(([string]$context -split "`r?`n") | Where-Object { $_.StartsWith('Contents of ') }).Count
}
Test-Case $allGuidance.Count $packed 'every guidance file fits a part of its own'
Test-Case ((1..$needed) -join ',') ($configuredParts -join ',') 'settings.json runs each context part every guidance file fills after three of own sections'

# The update reports why it threw, and swallows its output so the hook's JSON stays clean.
try {
    $UpdateScript = Join-Path $fixtureDir 'update-config.ps1'
    Set-Content -LiteralPath $UpdateScript -Value "'progress'; Write-Host 'host'; Write-Warning 'first'"
    Test-Case '' (Invoke-ConfigUpdate 'fedcba9876543210fedcba9876543210fedcba98') 'a successful update reports no failure'
    Set-Content -LiteralPath $UpdateScript -Value "Write-Warning 'first'; throw 'could not download x'"
    Test-Case 'could not download x' (Invoke-ConfigUpdate 'fedcba9876543210fedcba9876543210fedcba98') 'a failed update reports why it threw'
}
finally {
    Remove-Item -Recurse -Force $fixtureDir
}

foreach ($source in 'startup', 'clear', 'compact') {
    Test-Case $true ($source -match $ContextSources) "context loads on $source"
}
Test-Case $false ('resume' -match $ContextSources) 'context skips resume'
Test-Case $true ('startup' -match $DriftSources) 'drift checks on startup'
foreach ($source in 'resume', 'clear', 'compact') {
    Test-Case $false ($source -match $DriftSources) "drift skips $source"
}

Test-Case 'claude-code' (Get-SessionTitle 'C:\Git\claude-code' '') 'title from a Windows path'
Test-Case 'claude-code' (Get-SessionTitle '/home/me/claude-code/' '') 'title from a path with a trailing slash'
Test-Case '' (Get-SessionTitle '/home/me/claude-code' 'my name') 'title keeps an existing custom title'
foreach ($source in 'startup', 'resume', 'fork') {
    Test-Case $true ($source -match $TitleSources) "title sets on $source"
}
foreach ($source in 'clear', 'compact') {
    Test-Case $false ($source -match $TitleSources) "title skips $source"
}

"$($total - $failed)/$total passed"
if ($failed -gt 0) { exit 1 }
