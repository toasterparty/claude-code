# Asserts status-line.ps1 end to end: Claude Code's status JSON on stdin, the line or nothing on stdout.
# Which title is suggested is run-commit-title-tests.sh's to assert.
# Run run-status-line-tests.sh for the .sh twin, which must pass the same cases.
$ErrorActionPreference = 'Stop'

$TopDir = Split-Path -Parent $PSScriptRoot
$Hook = [System.IO.Path]::Combine($TopDir, 'claude-code', 'hooks', 'status-line.ps1')
$CommitTitle = [System.IO.Path]::Combine($TopDir, 'claude-code', 'practices', 'commit-title.sh')
. (Join-Path $PSScriptRoot 'hook-process.ps1')

$total = 0
$failed = 0

function Test-Line($expected, $request, $label) {
    $actual = ([string](Invoke-Hook $Hook $request)).TrimEnd()
    if ($LASTEXITCODE -ne 0) { $actual = "exit $LASTEXITCODE" }
    $script:total++
    if ($actual -cne $expected) {
        $script:failed++
        "FAIL expected=$expected actual=$actual : $label"
    }
}

function New-Request($dir) {
    @{ cwd = $dir; workspace = @{ current_dir = $dir; project_dir = $dir } } | ConvertTo-Json -Compress
}

# The ceiling keeps the fixture's non-repo directory from finding a repo above the temp dir.
$fixtureDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
$savedCeiling = $env:GIT_CEILING_DIRECTORIES
try {
    $env:GIT_CEILING_DIRECTORIES = $fixtureDir
    $repo = Join-Path $fixtureDir "repo-caf$([char]0xE9)"
    $plain = Join-Path $fixtureDir 'plain'
    New-Item -ItemType Directory -Path (Join-Path $repo 'sub'), $plain | Out-Null
    git init -q $repo

    Test-Line '' (New-Request $repo) 'a repo with no stored title shows nothing'
    bash $CommitTitle --repo $repo --title 'Port the draw path'
    Test-Line 'Port the draw path' (New-Request $repo) 'the suggested title shows'
    Test-Line 'Port the draw path' (New-Request (Join-Path $repo 'sub')) 'a subdirectory shows the title of its repo'
    Test-Line '' (New-Request $plain) 'a directory outside any repo shows nothing'
    Test-Line '' (New-Request (Join-Path $fixtureDir 'gone')) 'a directory since deleted shows nothing'
    Test-Line '' '{"model":{"display_name":"Opus"}}' 'a request without a workspace shows nothing'
}
finally {
    $env:GIT_CEILING_DIRECTORIES = $savedCeiling
    Remove-Item -Recurse -Force $fixtureDir
}

"$($total - $failed)/$total passed"
if ($failed -gt 0) { exit 1 }
