# Status line (Windows): the open work of the session's dashboard project, as the one line
# `agent-dashboard status` prints in the session's directory, such as "3 unblocked agent tasks | 1
# blocked agent tasks | 2 user actions | 4 user decisions", then the recommended commit title that
# practices/commit-title.sh keeps, after three em dashes. The counts are left out wherever the command
# exits non-zero: outside a dashboard project, with its runner down, or with no agent-dashboard on
# PATH. A title the working state has moved past is left out, and so is any title outside a git repo.
# Prints nothing when there is neither. commit-title.sh runs under the bash on PATH, and without one
# the title is left out.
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

$CommitTitle = Join-Path $PSScriptRoot '..\practices\commit-title.sh'
# Three em dashes: the user made the separator an exception to the ASCII rule ("8b use emdashes").
# Built from the code point, since Windows PowerShell reads a script without a byte-order mark as ANSI.
$TitleSeparator = ' {0} ' -f ([string][char]0x2014 * 3)

# Returns the title in one line of commit-title.sh output, or nothing when it is stale or absent.
function Get-TitlePart($check) {
    if ($check -cmatch '^fresh (.*)$') { return $Matches[1] }
}

function Join-StatusParts($counts, $title) {
    return (@($counts, $title) | Where-Object { $_ }) -join $TitleSeparator
}

# Returns the title part for the repo, or nothing. A failed check costs only the title, never the counts.
function Find-TitlePart($repo) {
    if (-not (Test-Path -LiteralPath $CommitTitle)) { return }
    $check = try { bash $CommitTitle --repo $repo 2>$null } catch { return }
    if ($LASTEXITCODE -ne 0) { return }
    return Get-TitlePart ([string]$check)
}

# Returns the counts line agent-dashboard gives for the directory, or nothing when it exits non-zero.
# The command finds the project from its working directory, a subdirectory included. Windows
# PowerShell turns redirected native stderr into a terminating error under Stop, which also means
# nothing.
function Find-CountsPart($dir) {
    try { Push-Location -LiteralPath $dir } catch { return }
    try { $counts = agent-dashboard status 2>$null } catch { return } finally { Pop-Location }
    if ($LASTEXITCODE -ne 0) { return }
    return [string]$counts
}

function Save-StatusUsage($request) {
    $usedPct = $request.rate_limits.five_hour.used_percentage
    $resetsAt = $request.rate_limits.five_hour.resets_at
    if ($usedPct -isnot [ValueType] -or $resetsAt -isnot [ValueType]) { return }
    # Dot-sourced here, since at script scope its -LibraryOnly would bind over this script's own.
    . ([System.IO.Path]::Combine($PSScriptRoot, 'session-reserve.ps1')) -LibraryOnly
    $now = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    Save-UsageCache $ReserveStateDir ('{0} {1} {2}' -f $now, [math]::Floor($usedPct), [math]::Floor($resetsAt)) 'status-line'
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
    $title = if ($repo) { Find-TitlePart $repo }
    $line = Join-StatusParts (Find-CountsPart $dir) $title
    if ($line) { [Console]::Out.Write($line) }
}

if (-not $LibraryOnly) {
    Invoke-StatusLine
}
