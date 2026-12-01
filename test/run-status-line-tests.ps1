# Asserts status-line.ps1 against test/status-line-cases.tsv and the fixtures below.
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

foreach ($caseLine in Get-Content (Join-Path $PSScriptRoot 'status-line-cases.tsv')) {
    if (-not $caseLine.Trim() -or $caseLine.StartsWith('#')) { continue }

    $fields = $caseLine -split "`t", 2
    $agendaLine = $fields[0]
    $expected = ConvertFrom-Dash $fields[1]
    Test-Case $expected (Get-StatusLine $agendaLine) "an agenda holding only '$agendaLine'"
}

Test-Case 'Port the draw path' (Get-TitlePart 'fresh Port the draw path' 'dirty') 'a fresh title shows as is'
Test-Case '(stale) Port the draw path' (Get-TitlePart 'stale Port the draw path' 'dirty') 'a stale title on a dirty tree is marked'
Test-Case '' (Get-TitlePart 'stale Port the draw path' 'clean') 'a stale title on a clean tree is left out'
Test-Case '' (Get-TitlePart '' 'dirty') 'no stored title shows nothing'
Test-Case '1 user action --- Port the draw path' (Join-StatusParts '1 user action' 'Port the draw path') 'the title follows the counts'
Test-Case 'Port the draw path' (Join-StatusParts '' 'Port the draw path') 'a title without counts shows alone'
Test-Case '1 user action' (Join-StatusParts '1 user action' '') 'counts without a title show alone'

