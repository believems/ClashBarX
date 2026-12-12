# Tray + self-test probe (screenshots unavailable in locked sessions; programmatic evidence):
#   1) invoke the top-bar "diagnostic self-test" button via UIA (Button supports InvokePattern;
#      Avalonia MenuItemPeer does not) and wait for the self-test log lines,
#   2) inject WM_APP+1(lParam=WM_RBUTTONUP) into the tray message window
#      (class ClashBarX.Avalonia.TrayWnd) and verify the ContextMenu rendered
#      (the menu item is findable in the UIA desktop tree = TrayMenu template works).
# Tray menu item clicking itself is left for manual verification on the BOSS machine.
# Usage: powershell -File tools\verify-traymenu.ps1 -ExePath <exe>
param(
    [Parameter(Mandatory = $true)][string]$ExePath
)

$ErrorActionPreference = 'Continue'
$logPath = Join-Path $env:LOCALAPPDATA 'ClashBarX\logs\shell-fatal.log'
Remove-Item $logPath -ErrorAction SilentlyContinue

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Win32DpiAware {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
"@
# 坐标点击前的 DPI 觉知（200% 缩放真机：非 aware 进程的 UIA/光标坐标被 96-DPI 虚拟化错位——点击落左上）
$null = [Win32DpiAware]::SetProcessDPIAware()

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Win32Tray {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowW(string cls, IntPtr title);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr hWnd, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
}
"@

function Wait-Log([string]$pattern, [int]$timeoutMs = 10000) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalMilliseconds -lt $timeoutMs) {
        if ((Test-Path $logPath) -and (Select-String -Path $logPath -Pattern ([regex]::Escape($pattern)) -Quiet)) {
            return $true
        }
        Start-Sleep -Milliseconds 100
    }
    return $false
}

# start app and wait for the main window
$p = Start-Process -FilePath $ExePath -PassThru
$deadline = [DateTime]::UtcNow.AddSeconds(20)
while ([DateTime]::UtcNow -lt $deadline) {
    $p.Refresh()
    if ($p.MainWindowHandle -ne 0 -and [Win32Tray]::IsWindowVisible($p.MainWindowHandle)) { break }
    Start-Sleep -Milliseconds 50
}

# --- A. self-test via tray menu item（批3：自检入口在托盘菜单——旧顶栏自检钮为批2 脚手架已随新壳消失；
#      Avalonia MenuItemPeer 无 InvokePattern，走 UIA ClickablePoint + Win32 坐标点击，口径同 verify-pages3a） ---
$testOk = $false
$testDetail = 'n/a'
try {
    Add-Type -AssemblyName UIAutomationClient
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Win32Click {
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
}
"@
    # 时序坑：主窗句柄可见 ≠ 托盘菜单控制器就绪——等「托盘初始化 ok」日志再开菜单
    $trayReady = Wait-Log ([string]::Join('', @([char]0x6258, [char]0x76D8, [char]0x521D, [char]0x59CB, [char]0x5316, ' ok'))) 15000
    $trayHwndA = [Win32Tray]::FindWindowW('ClashBarX.Avalonia.TrayWnd', [IntPtr]::Zero)
    $null = [Win32Tray]::PostMessageW($trayHwndA, 0x8001, [IntPtr]::Zero, [IntPtr]0x0205)
    Start-Sleep -Milliseconds 1200
    $desktop = [System.Windows.Automation.AutomationElement]::RootElement
    $diagName = [string]::Join('', @([char]0x8BCA, [char]0x65AD, [char]0x81EA, [char]0x68C0))
    $diagItem = $null
    foreach ($child in $desktop.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {
        $diagItem = $child.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
            (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $diagName)))
        if ($diagItem) { break }
    }
    if ($diagItem) {
        $clickable = $diagItem.GetClickablePoint()
        $null = [Win32Click]::SetCursorPos([int]$clickable.X, [int]$clickable.Y)
        Start-Sleep -Milliseconds 120
        [Win32Click]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
        [Win32Click]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
        $proxyOk = Wait-Log ([string]::Join('', @([char]0x7CFB, [char]0x7EDF, [char]0x4EE3, [char]0x7406, [char]0x81EA, [char]0x68C0)))
        $autoOk = Wait-Log ([string]::Join('', @([char]0x81EA, [char]0x542F, [char]0x81EA, [char]0x68C0)))
        $testOk = $proxyOk -and $autoOk
        $testDetail = "coordinate-clicked tray-ready=$trayReady proxy-log=$proxyOk autostart-log=$autoOk"
    } else {
        $testDetail = "tray menu item not found (tray-ready=$trayReady)"
    }
} catch {
    $testDetail = "uia-failed: $($_.Exception.Message)"
}

# --- B. tray right-click injection -> ContextMenu rendered (item findable in UIA tree) ---
$menuOk = $false
$menuDetail = 'n/a'
$trayHwnd = [Win32Tray]::FindWindowW('ClashBarX.Avalonia.TrayWnd', [IntPtr]::Zero)
if ($trayHwnd -ne [IntPtr]::Zero) {
    # WM_APP+1 with lParam low word = WM_RBUTTONUP (legacy NOTIFYICON callback protocol)
    $null = [Win32Tray]::PostMessageW($trayHwnd, 0x8001, [IntPtr]::Zero, [IntPtr]0x0205)
    Start-Sleep -Milliseconds 1200
    try {
        $desktop = [System.Windows.Automation.AutomationElement]::RootElement
        $itemName = [string]::Join('', @([char]0x663E, [char]0x793A, [char]0x4E3B, [char]0x7A97))
        $found = $false
        foreach ($child in $desktop.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {
            if ($child.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
                    (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $itemName)))) {
                $found = $true
                break
            }
        }
        $menuOk = $found
        $menuDetail = "right-click injected; tray menu item visible in UIA tree=$found"
    } catch {
        $menuDetail = "uia-failed: $($_.Exception.Message)"
    }
} else {
    $menuDetail = 'tray window not found'
}

Write-Host ("A self-test via button: {0} ({1})" -f $(if ($testOk) { 'PASS' } else { 'FAIL' }), $testDetail)
Write-Host ("B tray menu popup:     {0} ({1})" -f $(if ($menuOk) { 'PASS' } else { 'FAIL' }), $menuDetail)
Write-Host "--- log tail ---"
if (Test-Path $logPath) { Get-Content $logPath -Tail 10 }

Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
exit $(if ($testOk -and $menuOk) { 0 } else { 1 })
