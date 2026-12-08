# Downloads this repo at a commit and deploys its payload into a Claude home with that commit's own
# deploy-config.ps1, so a change to deployment, such as a new settings.json placeholder, ships together
# with the payload that needs it. Failures throw, so a caller running this in its own process catches them.
#
# Every change here is mirrored in update-config.sh.
param(
    [string]$Commit,
    [string]$ClaudeDir
)

$ErrorActionPreference = 'Stop'
# Windows PowerShell's progress bar slows Invoke-WebRequest many times over.
$ProgressPreference = 'SilentlyContinue'

$RepoArchiveUrl = 'https://github.com/toasterparty/claude-code/archive/{0}.zip'
# The session-start hook runs this under its own timeout, which this has to fit within.
$DownloadTimeoutS = 30

if ($Commit -cnotmatch '^[0-9a-f]{40}$') { throw "-Commit '$Commit' is not a full commit hash" }
if (-not $ClaudeDir) { throw '-ClaudeDir is required' }

$archive = $RepoArchiveUrl -f $Commit
$tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $tempDir | Out-Null
try {
    $zip = Join-Path $tempDir 'repo.zip'
    try { Invoke-WebRequest -Uri $archive -OutFile $zip -TimeoutSec $DownloadTimeoutS -UseBasicParsing }
    catch { throw "could not download ${archive}: $($_.Exception.Message)" }
    # Not Expand-Archive: Windows PowerShell started under PowerShell 7 can inherit its PSModulePath and
    # load its Archive module, which calls a .NET overload the .NET Framework lacks.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($zip, $tempDir)
    $payload = Join-Path (Join-Path $tempDir "claude-code-$Commit") 'claude-code'
    $deploy = Join-Path (Join-Path $payload 'deploy') 'deploy-config.ps1'
    if (-not (Test-Path -LiteralPath $deploy)) { throw "$archive has no claude-code/deploy/deploy-config.ps1" }
    & $deploy -Source $payload -Commit $Commit -ClaudeDir $ClaudeDir
}
finally {
    Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
}
