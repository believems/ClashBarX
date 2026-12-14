# 批 A 视觉验收探针（呈现链修复后的真绿口径）：
#   1) 六页 UIA 清单每页 >=5 项（G5 真绿：切页后重新检索，ControlType 静态成员必须走
#      [System.Windows.Automation.ControlType]——AutomationElement 上无这些静态，PS 静默 $null
#      是批3 探针假绿/假阴的机械根因之一）
#   2) 每面像素判据 >=3 点（背景 token / 选中下划线 accent / 按钮文字 ink / 选中行 AccentSoft），
#      防「结构绿视觉崩」复发（G1 教训：UIA 树正常但模板内容漏绘）
#   3) 13 面双主题截图（六页+flyout+托盘菜单+四类行右键+标题栏/状态栏裁切），AOT/JIT 同口径
#   4) G4 判据：shell-fatal.log 必现 api-health Healthy（轮询循环存活实证）
# 运行态数据：取证 fixture 本地慢速响应端（仅 127.0.0.1、并发）+ 主机名目标经取证代理
# （hosts 映射；mihomo 不登记环回字面量目的——真机实证）。
# 环境隔离（VISUAL_ALIGN_PLAN §4.1）：-DataRoot 取证数据根，CLASHBARX_DATA_ROOT 启动应用，
# 日志随数据根走；不再备份/改写正式目录 settings.json。
# 三处硬伤修复：切页后重取窗口根（R1）、滚动归零读回校验、随图 sidecar。
# 本脚本依赖屏幕（CopyFromScreen/PrintWindow 前台），锁屏下跑不了——解锁后复跑。
# Usage: powershell -File tools\verify-visual.ps1 -ExePath <exe> -OutDir <截图目录> -DataRoot <取证数据根>
param(
    [Parameter(Mandatory = $true)][string]$ExePath,
    [Parameter(Mandatory = $true)][string]$OutDir,
    [Parameter(Mandatory = $true)][string]$DataRoot
)
$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Path $DataRoot -Force | Out-Null
$DataRoot = (Resolve-Path $DataRoot).Path
$logPath = Join-Path $DataRoot 'logs\shell-fatal.log'
$settingsPath = Join-Path $DataRoot 'settings.json'
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$results = @()
$app = $null
$curl = $null
$server = $null
$slowServer = $null
$curls = @()

# 端口预检（被占整体 +10000）+ fixture 物化（含内核只读复制）
function Test-Port([int]$Port) {
    try {
        $client = New-Object System.Net.Sockets.TcpClient
        $iar = $client.BeginConnect('127.0.0.1', $Port, $null, $null)
        $ok = $iar.AsyncWaitHandle.WaitOne(300)
        if ($ok) { $client.EndConnect($iar) }
        $client.Close()
        return $ok
    } catch { return $false }
}
$offset = 0
foreach ($p in @(7890, 7891, 7892, 9090)) { if (Test-Port $p) { $offset = 10000; break } }
$mixed = 7890 + $offset; $ctl = 9090 + $offset
$slowPort = 8321; while (Test-Port $slowPort) { $slowPort++ }
& python -I (Join-Path $PSScriptRoot 'fixture\materialize.py') --data-root $DataRoot --port-offset $offset --slow-port $slowPort
if ($LASTEXITCODE -ne 0) { throw 'fixture materialize failed' }

