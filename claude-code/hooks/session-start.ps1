# SessionStart hook (Windows): title the session with its directory name, and update the deployed
# config when it lags main. The deploy stamps its commit beside hooks/.
#
# With --context-part N it does neither, and instead loads part N of the session context. That is the
# project memory in <repo>/.agent/AGENTS.md, which Claude Code itself loads only once a file under
# .agent/ is read, then the doc index in <repo>/.agent/doc/index.md, which sessions skipped when told
# to read it, then the tracked governance doc in <repo>/doc/maintainer/governance.md, which
# practices/governance.md makes mandatory reading, then the user's personal governance, from
# `agent-dashboard governance` in a project on the dashboard and from <repo>/.agent/governance.md
# elsewhere, then the project settings `agent-dashboard settings` prints where any is set, and last,
# in a main session only, the guidance files the repo's paths trigger in guidance-triggers.tsv, so
# guidance-gate need not deny the session's first triggering call. The root AGENTS.md loads natively
# through pluginConfigs in settings.json, so printing it here would load it twice. Claude Code shows
# the model only a preview of one hook run's context beyond $HookContextMaxChars, so settings.json
# runs this hook once per part. The repo's own sections lead, so a repo that overfills every part
# loses guidance, which guidance-gate still gives, before them.
#
# Every change here is mirrored in session-start.sh, and test/session-start-cases.tsv must pass on both.
param(
    # Load the policy without reading stdin, which is how the tests drive it.
    [switch]$LibraryOnly
)
# Unbound, so the shared settings.json can pass the .sh twin's --context-part N.
$ScriptArgs = @($args)

$ErrorActionPreference = 'Stop'

$ClaudeHome = Split-Path -Parent $PSScriptRoot
$DeployedCommitFile = Join-Path $ClaudeHome '.deployed-commit'
$UpdateScript = Join-Path (Join-Path $ClaudeHome 'deploy') 'update-config.ps1'
$LatestCommitUrl = 'https://api.github.com/repos/toasterparty/claude-code/commits/main'
$FetchTimeoutS = 3
$ShortShaLen = 7
$GovernanceLabel = 'governance doc: agent authority in each domain, as practices/governance.md describes'
$PersonalGovernanceLabel = "personal governance doc: each row replaces the governance doc's row for the same domain"
$EffectiveGovernanceLabel = "effective governance: the user's personal doc where they keep one, each of whose rows replaces the governance doc's row for the same domain, then the level each domain holds in this project and what sets it, which binds where the docs differ, except that in a project with neither doc an unset domain follows practices/decisions.md alone. This project is on the agent-dashboard: read practices/agenda.md before running a skill, asking a question, or reporting a task done"
$UnreadGovernanceLine = 'The personal governance could not be read. Hold every domain at Supervised or lower until "agent-dashboard governance" answers.'
$ProjectSettingsLabel = 'project settings: the validation to run before reporting done, the references to know, and the build and host limits to keep'
$DocIndexLabel = 'doc index: read each doc when its line says a task needs it'
$TriggerTable = Join-Path $PSScriptRoot 'guidance-triggers.tsv'
$GuidanceLabel = 'guidance file: rules for work on the paths that trigger it in hooks/guidance-triggers.tsv'

# What agent-dashboard exits with outside every project, and what Invoke-Dashboard returns where the
# command is not installed.
$ExitNotAProject = 4
$ExitNoCommand = 127

# A longer context reaches the model as a preview while the transcript keeps the whole text, where
# guidance-gate would count the rest as read.
$HookContextMaxChars = 10000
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

# Returns what `agent-dashboard <subcommand>` prints in the repo root, and its exit code.
function Invoke-Dashboard($root, $subcommand) {
    if (-not (Get-Command agent-dashboard -ErrorAction SilentlyContinue)) { return @{ Exit = $ExitNoCommand; Output = '' } }
    $output = $null
    $global:LASTEXITCODE = 0
    Push-Location -LiteralPath $root
    try {
        # Windows PowerShell turns a native command's redirected stderr into a terminating error under Stop.
        $ErrorActionPreference = 'Continue'
        $output = (agent-dashboard $subcommand 2>$null) -join "`n"
    }
    catch { return @{ Exit = 1; Output = '' } }
    finally { Pop-Location }
    @{ Exit = $global:LASTEXITCODE; Output = $output }
}

function Format-CommandSection($subcommand, $label, $output) {
    if (-not $output) { return }
    "Output of agent-dashboard $subcommand ($label):`n`n$output"
}

