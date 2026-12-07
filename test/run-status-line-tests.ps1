# Asserts status-line.ps1 against test/status-line-cases.tsv and the fixtures below, with a stub
# agent-dashboard first on PATH.
# Run run-status-line-tests.sh for the .sh twin.
$ErrorActionPreference = 'Stop'

$TopDir = Split-Path -Parent $PSScriptRoot
$Hook = Join-Path $TopDir 'claude-code\hooks\status-line.ps1'
. $Hook -LibraryOnly
. (Join-Path $PSScriptRoot 'hook-process.ps1')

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

# The ceiling keeps the fixture's non-repo directory from finding a repo above the temp dir.
$fixtureDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
$stubDir = Join-Path $fixtureDir 'bin'
$workDir = Join-Path $fixtureDir 'work'
$emptyBin = Join-Path $fixtureDir 'empty-bin'
$savedCeiling = $env:GIT_CEILING_DIRECTORIES
$savedPath = $env:PATH
New-Item -ItemType Directory -Path $stubDir, $workDir, $emptyBin | Out-Null

# Makes the stub agent-dashboard print the line given, if any, and exit with the code given, writing
# an error line to stderr on a non-zero exit. It records its working directory in cwd.txt. A .cmd
# under Windows, where a test runs under Windows PowerShell, and a bash script elsewhere.
function Write-Stub($exitCode, $line) {
    $stdout = Join-Path $stubDir 'stdout.txt'
    $cwd = Join-Path $stubDir 'cwd.txt'
    [System.IO.File]::WriteAllText($stdout, $(if ($line) { "$line`n" } else { '' }))
    if ($IsLinux -or $IsMacOS) {
        $stub = Join-Path $stubDir 'agent-dashboard'
        [System.IO.File]::WriteAllText($stub, (
            "#!/usr/bin/env bash`n" +
            "pwd > '$cwd'`n" +
            "cat '$stdout'`n" +
            "if [[ $exitCode != 0 ]]; then echo 'error: stub failure' >&2; fi`n" +
            "exit $exitCode`n"))
        chmod +x $stub
        return
    }
    [System.IO.File]::WriteAllText((Join-Path $stubDir 'agent-dashboard.cmd'), (
        "@echo off`r`n" +
        "cd > `"$cwd`"`r`n" +
        "type `"$stdout`"`r`n" +
        "if not `"$exitCode`"==`"0`" echo error: stub failure 1>&2`r`n" +
        "exit /b $exitCode`r`n"))
}

