# Asserts deploy-config.ps1 against fixture payloads and Claude homes.
# Run run-deploy-config-tests.sh for the .sh twin, which must pass the same cases.
$ErrorActionPreference = 'Stop'

$TopDir = Split-Path -Parent $PSScriptRoot
$Deploy = Join-Path (Join-Path (Join-Path $TopDir 'claude-code') 'deploy') 'deploy-config.ps1'
$Commit = 'fedcba9876543210fedcba9876543210fedcba98'

$fixtureDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $fixtureDir | Out-Null

$total = 0
$failed = 0

function Test-Case($expected, $actual, $label) {
    $script:total++
    if ([string]$actual -cne [string]$expected) {
        $script:failed++
        "FAIL expected=$expected actual=$actual : $label"
    }
}

function Write-Fixture($path, $text) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path) | Out-Null
    [System.IO.File]::WriteAllText($path, $text)
}

# Builds a payload at $root holding CLAUDE.md, one hook, and a settings.json with a placeholder.
function New-Payload($root) {
    Write-Fixture (Join-Path $root 'CLAUDE.md') "rules`n"
    Write-Fixture (Join-Path (Join-Path $root 'hooks') 'session-start.ps1') "new hook`n"
    Write-Fixture (Join-Path $root 'settings.json') "{`"hooks`":{`"start`":`"{{HOOK:session-start}}`",`"part`":`"{{HOOK:session-start}} --context-part 2`"},`"tracked`":`"new`"}`n"
}

function Invoke-Deploy($source, $home_, $commit = $Commit) {
    try { & $Deploy -Source $source -Commit $commit -ClaudeDir $home_ 3>$null | Out-Null; 'ok' } catch { 'failed' }
}

