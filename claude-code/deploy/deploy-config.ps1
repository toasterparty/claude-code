# Deploys an unpacked claude-code/ payload into a Claude home and stamps the commit it came from.
# Sessions keep running from that home while it deploys, so every entry swaps in by rename and never
# sits half-copied, and a lock keeps two deploys from interleaving. Failures throw, so a caller running
# this in its own process catches them.
#
# Every change here is mirrored in deploy-config.sh, and test/run-deploy-config-tests.* must pass on both.
param(
    [string]$Source,
    [string]$Commit,
    [string]$ClaudeDir
)

$ErrorActionPreference = 'Stop'

$LockName = '.deploy.lock'
$StampName = '.deployed-commit'
$SettingsName = 'settings.json'
# Matches the command of the statusLine entry that earlier deploys registered.
$RetiredStatusLinePattern = 'hooks[/\\]status-line\.(sh|ps1)'
$LockWaitS = 10
# A deploy takes well under a second, so a lock this old belongs to a deploy that was killed.
$StaleLockMin = 2
# Windows refuses to rename a directory while another process has a file in it open, which a hook
# of a running session does for a moment at a time.
$MoveAttempts = 10
$MoveRetryMs = 200
$Utf8 = [System.Text.UTF8Encoding]::new($false)

function Assert-Arguments {
    if (-not (Test-Path -LiteralPath $Source -PathType Container)) { throw "-Source '$Source' is not a directory" }
    if ($Commit -cnotmatch '^[0-9a-f]{40}$') { throw "-Commit '$Commit' is not a full commit hash" }
    if (-not $ClaudeDir) { throw '-ClaudeDir is required' }
}

# Returns the lock path once this deploy holds it.
function Enter-Lock {
    $lockPath = Join-Path $ClaudeDir $LockName
    $deadline = (Get-Date).AddSeconds($LockWaitS)
    while ($true) {
        # CreateNew is an exclusive create, so only one deploy wins the lock.
        try { [System.IO.File]::Open($lockPath, 'CreateNew', 'Write', 'None').Dispose(); return $lockPath } catch [System.IO.IOException] {}
        $lock = Get-Item -LiteralPath $lockPath -Force -ErrorAction SilentlyContinue
        if ($lock -and $lock.LastWriteTime -lt (Get-Date).AddMinutes(-$StaleLockMin)) {
            Remove-Item -LiteralPath $lockPath -Force -ErrorAction SilentlyContinue
            continue
        }
        if ((Get-Date) -gt $deadline) { throw "$lockPath held by another deploy for ${LockWaitS}s" }
        Start-Sleep -Seconds 1
    }
}

function Move-WithRetry($from, $to) {
    for ($attempt = 1; ; $attempt++) {
        try { Move-Item -LiteralPath $from -Destination $to; return }
        catch { if ($attempt -ge $MoveAttempts) { throw } }
        Start-Sleep -Milliseconds $MoveRetryMs
    }
}

# Copies every payload entry but settings.json into a work directory inside the Claude home, where a
# rename into place stays on one volume and so cannot degrade into a copy. Returns the work directory.
function New-Staging {
    $workDir = Join-Path $ClaudeDir ('.deploy-' + [System.IO.Path]::GetRandomFileName())
    New-Item -ItemType Directory -Path (Join-Path $workDir 'new'), (Join-Path $workDir 'old') | Out-Null
    Get-ChildItem -LiteralPath $Source -Force | Where-Object { $_.Name -ne $SettingsName } | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $workDir 'new') -Recurse
    }
    $workDir
}

