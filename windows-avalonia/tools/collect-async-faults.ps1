# IL3HVE H5 取证采集：ForensicMode 门内强制抛点 → 全局钩子兜底证据 + A 组失败反馈证据。
# 红线：只用临时目录与取证数据根（CLASHBARX_DATA_ROOT），不碰 BOSS 正式数据、不切系统代理、不开 TUN；
# 不结束任何非取证进程（只等自己启动的取证进程退出）。
param(
    [string]$Faults = "hook-post,hook-sink,hook-post-ui",
    [string]$Exe = "",
    [int]$TimeoutSec = 180,
    [string]$EvidenceDir = "",
    [string]$DataRoot = ""   # 复用已物化的取证 fixture 根（空＝新建空根）
)

$ErrorActionPreference = "Stop"
$runRoot = Join-Path $env:TEMP ("cbx-async-" + [guid]::NewGuid().ToString("N"))
if ($DataRoot) { $dataRoot = (Resolve-Path $DataRoot).Path }
else { $dataRoot = Join-Path $runRoot "data" }
$dumpDir = Join-Path $runRoot "dump"
New-Item -ItemType Directory -Force -Path $dataRoot, $dumpDir | Out-Null

if (-not $Exe) {
    $Exe = Join-Path $PSScriptRoot "..\src\ClashBarX.Avalonia\bin\Debug\net8.0\ClashBarX.Avalonia.exe"
}
$Exe = (Resolve-Path $Exe).Path
if (-not $EvidenceDir) { $EvidenceDir = Join-Path $runRoot "evidence" }
New-Item -ItemType Directory -Force -Path $EvidenceDir | Out-Null

Write-Host "[async-fault] exe=$Exe"
Write-Host "[async-fault] dataRoot=$dataRoot faults=$Faults"

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $Exe
$psi.UseShellExecute = $false
$psi.WorkingDirectory = (Split-Path $Exe)
$psi.EnvironmentVariables['CLASHBARX_DATA_ROOT'] = $dataRoot
$psi.EnvironmentVariables['CLASHBARX_VISUAL_DUMP'] = $dumpDir
$psi.EnvironmentVariables['CLASHBARX_ASYNC_FAULT'] = $Faults
$proc = [System.Diagnostics.Process]::Start($psi)
$exited = $proc.WaitForExit($TimeoutSec * 1000)
if (-not $exited) {
    Write-Host "[async-fault] TIMEOUT ${TimeoutSec}s -> kill forensic pid $($proc.Id)"
    $proc.Kill()
    $proc.WaitForExit(10000) | Out-Null
}
$code = $proc.ExitCode
Write-Host "[async-fault] app exited code=$code exited=$exited pid=$($proc.Id)"

$fatalLog = Join-Path $dataRoot "logs\shell-fatal.log"
$wlanLog = Join-Path $dataRoot "wlan-diag.log"
foreach ($pair in @(@($fatalLog, "shell-fatal.log"), @($wlanLog, "wlan-diag.log"))) {
    if (Test-Path $pair[0]) {
        Copy-Item $pair[0] (Join-Path $EvidenceDir $pair[1]) -Force
        Write-Host "[async-fault] ---- $($pair[1]) ----"
        Get-Content $pair[0] | ForEach-Object { Write-Host $_ }
    }
    else {
        Write-Host "[async-fault] $($pair[1]) absent"
    }
}

# 判据：钩子兜底证据（FATAL Dispatcher）+ ①层同步转写 catch 留痕 + ②层 Post lambda catch 留痕
$verdict = @()
if (Test-Path $fatalLog) {
    $text = Get-Content $fatalLog -Raw
    $verdict += "hook-fatal=" + ($text -match "FATAL Dispatcher")
    $verdict += "layer1-sync-catch=" + ($text -match "ui-sink failed \(ui source\)")
    $verdict += "layer2-post-catch=" + ($text -match "ui-sink failed \(posted\)")
    $verdict += "app-survived=" + ($exited -and $code -eq 0)
}
$verdict -join " " | Write-Host
$verdict -join " " | Set-Content (Join-Path $EvidenceDir "verdict.txt") -Encoding UTF8
Write-Host "[async-fault] evidence=$EvidenceDir"
