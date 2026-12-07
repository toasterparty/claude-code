# Install/upgrade Claude Code and deploy this repo's config into ~/.claude.
#Requires -Version 5
$ErrorActionPreference = 'Stop'

$LatestCommitUrl = 'https://api.github.com/repos/toasterparty/claude-code/commits/main'
$RepoArchiveUrl = 'https://github.com/toasterparty/claude-code/archive/{0}.zip'
$ClaudeDir = if ($env:CLAUDE_DIR) { $env:CLAUDE_DIR } else { Join-Path $HOME '.claude' }
$script:TempDir = $null
$script:Commit = $null

function Write-Step($msg) { Write-Host "==> $msg" }

function Install-ClaudeCode {
    if (Get-Command claude -ErrorAction SilentlyContinue) {
        Write-Step 'Updating Claude Code'
        claude update
    }
    else {
        Write-Step 'Installing Claude Code'
        Invoke-RestMethod https://claude.ai/install.ps1 | Invoke-Expression
    }
}

# Download the repo at the commit main points at and return the config directory within it.
# Pinning the commit lets the session-start hook compare the deployed config against main.
function Resolve-Source {
    $script:Commit = [string](Invoke-RestMethod -Uri $LatestCommitUrl -UseBasicParsing).sha
    $archive = $RepoArchiveUrl -f $script:Commit
    Write-Step "Downloading config from $archive"
    $script:TempDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
    New-Item -ItemType Directory -Path $script:TempDir | Out-Null
    $zip = Join-Path $script:TempDir 'repo.zip'
    Invoke-WebRequest -Uri $archive -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath $script:TempDir -Force
    return (Join-Path $script:TempDir "claude-code-$($script:Commit)\claude-code")
}

# Recursively merge $overlay into $base in place (overlay wins on conflicts).
function Merge-Json($base, $overlay) {
    foreach ($prop in $overlay.PSObject.Properties) {
        $existing = $base.PSObject.Properties[$prop.Name]
        if ($existing -and ($existing.Value -is [PSCustomObject]) -and ($prop.Value -is [PSCustomObject])) {
            Merge-Json $existing.Value $prop.Value
        }
        elseif ($existing) { $existing.Value = $prop.Value }
        else { $base | Add-Member -NotePropertyName $prop.Name -NotePropertyValue $prop.Value }
    }
}

# Hook and status line commands need an absolute path, which only exists once $ClaudeDir is resolved,
# so the tracked settings.json carries a placeholder instead. The agent-dashboard hook names the binary
# where the dashboard's setup page installs it, the same for every Claude home of the user.
function Resolve-HookPlaceholders($json) {
    $gates = [ordered]@{
        '{{PERMISSION_GATE}}'      = 'permission-gate.ps1'
        '{{GUIDANCE_GATE}}'        = 'guidance-gate.ps1'
        '{{SESSION_START}}'        = 'session-start.ps1'
        '{{AGENDA_REMINDER}}'      = 'agenda-reminder.ps1'
        '{{STATUS_LINE}}'          = 'status-line.ps1'
        '{{SESSION_RESERVE}}'      = 'session-reserve.ps1'
        '{{SESSION_RESERVE_POLL}}' = 'session-reserve-poll.ps1'
    }
    foreach ($placeholder in $gates.Keys) {
        $gate = 'powershell -NoProfile -NonInteractive -File "{0}"' -f (Join-Path $ClaudeDir "hooks\$($gates[$placeholder])")
        $json = $json.Replace($placeholder, $gate.Replace('\', '\\').Replace('"', '\"'))
    }
    $dashboardHook = '"{0}" hook' -f (Join-Path $env:USERPROFILE '.local\bin\agent-dashboard.exe')
    $json = $json.Replace('{{AGENT_DASHBOARD_HOOK}}', $dashboardHook.Replace('\', '\\').Replace('"', '\"'))
    return $json
}

# Enforce the keys from the tracked settings.json onto the user's existing file,
# preserving any keys the user set that we don't specify.
function Merge-Settings($tracked, $target) {
    if (-not (Test-Path $tracked)) { return }
    $trackedObj = Resolve-HookPlaceholders (Get-Content -Raw $tracked) | ConvertFrom-Json
    $baseObj = if (Test-Path $target) { Get-Content -Raw $target | ConvertFrom-Json } else { $null }
    if (-not $baseObj) { $baseObj = [PSCustomObject]@{} }
    Merge-Json $baseObj $trackedObj
    [System.IO.File]::WriteAllText($target, ($baseObj | ConvertTo-Json -Depth 20))
}

# Replace each top-level entry of $ClaudeDir that this repo owns with a fresh copy from $src,
# so entries removed from $src (e.g. a deleted languages/*.md) don't linger in $ClaudeDir.
function Sync-Config($src) {
    Write-Step "Deploying config into $ClaudeDir"
    New-Item -ItemType Directory -Force -Path $ClaudeDir | Out-Null
    $srcFull = (Resolve-Path $src).Path
    Get-ChildItem -Path $srcFull -Force | Where-Object { $_.Name -ne 'settings.json' } | ForEach-Object {
        $dest = Join-Path $ClaudeDir $_.Name
        Remove-Item -Recurse -Force $dest -ErrorAction SilentlyContinue
        Copy-Item -Path $_.FullName -Destination $dest -Recurse -Force
    }
    Merge-Settings (Join-Path $srcFull 'settings.json') (Join-Path $ClaudeDir 'settings.json')
    [System.IO.File]::WriteAllText((Join-Path $ClaudeDir '.deployed-commit'), $script:Commit)
}

try {
    Install-ClaudeCode
    Sync-Config (Resolve-Source)
    Write-Step "Done."
}
finally {
    if ($script:TempDir -and (Test-Path $script:TempDir)) { Remove-Item -Recurse -Force $script:TempDir }
}