function Get-Entries($root) {
    $prefix = (Resolve-Path -LiteralPath $root).Path.TrimEnd([System.IO.Path]::DirectorySeparatorChar).Length + 1
    $names = Get-ChildItem -LiteralPath $root -Recurse -Force | ForEach-Object { './' + $_.FullName.Substring($prefix).Replace('\', '/') }
    $sorted = [string[]]@($names)
    [System.Array]::Sort($sorted, [System.StringComparer]::Ordinal)
    ($sorted | ForEach-Object { "$_ " }) -join ''
}

function Read-Text($path) { [System.IO.File]::ReadAllText($path).Trim() }

try {
    $payload = Join-Path $fixtureDir 'payload'
    New-Payload $payload

    # A fresh home gets the payload, resolved settings, and the stamp, and nothing left over.
    $home_ = Join-Path $fixtureDir 'fresh'
    Test-Case 'ok' (Invoke-Deploy $payload $home_) 'a fresh home deploys'
    Test-Case './.deployed-commit ./CLAUDE.md ./hooks ./hooks/session-start.ps1 ./settings.json ' (Get-Entries $home_) 'a fresh home holds the payload and nothing else'
    Test-Case $Commit (Read-Text (Join-Path $home_ '.deployed-commit')) 'the stamp names the deployed commit'
    $expectedStart = 'powershell -NoProfile -NonInteractive -File "{0}"' -f (Join-Path (Join-Path $home_ 'hooks') 'session-start.ps1')
    Test-Case $expectedStart (Get-Content -Raw (Join-Path $home_ 'settings.json') | ConvertFrom-Json).hooks.start 'a hook placeholder resolves to its script in the home'
    Test-Case "$expectedStart --context-part 2" (Get-Content -Raw (Join-Path $home_ 'settings.json') | ConvertFrom-Json).hooks.part 'a hook placeholder keeps the arguments after it'

    # The tracked settings name only hooks the payload ships.
    $home_ = Join-Path $fixtureDir 'tracked'
    Test-Case 'ok' (Invoke-Deploy (Join-Path $TopDir 'claude-code') $home_) 'the tracked payload deploys'
    $settingsText = Read-Text (Join-Path $home_ 'settings.json')
    Test-Case $false $settingsText.Contains('{{') 'every tracked placeholder resolves'
    $commands = @(($settingsText | ConvertFrom-Json).hooks.PSObject.Properties | ForEach-Object { $_.Value.hooks.command })
    $missingHooks = @($commands | Where-Object { $_.StartsWith('powershell ') -and -not (Test-Path -LiteralPath $_.Split('"')[1] -PathType Leaf) })
    Test-Case '' ($missingHooks -join ' ') 'every tracked hook command names a deployed script'

    # A redeploy replaces each payload entry whole and keeps everything else of the user's.
    $home_ = Join-Path $fixtureDir 'existing'
    Write-Fixture (Join-Path (Join-Path $home_ 'hooks') 'removed-hook.ps1') "stale`n"
    Write-Fixture (Join-Path (Join-Path $home_ 'projects') 'log') "session`n"
    Write-Fixture (Join-Path $home_ 'settings.json') '{"tracked":"old","mine":"kept"}'
    Test-Case 'ok' (Invoke-Deploy $payload $home_) 'an existing home deploys'
    Test-Case './session-start.ps1 ' (Get-Entries (Join-Path $home_ 'hooks')) 'a payload directory replaces its old copy whole'
    Test-Case 'session' (Read-Text (Join-Path (Join-Path $home_ 'projects') 'log')) 'an entry outside the payload is kept'
    $settings = Get-Content -Raw (Join-Path $home_ 'settings.json') | ConvertFrom-Json
    Test-Case 'new kept' "$($settings.tracked) $($settings.mine)" 'tracked settings win and user settings are kept'

    # The tracked payload registers its status line in place of any other.
    $home_ = Join-Path $fixtureDir 'status-line'
    Write-Fixture (Join-Path $home_ 'settings.json') '{"statusLine":{"type":"command","command":"my-line.ps1"}}'
    Test-Case 'ok' (Invoke-Deploy (Join-Path $TopDir 'claude-code') $home_) 'the tracked payload deploys'
    $expectedLine = 'powershell -NoProfile -NonInteractive -File "{0}"' -f (Join-Path (Join-Path $home_ 'hooks') 'status-line.ps1')
    Test-Case $expectedLine (Get-Content -Raw (Join-Path $home_ 'settings.json') | ConvertFrom-Json).statusLine.command 'the tracked status line runs the deployed hook'

    # A settings.json the deploy cannot parse is left as it was.
    $home_ = Join-Path $fixtureDir 'bad-settings'
    Write-Fixture (Join-Path $home_ 'settings.json') 'not json'
    Test-Case 'ok' (Invoke-Deploy $payload $home_) 'a home with invalid settings deploys'
    Test-Case 'not json' (Read-Text (Join-Path $home_ 'settings.json')) 'invalid settings are left untouched'

    # An empty settings.json counts as one with no settings.
    $home_ = Join-Path $fixtureDir 'empty-settings'
    Write-Fixture (Join-Path $home_ 'settings.json') ''
    Test-Case 'ok' (Invoke-Deploy $payload $home_) 'a home with an empty settings.json deploys'
    Test-Case 'new' (Get-Content -Raw (Join-Path $home_ 'settings.json') | ConvertFrom-Json).tracked 'an empty settings.json gets the tracked settings'

    # Hooks run from any directory, so a relative home still yields absolute commands.
    Push-Location -LiteralPath $fixtureDir
    try { Test-Case 'ok' (Invoke-Deploy $payload 'relative') 'a relative home deploys' }
    finally { Pop-Location }
    $home_ = Join-Path $fixtureDir 'relative'
    $expectedStart = 'powershell -NoProfile -NonInteractive -File "{0}"' -f (Join-Path (Join-Path $home_ 'hooks') 'session-start.ps1')
    Test-Case $expectedStart (Get-Content -Raw (Join-Path $home_ 'settings.json') | ConvertFrom-Json).hooks.start 'a relative home resolves hook placeholders to absolute paths'

    # A deploy that stops between moving an entry out and its replacement in puts the old entry back.
    $home_ = Join-Path $fixtureDir 'stopped'
    Write-Fixture (Join-Path (Join-Path $home_ 'hooks') 'old-hook.ps1') "old`n"
    # The deploy script finds this function ahead of the cmdlet.
    function Move-Item($LiteralPath, $Destination) {
        if ($LiteralPath -match '[/\\]new[/\\]hooks$') { throw 'stopped' }
        Microsoft.PowerShell.Management\Move-Item -LiteralPath $LiteralPath -Destination $Destination
    }
    Test-Case 'failed' (Invoke-Deploy $payload $home_) 'a stopped deploy fails'
    Remove-Item -LiteralPath Function:\Move-Item
    Test-Case './old-hook.ps1 ' (Get-Entries (Join-Path $home_ 'hooks')) 'a stopped deploy puts the old entry back'

    # A killed deploy cannot remove its work directory, so the next deploy does.
    $home_ = Join-Path $fixtureDir 'orphaned'
    Write-Fixture (Join-Path (Join-Path (Join-Path $home_ '.deploy-work') 'old') 'CLAUDE.md') "old`n"
    Test-Case 'ok' (Invoke-Deploy $payload $home_) 'a home with a killed deploy work directory deploys'
    Test-Case './.deployed-commit ./CLAUDE.md ./hooks ./hooks/session-start.ps1 ./settings.json ' (Get-Entries $home_) 'a killed deploy work directory is removed'

    # Every placeholder the tracked settings.json uses has to resolve to a hook the payload ships.
    $home_ = Join-Path $fixtureDir 'tracked'
    Test-Case 'ok' (Invoke-Deploy (Join-Path $TopDir 'claude-code') $home_) 'the tracked payload deploys'
    $deployedSettings = Read-Text (Join-Path $home_ 'settings.json')
    Test-Case '' ([regex]::Matches($deployedSettings, '\{\{[^}]*\}\}') -join ' ') 'no placeholder in the tracked settings stays unresolved'
    $commands = ($deployedSettings | ConvertFrom-Json).hooks.PSObject.Properties.Value.hooks.command
    $scripts = $commands | ForEach-Object { if ($_ -match '^powershell .*-File "([^"]*)"') { $Matches[1] } } | Sort-Object -Unique
    Test-Case '' (@($scripts | Where-Object { -not (Test-Path -LiteralPath $_) }) -join ' ') 'every hook script the tracked settings run is deployed'

    # A lock another deploy holds blocks the deploy, until it is old enough to be a killed deploy's.
    $home_ = Join-Path $fixtureDir 'locked'
    $lock = Join-Path $home_ '.deploy.lock'
    Write-Fixture $lock ''
    Test-Case 'failed' (Invoke-Deploy $payload $home_) 'a held lock fails the deploy'
    Test-Case './.deploy.lock ' (Get-Entries $home_) 'a failed deploy changes nothing and keeps the other lock'
    (Get-Item -LiteralPath $lock -Force).LastWriteTime = (Get-Date).AddMinutes(-3)
    Test-Case 'ok' (Invoke-Deploy $payload $home_) 'a stale lock is taken over'
    Test-Case $Commit (Read-Text (Join-Path $home_ '.deployed-commit')) 'a deploy past a stale lock stamps its commit'
    Test-Case 0 @(Get-ChildItem -LiteralPath $home_ -Force | Where-Object { $_.Name -eq '.deploy.lock' -or $_.Name -like '.deploy-*' }).Count 'a deploy leaves no lock or work directory'

    # Bad arguments change nothing.
    $home_ = Join-Path $fixtureDir 'bad-args'
    Test-Case 'failed' (Invoke-Deploy $payload $home_ 'main') 'a commit that is not a full hash fails'
    Test-Case 'failed' (Invoke-Deploy (Join-Path $fixtureDir 'missing') $home_) 'a missing source fails'
    Test-Case $false (Test-Path -LiteralPath $home_) 'bad arguments create no home'
}
finally {
    Remove-Item -Recurse -Force $fixtureDir
}

"$($total - $failed)/$total passed"
if ($failed -gt 0) { exit 1 }
