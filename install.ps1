# Install/upgrade Claude Code and deploy this repo's config into ~/.claude.
#Requires -Version 5
$ErrorActionPreference = 'Stop'

$LatestCommitUrl = 'https://api.github.com/repos/toasterparty/claude-code/commits/main'
$RawUrl = 'https://raw.githubusercontent.com/toasterparty/claude-code'
$ClaudeDir = if ($env:CLAUDE_DIR) { $env:CLAUDE_DIR } else { Join-Path $HOME '.claude' }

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

# Deploys the config at the commit main points at, through the same update-config.ps1 the session-start
# hook runs to keep it there. A child process with its own execution policy runs it, since this script
# itself usually arrives through Invoke-Expression, which no policy covers.
function Deploy-Config {
    $commit = [string](Invoke-RestMethod -Uri $LatestCommitUrl -UseBasicParsing).sha
    Write-Step "Deploying config from commit $commit into $ClaudeDir"
    $tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.IO.Path]::GetRandomFileName())
    New-Item -ItemType Directory -Path $tempDir | Out-Null
    try {
        $updateScript = Join-Path $tempDir 'update-config.ps1'
        Invoke-WebRequest -Uri "$RawUrl/$commit/claude-code/deploy/update-config.ps1" -OutFile $updateScript -UseBasicParsing
        & (Get-Process -Id $PID).Path -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $updateScript -Commit $commit -ClaudeDir $ClaudeDir
        if ($LASTEXITCODE -ne 0) { throw "update-config.ps1 exited $LASTEXITCODE" }
    }
    finally {
        Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Install-ClaudeCode
Deploy-Config
Write-Step "Done."
