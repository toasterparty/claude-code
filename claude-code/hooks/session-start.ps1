# SessionStart hook (Windows): title the session with its directory name, load the project memory in
# <repo>/.agent/AGENTS.md, which Claude Code itself loads only once a file under .agent/ is read, then
# the doc index in <repo>/.agent/doc/index.md, which sessions skipped when told to read it, then the
# governance docs in <repo>/doc/maintainer/governance.md and <repo>/.agent/governance.md, which
# practices/governance.md makes mandatory reading, and warn the user when the deployed config lags
# main. Install stamps the deployed commit beside hooks/. The root AGENTS.md loads natively through
# pluginConfigs in settings.json, so printing it here would load it twice.
#
# Every change here is mirrored in session-start.sh, and test/session-start-cases.tsv must pass on both.
param(
    # Load the policy without reading stdin, which is how the tests drive it.
    [switch]$LibraryOnly
)

$ErrorActionPreference = 'Stop'

$DeployedCommitFile = Join-Path $PSScriptRoot '..\.deployed-commit'
$LatestCommitUrl = 'https://api.github.com/repos/toasterparty/claude-code/commits/main'
$FetchTimeoutS = 3
$ShortShaLen = 7
$GovernanceLabel = 'governance doc: agent authority in each domain, as practices/governance.md describes'
$PersonalGovernanceLabel = "personal governance doc: each row replaces the governance doc's row for the same domain"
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
    $memory = Get-FileSection (Join-Path $root '.agent/AGENTS.md') 'project memory'
    $docIndex = Get-FileSection (Join-Path $root '.agent/doc/index.md') $DocIndexLabel
    $governance = Get-FileSection (Join-Path $root 'doc/maintainer/governance.md') $GovernanceLabel
    $personalGovernance = Get-FileSection (Join-Path $root '.agent/governance.md') $PersonalGovernanceLabel
    (@($memory, $docIndex, $governance, $personalGovernance) | Where-Object { $_ }) -join "`n`n"
}

function Get-DriftMessage($deployed, $latest) {
    if (-not $deployed -or -not $latest -or $deployed -eq $latest) { return }
    $short = { param($sha) $sha.Substring(0, [Math]::Min($ShortShaLen, $sha.Length)) }
    'claude-code config deployed from {0}, main is at {1}' -f (& $short $deployed), (& $short $latest)
}

function Get-LatestCommit {
    try { return [string](Invoke-RestMethod -Uri $LatestCommitUrl -TimeoutSec $FetchTimeoutS -UseBasicParsing).sha } catch {}
}

function Invoke-SessionStart {
    [Console]::InputEncoding = [Console]::OutputEncoding = $Utf8
    $request = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $source = if ($request.PSObject.Properties['source']) { [string]$request.source } else { '' }
    $cwd = if ($request.PSObject.Properties['cwd']) { [string]$request.cwd } else { '' }

    $specific = @{ hookEventName = 'SessionStart' }
    if ($source -match $ContextSources -and $cwd) {
        $context = Get-RepoContext (Resolve-RepoRoot $cwd)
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
        $message = Get-DriftMessage $deployed (Get-LatestCommit)
        if ($message) { $payload.systemMessage = $message }
    }

    if ($payload.Count -eq 0) { return }
    [Console]::Out.Write((ConvertTo-Json $payload -Depth 5 -Compress))
}

if (-not $LibraryOnly) {
    Invoke-SessionStart
}
