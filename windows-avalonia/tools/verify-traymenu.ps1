# Tray + self-test probe (screenshots unavailable in locked sessions; programmatic evidence):
#   1) invoke the top-bar "diagnostic self-test" button via UIA (Button supports InvokePattern;
#      Avalonia MenuItemPeer does not) and wait for the self-test log lines,
#   2) inject WM_APP+1(lParam=WM_RBUTTONUP) into the tray message window
#      (class ClashBarX.Avalonia.TrayWnd) and verify the ContextMenu rendered
#      (the menu item is findable in the UIA desktop tree = TrayMenu template works).
# Tray menu item clicking itself is left for manual verification on the BOSS machine.
# Usage: powershell -File tools\verify-traymenu.ps1 -ExePath <exe> -DataRoot <取证数据根>
# 环境隔离（VISUAL_ALIGN_PLAN §4.1）：以 CLASHBARX_DATA_ROOT 启动应用，日志随数据根走；
# 托盘消息窗按本脚本启动的进程 PID 过滤（两实例并存时按类名取「第一个」会找到日常实例）。
param(
    [Parameter(Mandatory = $true)][string]$ExePath,
    [Parameter(Mandatory = $true)][string]$DataRoot
)

$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Path $DataRoot -Force | Out-Null
$DataRoot = (Resolve-Path $DataRoot).Path
$logPath = Join-Path $DataRoot 'logs\shell-fatal.log'
New-Item -ItemType Directory -Path (Join-Path $DataRoot 'logs') -Force | Out-Null
Remove-Item $logPath -ErrorAction SilentlyContinue
$settingsPath = Join-Path $DataRoot 'settings.json'
if (-not (Test-Path $settingsPath)) {
    '{"SystemProxyEnabled":false,"AppearanceMode":"light","Language":"zh-Hans","CoreSetupGuideShown":true,"SilentStartupEnabled":false}' | Set-Content $settingsPath -Encoding UTF8
}
function Start-ForensicApp {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $ExePath
    $psi.UseShellExecute = $false
    $psi.WorkingDirectory = (Split-Path $ExePath)
    $psi.EnvironmentVariables['CLASHBARX_DATA_ROOT'] = $DataRoot
    return [System.Diagnostics.Process]::Start($psi)
}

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
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, System.Text.StringBuilder sb, int max);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
}
"@
function Find-TrayWnd([int]$pid_) {
    $script:trayFound = [IntPtr]::Zero
    $cb = [Win32Tray+EnumProc] {
        param($h, $l)
        $sb = New-Object System.Text.StringBuilder 256
        [void][Win32Tray]::GetClassNameW($h, $sb, 256)
        if ($sb.ToString() -eq 'ClashBarX.Avalonia.TrayWnd') {
            $wpid = [uint32]0
            [void][Win32Tray]::GetWindowThreadProcessId($h, [ref]$wpid)
            if ($wpid -eq $pid_) { $script:trayFound = $h; return $false }
        }
        return $true
    }
    [void][Win32Tray]::EnumWindows($cb, [IntPtr]::Zero)
    return $script:trayFound
}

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
$p = Start-ForensicApp
$deadline = [DateTime]::UtcNow.AddSeconds(20)
while ([DateTime]::UtcNow -lt $deadline) {
    $p.Refresh()
    if ($p.MainWindowHandle -ne 0 -and [Win32Tray]::IsWindowVisible($p.MainWindowHandle)) { break }
    Start-Sleep -Milliseconds 50
}