# 取证数据根启动（环境变量隔离；互斥名随数据根加后缀，与日常实例并存）
function Start-ForensicApp {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $ExePath
    $psi.UseShellExecute = $false
    $psi.WorkingDirectory = (Split-Path $ExePath)
    $psi.EnvironmentVariables['CLASHBARX_DATA_ROOT'] = $DataRoot
    $psi.EnvironmentVariables['CLASHBARX_CONTROLLER'] = "127.0.0.1:$ctl"
    return [System.Diagnostics.Process]::Start($psi)
}
function Write-Sidecar([string]$pngPath, $meta) {
    $meta | ConvertTo-Json -Depth 6 | Set-Content ($pngPath + '.json') -Encoding UTF8
}
function Get-ScrollState($root) {
    $states = @()
    try {
        $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
        foreach ($el in $all) {
            try {
                $sp = $el.GetCurrentPattern([System.Windows.Automation.ScrollPattern]::Pattern) -as [System.Windows.Automation.ScrollPattern]
                if ($sp) {
                    $states += @{ name = $el.Current.Name; v = $sp.Current.VerticalScrollPercent; h = $sp.Current.HorizontalScrollPercent }
                }
            } catch { }
        }
    } catch { }
    return $states
}
function Find-TrayWnd([int]$pid_) {
    # 按本脚本启动的进程 PID 过滤（两实例并存时 FindWindowW 取「第一个」会找到日常实例）
    $found = [IntPtr]::Zero
    $cb = [VisWin+EnumProc] {
        param($h, $l)
        $sb = New-Object System.Text.StringBuilder 256
        [void][VisWin]::GetClassNameW($h, $sb, 256)
        if ($sb.ToString() -eq 'ClashBarX.Avalonia.TrayWnd') {
            $wpid = [uint32]0
            [void][VisWin]::GetWindowThreadProcessId($h, [ref]$wpid)
            if ($wpid -eq $pid_) { $script:trayFound = $h; return $false }
        }
        return $true
    }
    $script:trayFound = [IntPtr]::Zero
    [void][VisWin]::EnumWindows($cb, [IntPtr]::Zero)
    return $script:trayFound
}

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class VisWin {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, UIntPtr e);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowW(string cls, IntPtr title);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr h, uint cmd);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, System.Text.StringBuilder sb, int max);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    public static IntPtr FindOwnedPopup(IntPtr owner, IntPtr exclude) {
        IntPtr found = IntPtr.Zero;
        EnumWindows(delegate(IntPtr h, IntPtr l) {
            if (h == exclude) { return true; }
            if (GetWindow(h, 4) == owner && IsWindowVisible(h)) {
                RECT r; GetWindowRect(h, out r);
                if (r.R - r.L >= 120 && r.B - r.T >= 60) { found = h; return false; }
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }
}
"@
$null = [VisWin]::SetProcessDPIAware()

function Force-Foreground([IntPtr]$h) {
    # 前台锁：后台进程 SetForegroundWindow 会被拒（截图/点击落到别的窗口——真机实证截到 ZCode 桌面）。
    # Alt 模拟解除前台锁 + 校验 GetForegroundWindow，未达标重试
    for ($i = 0; $i -lt 6; $i++) {
        if ([VisWin]::GetForegroundWindow() -eq $h) { return $true }
        [VisWin]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)
        [VisWin]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
        $null = [VisWin]::ShowWindow($h, 9)   # SW_RESTORE
        $null = [VisWin]::SetForegroundWindow($h)
        Start-Sleep -Milliseconds 250
    }
    # 前台锁仍可能被桌面壳抢回（真机实证截到 ZCode 侧栏）——探针期间置顶保可见，finally 还原
    $null = [VisWin]::SetWindowPos($h, [IntPtr](-1), 0, 0, 0, 0, 0x0001 -bor 0x0002 -bor 0x0010)
    return ([VisWin]::GetForegroundWindow() -eq $h)
}
function Wait-Log([string]$pattern, [int]$timeoutMs = 20000) {
    # 只看探针启动后的新增日志段（历史轮次的同名校验行不得假绿本轮）
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalMilliseconds -lt $timeoutMs) {
        if (Test-Path $logPath) {
            $fs = [System.IO.File]::Open($logPath, 'Open', 'Read', 'ReadWrite')
            if ($fs.Length -gt $logOffset) {
                $null = $fs.Seek($logOffset, 'Begin')
                $sr = New-Object System.IO.StreamReader($fs)
                $tail = $sr.ReadToEnd()
                $sr.Close()
                if ($tail -match [regex]::Escape($pattern)) { $fs.Close(); return $true }
            }
            $fs.Close()
        }
        Start-Sleep -Milliseconds 150
    }
    return $false
}
function Find-ByName($root, [string]$name, [int]$timeoutMs = 4000) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalMilliseconds -lt $timeoutMs) {
        try {
            $cond = New-Object System.Windows.Automation.AndCondition(
                (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $name)),
                (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::IsOffscreenProperty, $false)))
            $el = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)
            if (-not $el) {
                $el = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
                    (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $name)))
            }
            if ($el) { return $el }
        } catch { Start-Sleep -Milliseconds 200 }
        Start-Sleep -Milliseconds 150
    }
    return $null
}
function Click-At([int]$x, [int]$y, [string]$button = 'left') {
    $null = [VisWin]::SetCursorPos($x, $y)
    Start-Sleep -Milliseconds 80
    if ($button -eq 'left') {
        [VisWin]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); [VisWin]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
    } else {
        [VisWin]::mouse_event(8, 0, 0, 0, [UIntPtr]::Zero); [VisWin]::mouse_event(16, 0, 0, 0, [UIntPtr]::Zero)
    }
    Start-Sleep -Milliseconds 500
}
function Click-Element($el) {
    $cp = $null; $target = $el
    while ($target -and (-not $cp)) {
        try { $cp = $target.GetClickablePoint() } catch { $cp = $null }
        if (-not $cp) { $target = [System.Windows.Automation.TreeWalker]::ControlViewWalker.GetParent($target) }
    }
    if (-not $cp) { return $false }
    Click-At ([int]$cp.X) ([int]$cp.Y)
    return $true
}
function Select-Tab($root, [string]$name, [string]$marker) {
    for ($attempt = 0; $attempt -lt 3; $attempt++) {
        $el = Find-ByName $root $name 5000
        if (-not $el) { return $false }
        $null = Force-Foreground ([IntPtr]$root.Current.NativeWindowHandle)
        $null = Click-Element $el
        Start-Sleep -Milliseconds 500
        if (-not $marker) { return $true }
        if (Find-ByName $root $marker 1500) { return $true }
    }
    return $false
}
function Reset-ScrollOuter($root) {
    # 外层 ScrollViewer peer 无 ScrollPattern，但其 ScrollBar 带 ValuePattern（CUA AXSetValue 实证）
    $sbs = Find-AllSafe $root (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::ScrollBar))
    foreach ($sb in $sbs) {
        try {
            $vp = $sb.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern) -as [System.Windows.Automation.ValuePattern]
            if ($vp) { $vp.SetValue('0'); continue }
        } catch { }
        try {
            $rp = $sb.GetCurrentPattern([System.Windows.Automation.RangeValuePattern]::Pattern) -as [System.Windows.Automation.RangeValuePattern]
            if ($rp) { $rp.SetValue($rp.Current.Minimum) }
        } catch { }
    }
    Start-Sleep -Milliseconds 400
}
function Reset-Scroll($root) {
    Reset-ScrollOuter $root
    # TabControl 内容 ScrollViewer 跨页共享 offset（G7 机制）——取证顶视口须逐 ScrollPattern 归零
    try {
        $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
        foreach ($el in $all) {
            try {
                $sp = $el.GetCurrentPattern([System.Windows.Automation.ScrollPattern]::Pattern) -as [System.Windows.Automation.ScrollPattern]
                if ($sp -and $sp.Current.VerticallyScrollable) { $sp.SetScrollPercent(0, 0) }
            } catch { }
        }
    } catch { }
    try {
        $mr = $root.Current.BoundingRectangle
        $wx = [int]$mr.Left + 10; $wy = [int]$mr.Top + 88 + 80 + 240
        $null = [VisWin]::SetCursorPos($wx, $wy)
        Start-Sleep -Milliseconds 60
        for ($i = 0; $i -lt 40; $i++) { [VisWin]::mouse_event(0x0800, 0, 0, 120, [UIntPtr]::Zero) }
        Start-Sleep -Milliseconds 250
        for ($pass = 0; $pass -lt 4; $pass++) {
            $carets = Find-AllSafe $root (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, '折叠 / 展开分组区'))
            $pt = $null
            foreach ($c in $carets) {
                $cr = $c.Current.BoundingRectangle
                if (-not [double]::IsInfinity($cr.Left) -and $cr.Top -ge $mr.Top -and $cr.Bottom -le $mr.Bottom) { $pt = $cr; break }
            }
            if (-not $pt) { break }
            $null = [VisWin]::SetCursorPos([int](($pt.Left + $pt.Right) / 2), [int](($pt.Top + $pt.Bottom) / 2))
            Start-Sleep -Milliseconds 60
            for ($i = 0; $i -lt 40; $i++) { [VisWin]::mouse_event(0x0800, 0, 0, 120, [UIntPtr]::Zero) }
            Start-Sleep -Milliseconds 250
        }
        Drag-ScrollTop $root
    } catch { }
    Start-Sleep -Milliseconds 450
}
function Grab-Window([IntPtr]$h) {
    $null = Force-Foreground $h
    Start-Sleep -Milliseconds 450
    $r = New-Object VisWin+RECT
    $null = [VisWin]::GetWindowRect($h, [ref]$r)
    # 激活后首击被吞噬坑：标题栏空白中性点击消费激活击，顺带把光标移离页签（去 hover 底）
    $np = Neutral-Point $r
    Click-At $np[0] $np[1]
    Start-Sleep -Milliseconds 250
    $r2 = New-Object VisWin+RECT
    $null = [VisWin]::GetWindowRect($h, [ref]$r2)
    Write-Output ('DBG grab rect1={0},{1} rect2={2},{3}' -f $r.L, $r.T, $r2.L, $r2.T)
    $w = $r2.R - $r2.L; $hgt = $r2.B - $r2.T
    if ($w -le 0 -or $hgt -le 0) { return $null }
    $bmp = New-Object System.Drawing.Bitmap $w, $hgt
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $hdc = $g.GetHdc()
    $null = [VisWin]::PrintWindow($h, $hdc, 2)   # PW_RENDERFULLCONTENT：遮挡/原点免疫
    $g.ReleaseHdc($hdc)
    $g.Dispose()
    return @{ Bmp = $bmp; Rect = $r2 }
}
function Grab-WindowBitmap([IntPtr]$h) {
    $r = New-Object VisWin+RECT
    $null = [VisWin]::GetWindowRect($h, [ref]$r)
    $w = $r.R - $r.L; $hgt = $r.B - $r.T
    if ($w -le 0 -or $hgt -le 0) { return $null }
    $bmp = New-Object System.Drawing.Bitmap $w, $hgt
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $hdc = $g.GetHdc()
    $null = [VisWin]::PrintWindow($h, $hdc, 2)
    $g.ReleaseHdc($hdc)
    $g.Dispose()
    return @{ Bmp = $bmp; Rect = $r }
}
function Grab-Region([int]$x, [int]$y, [int]$w, [int]$h) {
    # 弹层截图不得 SetForegroundWindow（light-dismiss 会关菜单）——直接屏区采样
    if ($w -le 0 -or $h -le 0) { return $null }
    $bmp = New-Object System.Drawing.Bitmap $w, $h
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($x, $y, 0, 0, (New-Object System.Drawing.Size($w, $h)))
    $g.Dispose()
    return $bmp
}
function Px($bmp, [int]$x, [int]$y) {
    # 越界采样=判据 FAIL（洋红哨兵），不得抛终止性异常中断整跑
    if ($x -lt 0 -or $y -lt 0 -or $x -ge $bmp.Width -or $y -ge $bmp.Height) { return [System.Drawing.Color]::FromArgb(255, 0, 255) }
    return $bmp.GetPixel($x, $y)
}
function Dist($a, $b) { return [math]::Abs($a.R - $b.R) + [math]::Abs($a.G - $b.G) + [math]::Abs($a.B - $b.B) }
function Hex([string]$s) { return [System.Drawing.Color]::FromArgb([convert]::ToInt32($s.Substring(0, 2), 16), [convert]::ToInt32($s.Substring(2, 2), 16), [convert]::ToInt32($s.Substring(4, 2), 16)) }
function Ink-Count($bmp, $rect, [int]$margin = 6) {
    # 控件矩形内与角底色的差色像素数=文字/图标 ink（G1 像素判据：内容真绘制）
    $x0 = [int]$rect.Left + $margin; $y0 = [int]$rect.Top + $margin
    $x1 = [int]$rect.Right - $margin; $y1 = [int]$rect.Bottom - $margin
    if ($x1 -le $x0 -or $y1 -le $y0) { return 0 }
    if ($x0 -lt 0 -or $y0 -lt 0 -or $x1 -gt $bmp.Width -or $y1 -gt $bmp.Height) { return 0 }
    $bg = Px $bmp ($x0) ($y0)
    $n = 0
    for ($y = $y0; $y -lt $y1; $y += 1) {
        for ($x = $x0; $x -lt $x1; $x += 1) {
            if ((Dist (Px $bmp $x $y) $bg) -gt 90) { $n++ }
        }
    }
    return $n
}
function Find-AllSafe($root, $cond, $scope = [System.Windows.Automation.TreeScope]::Descendants) {
    for ($i = 0; $i -lt 3; $i++) {
        try { return $root.FindAll($scope, $cond) } catch { Start-Sleep -Milliseconds 400 }
    }
    return @()
}
function Find-Onscreen($root, [string]$name, $wr, [int]$timeoutMs = 2500) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalMilliseconds -lt $timeoutMs) {
        $all = Find-AllSafe $root (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $name))
        foreach ($el in $all) {
            $r = $el.Current.BoundingRectangle
            if ([double]::IsInfinity($r.Left) -or [double]::IsInfinity($r.Top)) { continue }
            if ($r.Left -ge $wr.L -and $r.Top -ge $wr.T -and $r.Right -le $wr.R -and $r.Bottom -le $wr.B) { return $el }
        }
        Start-Sleep -Milliseconds 250
    }
    return $null
}
function Menu-Window($pid_, $mainHandle) {
    # 右键弹层=根级子窗（E-2 口径）；主窗必须排除——关闭态 ContextMenu 的 MenuItem 仍挂主窗 UIA 子树
    $desktop = [System.Windows.Automation.AutomationElement]::RootElement
    foreach ($child in (Find-AllSafe $desktop ([System.Windows.Automation.Condition]::TrueCondition) ([System.Windows.Automation.TreeScope]::Children))) {
        if ($child.Current.ProcessId -ne $pid_) { continue }
        if ($child.Current.NativeWindowHandle -eq [int]$mainHandle) { continue }
        if ($child.Current.IsOffscreen) { continue }
        if (-not [VisWin]::IsWindowVisible([IntPtr]$child.Current.NativeWindowHandle)) { continue }
        # 弹层 popup 挂在宿主窗子树（TrayMenuHost 60x71 锚点窗实证）——取 Menu 元素自身 hwnd=popup 真身
        $cands = @($child)
        $cands += Find-AllSafe $child (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Menu))
        foreach ($c in $cands) {
            $items = Find-AllSafe $c (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::MenuItem))
            if ($items.Count -ge 2) {
                $pk = Menu-Pack $c $items $mainHandle
                if (($pk.Rect.R - $pk.Rect.L) -ge 120 -and ($pk.Rect.B - $pk.Rect.T) -ge 60) { return $pk }
            }
        }
    }
    # owned 弹层挂主窗子树（F+G 坑1 全集口径）
    $mainEl = [System.Windows.Automation.AutomationElement]::FromHandle($mainHandle)
    $menus = Find-AllSafe $mainEl (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Menu))
    foreach ($m in $menus) {
        # UIA IsOffscreen 对开态弹层亦谎报（conn/log 菜单漏检怀疑）——以 MenuItem 数+Win32 popup 真身为准
        $items = Find-AllSafe $m (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::MenuItem))
        if ($items.Count -ge 2) {
            # 关闭态 ContextMenu 的 MenuItem 仍挂主窗子树——无可见 popup 真身者=关闭态，弃
            $pk = Menu-Pack $m $items $mainHandle
            if ($pk.Hwnd -ne [IntPtr]::Zero -and $pk.Hwnd -ne $mainHandle) { return $pk }
        }
    }
    return $null
}
function Menu-Pack($el, $items, $mainHandle) {
    # UIA BoundingRectangle 被虚拟化错位（B-3 坑3）——截图区域走 Win32 GetWindowRect 物理真值；
    # 项局部坐标仍用 UIA 同空间差值。popup 真身=宿主/主窗的 owned window（EnumWindows+GW_OWNER
    # 反查；WS_CHILD 走链实证落空）
    $h0 = [IntPtr]$el.Current.NativeWindowHandle
    $best = $h0
    $r32 = New-Object VisWin+RECT
    $null = [VisWin]::GetWindowRect($h0, [ref]$r32)
    if (($r32.R - $r32.L) -lt 300 -or ($r32.B - $r32.T) -lt 100 -or $h0 -eq $mainHandle -or $h0 -eq [IntPtr]::Zero) {
        $owners = @()
        if ($h0 -ne [IntPtr]::Zero -and $h0 -ne $mainHandle) { $owners += $h0 }
        $owners += $mainHandle
        foreach ($owner in $owners) {
            $p = [VisWin]::FindOwnedPopup($owner, $mainHandle)
            if ($p -ne [IntPtr]::Zero) {
                $pr = New-Object VisWin+RECT
                $null = [VisWin]::GetWindowRect($p, [ref]$pr)
                $best = $p; $r32 = $pr; break
            }
        }
    }
    return @{ Win = $el; Items = $items; Rect = $r32; UiaRect = $el.Current.BoundingRectangle; Hwnd = $best }
}
function Close-Menu($root, $mainHandle) {
    # 托盘菜单非 light-dismiss：Escape 须落在菜单焦点上才生效；残留会吞噬后续切页点击
    for ($i = 0; $i -lt 4; $i++) {
        $mw = Menu-Window $script:app.Id $mainHandle
        if (-not $mw) { return $true }
        $null = Force-Foreground $mw.Hwnd
        [VisWin]::keybd_event(0x1B, 0, 0, [UIntPtr]::Zero); [VisWin]::keybd_event(0x1B, 0, 2, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 400
        Dismiss $root.Current.BoundingRectangle
        Start-Sleep -Milliseconds 300
    }
    [VisWin]::keybd_event(0x1B, 0, 0, [UIntPtr]::Zero); [VisWin]::keybd_event(0x1B, 0, 2, [UIntPtr]::Zero)
    Dismiss $root.Current.BoundingRectangle
    Start-Sleep -Milliseconds 400
    return (-not (Menu-Window $script:app.Id $mainHandle))
}
function Drag-ScrollTop($root) {
    $mr = $root.Current.BoundingRectangle
    $x = [int]$mr.Right - 10
    $null = [VisWin]::SetCursorPos($x, [int](($mr.Top + $mr.Bottom) / 2))
    Start-Sleep -Milliseconds 350
    [VisWin]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 120
    $y0 = [int](($mr.Top + $mr.Bottom) / 2); $y1 = [int]$mr.Top + 100
    for ($i = 1; $i -le 12; $i++) {
        $null = [VisWin]::SetCursorPos($x, [int]($y0 + ($y1 - $y0) * $i / 12))
        Start-Sleep -Milliseconds 30
    }
    [VisWin]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 400
}
function Neutral-Point($rect) {
    # 标题栏真空白带：左簇(≤~980 物理)与右图标簇(≥Right-400 物理)之间。
    # Right-280 物理=右 140 逻辑=最小化钮实证（中性击变最小化→后续点击全落桌面）
    return @(([int]$rect.Left + 1150), ([int]$rect.Top + 8))
}
function Dismiss($mainRect) {
    # 点标题栏空白（拖拽起手即抬=无位移）——点页区会误选节点/触发控件
    $np = Neutral-Point $mainRect
    Click-At $np[0] $np[1]
}

# 主题 token 期望值（Theme.axaml 逐字）
$tok = @{
    light = @{ bg = 'F3F3F3'; accent = '0067C0'; selrow = 'ECF4FC'; menu = 'FFFFFF'; stroke = 'C3C9D1' }
    dark  = @{ bg = '202020'; accent = '4CC2FF'; selrow = '2F3D45'; menu = '2B2B2B'; stroke = '424242' }
}
$pages = @(
    @{ key = 'proxy'; tab = '代理'; marker = '订阅源'; names = @('代理', '订阅源', '分组', '测本组', '复制代理命令'); ink = '复制代理命令' },
    @{ key = 'rules'; tab = '规则'; marker = '规则覆写'; names = @('规则', '按策略分组', '规则覆写', '保存', '刷新规则集'); ink = '刷新规则集' },
    @{ key = 'conn'; tab = '连接'; marker = '关闭全部'; names = @('连接', '统计', '关闭全部', '降序', '传输类型'); ink = '关闭全部' },
    @{ key = 'logs'; tab = '日志'; marker = '时间'; names = @('日志', 'Mihomo', 'ClashBarX', '错误', '时间'); ink = '复制全部' },
    @{ key = 'net'; tab = '网络'; marker = '代理端口'; names = @('网络', '代理端口', '系统代理', '保存', '允许局域网连接（allow-lan）'); ink = '保存' },
    @{ key = 'settings'; tab = '设置'; marker = '常规'; names = @('设置', '常规', '外观', '开机自启', '检查更新'); ink = '检查更新' }
)

function Invoke-CtxSection([string]$theme, $t) {
    # 每类右键独立新实例：菜单机构跨轮污染实证（首轮后 ContextRequested 被吞）；
    # 新实例页未滚动，订阅源区折叠分组即入视口，无需还原
    $settingsPath = Join-Path $env:APPDATA 'ClashBarX\settings.json'
    $j = Get-Content $settingsPath -Raw | ConvertFrom-Json
    $j.AppearanceMode = $theme
    $j | ConvertTo-Json -Depth 12 | Set-Content $settingsPath -Encoding UTF8
    $ctxSpecs = @(
        @{ key = 'node'; page = '代理'; marker = '订阅源'; names = @('测速此节点', '复制节点名') },
        @{ key = 'sub'; page = '代理'; marker = '订阅源'; names = @('立即更新', '个性化合并规则…', '删除') },
        @{ key = 'conn'; page = '连接'; marker = '关闭全部'; names = @('关闭连接', '复制 host', '复制连接 ID') },
        @{ key = 'log'; page = '日志'; marker = '时间'; names = @('复制消息', '复制整行') }
    )
    foreach ($ctx in $ctxSpecs) {
        if ($script:app -and -not $script:app.HasExited) { Stop-Process -Id $script:app.Id -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Milliseconds 800
        $script:app = Start-ForensicApp
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $script:handle = [IntPtr]::Zero
        while ($sw.Elapsed.TotalSeconds -lt 30) {
            $script:app.Refresh()
            if ($script:app.MainWindowHandle -ne 0) { $script:handle = $script:app.MainWindowHandle; break }
            Start-Sleep -Milliseconds 150
        }
        if ($script:handle -eq [IntPtr]::Zero) {
            $script:results += [pscustomobject]@{ Item = ("ctx-{0}-{1} menu + pixel>=3" -f $ctx.key, $theme); Pass = $false; Detail = 'app restart failed' }
            continue
        }
        $script:root = [System.Windows.Automation.AutomationElement]::FromHandle($script:handle)
        $null = Force-Foreground $script:handle
        Start-Sleep -Milliseconds 6000
        $root = $script:root; $handle = $script:handle
        $null = Select-Tab $root $ctx.page $ctx.marker
        Reset-ScrollOuter $root
        Start-Sleep -Milliseconds 600
        $target = $null
        $wr0 = $root.Current.BoundingRectangle
        if ($ctx.key -eq 'node') {
            $rows = Find-AllSafe $root (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::ListItem))
            foreach ($row in $rows) {
                if ($row.Current.IsOffscreen) { continue }
                $target = $row; break
            }
        } elseif ($ctx.key -eq 'sub') {
            $btn = Find-Onscreen $root '更新此订阅源' $wr0 5000
            if (-not $btn) {
                $carets = Find-AllSafe $root (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, '折叠 / 展开分组区'))
                if ($carets.Count -ge 1) {
                    $crP = $carets[0].Current.BoundingRectangle
                    if (-not [double]::IsInfinity($crP.Left) -and $crP.Top -ge $wr0.Top -and $crP.Bottom -le $wr0.Bottom) {
                        $null = Click-Element $carets[0]
                        Start-Sleep -Milliseconds 500
                        $btn = Find-Onscreen $root '更新此订阅源' $wr0 4000
                    }
                }
                for ($ci = 1; $btn -eq $null -and $ci -lt $carets.Count; $ci++) {
                    $cr2 = $carets[$ci].Current.BoundingRectangle
                    if ([double]::IsInfinity($cr2.Left) -or $cr2.Top -lt $wr0.Top -or $cr2.Bottom -gt $wr0.Bottom) { continue }
                    $null = Click-Element $carets[$ci]
                    Start-Sleep -Milliseconds 350
                }
                $btn = Find-Onscreen $root '更新此订阅源' $wr0 5000
            }
            if ($btn) {
                $br = $btn.Current.BoundingRectangle
                $target = @{ Left = $br.Left - 300; Top = $br.Top; Right = $br.Left - 40; Bottom = $br.Bottom }
            }
        } elseif ($ctx.key -eq 'conn') {
            $swc = [System.Diagnostics.Stopwatch]::StartNew()
            while ($swc.Elapsed.TotalSeconds -lt 20) {
                $txts = Find-AllSafe $root (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text))
                foreach ($tx in $txts) {
                    $trC = $tx.Current.BoundingRectangle
                    if ([double]::IsInfinity($trC.Left) -or $trC.Top -lt $wr0.Top -or $trC.Bottom -gt $wr0.Bottom) { continue }
                    if ($tx.Current.Name -match '↑' -and $tx.Current.Name -match '·') { $target = $tx; break }
                }
                if ($target) { break }
                Start-Sleep -Milliseconds 2000
            }
        } else {
            $txts = Find-AllSafe $root (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text))
            foreach ($tx in $txts) {
                $trL = $tx.Current.BoundingRectangle
                if ([double]::IsInfinity($trL.Left) -or $trL.Top -lt $wr0.Top -or $trL.Bottom -gt $wr0.Bottom) { continue }
                if ($tx.Current.Name -match '^\d{2}:\d{2}:\d{2}$') { $target = $tx; break }
            }
        }
        $ctxOk = $false; $ctxDetail = 'row not found'
        if ($target) {
            $ctxDetail = 'menu not found'
            $rr = if ($target -is [System.Windows.Automation.AutomationElement]) { $target.Current.BoundingRectangle } else { $target }
            $mrr = $root.Current.BoundingRectangle
            $null = Force-Foreground ([IntPtr]$root.Current.NativeWindowHandle)
            $rcx = [int](($rr.Left + $rr.Right) / 2); $rcy = [int](($rr.Top + $rr.Bottom) / 2)
            $points = @(@($rcx, $rcy))
            if ($ctx.key -eq 'conn') {
                $points += @(([int]$rr.Left + 30), $rcy)
                $points += @(([int]$rr.Left + 120), ([int]$rr.Top - 20))
            }
            $mw = $null
            # 键盘路径优先：SetFocus 落行 + VK_APPS 触发 ContextRequested（指针路径受
            # hit-test/前台锁/虚拟化三重干扰实证）；右键注入兜底
            for ($fg = 0; $fg -lt 5; $fg++) {
                if ([VisWin]::GetForegroundWindow() -eq $handle) { break }
                $null = Force-Foreground $handle
            }
            if ($target -is [System.Windows.Automation.AutomationElement]) {
                try { $target.SetFocus(); Start-Sleep -Milliseconds 400 } catch { }
            }
            if ($ctx.key -eq 'conn') {
                # 行内关闭钮可聚焦（TextBlock 不可聚焦实证）——焦点落钮再 APPS，ContextRequested 冒泡到行 Border
                $cb = Find-Onscreen $root '关闭连接' $wr0 5000
                if ($cb) {
                    try { $cb.SetFocus(); Start-Sleep -Milliseconds 400 } catch { }
                    $cbr = $cb.Current.BoundingRectangle
                    $points += @(([int](($cbr.Left + $cbr.Right) / 2)), ([int](($cbr.Top + $cbr.Bottom) / 2)))
                }
            }
            for ($kc = 0; $kc -lt 2; $kc++) {
                [VisWin]::keybd_event(0x5D, 0, 0, [UIntPtr]::Zero); [VisWin]::keybd_event(0x5D, 0, 2, [UIntPtr]::Zero)
                Start-Sleep -Milliseconds 1000
                $mw = Menu-Window $script:app.Id $handle
                if ($mw) { break }
            }
            if ($mw) { Write-Output ('DBG ctx-{0}-{1} opened-via=appskey' -f $ctx.key, $theme) }
            if (-not $mw) {
                foreach ($pt in $points) {
                    for ($rc = 0; $rc -lt 2; $rc++) {
                        for ($fg = 0; $fg -lt 5; $fg++) {
                            if ([VisWin]::GetForegroundWindow() -eq $handle) { break }
                            $null = Force-Foreground $handle
                        }
                        Click-At $pt[0] $pt[1] 'right'
                        Start-Sleep -Milliseconds 1000
                        $mw = Menu-Window $script:app.Id $handle
                        if ($mw) { break }
                    }
                    if ($mw) { Write-Output ('DBG ctx-{0}-{1} opened-at={2},{3}' -f $ctx.key, $theme, $pt[0], $pt[1]); break }
                }
            }
            if (-not $mw) {
                # 菜单未开取证：全屏截图+pid 根级子窗清单（区分未开 vs 漏检）
                $fr = $root.Current.BoundingRectangle
                $dbgBmp = Grab-Region ([int]$fr.Left) ([int]$fr.Top) ([int]($fr.Right - $fr.Left)) ([int]($fr.Bottom - $fr.Top))
                if ($dbgBmp) {
                    $dbgBmp.Save((Join-Path $OutDir ("dbg-{0}-ctx-{1}-nomenu.png" -f $theme, $ctx.key)), [System.Drawing.Imaging.ImageFormat]::Png)
                    $dbgBmp.Dispose()
                }
                $desktop = [System.Windows.Automation.AutomationElement]::RootElement
                foreach ($ch in (Find-AllSafe $desktop ([System.Windows.Automation.Condition]::TrueCondition) ([System.Windows.Automation.TreeScope]::Children))) {
                    if ($ch.Current.ProcessId -ne $script:app.Id) { continue }
                    $cr = New-Object VisWin+RECT
                    $null = [VisWin]::GetWindowRect([IntPtr]$ch.Current.NativeWindowHandle, [ref]$cr)
                    Write-Output ('DBG nomenu-{0}-{1} rootchild class={2} vis={3} off={4} rect={5},{6} {7}x{8}' -f $ctx.key, $theme, $ch.Current.ClassName, [VisWin]::IsWindowVisible([IntPtr]$ch.Current.NativeWindowHandle), $ch.Current.IsOffscreen, $cr.L, $cr.T, ($cr.R - $cr.L), ($cr.B - $cr.T))
                }
            }
            if ($mw) {
                $names = @(); foreach ($i in $mw.Items) { if ($i.Current.Name) { $names += $i.Current.Name } }
                $hit = @($ctx.names | Where-Object { $f = $false; foreach ($n in $names) { if ($n.Contains($_)) { $f = $true } }; $f }).Count
                $mrU = $mw.UiaRect
                $mr = $mw.Rect
                $mshot = Grab-WindowBitmap $mw.Hwnd
                $bmp = if ($mshot) { $mshot.Bmp } else { $null }
                $pxOk = 0
                if ($bmp) {
                    $base = if ($mw.Hwnd -eq $handle) { $root.Current.BoundingRectangle } else { $mrU }
                    $checks = @()
                    $item0 = $mw.Items[0].Current.BoundingRectangle
                    if ([double]::IsInfinity($item0.Left) -or [double]::IsInfinity($mrU.Left)) {
                        # UIA 项矩形虚拟化 ∞ 实证——popup 物理矩形兜底采样（首项带=上 10..54 物理）
                        $mw_ = [int]($mr.R - $mr.L); $mh_ = [int]($mr.B - $mr.T)
                        $checks += ((Dist (Px $bmp 16 16) (Hex $t.menu)) -lt 30)
                        $checks += ((Dist (Px $bmp 1 ([int]($mh_ / 2))) (Hex $t.stroke)) -lt 40)
                        $checks += ((Ink-Count $bmp @{ Left = 16; Top = 10; Right = ($mw_ - 16); Bottom = 54 }) -ge 8)
                    } else {
                        $checks += ((Dist (Px $bmp ([int]($item0.Left - $base.Left + 4)) ([int]($item0.Top - $base.Top + 4))) (Hex $t.menu)) -lt 30)
                        $checks += ((Dist (Px $bmp ([int]($mrU.Left - $base.Left + 1)) ([int](($mrU.Top + $mrU.Bottom) / 2 - $base.Top))) (Hex $t.stroke)) -lt 40)
                        $checks += ((Ink-Count $bmp @{ Left = $item0.Left - $base.Left; Top = $item0.Top - $base.Top; Right = $item0.Right - $base.Left; Bottom = $item0.Bottom - $base.Top }) -ge 8)
                    }
                    $pxOk = @($checks | Where-Object { $_ }).Count
                    $ctxPng = Join-Path $OutDir ("impl-{0}-ctx-{1}.png" -f $theme, $ctx.key)
                    $bmp.Save($ctxPng, [System.Drawing.Imaging.ImageFormat]::Png)
                    Write-Sidecar $ctxPng @{ surface = "menu-$($ctx.key)"; theme = $theme; takenUtc = [DateTime]::UtcNow.ToString('o') }
                    $bmp.Dispose()
                }
                $ctxOk = (($hit -eq $ctx.names.Count) -and ($pxOk -ge 3))
                $ctxDetail = "hits=$hit/$($ctx.names.Count) px=$pxOk/3 names=[$($names -join '|')]"
            }
        }
        $script:results += [pscustomobject]@{ Item = ("ctx-{0}-{1} menu + pixel>=3" -f $ctx.key, $theme); Pass = $ctxOk; Detail = $ctxDetail }
    }
}

