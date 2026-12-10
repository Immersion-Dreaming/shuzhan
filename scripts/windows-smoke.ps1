param([Parameter(Mandatory = $true)][string]$ExecutablePath)
$ErrorActionPreference = 'Stop'
$executable = (Resolve-Path $ExecutablePath).Path
Add-Type @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class ShuzhanWindows {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr FindWindow(string className, string windowName);
    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll")]
    public static extern bool PostMessage(IntPtr window, uint message, IntPtr wparam, IntPtr lparam);
}
'@
$process = Start-Process -FilePath $executable -PassThru
try {
    $main = [IntPtr]::Zero
    $companion = [IntPtr]::Zero
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        Start-Sleep -Seconds 1
        $process.Refresh()
        if ($process.HasExited) { throw "Application exited during startup: $($process.ExitCode)" }
        $main = [ShuzhanWindows]::FindWindow($null, '舒展 · 工作健康提醒')
        $companion = [ShuzhanWindows]::FindWindow($null, '舒展精灵')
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
} finally {
    $process.Refresh()
    if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force }
}