# Replaces each Claude home entry the payload owns, moving the old one aside first and back on failure.
function Switch-Entries($workDir) {
    foreach ($staged in Get-ChildItem -LiteralPath (Join-Path $workDir 'new') -Force) {
        $dest = Join-Path $ClaudeDir $staged.Name
        $old = Join-Path (Join-Path $workDir 'old') $staged.Name
        if (Test-Path -LiteralPath $dest) { Move-WithRetry $dest $old }
        try { Move-WithRetry $staged.FullName $dest }
        catch {
            if (Test-Path -LiteralPath $old) { Move-WithRetry $old $dest }
            throw "could not move $($staged.Name) into ${ClaudeDir}: $($_.Exception.Message)"
        }
    }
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

# Hook commands need an absolute path, which only exists once the Claude home is known,
# so the tracked settings.json carries a placeholder instead. The agent-dashboard hook names the binary
# where the dashboard's install-and-add line puts it (~/.local/bin), the same for every Claude home of the user.
function Resolve-HookPlaceholders($json) {
    $hooks = [ordered]@{
        '{{PERMISSION_GATE}}'      = 'permission-gate.ps1'
        '{{GUIDANCE_GATE}}'        = 'guidance-gate.ps1'
        '{{SESSION_START}}'        = 'session-start.ps1'
        '{{AGENDA_REMINDER}}'      = 'agenda-reminder.ps1'
        '{{SESSION_RESERVE}}'      = 'session-reserve.ps1'
        '{{SESSION_RESERVE_POLL}}' = 'session-reserve-poll.ps1'
    }
    $hookDir = Join-Path $ClaudeDir 'hooks'
    foreach ($placeholder in $hooks.Keys) {
        $command = 'powershell -NoProfile -NonInteractive -File "{0}"' -f (Join-Path $hookDir $hooks[$placeholder])
        $json = $json.Replace($placeholder, $command.Replace('\', '\\').Replace('"', '\"'))
    }
    $dashboardHook = '"{0}" hook' -f (Join-Path (Join-Path (Join-Path $HOME '.local') 'bin') 'agent-dashboard.exe')
    $json.Replace('{{AGENT_DASHBOARD_HOOK}}', $dashboardHook.Replace('\', '\\').Replace('"', '\"'))
}

# Writes $text to $path through a rename, so a session reading $path never sees it half-written.
function Write-FileAtomic($path, $text, $workDir) {
    $staged = Join-Path $workDir ([System.IO.Path]::GetFileName($path))
    [System.IO.File]::WriteAllText($staged, $text, $Utf8)
    # PowerShell turns a plain $null into an empty string for a .NET string parameter, which Replace rejects.
    if (Test-Path -LiteralPath $path) { [System.IO.File]::Replace($staged, $path, [NullString]::Value); return }
    [System.IO.File]::Move($staged, $path)
}

# Enforces the tracked settings.json keys onto the Claude home's settings.json, keeping every key the
# user set that the tracked file leaves out, except a statusLine that still runs the status-line hook
# an earlier deploy registered and this one no longer ships.
function Merge-Settings($workDir) {
    $tracked = Join-Path $Source $SettingsName
    $target = Join-Path $ClaudeDir $SettingsName
    if (-not (Test-Path -LiteralPath $tracked)) { return }
    $trackedObj = Resolve-HookPlaceholders ([System.IO.File]::ReadAllText($tracked, $Utf8)) | ConvertFrom-Json
    $baseObj = [PSCustomObject]@{}
    if (Test-Path -LiteralPath $target) {
        try { $baseObj = [System.IO.File]::ReadAllText($target, $Utf8) | ConvertFrom-Json }
        catch {
            Write-Warning "$target is not valid JSON, left untouched"
            return
        }
        if (-not $baseObj) { $baseObj = [PSCustomObject]@{} }
    }
    $statusLine = $baseObj.PSObject.Properties['statusLine']
    if ($statusLine -and "$($statusLine.Value.command)" -cmatch $RetiredStatusLinePattern) {
        $baseObj.PSObject.Properties.Remove('statusLine')
    }
    Merge-Json $baseObj $trackedObj
    Write-FileAtomic $target ($baseObj | ConvertTo-Json -Depth 20) $workDir
}

Assert-Arguments
New-Item -ItemType Directory -Force -Path $ClaudeDir | Out-Null
$lockPath = Enter-Lock
$workDir = $null
try {
    $workDir = New-Staging
    Switch-Entries $workDir
    Merge-Settings $workDir
    Write-FileAtomic (Join-Path $ClaudeDir $StampName) "$Commit`n" $workDir
}
finally {
    if ($workDir) { Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $lockPath -Force -ErrorAction SilentlyContinue
}
