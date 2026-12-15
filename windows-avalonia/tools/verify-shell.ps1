# Shell acceptance probe (4 items) — programmatic evidence (screenshots unavailable in locked sessions,
# so we verify via shell-fatal.log + Win32 window state).
# Usage: powershell -File tools\verify-shell.ps1 -ExePath <path-to-ClashBarX.Avalonia.exe> -DataRoot <取证数据根>
# Item order: start+main window+tray -> second instance -> theme toggle (UIA) -> close-to-tray (last,
# because it hides the window).
# 环境隔离（VISUAL_ALIGN_PLAN §4.1）：以 CLASHBARX_DATA_ROOT 启动应用，日志随数据根走，
# 不再删除/读写正式目录的 shell-fatal.log；互斥名随数据根加后缀，与日常实例并存。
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
# 取证数据根最小设置：静默关（启动见主窗）+ 无引导弹窗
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
$p = Start-ForensicApp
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
# 批3 新壳：窗口 ctor 必达的 smoke-fields 行取代旧批2 的 'opened:' 标记
$openedLog = Wait-Log 'smoke-fields'
$trayLog = Wait-Log ([char]0x6258 + [char]0x76D8 + [char]0x521D + [char]0x59CB + [char]0x5316 + ' ok')
$results += [pscustomobject]@{
    Item = '1 main window + tray resident'; Pass = (($handle -ne [IntPtr]::Zero) -and $openedLog -and $trayLog)
    Detail = "spawn->visible ${mainVisibleMs}ms handle!=0 smoke-fields=$openedLog tray-ok=$trayLog"
}

# --- 2. second instance: exit code 2 + first instance shows window ---
$p2 = Start-ForensicApp
$null = $p2.WaitForExit(15000)
$secondExit = if ($p2.HasExited) { $p2.ExitCode } else { -1 }
$showLog = Wait-Log 'show-and-activate'
$results += [pscustomobject]@{
    Item = '2 single-instance wake'; Pass = (($secondExit -eq 2) -and $showLog)
    Detail = "second-exit-code=$secondExit wake-log=$showLog"
}

# --- 3. theme toggle via UIA (settings page appearance seg, window still visible) ---
# TL-34（BOSS 定值）砍标题栏主题钮后，主题经设置页外观三选切换：先 UIA 选「设置」页签，
# 再选「深色」RadioButton（SelectionItemPattern），走设置 VM→AppearanceChanged→ApplyTheme。
# 判据随行为更新（§14.8 口径，非绕过）：theme-applied 行数较切换前 +1。
$themePass = $false
$themeDetail = 'n/a'
try {
    Add-Type -AssemblyName UIAutomationClient
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($handle)
    $nameSettings = [string]::Join('', @([char]0x8BBE, [char]0x7F6E))   # 设置
    $nameDark = [string]::Join('', @([char]0x6DF1, [char]0x8272))       # 深色
    $tab = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
        (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $nameSettings)))
    if ($tab) {
        $sel = $tab.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern) -as [System.Windows.Automation.SelectionItemPattern]
        if ($sel) { $sel.Select() }
        Start-Sleep -Milliseconds 600
    }
    $radio = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
        (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $nameDark)))
    if ($radio) {
        $before = 0
        if (Test-Path $logPath) { $before = @(Select-String -Path $logPath -Pattern 'theme-applied').Count }
        $rsel = $radio.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern) -as [System.Windows.Automation.SelectionItemPattern]
        if ($rsel) { $rsel.Select() } else {
            $tog = $radio.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern) -as [System.Windows.Automation.TogglePattern]
            if ($tog) { $tog.Toggle() }
        }
        Start-Sleep -Milliseconds 800
        $after = 0
        if (Test-Path $logPath) { $after = @(Select-String -Path $logPath -Pattern 'theme-applied').Count }
        $themePass = ($after - $before -ge 1)
        $themeDetail = "settings-tab=$([bool]$tab) dark-radio uia-selected theme-applied $before->$after"
    } else {
        $themeDetail = "settings-tab=$([bool]$tab) dark radio not found"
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
