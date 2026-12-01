# Status line (Windows): the open items on the agenda of the session's repo, counted by kind, as
# "N unblocked agent tasks | N blocked agent tasks | N user actions | N user decisions", with the
# singular noun where N is 1 and a kind with no item left out, then the recommended commit title that
# practices/commit-title.sh keeps, after " --- ". A title the working state has moved past is marked
# "(stale) ", and left out on a clean tree, where it most likely named work already committed. Prints
# nothing outside a git repo, or when there is neither an item nor a title. commit-title.sh runs under
# the bash on PATH, and without one the title is left out.
#
# The agenda is .agent/doc/agenda.md, or agenda/*.md once split. An item is a line opening with
# "- #<digits> " at column 0. Its tags are the inline-code spans that end the line, so a span inside
# the headline is never a tag. The first rule that matches decides an item's kind: `User Decision`,
# then `User Task`, then `blocked by ...` or `blocked: ...`, else unblocked.
#
# The 5-hour usage figures in the input, present for Pro and Max accounts once the session has had an
# API response, go to the session reserve's usage cache, which spares session-reserve.ps1 a
# `claude -p /usage` call.
#
# Every change here is mirrored in status-line.sh, and test/status-line-cases.tsv must pass on both.
param(
    # Load the policy without reading stdin, which is how the tests drive it.
    [switch]$LibraryOnly
)

$ErrorActionPreference = 'Stop'

$ItemPattern = '^- #[0-9]+ '
$TagRunPattern = '((?: +`[^`]*`)+) *$'
$ItemKinds = 'unblocked agent task', 'blocked agent task', 'user action', 'user decision'
$CommitTitle = Join-Path $PSScriptRoot '..\practices\commit-title.sh'
# The user asked for a separator unlike the one between counts: "3 emdashes or something clearly
# distinguishing the two".
$TitleSeparator = ' --- '

# Returns the title part for one line of commit-title.sh output and the tree state (clean or dirty), or
# nothing.
function Get-TitlePart($check, $tree) {
    if ($check -cmatch '^fresh (.*)$') { return $Matches[1] }
    if ($check -cmatch '^stale (.*)$' -and $tree -ne 'clean') { return "(stale) $($Matches[1])" }
}

function Join-StatusParts($counts, $title) {
    return (@($counts, $title) | Where-Object { $_ }) -join $TitleSeparator
}

# Returns clean when git sees no staged, unstaged, or untracked change, else dirty.
function Get-TreeState($repo) {
    if (git -C $repo status --porcelain) { return 'dirty' }
    return 'clean'
}

# Returns the title part for the repo, or nothing. A failed check costs only the title, never the counts.
function Find-TitlePart($repo) {
    if (-not (Test-Path -LiteralPath $CommitTitle)) { return }
    $check = try { bash $CommitTitle --repo $repo 2>$null } catch { return }
    if ($LASTEXITCODE -ne 0) { return }
    # Only a stale title reads the tree state, so the common case skips a git call.
    $tree = if ($check -match '^stale ') { Get-TreeState $repo } else { 'dirty' }
    return Get-TitlePart ([string]$check) $tree
}

# Returns the status line for the agenda lines given, or nothing when none is an item.
function Get-StatusLine([string[]]$lines) {
    $counts = @{}
    foreach ($line in $lines) {
        if ($line -cnotmatch $ItemPattern) { continue }
        $tags = if ($line -cmatch $TagRunPattern) { $Matches[1] } else { '' }
        $kind = if ($tags.Contains('`User Decision`')) { 'user decision' }
            elseif ($tags.Contains('`User Task`')) { 'user action' }
            elseif ($tags.Contains('`blocked by ') -or $tags.Contains('`blocked: ')) { 'blocked agent task' }
            else { 'unblocked agent task' }
        $counts[$kind]++
    }
    if ($counts.Count -eq 0) { return }

    $parts = foreach ($kind in $ItemKinds) {
        $count = [int]$counts[$kind]
        if ($count -eq 0) { continue }
        $noun = if ($count -eq 1) { $kind } else { "${kind}s" }
        "$count $noun"
    }
    return $parts -join ' | '
}

function Save-StatusUsage($request) {
    $usedPct = $request.rate_limits.five_hour.used_percentage
    $resetsAt = $request.rate_limits.five_hour.resets_at
    if ($usedPct -isnot [ValueType] -or $resetsAt -isnot [ValueType]) { return }
    # Dot-sourced here, since at script scope its -LibraryOnly would bind over this script's own.
    . ([System.IO.Path]::Combine($PSScriptRoot, 'session-reserve.ps1')) -LibraryOnly
    $now = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    Save-UsageCache $ReserveStateDir ('{0} {1} {2}' -f $now, [math]::Floor($usedPct), [math]::Floor($resetsAt))
}

function Invoke-StatusLine {
    # Claude Code exchanges status JSON as UTF-8, but a hook's console starts on the OEM code page (437
    # in the US), which the console streams and git's decoded output follow.
    [Console]::InputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $request = [Console]::In.ReadToEnd() | ConvertFrom-Json
    try { Save-StatusUsage $request } catch {}
    $dir = [string]$request.workspace.current_dir
    if (-not $dir) { return }

    # Windows PowerShell turns redirected native stderr into a terminating error under Stop.
    $repo = $null
    try { $repo = git -C $dir rev-parse --show-toplevel 2>$null } catch {}
    if (-not $repo) { return }
    $docDir = [System.IO.Path]::Combine($repo, '.agent', 'doc')
    $splitDir = [System.IO.Path]::Combine($docDir, 'agenda')
    $files = @([System.IO.Path]::Combine($docDir, 'agenda.md'))
    if ([System.IO.Directory]::Exists($splitDir)) { $files += [System.IO.Directory]::GetFiles($splitDir, '*.md') }
    $agendaLines = foreach ($file in $files) {
        if (-not [System.IO.File]::Exists($file)) { continue }
        [System.IO.File]::ReadAllLines($file)
    }
    $line = Join-StatusParts (Get-StatusLine $agendaLines) (Find-TitlePart $repo)
    if ($line) { [Console]::Out.Write($line) }
}

if (-not $LibraryOnly) {
    Invoke-StatusLine
}
