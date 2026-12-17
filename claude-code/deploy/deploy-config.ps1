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
$WorkDirName = '.deploy-work'
$StampName = '.deployed-commit'
$SettingsName = 'settings.json'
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

# Creates the Claude home where it is missing and returns its absolute path, which hook commands need,
# since a hook runs in its session's directory.
function Initialize-ClaudeDir {
    New-Item -ItemType Directory -Force -Path $ClaudeDir | Out-Null
    (Resolve-Path -LiteralPath $ClaudeDir).ProviderPath
}

# CreateNew is an exclusive create, so only one deploy wins the file.
function New-ExclusiveFile($path) {
    try { [System.IO.File]::Open($path, 'CreateNew', 'Write', 'None').Dispose(); $true }
    catch [System.IO.IOException] { $false }
}

# Removes the lock a killed deploy left, and returns whether it did. Only the deploy that creates the
# guard may check and remove, or a slower one would remove the lock a faster one has since taken.
function Remove-StaleLock($lockPath) {
    $guard = "$lockPath.takeover"
    if (-not (New-ExclusiveFile $guard)) { return $false }
    try {
        $lock = Get-Item -LiteralPath $lockPath -Force -ErrorAction SilentlyContinue
        if (-not $lock -or $lock.LastWriteTime -ge (Get-Date).AddMinutes(-$StaleLockMin)) { return $false }
        Remove-Item -LiteralPath $lockPath -Force -ErrorAction SilentlyContinue
        -not (Test-Path -LiteralPath $lockPath)
    }
    finally { Remove-Item -LiteralPath $guard -Force -ErrorAction SilentlyContinue }
}

# Returns the lock path once this deploy holds it.
function Enter-Lock {
    $lockPath = Join-Path $ClaudeDir $LockName
    $deadline = (Get-Date).AddSeconds($LockWaitS)
    while (-not (New-ExclusiveFile $lockPath)) {
        if (Remove-StaleLock $lockPath) { continue }
        if ((Get-Date) -gt $deadline) { throw "$lockPath held by another deploy for ${LockWaitS}s" }
        Start-Sleep -Seconds 1
    }
    $lockPath
}

function Move-WithRetry($from, $to) {
    for ($attempt = 1; ; $attempt++) {
        try { Move-Item -LiteralPath $from -Destination $to; return }
        catch { if ($attempt -ge $MoveAttempts) { throw } }
        Start-Sleep -Milliseconds $MoveRetryMs
    }
}

# Copies every payload entry but settings.json into a work directory inside the Claude home, where a
# rename into place stays on one volume and so cannot degrade into a copy. The lock makes the directory
# this deploy's alone, so one already there is left from a killed deploy.
function Initialize-Staging($workDir) {
    if (Test-Path -LiteralPath $workDir) { Remove-Item -LiteralPath $workDir -Recurse -Force }
    New-Item -ItemType Directory -Path (Join-Path $workDir 'new'), (Join-Path $workDir 'old') | Out-Null
    Get-ChildItem -LiteralPath $Source -Force | Where-Object { $_.Name -ne $SettingsName } | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $workDir 'new') -Recurse
    }
}

# Replaces each Claude home entry the payload owns, moving the old one aside first.
function Switch-Entries($workDir) {
    foreach ($staged in Get-ChildItem -LiteralPath (Join-Path $workDir 'new') -Force) {
        $dest = Join-Path $ClaudeDir $staged.Name
        if (Test-Path -LiteralPath $dest) { Move-WithRetry $dest (Join-Path (Join-Path $workDir 'old') $staged.Name) }
        try { Move-WithRetry $staged.FullName $dest }
        catch { throw "could not move $($staged.Name) into ${ClaudeDir}: $($_.Exception.Message)" }
    }
}

# Puts back each entry a stopped swap moved aside and did not replace. Without hooks/, the session-start
# hook could not repair the home at the next session.
function Restore-Entries($workDir) {
    foreach ($old in Get-ChildItem -LiteralPath (Join-Path $workDir 'old') -Force -ErrorAction SilentlyContinue) {
        $dest = Join-Path $ClaudeDir $old.Name
        if (-not (Test-Path -LiteralPath $dest)) { Move-WithRetry $old.FullName $dest }
    }
}

# Merges $overlay into $base in place, where $overlay wins.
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

# The tracked settings.json names each hook by a placeholder, which arguments may follow, because the
# Claude home is known only here: {{HOOK:<name>}} runs hooks/<name>.ps1. The agent-dashboard hook names
# the binary where the dashboard's install-and-add line puts it (~/.local/bin), the same for every
# Claude home of the user.
function Resolve-HookPlaceholders($json) {
    $hookDir = Join-Path $ClaudeDir 'hooks'
    $json = [regex]::Replace($json, '\{\{HOOK:([a-z0-9-]+)\}\}', {
        $command = 'powershell -NoProfile -NonInteractive -File "{0}"' -f (Join-Path $hookDir "$($args[0].Groups[1].Value).ps1")
        $command.Replace('\', '\\').Replace('"', '\"')
    })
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
# user set that the tracked file leaves out.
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
    Merge-Json $baseObj $trackedObj
    Write-FileAtomic $target ($baseObj | ConvertTo-Json -Depth 20) $workDir
}

Assert-Arguments
$ClaudeDir = Initialize-ClaudeDir
$lockPath = Enter-Lock
$workDir = Join-Path $ClaudeDir $WorkDirName
try {
    Initialize-Staging $workDir
    Switch-Entries $workDir
    Merge-Settings $workDir
    Write-FileAtomic (Join-Path $ClaudeDir $StampName) "$Commit`n" $workDir
}
finally {
    Restore-Entries $workDir
    Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $lockPath -Force -ErrorAction SilentlyContinue
}
