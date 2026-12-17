# Status line (Windows): the recommended commit title of the repo the session is in, as
# `practices/commit-title.sh --suggest` gives it, the same title the dashboard's commit box starts from.
# Prints nothing outside a git repo, with no title to suggest, or with no bash on PATH to run that script.
#
# Every change here is mirrored in status-line.sh, and test/run-status-line-tests.* must pass on both.
$ErrorActionPreference = 'Stop'

$CommitTitle = Join-Path (Join-Path (Join-Path $PSScriptRoot '..') 'practices') 'commit-title.sh'

# Claude Code exchanges status JSON as UTF-8, but a hook's console starts on the OEM code page (437 in
# the US), which the console streams and the decoded output of native commands follow.
[Console]::InputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$dir = [string]([Console]::In.ReadToEnd() | ConvertFrom-Json).workspace.current_dir
if (-not $dir) { return }
if (-not (Get-Command bash -ErrorAction SilentlyContinue)) { return }

# Windows PowerShell turns redirected native stderr into a terminating error under Stop, which here
# only ever means a directory outside any git repo.
try { git -C $dir rev-parse --show-toplevel 2>$null | Out-Null } catch { return }
if ($LASTEXITCODE -ne 0) { return }
$title = bash $CommitTitle --repo $dir --suggest
if ($title) { [Console]::Out.WriteLine($title) }