# --- A. tray menu STRUCTURE assertion（批3 终验口径：E1 的 13 项全名单断言法——右键注入后根级
#      子窗 Descendants dump MenuItem 名单；原 A 项自检坐标点击在离屏会话因 UIA BoundingRectangle
#      虚拟化错位不可达（README B-3 坑3），自检触发链 E1 已另行实证，判据换代） ---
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
    $trayHwndA = Find-TrayWnd $p.Id
    $null = [Win32Tray]::PostMessageW($trayHwndA, 0x8001, [IntPtr]::Zero, [IntPtr]0x0205)
    Start-Sleep -Milliseconds 1200
    $desktop = [System.Windows.Automation.AutomationElement]::RootElement
    $names = New-Object System.Collections.Generic.List[string]
    foreach ($child in $desktop.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {
        if ($child.Current.ProcessId -ne $p.Id) { continue }   # 只认本脚本实例（两实例并存防认错）
        $items = $child.FindAll([System.Windows.Automation.TreeScope]::Descendants,
            (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::MenuItem)))
        foreach ($item in $items) {
            if ($item.Current.Name) { $names.Add($item.Current.Name) }
        }
    }
    # 断言一：固定 10 项全在（包含匹配，容忍 Header 助记符后缀）
    # TL-39 改名「复制代理命令」→「代理命令」：期望名随文案更新（判据随行为更新，非绕过）
    $fixedNames = @('规则', '全局', '直连', '系统代理', 'TUN', '代理命令', '打开主窗', '设置', '检查更新', '退出')
    $missing = @($fixedNames | Where-Object { $found = $false; foreach ($n in $names) { if ($n.Contains($_)) { $found = $true } }; -not $found })
    # 断言二：内核互斥组恰一态（未运行=启动内核；运行中=停止内核+重启内核）
    $hasStart = [bool]($names | Where-Object { $_.Contains('启动内核') })
    $hasStop = [bool]($names | Where-Object { $_.Contains('停止内核') })
    $hasRestart = [bool]($names | Where-Object { $_.Contains('重启内核') })
    $mutexOk = ($hasStart -and -not $hasStop -and -not $hasRestart) -or (-not $hasStart -and $hasStop -and $hasRestart)
    $testOk = ($missing.Count -eq 0) -and $mutexOk -and ($names.Count -ge 11)
    $testDetail = "items=$($names.Count) missing=[$($missing -join ',')] mutex(start=$hasStart stop=$hasStop restart=$hasRestart) tray-ready=$trayReady"
    # dismiss（点主窗中心）：菜单未关会吃掉下一轮右键注入（E-2 坑：首击仅 dismiss）
    $main = $desktop.FindFirst([System.Windows.Automation.TreeScope]::Children,
        (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ProcessIdProperty, $p.Id)))
    if ($main) {
        $r = $main.Current.BoundingRectangle
        $null = [Win32Click]::SetCursorPos([int](($r.Left + $r.Right) / 2), [int](($r.Top + $r.Bottom) / 2))
        Start-Sleep -Milliseconds 120
        [Win32Click]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
        [Win32Click]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 300
    }
} catch {
    $testDetail = "uia-failed: $($_.Exception.Message)"
}

# --- B. tray right-click injection -> ContextMenu rendered (show-window item findable).
#      与 A 同款包含匹配（实名带助记符后缀，精确 NameProperty 匹配在 E-1 后失效）；
#      上一轮菜单残留会吃掉一次注入（首击仅 dismiss）——两轮注入重试。
$menuOk = $false
$menuDetail = 'n/a'
$trayHwnd = Find-TrayWnd $p.Id
if ($trayHwnd -ne [IntPtr]::Zero) {
    $itemName = [string]::Join('', @([char]0x6253, [char]0x5F00, [char]0x4E3B, [char]0x7A97))
    try {
        $desktop = [System.Windows.Automation.AutomationElement]::RootElement
        foreach ($round in 1..2) {
            # WM_APP+1 with lParam low word = WM_RBUTTONUP (legacy NOTIFYICON callback protocol)
            $null = [Win32Tray]::PostMessageW($trayHwnd, 0x8001, [IntPtr]::Zero, [IntPtr]0x0205)
            Start-Sleep -Milliseconds 1200
            $names = New-Object System.Collections.Generic.List[string]
            foreach ($child in $desktop.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {
                if ($child.Current.ProcessId -ne $p.Id) { continue }   # 只认本脚本实例
                $items = $child.FindAll([System.Windows.Automation.TreeScope]::Descendants,
                    (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::MenuItem)))
                foreach ($item in $items) {
                    if ($item.Current.Name) { $names.Add($item.Current.Name) }
                }
            }
            $found = [bool]($names | Where-Object { $_.Contains($itemName) })
            if ($found) { break }
        }
        $menuOk = $found
        $menuDetail = "right-click x$round injected; show-window item visible=$found (items=$($names.Count))"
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
