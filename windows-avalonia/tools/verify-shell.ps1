# Shell acceptance probe (4 items) — programmatic evidence (screenshots unavailable in locked sessions,
# so we verify via shell-fatal.log + Win32 window state).
# Usage: powershell -File tools\verify-shell.ps1 -ExePath <path-to-ClashBarX.Avalonia.exe>
# Item order: start+main window+tray -> second instance -> theme toggle (UIA) -> close-to-tray (last,
# because it hides the window).
param(
    [Parameter(Mandatory = $true)][string]$ExePath
)

$ErrorActionPreference = 'Continue'
$logPath = Join-Path $env:LOCALAPPDATA 'ClashBarX\logs\shell-fatal.log'
Remove-Item $logPath -ErrorAction SilentlyContinue

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Win32Vis {
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr hWnd, uint msg, IntPtr w, IntPtr l);
}
"@

function Wait-Log([string]$pattern, [int]$timeoutMs = 15000) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalMilliseconds -lt $timeoutMs) {
        if ((Test-Path $logPath) -and (Select-String -Path $logPath -Pattern ([regex]::Escape($pattern)) -Quiet)) {
            return $true
        }
        Start-Sleep -Milliseconds 100
    }
    return $false
}

$results = @()

# --- 1. start; main window visible; tray NIM_ADD ---
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$p = Start-Process -FilePath $ExePath -PassThru
$handle = [IntPtr]::Zero
while ($sw.Elapsed.TotalSeconds -lt 30) {
    $p.Refresh()
    if ($p.MainWindowHandle -ne 0 -and [Win32Vis]::IsWindowVisible($p.MainWindowHandle)) {
        $handle = $p.MainWindowHandle
        break
    }
    Start-Sleep -Milliseconds 10
}
$mainVisibleMs = [math]::Round($sw.Elapsed.TotalMilliseconds)
$openedLog = Wait-Log 'opened:'
$trayLog = Wait-Log ([char]0x6258 + [char]0x76D8 + [char]0x521D + [char]0x59CB + [char]0x5316 + ' ok')
$results += [pscustomobject]@{
    Item = '1 main window + tray resident'; Pass = (($handle -ne [IntPtr]::Zero) -and $openedLog -and $trayLog)
    Detail = "spawn->visible ${mainVisibleMs}ms handle!=0 opened=$openedLog tray-ok=$trayLog"
}

# --- 2. second instance: exit code 2 + first instance shows window ---
$p2 = Start-Process -FilePath $ExePath -PassThru
$null = $p2.WaitForExit(15000)
$secondExit = if ($p2.HasExited) { $p2.ExitCode } else { -1 }
$showLog = Wait-Log 'show-and-activate'
$results += [pscustomobject]@{
    Item = '2 single-instance wake'; Pass = (($secondExit -eq 2) -and $showLog)
    Detail = "second-exit-code=$secondExit wake-log=$showLog"
}

# --- 3. theme toggle via UIA (top bar toggle, window still visible) ---
$themePass = $false
$themeDetail = 'n/a'
try {
    Add-Type -AssemblyName UIAutomationClient
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($handle)
    $btnName = [string]::Join('', @([char]0x5207, [char]0x6362, [char]0x6D45, [char]0x8272, ' / ', [char]0x6DF1, [char]0x8272))
    $btn = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
        (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $btnName)))
    if ($btn) {
        # ToggleButton exposes TogglePattern (InvokePattern is unsupported on it)
        $patterns = $btn.GetSupportedPatterns()
        if ($patterns -contains [System.Windows.Automation.TogglePattern]::Pattern) {
            $tog = $btn.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern) -as [System.Windows.Automation.TogglePattern]
            $tog.Toggle()
        } else {
            $inv = $btn.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern) -as [System.Windows.Automation.InvokePattern]
            $inv.Invoke()
        }
        Start-Sleep -Milliseconds 800
        $themePass = Wait-Log 'toggled' 5000
        $themeDetail = 'uia-invoked'
    } else {
        $themeDetail = 'button not found'
    }
} catch {
    $themeDetail = "uia-failed: $($_.Exception.Message)"
}
$results += [pscustomobject]@{
    Item = '3 theme toggle'; Pass = $themePass
    Detail = $themeDetail
}

# --- 4. WM_CLOSE hides to tray (process stays alive) ---
$null = [Win32Vis]::PostMessageW($handle, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
Start-Sleep -Milliseconds 2500
$hidden = -not [Win32Vis]::IsWindowVisible($handle)
$p.Refresh()
$alive = -not $p.HasExited
$hideLog = Wait-Log 'hide-to-tray' 3000
$results += [pscustomobject]@{
    Item = '4 close-to-tray'; Pass = ($hidden -and $alive -and $hideLog)
    Detail = "hidden=$hidden alive=$alive log=$hideLog"
}

# --- report ---
$results | Format-Table -AutoSize
$fail = @($results | Where-Object { -not $_.Pass })
Write-Host ("=== shell acceptance: {0} ===" -f $(if ($fail.Count -eq 0) { 'ALL PASS' } else { "FAIL x$($fail.Count)" }))
Write-Host "--- log tail ---"
if (Test-Path $logPath) { Get-Content $logPath -Tail 20 }

Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
exit $(if ($fail.Count -eq 0) { 0 } else { 1 })