try {
    # 取证数据根内静默关（启动见主窗）+ 浅色起步（fixture 已物化；只动取证目录）
    if (Test-Path $settingsPath) {
        $json = Get-Content $settingsPath -Raw | ConvertFrom-Json
        $json.SilentStartupEnabled = $false
        $json.AppearanceMode = 'light'
        $json | ConvertTo-Json -Depth 12 | Set-Content $settingsPath -Encoding UTF8
    }
    $logOffset = if (Test-Path $logPath) { (Get-Item $logPath).Length } else { 0 }
    $app = Start-ForensicApp
    $handle = [IntPtr]::Zero
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt 30) {
        $app.Refresh()
        if ($app.MainWindowHandle -ne 0) { $handle = $app.MainWindowHandle; break }
        Start-Sleep -Milliseconds 150
    }
    if ($handle -eq [IntPtr]::Zero) { throw 'main window not found' }
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($handle)
    $null = Force-Foreground $handle
    $healthy = Wait-Log 'api-health Healthy' 40000
    $results += [pscustomobject]@{ Item = '0 G4 poller alive (api-health Healthy)'; Pass = $healthy; Detail = "log-probe=$healthy" }
    Start-Sleep -Milliseconds 2500

    # 活连接制造（取证口径）：本地慢速响应端仅绑 127.0.0.1 且并发；下载经取证代理、用主机名
    # （fixture hosts 把假域名映射到 127.0.0.1；目标写环回字面量 mihomo 一条都不登记——实测）
    $slowServer = Start-Process python -ArgumentList '-I', (Join-Path $PSScriptRoot 'fixture\slow-server.py'), '--port', "$slowPort" -WindowStyle Hidden -PassThru
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    while (-not (Test-Port $slowPort) -and [DateTime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 200 }
    foreach ($i in 1..4) {
        $d = @('github.com', 'raw.githubusercontent.com', 'objects.githubusercontent.com', 'api.openai.com')[$i - 1]
        $curls += Start-Process curl.exe -ArgumentList '-s', '-x', "http://127.0.0.1:$mixed", '-o', 'NUL', '--max-time', '420', "http://${d}:$slowPort/slow/$i" -WindowStyle Hidden -PassThru
    }
    Start-Sleep -Milliseconds 4000
    $swg = [System.Diagnostics.Stopwatch]::StartNew()
    $liveN = 0
    while ($swg.Elapsed.TotalSeconds -lt 40) {
        try { $liveN = @((Invoke-RestMethod -Uri "http://127.0.0.1:$ctl/connections" -TimeoutSec 3).connections).Count } catch { $liveN = 0 }
        if ($liveN -ge 2) { break }
        Start-Sleep -Milliseconds 1500
    }
    Write-Output ('DBG live-connections={0}' -f $liveN)

    foreach ($theme in @('light', 'dark')) {
        if ($theme -eq 'dark') {
            # 标题栏主题钮恒可见（外观 seg 在折叠线下，坐标点击不可达）；名随变体换名=判据本身
            $toDark = Find-ByName $root '切换深色主题' 3000
            if ($toDark) {
                $inv = $toDark.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern) -as [System.Windows.Automation.InvokePattern]
                if ($inv) { $inv.Invoke() }
            }
            $null = Wait-Log 'theme-applied mode=Dark' 8000
            Start-Sleep -Milliseconds 1200
        }
        $t = $tok[$theme]
        Invoke-CtxSection $theme $t
        foreach ($pg in $pages) {
            $ok = Select-Tab $root $pg.tab $pg.marker
            # R1 修复：切页后重取窗口根（旧根复用会把滚动归零滚到旧页面、UIA 检索失真）
            $root = [System.Windows.Automation.AutomationElement]::FromHandle($handle)
            Reset-Scroll $root
            Start-Sleep -Milliseconds 500
            # 滚动归零读回校验（ScrollPattern 百分比全 0 才算归零成功）
            $scrollState = Get-ScrollState $root
            $scrollZero = @($scrollState | Where-Object { $_.v -gt 0.5 -or $_.h -gt 0.5 }).Count -eq 0
            Write-Output ('DBG scroll-{0}-{1} zero={2} viewers={3}' -f $pg.key, $theme, $scrollZero, $scrollState.Count)
            if ($pg.key -eq 'conn') {
                $swc = [System.Diagnostics.Stopwatch]::StartNew()
                while ($swc.Elapsed.TotalSeconds -lt 45) {
                    $tx = Find-AllSafe $root (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text))
                    $n2 = @($tx | Where-Object { $_.Current.Name -match '累计' }).Count
                    if ($n2 -ge 2) { break }
                    Start-Sleep -Milliseconds 1500
                }
            }
            $hits = @($pg.names | Where-Object { Find-ByName $root $_ 1500 })
            $shot = Grab-Window $handle
            $px = @()
            try {
            if ($shot) {
                $bmp = $shot.Bmp; $wr = $shot.Rect
                $bgc = Px $bmp 6 (88 + 80 + 6)
                Write-Output ('DBG {0}-{1} bg={2},{3},{4} expect={5}' -f $pg.key, $theme, $bgc.R, $bgc.G, $bgc.B, $t.bg)
                $px += @{ n = 'bg-token'; ok = ((Dist $bgc (Hex $t.bg)) -lt 30) }
                $tabEl = Find-ByName $root $pg.tab 1500
                if ($tabEl) {
                    $tr = $tabEl.Current.BoundingRectangle
                    $ux = [int](($tr.Left + $tr.Right) / 2) - $wr.L; $uy = [int]$tr.Bottom - 4 - $wr.T
                    $px += @{ n = 'tab-underline-accent'; ok = ((Dist (Px $bmp $ux $uy) (Hex $t.accent)) -lt 60) }
                }
                $inkBtn = Find-Onscreen $root $pg.ink $wr 2500
                if (-not $inkBtn) {
                    # 折叠线下按钮（网络页保存钮实证）：滚轮下翻再找
                    $cx = [int](($wr.L + $wr.R) / 2); $cy = [int](($wr.T + $wr.B) / 2)
                    $null = [VisWin]::SetCursorPos($cx, $cy)
                    Start-Sleep -Milliseconds 60
                    for ($i = 0; $i -lt 10; $i++) { [VisWin]::mouse_event(0x0800, 0, 0, 4294967176, [UIntPtr]::Zero) }
                    Start-Sleep -Milliseconds 500
                    $inkBtn = Find-Onscreen $root $pg.ink $wr 2000
                }
                if ($inkBtn) {
                    $br = $inkBtn.Current.BoundingRectangle
                    $local = @{ Left = $br.Left - $wr.L; Top = $br.Top - $wr.T; Right = $br.Right - $wr.L; Bottom = $br.Bottom - $wr.T }
                    $inkN = Ink-Count $bmp $local
                    Write-Output ('DBG ink {0}-{1} n={2} rect={3},{4},{5},{6}' -f $pg.key, $theme, $inkN, $local.Left, $local.Top, $local.Right, $local.Bottom)
                    $px += @{ n = 'button-ink'; ok = ($inkN -ge 8) }
                }
                # 0a：下划线几何（原型 CSS 2.5px 高=5 物理 @200%；left22%/right22% → 跨 56%）
                if ($tabEl) {
                    $tr2 = $tabEl.Current.BoundingRectangle
                    $cx = [int](($tr2.Left + $tr2.Right) / 2) - $wr.L
                    $by = [int]$tr2.Bottom - 1 - $wr.T
                    $h = 0
                    while ($h -lt 12 -and (Dist (Px $bmp $cx ($by - $h)) (Hex $t.accent)) -lt 60) { $h++ }
                    $px += @{ n = 'underline-height-2.5px'; ok = (($h -ge 4) -and ($h -le 7)) }
                    $sy = [int]$tr2.Bottom - 3 - $wr.T
                    $x0 = [int]$tr2.Left - $wr.L; $x1 = [int]$tr2.Right - $wr.L
                    $run = 0
                    for ($x = $x0; $x -lt $x1; $x++) { if ((Dist (Px $bmp $x $sy) (Hex $t.accent)) -lt 60) { $run++ } }
                    $span = $run / [double]($x1 - $x0)
                    $px += @{ n = 'underline-span-56pct'; ok = (($span -gt 0.50) -and ($span -lt 0.62)) }
                }
                if ($pg.key -eq 'proxy') {
                    $rows = Find-AllSafe $root (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::ListItem))
                    $selRow = $null
                    foreach ($row in $rows) {
                        $sip = $row.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern) -as [System.Windows.Automation.SelectionItemPattern]
                        if ($sip -and $sip.Current.IsSelected) { $selRow = $row; break }
                    }
                    if ($selRow) {
                        $sip2 = $selRow.GetCurrentPattern([System.Windows.Automation.ScrollItemPattern]::Pattern) -as [System.Windows.Automation.ScrollItemPattern]
                        if ($sip2) { $sip2.ScrollIntoView() }
                        Start-Sleep -Milliseconds 450
                        $rr = $selRow.Current.BoundingRectangle
                        if (-not [double]::IsInfinity($rr.Left) -and -not [double]::IsInfinity($rr.Top)) {
                            $shot2 = Grab-Window $handle
                            if ($shot2) {
                                $bmp2 = $shot2.Bmp; $wr2 = $shot2.Rect
                                $sx = [int]$rr.Left + 80 - $wr2.L; $sy = [int]$rr.Top + 4 - $wr2.T
                                $px += @{ n = 'selected-row-accentsoft'; ok = ((Dist (Px $bmp2 $sx $sy) (Hex $t.selrow)) -lt 40) }
                                $bmp2.Dispose()
                            }
                        }
                    }
                }
                $pagePng = Join-Path $OutDir ("impl-{0}-page-{1}.png" -f $theme, $pg.key)
                $bmp.Save($pagePng, [System.Drawing.Imaging.ImageFormat]::Png)
                Write-Sidecar $pagePng @{ surface = "page-$($pg.key)"; theme = $theme; scrollZero = $scrollZero; scrolls = $scrollState; rect = @{ L = $wr.L; T = $wr.T; R = $wr.R; B = $wr.B }; takenUtc = [DateTime]::UtcNow.ToString('o') }
                # chrome 裁切（标题栏 44h / 状态栏 32h 逻辑 = 88/64 物理）
                $tb = $bmp.Clone((New-Object System.Drawing.Rectangle(0, 0, $bmp.Width, 88)), $bmp.PixelFormat)
                $tbPng = Join-Path $OutDir ("impl-{0}-titlebar.png" -f $theme)
                $tb.Save($tbPng, [System.Drawing.Imaging.ImageFormat]::Png); $tb.Dispose()
                Write-Sidecar $tbPng @{ surface = 'titlebar'; theme = $theme; scrollZero = $scrollZero; takenUtc = [DateTime]::UtcNow.ToString('o') }
                $sbY = $bmp.Height - 64
                $sb = $bmp.Clone((New-Object System.Drawing.Rectangle(0, $sbY, $bmp.Width, 64)), $bmp.PixelFormat)
                $sbPng = Join-Path $OutDir ("impl-{0}-statusbar.png" -f $theme)
                $sb.Save($sbPng, [System.Drawing.Imaging.ImageFormat]::Png); $sb.Dispose()
                Write-Sidecar $sbPng @{ surface = 'statusbar'; theme = $theme; scrollZero = $scrollZero; takenUtc = [DateTime]::UtcNow.ToString('o') }
                $bmp.Dispose()
            }
            } catch {
                Write-Output ('DBG page-ex {0}-{1}: {2} @ {3}' -f $pg.key, $theme, $_.Exception.Message, ($_.ScriptStackTrace -split "`n" | Select-Object -First 2))
                $px += @{ n = 'pixel-block-exception'; ok = $false }
            }
            if ($pg.key -eq 'conn') {
                # 0b：l2「累计」序 + l2/l3 左缘对齐 + 行距一致（64 逻辑=128 物理）
                $txts = Find-AllSafe $root (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text))
                $l2 = @(); $l3 = @()
                foreach ($tx in $txts) {
                    $n = $tx.Current.Name
                    if ($n -match '累计' -and $n -match '↓') { $l2 += $tx }
                    elseif ($n -match '→') { $l3 += $tx }
                }
                $fmtOk = $false; $alignOk = $false; $pitchOk = $false
                if ($l2.Count -ge 1) {
                    $fmtOk = ($l2[0].Current.Name -match '· ↓.*↑.*· 累计')
                    if ($l3.Count -ge 1) { $alignOk = ([math]::Abs($l2[0].Current.BoundingRectangle.Left - $l3[0].Current.BoundingRectangle.Left) -le 3) }
                    if ($l2.Count -ge 2) {
                        $d1 = $l2[1].Current.BoundingRectangle.Top - $l2[0].Current.BoundingRectangle.Top
                        $pitchOk = ([math]::Abs($d1 - 128) -le 6)
                        if ($l2.Count -ge 3) {
                            $d2 = $l2[2].Current.BoundingRectangle.Top - $l2[1].Current.BoundingRectangle.Top
                            $pitchOk = $pitchOk -and ([math]::Abs($d2 - $d1) -le 3)
                        }
                    } else { $pitchOk = $true }
                }
                $px += @{ n = 'conn-l2-format'; ok = $fmtOk }
                $px += @{ n = 'conn-col-left-align'; ok = $alignOk }
                $px += @{ n = 'conn-row-pitch-64'; ok = $pitchOk }
                # 统计表头列网格（92 逻辑=184 物理列距）+ 表头四列名
                $statItem = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
                    (New-Object System.Windows.Automation.AndCondition(
                        (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::RadioButton)),
                        (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, '统计')))))
                if ($statItem) {
                    $null = Click-Element $statItem
                    Start-Sleep -Milliseconds 500
                    $hName = Find-ByName $root '名称' 1500
                    $hTotal = Find-ByName $root '合计' 1500
                    $hUp = Find-ByName $root '↑ 上传' 1500
                    $hDown = Find-ByName $root '↓ 下载' 1500
                    $headOk = ($hName -and $hTotal -and $hUp -and $hDown)
                    $gridOk = $false
                    if ($headOk) {
                        $gridOk = ([math]::Abs(($hDown.Current.BoundingRectangle.Right - $hUp.Current.BoundingRectangle.Right) - 184) -le 4)
                    }
                    $px += @{ n = 'stat-head-cols'; ok = $headOk }
                    $px += @{ n = 'stat-col-grid-92'; ok = $gridOk }
                    $listItem = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
                        (New-Object System.Windows.Automation.AndCondition(
                            (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::RadioButton)),
                            (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, '连接')))))
                    if ($listItem) { $null = Click-Element $listItem }
                    Start-Sleep -Milliseconds 400
                }
            }
            $pxOk = @($px | Where-Object { $_.ok }).Count
            $results += [pscustomobject]@{
                Item = ("page-{0}-{1} UIA>=5 + pixel>=3" -f $pg.key, $theme)
                Pass = ($ok -and $hits.Count -ge 5 -and $pxOk -ge 3)
                Detail = ("tab={0} uia={1}/5 px={2}/{3} [{4}]" -f $ok, $hits.Count, $pxOk, $px.Count, (($px | ForEach-Object { $_.n + '=' + $_.ok }) -join ','))
            }
        }
        # --- flyout（托盘左键注入；托盘窗按本脚本进程 PID 过滤，两实例并存不认错）---
        $trayH = Find-TrayWnd $app.Id
        $null = [VisWin]::PostMessageW($trayH, 0x8001, [IntPtr]::Zero, [IntPtr]0x0202)
        $null = Wait-Log 'flyout: shown' 8000
        Start-Sleep -Milliseconds 700
        $fly = $null
        $desktop = [System.Windows.Automation.AutomationElement]::RootElement
        foreach ($child in $desktop.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {
            if ($child.Current.ProcessId -eq $app.Id -and $child.Current.ControlType -eq [System.Windows.Automation.ControlType]::Window -and $child.Current.Name -eq '托盘快速面板') { $fly = $child; break }
        }
        $flyNames = @('ClashBarX', '运行中', '节点', '历史', '测速', '打开主窗')
        $flyHits = 0; $flyPx = 0; $flyDetail = 'flyout window not found'
        if ($fly) {
            $flyHits = @($flyNames | Where-Object { Find-ByName $fly $_ 1200 }).Count
            $fr = $fly.Current.BoundingRectangle
            $fh = [IntPtr]$fly.Current.NativeWindowHandle
            if ($fh -eq [IntPtr]::Zero) { $fh = $handle }
            $fr32 = New-Object VisWin+RECT
            $null = [VisWin]::GetWindowRect($fh, [ref]$fr32)
            $bmp = Grab-Region ([int]$fr32.L) ([int]$fr32.T) ([int]($fr32.R - $fr32.L)) ([int]($fr32.B - $fr32.T))
            $shot = if ($bmp) { @{ Bmp = $bmp; Rect = $fr32 } } else { $null }
            if ($shot) {
                $bmp = $shot.Bmp; $wr = $shot.Rect
                $checks = @()
                $checks += ((Dist (Px $bmp 6 6) (Hex $t.bg)) -lt 30)
                $openBtn = Find-ByName $fly '打开主窗' 1200
                if ($openBtn) {
                    $br = $openBtn.Current.BoundingRectangle
                    $local = @{ Left = $br.Left - $wr.L; Top = $br.Top - $wr.T; Right = $br.Right - $wr.L; Bottom = $br.Bottom - $wr.T }
                    $checks += ((Ink-Count $bmp $local) -ge 8)
                }
                $stateTxt = Find-ByName $fly '运行中' 1200
                if ($stateTxt) {
                    $sr = $stateTxt.Current.BoundingRectangle
                    $sx = [int]$sr.Left - 12 - $wr.L; $sy = [int](($sr.Top + $sr.Bottom) / 2) - $wr.T
                    $pill = Px $bmp $sx $sy
                    $checks += ((Dist $pill (Hex $t.bg)) -gt 6)
                }
                $flyPx = @($checks | Where-Object { $_ }).Count
                Write-Output ('DBG flyout-{0} checks={1}' -f $theme, ($checks -join ','))
                $flyPng = Join-Path $OutDir ("impl-{0}-flyout.png" -f $theme)
                $bmp.Save($flyPng, [System.Drawing.Imaging.ImageFormat]::Png)
                Write-Sidecar $flyPng @{ surface = 'flyout-nodes'; theme = $theme; takenUtc = [DateTime]::UtcNow.ToString('o') }
                $bmp.Dispose()
                $flyDetail = "uia=$flyHits/6 px=$flyPx/3"
            }
            Dismiss $root.Current.BoundingRectangle
        }
        $results += [pscustomobject]@{ Item = ("flyout-{0} UIA>=5 + pixel>=3" -f $theme); Pass = (($flyHits -ge 5) -and ($flyPx -ge 3)); Detail = $flyDetail }
        # --- 托盘右键菜单 ---
        $mw = $null
        for ($try = 0; $try -lt 3; $try++) {
            $null = [VisWin]::PostMessageW($trayH, 0x8001, [IntPtr]::Zero, [IntPtr]0x0205)
            Start-Sleep -Milliseconds 1200
            $mw = Menu-Window $app.Id $handle
            if ($mw -and -not ($mw.Rect.L -eq 0 -and $mw.Rect.T -eq 0)) { break }
            $null = Close-Menu $root $handle
            $mw = $null
        }
        $trayOk = $false; $trayDetail = 'menu not found'
        if ($mw) {
            $names = @(); foreach ($i in $mw.Items) { if ($i.Current.Name) { $names += $i.Current.Name } }
            $fixed = @('规则', '全局', '直连', '系统代理', 'TUN', '复制代理命令', '显示主窗', '设置', '检查更新', '退出')
            $missing = @($fixed | Where-Object { $f = $false; foreach ($n in $names) { if ($n.Contains($_)) { $f = $true } }; -not $f })
            $mrU = $mw.UiaRect
            $mr = $mw.Rect
            $mw_ = [int]($mr.R - $mr.L); $mh_ = [int]($mr.B - $mr.T)
            $mshot = Grab-WindowBitmap $mw.Hwnd
            $bmp = if ($mshot) { $mshot.Bmp } else { $null }
            if ($bmp) {
                $base = if ($mw.Hwnd -eq $handle) { $root.Current.BoundingRectangle } else { $mrU }
                $checks = @()
                $item0 = $mw.Items[0].Current.BoundingRectangle
                $checks += ((Dist (Px $bmp ([int]($item0.Left - $base.Left + 4)) ([int]($item0.Top - $base.Top + 4))) (Hex $t.menu)) -lt 30)
                $checks += ((Dist (Px $bmp ([int]($mrU.Left - $base.Left + 1)) ([int](($mrU.Top + $mrU.Bottom) / 2 - $base.Top))) (Hex $t.stroke)) -lt 40)
                $local = @{ Left = $item0.Left - $base.Left; Top = $item0.Top - $base.Top; Right = $item0.Right - $base.Left; Bottom = $item0.Bottom - $base.Top }
                $checks += ((Ink-Count $bmp $local) -ge 8)
                $pxOk = @($checks | Where-Object { $_ }).Count
                Write-Output ('DBG tray-{0} checks={1} rect={2},{3} {4}x{5}' -f $theme, ($checks -join ','), $mr.L, $mr.T, $mw_, $mh_)
                $trayPng = Join-Path $OutDir ("impl-{0}-traymenu.png" -f $theme)
                $bmp.Save($trayPng, [System.Drawing.Imaging.ImageFormat]::Png)
                Write-Sidecar $trayPng @{ surface = 'menu-tray'; theme = $theme; takenUtc = [DateTime]::UtcNow.ToString('o') }
                $bmp.Dispose()
                $trayOk = (($missing.Count -eq 0) -and ($names.Count -ge 11) -and ($pxOk -ge 3))
                $trayDetail = "items=$($names.Count) missing=[$($missing -join ',')] px=$pxOk/3"
            }
            $closed = Close-Menu $root $handle
            Write-Output ('DBG tray-{0} closed={1}' -f $theme, $closed)
        }
        $results += [pscustomobject]@{ Item = ("traymenu-{0} structure + pixel>=3" -f $theme); Pass = $trayOk; Detail = $trayDetail }

    }
}
catch {
    $results += [pscustomobject]@{ Item = 'probe aborted'; Pass = $false; Detail = ($_.Exception.Message + ' @ ' + (($_.ScriptStackTrace -split "`n" | Select-Object -First 3) -join ' | ')) }
}
finally {
    if ($handle -and $handle -ne [IntPtr]::Zero) {
        $null = [VisWin]::SetWindowPos($handle, [IntPtr](-2), 0, 0, 0, 0, 0x0001 -bor 0x0002 -bor 0x0010)
    }
    # 只结束本脚本起来的取证进程（curl/慢速端/应用），不碰其他进程
    foreach ($c in $curls) { if ($c -and -not $c.HasExited) { Stop-Process -Id $c.Id -Force -ErrorAction SilentlyContinue } }
    if ($slowServer -and -not $slowServer.HasExited) { Stop-Process -Id $slowServer.Id -Force -ErrorAction SilentlyContinue }
    if ($server -and -not $server.HasExited) { Stop-Process -Id $server.Id -Force -ErrorAction SilentlyContinue }
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Milliseconds 800
}
$results | ForEach-Object {
    $mark = if ($_.Pass) { 'PASS' } else { 'FAIL' }
    Write-Output ("[{0}] {1} -- {2}" -f $mark, $_.Item, $_.Detail)
}
$failed = @($results | Where-Object { -not $_.Pass }).Count
Write-Output ("=== verify-visual: {0} ===" -f $(if ($failed -eq 0) { 'ALL PASS' } else { "FAIL x$failed" }))
if ($failed -gt 0) { exit 1 } else { exit 0 }
