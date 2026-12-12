# Dot-sourced by the .ps1 runners to run a hook end to end the way Claude Code does.

# $IsWindows exists only from PowerShell 6, so the platform is read from .NET, which Windows PowerShell 5.1 has.
$IsWindowsHost = [System.Environment]::OSVersion.Platform -eq [System.PlatformID]::Win32NT
$HookShell = if ($IsWindowsHost) { 'powershell' } else { 'pwsh' }

# Starts $hook under Windows PowerShell 5.1 (pwsh off Windows, which has no 5.1) with $request as UTF-8
# on stdin and $arguments after the script on its command line, and returns the process for
# Receive-Hook. The hidden console starts on the OEM code page, as Claude Code's hooks do, whatever the
# caller's console uses.
function Start-Hook([string]$hook, [string]$request, [string]$arguments = '') {
    $encoding = [System.Text.UTF8Encoding]::new($false)
    $start = [System.Diagnostics.ProcessStartInfo]::new($HookShell, "-NoProfile -NonInteractive -File `"$hook`" $arguments")
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = $encoding
    # .NET Framework opens the child's stdin with the caller's console input encoding and sends its
    # preamble at once, so a caller on code page 65001 would put a byte-order mark before the request,
    # which Claude Code never sends.
    $callerEncoding = [Console]::InputEncoding
    [Console]::InputEncoding = $encoding
    try { $process = [System.Diagnostics.Process]::Start($start) }
    finally { [Console]::InputEncoding = $callerEncoding }
    $bytes = $encoding.GetBytes($request)
    $process.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
    $process.StandardInput.Close()
    return $process
}

# Waits for a hook that Start-Hook started and returns its stdout read as UTF-8, with its stderr passed
# on and its exit code left in $LASTEXITCODE as a native call leaves it.
function Receive-Hook([System.Diagnostics.Process]$process) {
    $errors = $process.StandardError.ReadToEndAsync()
    $output = $process.StandardOutput.ReadToEnd()
    $process.WaitForExit()
    if ($errors.Result) { [Console]::Error.Write($errors.Result) }
    $global:LASTEXITCODE = $process.ExitCode
    return $output
}

function Invoke-Hook([string]$hook, [string]$request, [string]$arguments = '') {
    return Receive-Hook (Start-Hook $hook $request $arguments)
}