try {
    $env:GIT_CEILING_DIRECTORIES = $fixtureDir
    $env:PATH = $stubDir + [System.IO.Path]::PathSeparator + $savedPath

    foreach ($caseLine in Get-Content (Join-Path $PSScriptRoot 'status-line-cases.tsv')) {
        if (-not $caseLine.Trim() -or $caseLine.StartsWith('#')) { continue }

        $fields = $caseLine -split "`t", 3
        Write-Stub $fields[0] (ConvertFrom-Dash $fields[1])
        Test-Case (ConvertFrom-Dash $fields[2]) (Find-CountsPart $workDir) "agent-dashboard status exiting $($fields[0]) with '$($fields[1])'"
    }

    $env:PATH = $emptyBin
    Test-Case '' (Find-CountsPart $workDir) 'no agent-dashboard on PATH shows no counts'
    $env:PATH = $stubDir + [System.IO.Path]::PathSeparator + $savedPath

    # The separator the user asked for: three em dashes (U+2014) between spaces.
    $Separator = " $([char]0x2014)$([char]0x2014)$([char]0x2014) "

    Test-Case 'Port the draw path' (Get-TitlePart 'fresh Port the draw path') 'a fresh title shows as is'
    Test-Case '' (Get-TitlePart 'stale Port the draw path') 'a stale title is left out'
    Test-Case '' (Get-TitlePart '') 'no stored title shows nothing'
    Test-Case "1 user action${Separator}Port the draw path" (Join-StatusParts '1 user action' 'Port the draw path') 'the title follows the counts after three em dashes'
    Test-Case 'Port the draw path' (Join-StatusParts '' 'Port the draw path') 'a title without counts shows alone'
    Test-Case '1 user action' (Join-StatusParts '1 user action' '') 'counts without a title show alone'

    # The status line end to end under Windows PowerShell, as install.ps1 registers it: Claude Code's
    # status JSON on stdin, the line or nothing on stdout.
    $repo = Join-Path $fixtureDir 'repo'
    $plain = Join-Path $fixtureDir 'plain'
    New-Item -ItemType Directory -Path (Join-Path $repo 'sub'), $plain | Out-Null
    git init -q $repo

    function Test-Line($expected, $request, $label) {
        $actual = Invoke-Hook $Hook $request
        if ($LASTEXITCODE -ne 0) { $actual = "exit $LASTEXITCODE" }
        Test-Case $expected $actual "end to end: $label"
    }

    function New-Request($dir) {
        @{ cwd = $dir; workspace = @{ current_dir = $dir; project_dir = $dir } } | ConvertTo-Json -Compress
    }

    $counts = '3 unblocked agent tasks | 1 blocked agent tasks | 2 user actions | 4 user decisions'
    Write-Stub 0 $counts
    Test-Line $counts (New-Request (Join-Path $repo 'sub')) 'the counts agent-dashboard prints show'
    Test-Case (Join-Path $repo 'sub') ([System.IO.File]::ReadAllText((Join-Path $stubDir 'cwd.txt')).TrimEnd()) 'end to end: agent-dashboard runs in the session directory'
    Test-Line $counts (New-Request $plain) 'a directory outside any repo still shows the counts'
    Test-Line '' '{"model":{"display_name":"Opus"}}' 'a request without a workspace shows nothing'

    # The recommended commit title follows the counts. The first write lays out .agent/, which changes
    # the working state, so the second records it as written.
    $notes = Join-Path $repo 'notes.txt'
    [System.IO.File]::WriteAllText($notes, "one`n")
    foreach ($write in 1, 2) {
        bash (Join-Path $TopDir 'claude-code/practices/commit-title.sh') --repo $repo --title 'Port the draw path' | Out-Null
    }
    Test-Line "$counts${Separator}Port the draw path" (New-Request $repo) 'a fresh title follows the counts'
    Write-Stub 3 ''
    Test-Line 'Port the draw path' (New-Request $repo) 'a fresh title shows alone where agent-dashboard fails'
    Write-Stub 0 $counts
    Remove-Item -LiteralPath $notes
    Test-Line $counts (New-Request $repo) 'a stale title on a clean tree is left out'
    [System.IO.File]::WriteAllText($notes, "two`n")
    Test-Line $counts (New-Request $repo) 'a stale title on a dirty tree is left out'
    Remove-Item -LiteralPath $notes, (Join-Path $repo '.agent\commit-title.txt')
    Write-Stub 4 ''
    Test-Line '' (New-Request $repo) 'no counts and no title show nothing'
    Write-Stub 0 $counts

    # A repo root reaches the hook as git output, which PowerShell decodes on the console's code page.
    $accentedRepo = Join-Path $fixtureDir "repo-caf$([char]0xE9)"
    New-Item -ItemType Directory -Path (Join-Path $accentedRepo 'sub') | Out-Null
    git init -q $accentedRepo
    [System.IO.File]::WriteAllText((Join-Path $accentedRepo 'notes.txt'), "one`n")
    foreach ($write in 1, 2) {
        bash (Join-Path $TopDir 'claude-code/practices/commit-title.sh') --repo $accentedRepo --title 'Port the draw path' | Out-Null
    }
    Test-Line "$counts${Separator}Port the draw path" `
        (New-Request (Join-Path $accentedRepo 'sub')) 'a subdirectory of a non-ASCII repo shows the title of its root'

    # The 5-hour usage the session reserve reads, cached in the Claude home the status line runs from.
    $fixtureHome = Join-Path $fixtureDir 'home'
    New-Item -ItemType Directory -Path (Join-Path $fixtureHome 'hooks') | Out-Null
    Copy-Item $Hook, (Join-Path $TopDir 'claude-code\hooks\session-reserve.ps1') (Join-Path $fixtureHome 'hooks')
    $deployedHook = Join-Path $fixtureHome 'hooks\status-line.ps1'
    $usagePath = Join-Path $fixtureHome 'session-reserve\usage'
    $usageRequest = @{
        workspace   = @{ current_dir = $plain }
        rate_limits = @{
            five_hour = @{ used_percentage = 23.5; resets_at = 1738425600 }
            seven_day = @{ used_percentage = 41.2; resets_at = 1738857600 }
        }
    } | ConvertTo-Json -Depth 5 -Compress
    $before = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    Test-Case $counts (Invoke-Hook $deployedHook $usageRequest) 'usage: a request with rate limits still shows the counts'
    $after = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $fetchedAt, $cachedUsage = (Get-Content -LiteralPath $usagePath) -split ' ', 2
    Test-Case '23 1738425600' $cachedUsage 'usage: the 5-hour window is cached, its percentage rounded down'
    Test-Case $true ([long]$fetchedAt -ge $before -and [long]$fetchedAt -le $after) 'usage: the cache records when the status line wrote it'
    [System.IO.File]::WriteAllText($usagePath, "1 60 1738425600`n")
    Invoke-Hook $deployedHook $usageRequest | Out-Null
    $fetchedAt, $cachedUsage = (Get-Content -LiteralPath $usagePath) -split ' ', 2
    Test-Case '60 1738425600' $cachedUsage 'usage: a lower reading in the cached window leaves the higher one'
    Test-Case $true ([long]$fetchedAt -ge $before) 'usage: a lower reading kept out still refreshes the cache time'
    [System.IO.File]::WriteAllText($usagePath, "1 50 2`n")
    Invoke-Hook $deployedHook (New-Request $plain) | Out-Null
    Test-Case '1 50 2' (Get-Content -LiteralPath $usagePath) 'usage: a request without rate limits leaves the cache alone'
}
finally {
    $env:GIT_CEILING_DIRECTORIES = $savedCeiling
    $env:PATH = $savedPath
    Remove-Item -Recurse -Force $fixtureDir
}

"$($total - $failed)/$total passed"
if ($failed -gt 0) { exit 1 }
