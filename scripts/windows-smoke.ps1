param([Parameter(Mandatory = $true)][string]$ExecutablePath)
$ErrorActionPreference = 'Stop'
$executable = (Resolve-Path $ExecutablePath).Path
Add-Type @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class ShuzhanWindows {
    public delegate bool EnumCallback(IntPtr window, IntPtr parameter);
    [DllImport("user32.dll")]
    public static extern bool EnumWindows(EnumCallback callback, IntPtr parameter);
    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowText(IntPtr window, StringBuilder title, int capacity);
    public static string DescribeWindows() {
        var lines = new StringBuilder();
        EnumWindows((window, parameter) => {
            uint processId;
            GetWindowThreadProcessId(window, out processId);
            var title = new StringBuilder(512);
            GetWindowText(window, title, title.Capacity);
            if (title.Length > 0) lines.AppendLine(processId + ": " + title);
            return true;
        }, IntPtr.Zero);
        return lines.ToString();
    }
    public static IntPtr FindProcessWindow(uint expectedProcessId, string expectedTitle) {
        IntPtr result = IntPtr.Zero;
        EnumWindows((window, parameter) => {
            uint processId;
            GetWindowThreadProcessId(window, out processId);
            if (processId != expectedProcessId) return true;
            var title = new StringBuilder(512);
            GetWindowText(window, title, title.Capacity);
            if (title.ToString() != expectedTitle) return true;
            result = window;
            return false;
        }, IntPtr.Zero);
        return result;
    }
    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll")]
    public static extern bool PostMessage(IntPtr window, uint message, IntPtr wparam, IntPtr lparam);
}
'@
$diagnostics = Join-Path $env:RUNNER_TEMP 'shuzhan-smoke'
New-Item -ItemType Directory -Force $diagnostics | Out-Null
$stderr = Join-Path $diagnostics 'stderr.txt'
$process = Start-Process -FilePath $executable -PassThru -RedirectStandardError $stderr
try {
    $main = [IntPtr]::Zero
    $companion = [IntPtr]::Zero
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        Start-Sleep -Seconds 1
        $process.Refresh()
        if ($process.HasExited) { throw "Application exited during startup: $($process.ExitCode)" }
        $main = [ShuzhanWindows]::FindProcessWindow([uint32]$process.Id, '舒展 · 工作健康提醒')
        $companion = [ShuzhanWindows]::FindProcessWindow([uint32]$process.Id, '舒展精灵')
        if ($main -ne [IntPtr]::Zero -and $companion -ne [IntPtr]::Zero) { break }
    }
    if ($main -eq [IntPtr]::Zero -or $companion -eq [IntPtr]::Zero) { throw 'Main and companion windows must both be created.' }
    if (-not [ShuzhanWindows]::IsWindowVisible($companion)) { throw 'Companion must be visible.' }
    [ShuzhanWindows]::PostMessage($main, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
    Start-Sleep -Seconds 2
    $process.Refresh()
    if ($process.HasExited -or [ShuzhanWindows]::IsWindowVisible($main)) { throw 'Closing main must hide it and keep the app running.' }
    if (-not [ShuzhanWindows]::IsWindowVisible($companion)) { throw 'Companion must remain visible after main closes.' }
    $second = Start-Process -FilePath $executable -PassThru
    if (-not $second.WaitForExit(15000)) { Stop-Process -Id $second.Id -Force; throw 'Second instance failed to exit.' }
    Start-Sleep -Seconds 2
    if (-not [ShuzhanWindows]::IsWindowVisible($main)) { throw 'Opening a second instance must restore the original main window.' }
    Write-Output 'PASS: startup, floating companion, close-to-tray, and single-instance restore.'
} catch {
    Write-Output ([ShuzhanWindows]::DescribeWindows())
    if (Test-Path $stderr) { Get-Content $stderr | Write-Output }
    throw
} finally {
    $process.Refresh()
    if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force }
}