# Returns the user's personal governance. A doc on disk counts only where no dashboard holds the
# project, since an agent could have written it. A failure that leaves the personal doc unknown
# leaves unknown what the user withheld, so it caps every domain.
function Get-PersonalGovernanceSection($root) {
    $reply = Invoke-Dashboard $root governance
    if ($reply.Exit -eq 0) { return Format-CommandSection governance $EffectiveGovernanceLabel $reply.Output }
    if ($reply.Exit -in $ExitNotAProject, $ExitNoCommand) {
        return Get-FileSection (Join-Path $root '.agent/governance.md') $PersonalGovernanceLabel
    }
    $UnreadGovernanceLine
}

function Get-SettingsSection($root) {
    $reply = Invoke-Dashboard $root settings
    if ($reply.Exit -ne 0) { return }
    Format-CommandSection settings $ProjectSettingsLabel $reply.Output
}

# Returns a section, a header line ending in a colon, a blank line, and a body. A section of
# $HookContextMaxChars or more is returned instead as chunks of whole lines under that, each headed by
# the section's header with the range of lines it holds. A line too long for a chunk of its own is cut
# into as many chunks as it fills.
function Get-SectionChunks($section) {
    if ($section.Length -lt $HookContextMaxChars) { return $section }

    $headerEnd = $section.IndexOf(":`n`n")
    $header = $section.Substring(0, $headerEnd)
    $lines = $section.Substring($headerEnd + 3) -split "`n"
    $lineCount = $lines.Count
    $widestHeader = "$header, lines $lineCount-$lineCount of ${lineCount}:`n`n"
    $budget = $HookContextMaxChars - 1 - $widestHeader.Length

    $pieces = [System.Collections.Generic.List[object]]::new()
    for ($number = 1; $number -le $lineCount; $number++) {
        $line = $lines[$number - 1]
        for ($start = 0; $start -eq 0 -or $start -lt $line.Length; $start += $budget) {
            $pieces.Add(@{ Text = $line.Substring($start, [Math]::Min($budget, $line.Length - $start)); Number = $number })
        }
    }

    $chunk = ''
    $first = 0
    $last = 0
    foreach ($piece in $pieces) {
        if ($first -gt 0 -and $chunk.Length + 1 + $piece.Text.Length -le $budget) {
            $chunk += "`n$($piece.Text)"
            $last = $piece.Number
            continue
        }
        if ($first -gt 0) { "$header, lines $first-$last of ${lineCount}:`n`n$chunk" }
        $first = $last = $piece.Number
        $chunk = $piece.Text
    }
    "$header, lines $first-$last of ${lineCount}:`n`n$chunk"
}

# Returns the repo's own context sections in load order, each under $HookContextMaxChars.
function Get-OwnSections($root) {
    # Collected from the output stream, never from variables: Windows PowerShell pipes nothing from an
    # array whose first two elements came from functions that returned nothing.
    $sections = @(
        Get-FileSection (Join-Path $root '.agent/AGENTS.md') 'project memory'
        Get-FileSection (Join-Path $root '.agent/doc/index.md') $DocIndexLabel
        Get-FileSection (Join-Path $root 'doc/maintainer/governance.md') $GovernanceLabel
        Get-PersonalGovernanceSection $root
        Get-SettingsSection $root
    )
    foreach ($section in $sections) { Get-SectionChunks $section }
}

