# Dot-sourced by the .ps1 runners to run a hook end to end the way Claude Code does.

# Runs $hook under Windows PowerShell 5.1 with $request as UTF-8 on stdin, and returns its stdout read
# as UTF-8, with its exit code left in $LASTEXITCODE as a native call leaves it. The hidden console
# starts on the OEM code page, as Claude Code's hooks do, whatever the caller's console uses.
function Invoke-Hook([string]$hook, [string]$request) {
    $encoding = [System.Text.UTF8Encoding]::new($false)
    $start = [System.Diagnostics.ProcessStartInfo]::new('powershell', "-NoProfile -NonInteractive -File `"$hook`"")
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = $encoding
    $process = [System.Diagnostics.Process]::Start($start)
    $errors = $process.StandardError.ReadToEndAsync()
    $bytes = $encoding.GetBytes($request)
    $process.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
    $process.StandardInput.Close()
    $output = $process.StandardOutput.ReadToEnd()
    $process.WaitForExit()
    if ($errors.Result) { [Console]::Error.Write($errors.Result) }
    $global:LASTEXITCODE = $process.ExitCode
    return $output
}