# The status line end to end under Windows PowerShell, as install.ps1 registers it: Claude Code's status
# JSON on stdin, the line or nothing on stdout. The ceiling keeps the fixture's non-repo directory from
# finding a repo above the temp dir.
$fixtureDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
$repo = Join-Path $fixtureDir 'repo'
$docDir = Join-Path $repo '.agent\doc'
$savedCeiling = $env:GIT_CEILING_DIRECTORIES
New-Item -ItemType Directory -Path (Join-Path $repo 'sub'), $docDir, (Join-Path $fixtureDir 'plain') | Out-Null
try {
    $env:GIT_CEILING_DIRECTORIES = $fixtureDir
    git init -q $repo

    function Test-Line($expected, $request, $label) {
        $actual = Invoke-Hook $Hook $request
        if ($LASTEXITCODE -ne 0) { $actual = "exit $LASTEXITCODE" }
        Test-Case $expected $actual "end to end: $label"
    }

    function New-Request($dir) {
        @{ cwd = $dir; workspace = @{ current_dir = $dir; project_dir = $dir } } | ConvertTo-Json -Compress
    }

    Test-Line '' (New-Request $repo) 'a repo without an agenda shows nothing'
    [System.IO.File]::WriteAllText((Join-Path $docDir 'agenda.md'), "# Agenda`n`n## Hooks - 2026-11-25`n")
    Test-Line '' (New-Request $repo) 'an agenda without items shows nothing'
    [System.IO.File]::WriteAllText((Join-Path $docDir 'agenda.md'), @'
# Agenda

## Hooks - 2026-11-25
- #1 Port the premultiplied draw path
- #2 Refine the status line twins
    - The sub-bullet `User Task` is context, not an item
- #3 Port the draw path to the pause screen `blocked by #4`
- #4 Decide whether the pause screen draws premultiplied `User Decision`
- #5 Decide the reticle color `User Decision` `open @8464ba4`

'@.Replace("`r`n", "`n"))
    Test-Line '2 unblocked agent tasks | 1 blocked agent task | 2 user decisions' `
        (New-Request $repo) 'a count above 1 takes the plural noun, 1 the singular, and a kind with no item is left out'
    Test-Line '2 unblocked agent tasks | 1 blocked agent task | 2 user decisions' `
        (New-Request (Join-Path $repo 'sub')) 'a subdirectory shows the counts of the repo root agenda'
    # A split agenda keeps unsplit sections in index.md. The section file has CRLF line ends, which
    # must not hide the tag that ends a line.
    New-Item -ItemType Directory -Path (Join-Path $docDir 'agenda') | Out-Null
    Move-Item -LiteralPath (Join-Path $docDir 'agenda.md') -Destination (Join-Path $docDir 'agenda\index.md')
    [System.IO.File]::WriteAllText((Join-Path $docDir 'agenda\board.md'),
        "# Board`r`n- #6 Flash the board ``User Task```r`n- #7 Flash the spare board ``User Task```r`n")
    Test-Line '2 unblocked agent tasks | 1 blocked agent task | 2 user actions | 2 user decisions' `
        (New-Request $repo) 'a split agenda counts the items of the index and every section file'

    # The recommended commit title follows the counts. The first write lays out .agent/, which changes
    # the working state, so the second records it as written.
    $counts = '2 unblocked agent tasks | 1 blocked agent task | 2 user actions | 2 user decisions'
    $notes = Join-Path $repo 'notes.txt'
    [System.IO.File]::WriteAllText($notes, "one`n")
    foreach ($write in 1, 2) {
        bash (Join-Path $TopDir 'claude-code/practices/commit-title.sh') --repo $repo --title 'Port the draw path' | Out-Null
    }
    Test-Line "$counts --- Port the draw path" (New-Request $repo) 'a fresh title follows the counts'
    Remove-Item -LiteralPath $notes
    Test-Line $counts (New-Request $repo) 'a stale title on a clean tree is left out'
    [System.IO.File]::WriteAllText($notes, "two`n")
    Test-Line "$counts --- (stale) Port the draw path" (New-Request $repo) 'a stale title on a dirty tree is marked'
    Remove-Item -LiteralPath $notes, (Join-Path $repo '.agent\commit-title.txt')

    Test-Line '' (New-Request (Join-Path $fixtureDir 'plain')) 'a directory outside any repo shows nothing'
    Test-Line '' '{"model":{"display_name":"Opus"}}' 'a request without a workspace shows nothing'
    # A repo root reaches the hook as git output, which PowerShell decodes on the console's code page.
    $accentedRepo = Join-Path $fixtureDir "repo-caf$([char]0xE9)"
    git init -q $accentedRepo
    New-Item -ItemType Directory -Path (Join-Path $accentedRepo 'sub'), (Join-Path $accentedRepo '.agent\doc') | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $accentedRepo '.agent\doc\agenda.md'), "- #1 Port the draw path`n")
    Test-Line '1 unblocked agent task' `
        (New-Request (Join-Path $accentedRepo 'sub')) 'a subdirectory of a non-ASCII repo shows the root agenda'

    # The 5-hour usage the session reserve reads, cached in the Claude home the status line runs from.
    $fixtureHome = Join-Path $fixtureDir 'home'
    New-Item -ItemType Directory -Path (Join-Path $fixtureHome 'hooks') | Out-Null
    Copy-Item $Hook, (Join-Path $TopDir 'claude-code\hooks\session-reserve.ps1') (Join-Path $fixtureHome 'hooks')
    $deployedHook = Join-Path $fixtureHome 'hooks\status-line.ps1'
    $usagePath = Join-Path $fixtureHome 'session-reserve\usage'
    $usageRequest = @{
        workspace   = @{ current_dir = $repo }
        rate_limits = @{
            five_hour = @{ used_percentage = 23.5; resets_at = 1738425600 }
            seven_day = @{ used_percentage = 41.2; resets_at = 1738857600 }
        }
    } | ConvertTo-Json -Depth 5 -Compress
    $before = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    Test-Case '2 unblocked agent tasks | 1 blocked agent task | 2 user actions | 2 user decisions' `
        (Invoke-Hook $deployedHook $usageRequest) 'usage: a request with rate limits still shows the agenda counts'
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
    Invoke-Hook $deployedHook (New-Request $repo) | Out-Null
    Test-Case '1 50 2' (Get-Content -LiteralPath $usagePath) 'usage: a request without rate limits leaves the cache alone'
}
finally {
    $env:GIT_CEILING_DIRECTORIES = $savedCeiling
    Remove-Item -Recurse -Force $fixtureDir
}

"$($total - $failed)/$total passed"
if ($failed -gt 0) { exit 1 }