# Returns the paths a session in the repo is likely to touch: the root itself, since guidance-gate
# matches absolute paths and the root may lie under another repo's .agent/git/, then the tracked paths,
# the top-level entries, which name an untracked .agent too, and the untracked .agent/scripts/ without
# its data/. The rest of .agent/ is left to guidance-gate, because scratch files come in languages the
# repo does not use.
function Get-RepoPaths($root) {
    "$($root.Replace('\', '/'))/"
    $tracked = @()
    # Windows PowerShell turns a native command's redirected stderr into a terminating error under Stop.
    try { $tracked = @(git -C $root -c core.quotePath=false ls-files 2>$null) } catch {}
    $entries = @(Get-ChildItem -LiteralPath $root -Force -Name -ErrorAction SilentlyContinue)
    $tracked + $entries
    Get-ChildItem -LiteralPath (Join-Path $root '.agent/scripts') -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne 'data' } |
        Get-ChildItem -Recurse -File -Force -ErrorAction SilentlyContinue |
        ForEach-Object { $_.FullName.Replace('\', '/') }
}

# Returns each guidance file a path among $paths triggers, once, in table order. Every tool counts,
# since the session may read, search, or edit any of them.
function Find-RepoGuidance($paths) {
    $paths = @($paths)
    $found = [System.Collections.Generic.List[string]]::new()
    foreach ($line in Get-Content -LiteralPath $TriggerTable) {
        if (-not $line -or $line.StartsWith('#')) { continue }
        $tools, $pattern, $exempt, $files = $line -split "`t", 4
        $matched = @($paths -match $pattern)
        if ($exempt -ne '-') { $matched = @($matched -notmatch $exempt) }
        if ($matched.Count -eq 0) { continue }
        foreach ($file in $files.Trim() -split ',') {
            if (-not $found.Contains($file)) { $found.Add($file) }
        }
    }
    return $found.ToArray()
}

# Returns part $wanted, numbered from 1, of the sections packed whole into parts shorter than
# $HookContextMaxChars, each section in the first part with room for it, in order within a part.
# A section too long for a part of its own is left out.
function Get-ContextPart($wanted, $sections) {
    $partLens = [System.Collections.Generic.List[int]]::new()
    $joined = ''
    foreach ($section in $sections) {
        if (-not $section -or $section.Length -ge $HookContextMaxChars) { continue }
        $part = 0
        while ($part -lt $partLens.Count -and $partLens[$part] + 2 + $section.Length -ge $HookContextMaxChars) { $part++ }
        if ($part -eq $partLens.Count) { $partLens.Add($section.Length) }
        else { $partLens[$part] += 2 + $section.Length }
        if ($part + 1 -ne $wanted) { continue }
        $joined = if ($joined) { "$joined`n`n$section" } else { $section }
    }
    $joined
}

# Returns part $wanted of the repo's own sections followed, in a main session, by its guidance.
function Get-SessionContextPart($root, $wanted, $isMainSession) {
    $sections = @(
        Get-OwnSections $root
        if ($isMainSession) {
            Find-RepoGuidance (Get-RepoPaths $root) | ForEach-Object { Get-FileSection (Join-Path $ClaudeHome $_) $GuidanceLabel }
        }
    )
    Get-ContextPart $wanted $sections
}

# Returns the part number --context-part names, or 0 when the arguments name none.
function Get-ContextPartArgument($arguments) {
    if ($arguments.Count -eq 0) { return 0 }
    if ($arguments.Count -ne 2 -or $arguments[0] -cne '--context-part') { throw "unknown arguments '$arguments'" }
    if ($arguments[1] -notmatch '^[1-9][0-9]*$') { throw "--context-part '$($arguments[1])' is not a part number" }
    [int]$arguments[1]
}

# A subagent gets no guidance: its brief carries what it needs, and guidance-gate gives it the rest.
function Start-ContextPart($request, $wanted) {
    $source = if ($request.PSObject.Properties['source']) { [string]$request.source } else { '' }
    $cwd = if ($request.PSObject.Properties['cwd']) { [string]$request.cwd } else { '' }
    if ($source -notmatch $ContextSources -or -not $cwd) { return }
    $isMainSession = -not ($request.PSObject.Properties['agent_id'] -and [string]$request.agent_id)

    $context = Get-SessionContextPart (Resolve-RepoRoot $cwd) $wanted $isMainSession
    if (-not $context) { return }
    $payload = @{ hookSpecificOutput = @{ hookEventName = 'SessionStart'; additionalContext = $context } }
    [Console]::Out.Write((ConvertTo-Json $payload -Depth 5 -Compress))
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

function Invoke-SessionStart($contextPart) {
    [Console]::InputEncoding = [Console]::OutputEncoding = $Utf8
    $request = [Console]::In.ReadToEnd() | ConvertFrom-Json
    if ($contextPart) {
        Start-ContextPart $request $contextPart
        return
    }

    $source = if ($request.PSObject.Properties['source']) { [string]$request.source } else { '' }
    $cwd = if ($request.PSObject.Properties['cwd']) { [string]$request.cwd } else { '' }

    $payload = @{}
    if ($source -match $TitleSources) {
        $existingTitle = if ($request.PSObject.Properties['session_title']) { [string]$request.session_title } else { '' }
        $title = Get-SessionTitle $cwd $existingTitle
        if ($title) { $payload.hookSpecificOutput = @{ hookEventName = 'SessionStart'; sessionTitle = $title } }
    }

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
    Invoke-SessionStart (Get-ContextPartArgument $ScriptArgs)
}
