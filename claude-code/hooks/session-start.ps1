# SessionStart hook (Windows): title the session with its directory name, load the project memory in
# <repo>/.agent/AGENTS.md, which Claude Code itself loads only once a file under .agent/ is read, then
# the doc index in <repo>/.agent/doc/index.md, which sessions skipped when told to read it, then the
# governance docs in <repo>/doc/maintainer/governance.md and <repo>/.agent/governance.md, which
# practices/governance.md makes mandatory reading, then the effective levels `agent-dashboard
# governance` prints where the dashboard answers, then the project settings `agent-dashboard settings`
# prints where any is set, and update the deployed config when it lags main.
# The deploy stamps its commit beside hooks/. The root AGENTS.md loads natively through pluginConfigs
# in settings.json, so printing it here would load it twice.
#
# Every change here is mirrored in session-start.sh, and test/session-start-cases.tsv must pass on both.
param(
    # Load the policy without reading stdin, which is how the tests drive it.
    [switch]$LibraryOnly
)

$ErrorActionPreference = 'Stop'

$ClaudeHome = Split-Path -Parent $PSScriptRoot
$DeployedCommitFile = Join-Path $ClaudeHome '.deployed-commit'
$UpdateScript = Join-Path (Join-Path $ClaudeHome 'deploy') 'update-config.ps1'
$LatestCommitUrl = 'https://api.github.com/repos/toasterparty/claude-code/commits/main'
$FetchTimeoutS = 3
$ShortShaLen = 7
$GovernanceLabel = 'governance doc: agent authority in each domain, as practices/governance.md describes'
$PersonalGovernanceLabel = "personal governance doc: each row replaces the governance doc's row for the same domain"
$EffectiveGovernanceLabel = "effective governance levels: the level each domain holds in this project with the account's defaults, which binds where the docs differ"
$ProjectSettingsLabel = 'project settings: the validation to run before reporting done, the references to know, and the build and host limits to keep'
$DocIndexLabel = 'doc index: read each doc when its line says a task needs it'
# Claude Code exchanges hook JSON as UTF-8, but starts a hook on the OEM code page (437 in the US),
# which the console streams and git's decoded output follow, and Windows PowerShell's Get-Content
# reads a file without a byte-order mark as ANSI.
$Utf8 = [System.Text.UTF8Encoding]::new($false)

# A resumed session already holds the context it loaded at its start.
$ContextSources = '^(startup|clear|compact)$'
$DriftSources = '^startup$'

# Claude Code applies a hook's sessionTitle only on these sources.
$TitleSources = '^(startup|resume|fork)$'

# Returns the working directory's name as the session title, or nothing when the session already
# has a custom title (a --name or /rename the user chose) or the directory has no name.
function Get-SessionTitle($cwd, $existingTitle) {
    if ($existingTitle) { return }
    ($cwd -replace '\\', '/').TrimEnd('/').Split('/')[-1]
}

function Resolve-RepoRoot($cwd) {
    $top = $null
    try { $top = git -C $cwd rev-parse --show-toplevel 2>$null } catch {}
    if (-not $top) { return $cwd }
    return $top
}

function Get-FileSection($path, $label) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return }
    $content = [System.IO.File]::ReadAllText($path, $Utf8).TrimEnd()
    "Contents of $path ($label):`n`n$content"
}

function Get-RepoContext($root) {
    # Collected from the output stream, never from variables: Windows PowerShell pipes nothing from an
    # array whose first two elements came from functions that returned nothing.
    $sections = @(
        Get-FileSection (Join-Path $root '.agent/AGENTS.md') 'project memory'
        Get-FileSection (Join-Path $root '.agent/doc/index.md') $DocIndexLabel
        Get-FileSection (Join-Path $root 'doc/maintainer/governance.md') $GovernanceLabel
        Get-FileSection (Join-Path $root '.agent/governance.md') $PersonalGovernanceLabel
    )
    $sections -join "`n`n"
}

