# 判据⑤/⑥ 统一测量口径：冷启动（进程 spawn → 主窗口句柄可见，多轮取中位）+ 常驻工作集（稳定 60s）
# 用法: .\measure-coldstart.ps1 -ExePath <exe> [-Rounds 7] [-SettleSeconds 60] [-Tag name]
param(
    [Parameter(Mandatory = $true)][string]$ExePath,
    [int]$Rounds = 7,
    [int]$SettleSeconds = 60,
    [string]$Tag = "app"
)

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Win32Vis {
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
}
"@

function Get-VisibleWindowMs([string]$exe) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $proc = Start-Process -FilePath $exe -PassThru
    $handle = [IntPtr]::Zero
    try {
        while ($sw.Elapsed.TotalSeconds -lt 30) {
            $proc.Refresh()
            if ($proc.MainWindowHandle -ne 0 -and [Win32Vis]::IsWindowVisible($proc.MainWindowHandle)) {
                $handle = $proc.MainWindowHandle
                break
            }
            Start-Sleep -Milliseconds 10
        }
    } finally { }
    $ms = $sw.Elapsed.TotalMilliseconds
    return [pscustomobject]@{ Ms = $ms; Pid = $proc.Id; Handle = $handle }
}

Write-Host "=== [$Tag] 冷启动 $Rounds 轮（spawn→主窗可见） ==="
$all = @()
for ($i = 1; $i -le $Rounds; $i++) {
    $r = Get-VisibleWindowMs $ExePath
    $all += $r.Ms
    Write-Host ("  round {0}: {1:F0} ms (handle={2})" -f $i, $r.Ms, ($r.Handle -ne [IntPtr]::Zero))
    Stop-Process -Id $r.Pid -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 900
}
$sorted = $all | Sort-Object
$median = $sorted[[int][Math]::Floor($sorted.Count / 2)]
$min = ($sorted | Measure-Object -Minimum).Minimum
$max = ($sorted | Measure-Object -Maximum).Maximum
Write-Host ("  中位 {0:F0} ms / 最小 {1:F0} / 最大 {2:F0}" -f $median, $min, $max)

Write-Host "=== [$Tag] 常驻 $SettleSeconds 秒后内存 ==="
$p = Start-Process -FilePath $ExePath -PassThru
Start-Sleep -Seconds $SettleSeconds
$p.Refresh()
Write-Host ("  WorkingSet {0:F1} MB / PrivateBytes {1:F1} MB" -f ($p.WorkingSet64 / 1MB), ($p.PrivateMemorySize64 / 1MB))
$ws = $p.WorkingSet64 / 1MB
$pb = $p.PrivateMemorySize64 / 1MB
Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue

[pscustomobject]@{ Tag = $Tag; MedianMs = [math]::Round($median, 0); MinMs = [math]::Round($min, 0); MaxMs = [math]::Round($max, 0); WorkingSetMB = [math]::Round($ws, 1); PrivateMB = [math]::Round($pb, 1) } | ConvertTo-Json -Compress
