# Asserts session-start.ps1 against test/session-start-cases.tsv and the cases below.
# Run run-session-start-tests.sh for the .sh twin.
$ErrorActionPreference = 'Stop'

$TopDir = Split-Path -Parent $PSScriptRoot
$Hook = Join-Path $TopDir 'claude-code\hooks\session-start.ps1'
. $Hook -LibraryOnly
. (Join-Path $PSScriptRoot 'hook-process.ps1')

$fixtureDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $fixtureDir | Out-Null
$savedCeiling = $env:GIT_CEILING_DIRECTORIES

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
    $files, $expected = $fields -split "`t", 2
    $root = New-ContextFixture $files
    $expected = (ConvertFrom-Dash $expected).Replace('\n', "`n")
    $expected = $expected.Replace('<memory>', (Join-Path $root '.agent/AGENTS.md'))
    $expected = $expected.Replace('<index>', (Join-Path $root '.agent/doc/index.md'))
    $expected = $expected.Replace('<governance>', (Join-Path $root 'doc/maintainer/governance.md'))
    $expected = $expected.Replace('<personal>', (Join-Path $root '.agent/governance.md'))
    Test-Case $expected (Get-RepoContext $root) "context files=$files"
}

try {
    foreach ($line in Get-Content (Join-Path $PSScriptRoot 'session-start-cases.tsv')) {
        if (-not $line.Trim() -or $line.StartsWith('#')) { continue }

        $kind, $fields = $line -split "`t", 2
        switch ($kind) {
            'behind' { Test-BehindCase $fields }
            'update' { Test-UpdateCase $fields }
            'context' { Test-ContextCase $fields }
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

    $dir = Join-Path $plain "caf$([char]0xE9)"
    New-Item -ItemType Directory -Path (Join-Path $dir '.agent') | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $dir '.agent\AGENTS.md'), "memory caf$([char]0xE9)`n")
    $output = Invoke-Hook $Hook (@{ source = 'clear'; cwd = $dir } | ConvertTo-Json -Compress) | ConvertFrom-Json
    $memoryPath = [System.IO.Path]::Combine($dir, '.agent', 'AGENTS.md')
    Test-Case "Contents of $memoryPath (project memory):`n`nmemory caf$([char]0xE9)" $output.hookSpecificOutput.additionalContext 'a non-ASCII directory and project memory pass through end to end'

    # A repo root reaches the hook as git output, which PowerShell decodes on the console's code page.
    $accentedRepo = Join-Path $fixtureDir "repo-caf$([char]0xE9)"
    git init -q $accentedRepo
    New-Item -ItemType Directory -Path (Join-Path $accentedRepo '.agent'), (Join-Path $accentedRepo 'sub') | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $accentedRepo '.agent\AGENTS.md'), "memory caf$([char]0xE9)`n")
    $output = Invoke-Hook $Hook (@{ source = 'clear'; cwd = (Join-Path $accentedRepo 'sub') } | ConvertTo-Json -Compress) | ConvertFrom-Json
    Test-Case $true (([string]$output.hookSpecificOutput.additionalContext).EndsWith("`n`nmemory caf$([char]0xE9)")) 'a subdirectory of a non-ASCII repo loads the root project memory end to end'

    # The effective governance table follows the docs where `agent-dashboard governance` prints one,
    # run from the repo root, and nothing else changes where the command is missing or fails.
    $stubBin = Join-Path $fixtureDir 'stub-bin'
    $emptyBin = Join-Path $fixtureDir 'empty-bin'
    New-Item -ItemType Directory -Path $stubBin, $emptyBin | Out-Null
    $stub = Join-Path $stubBin 'agent-dashboard.ps1'
    $savedPath = $env:PATH
    $pathSeparator = [System.IO.Path]::PathSeparator
    try {
        Set-Content -LiteralPath $stub -Value 'if ($args[0] -ne ''governance'') { exit 2 }; "| Domain | Level | Set by |"; "| $(Split-Path -Leaf (Get-Location).Path) |"'
        $env:PATH = "$stubBin$pathSeparator$savedPath"
        Test-Case "Output of agent-dashboard governance ($EffectiveGovernanceLabel):`n`n| Domain | Level | Set by |`n| plain |" `
            (Get-CommandSection $plain governance $EffectiveGovernanceLabel) 'the governance table is labeled and read from the repo root'
        $env:PATH = $emptyBin
        Test-Case '' (Get-CommandSection $plain governance $EffectiveGovernanceLabel) 'no agent-dashboard command adds no table'
        Set-Content -LiteralPath $stub -Value '"| Domain |"; Write-Error "error: unreachable"; exit 1'
        $env:PATH = "$stubBin$pathSeparator$savedPath"
        Test-Case '' (Get-CommandSection $plain governance $EffectiveGovernanceLabel) 'a failing agent-dashboard command adds no table'

        # The project settings follow the governance table end to end where `agent-dashboard settings`
        # prints any, and add nothing where it prints nothing, as for a project with neither copy.
        $settingsRepo = Join-Path $fixtureDir 'settings-repo'
        git init -q $settingsRepo
        Set-Content -LiteralPath $stub -Value 'switch ($args[0]) { ''governance'' { "| Domain |" } ''settings'' { if (Test-Path -LiteralPath .agent/settings.md) { "## Validation (personal)"; "- fac test" } } }'
        $request = @{ source = 'startup'; cwd = $settingsRepo } | ConvertTo-Json -Compress
        $output = Invoke-Hook $Hook $request | ConvertFrom-Json
        Test-Case "Output of agent-dashboard governance ($EffectiveGovernanceLabel):`n`n| Domain |" `
            $output.hookSpecificOutput.additionalContext 'a project with no settings adds none to the context'
        New-Item -ItemType Directory -Path (Join-Path $settingsRepo '.agent') | Out-Null
        New-Item -ItemType File -Path (Join-Path $settingsRepo '.agent/settings.md') | Out-Null
        $output = Invoke-Hook $Hook $request | ConvertFrom-Json
        Test-Case "Output of agent-dashboard governance ($EffectiveGovernanceLabel):`n`n| Domain |`n`nOutput of agent-dashboard settings ($ProjectSettingsLabel):`n`n## Validation (personal)`n- fac test" `
            $output.hookSpecificOutput.additionalContext 'the project settings follow the governance table'
    }
    finally {
        $env:PATH = $savedPath
    }
}
finally {
    $env:GIT_CEILING_DIRECTORIES = $savedCeiling
}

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