# Returns what `agent-dashboard <subcommand>` prints in the repo root as a context section, or nothing
# where the command is missing or fails (the dashboard unreachable, the project not added) or prints
# nothing, which leaves the docs alone.
function Get-CommandSection($root, $subcommand, $label) {
    if (-not (Get-Command agent-dashboard -ErrorAction SilentlyContinue)) { return }
    $output = $null
    $global:LASTEXITCODE = 0
    Push-Location -LiteralPath $root
    try {
        # Windows PowerShell turns a native command's redirected stderr into a terminating error under Stop.
        $ErrorActionPreference = 'Continue'
        $output = (agent-dashboard $subcommand 2>$null) -join "`n"
    }
    catch { return }
    finally { Pop-Location }
    if ($global:LASTEXITCODE -ne 0 -or -not $output) { return }
    "Output of agent-dashboard $subcommand ($label):`n`n$output"
}

# An install that predates the stamp, or main unreachable, leaves a commit empty and the config alone.
function Test-Behind($deployed, $latest) {
    [bool]($deployed -and $latest -and $deployed -ne $latest)
}

# An empty failure means the update succeeded. The session already loaded the old config.
function Get-UpdateMessage($deployed, $latest, $failure) {
    $short = { param($sha) $sha.Substring(0, [Math]::Min($ShortShaLen, $sha.Length)) }
    $from = & $short $deployed
    $to = & $short $latest
    if (-not $failure) { return 'claude-code config updated from {0} to {1}, effective next session' -f $from, $to }
    'claude-code config deployed from {0}, main is at {1}, update failed: {2}' -f $from, $to, $failure
}

function Get-LatestCommit {
    try { return [string](Invoke-RestMethod -Uri $LatestCommitUrl -TimeoutSec $FetchTimeoutS -UseBasicParsing).sha } catch {}
}

# Returns why the update to a commit failed, or nothing when it succeeded. The update runs in this
# process, where its output would corrupt the hook's JSON on stdout.
function Invoke-ConfigUpdate($commit) {
    try { & $UpdateScript -Commit $commit -ClaudeDir $ClaudeHome *>&1 | Out-Null }
    catch { return $_.Exception.Message }
}

function Invoke-SessionStart {
    [Console]::InputEncoding = [Console]::OutputEncoding = $Utf8
    $request = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $source = if ($request.PSObject.Properties['source']) { [string]$request.source } else { '' }
    $cwd = if ($request.PSObject.Properties['cwd']) { [string]$request.cwd } else { '' }

    $specific = @{ hookEventName = 'SessionStart' }
    if ($source -match $ContextSources -and $cwd) {
        $root = Resolve-RepoRoot $cwd
        $sections = @(
            Get-RepoContext $root
            Get-CommandSection $root governance $EffectiveGovernanceLabel
            Get-CommandSection $root settings $ProjectSettingsLabel
        ) | Where-Object { $_ }
        $context = $sections -join "`n`n"
        if ($context) { $specific.additionalContext = $context }
    }

    if ($source -match $TitleSources) {
        $existingTitle = if ($request.PSObject.Properties['session_title']) { [string]$request.session_title } else { '' }
        $title = Get-SessionTitle $cwd $existingTitle
        if ($title) { $specific.sessionTitle = $title }
    }

    $payload = @{}
    if ($specific.Count -gt 1) { $payload.hookSpecificOutput = $specific }

    if ($source -match $DriftSources -and (Test-Path -LiteralPath $DeployedCommitFile)) {
        $deployed = [System.IO.File]::ReadAllText($DeployedCommitFile).Trim()
        $latest = Get-LatestCommit
        if (Test-Behind $deployed $latest) {
            $payload.systemMessage = Get-UpdateMessage $deployed $latest (Invoke-ConfigUpdate $latest)
        }
    }

    if ($payload.Count -eq 0) { return }
    [Console]::Out.Write((ConvertTo-Json $payload -Depth 5 -Compress))
}

if (-not $LibraryOnly) {
    Invoke-SessionStart
}
