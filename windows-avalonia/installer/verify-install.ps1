# ClashBarX Avalonia 安装器全链验证（T1）：干净目录安装→启动→托盘→卸载（保用户数据）
# ＋一次非默认路径安装＋安装版/绿色版并存（同数据根互斥：先退一个再启另一个）。
# 用法：powershell -File verify-install.ps1 -SetupExe <setup.exe> -PortableZip <portable.zip> [-WorkRoot <temp>]
# 红线：只用临时目录与取证数据根（CLASHBARX_DATA_ROOT），不碰 BOSS 正式数据、不切系统代理、不开 TUN。
param(
    [Parameter(Mandatory = $true)][string]$SetupExe,
    [Parameter(Mandatory = $true)][string]$PortableZip,
    [string]$WorkRoot = ""
)
$ErrorActionPreference = "Stop"
if (-not $WorkRoot) { $WorkRoot = Join-Path $env:TEMP "cbx-install-verify" }
if (Test-Path $WorkRoot) { Remove-Item $WorkRoot -Recurse -Force }
New-Item -ItemType Directory -Force -Path $WorkRoot | Out-Null
$pass = @(); $fail = @()
function Check([string]$name, [bool]$ok) {
    if ($ok) { $script:pass += $name; Write-Host "PASS  $name" } else { $script:fail += $name; Write-Host "FAIL  $name" }
}
function Stop-VerifyInstances {
    Get-Process ClashBarX.Avalonia -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -like "$WorkRoot*" } |
        ForEach-Object { Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Milliseconds 600
}

# 取证数据根（fixture）：安装版与绿色版共用，验证同数据根互斥
$dataRoot = Join-Path $WorkRoot "data"
New-Item -ItemType Directory -Force -Path $dataRoot | Out-Null
$env:CLASHBARX_DATA_ROOT = $dataRoot

# --- 1 干净目录默认路径安装（用户级 silent） ---
$installDir = Join-Path $WorkRoot "install-default"
$p = Start-Process -FilePath $SetupExe -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /DIR=`"$installDir`" /NOICONS" -Wait -PassThru
Check "install-default-exit0" ($p.ExitCode -eq 0)
Check "install-default-exe" (Test-Path (Join-Path $installDir "ClashBarX.Avalonia.exe"))
Check "install-default-no-pdb" (-not (Get-ChildItem $installDir -Recurse -Filter "*.pdb" -ErrorAction SilentlyContinue))

# --- 2 启动→进程/托盘就绪 ---
$env:CLASHBARX_DATA_ROOT = $dataRoot
$proc = Start-Process -FilePath (Join-Path $installDir "ClashBarX.Avalonia.exe") -PassThru
Start-Sleep -Seconds 4
Check "launch-alive" (-not $proc.HasExited)
Check "single-instance-data-root" ((Get-Process ClashBarX.Avalonia -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$installDir*" } | Measure-Object).Count -eq 1)
Stop-VerifyInstances

# --- 3 卸载（保留用户数据目录） ---
$unins = Join-Path $installDir "unins000.exe"
Check "uninstall-exe-present" (Test-Path $unins)
if (Test-Path $unins) {
    $u = Start-Process -FilePath $unins -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART" -Wait -PassThru
    Check "uninstall-exit0" ($u.ExitCode -eq 0)
    Check "uninstall-app-removed" (-not (Test-Path (Join-Path $installDir "ClashBarX.Avalonia.exe")))
    Check "uninstall-data-kept" (Test-Path $dataRoot)
}

# --- 4 非默认路径安装 ---
$altDir = Join-Path $WorkRoot "alt-path\ClashBarX-alt"
$p2 = Start-Process -FilePath $SetupExe -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /DIR=`"$altDir`" /NOICONS" -Wait -PassThru
Check "install-altpath-exit0" ($p2.ExitCode -eq 0)
Check "install-altpath-exe" (Test-Path (Join-Path $altDir "ClashBarX.Avalonia.exe"))
Stop-VerifyInstances

# --- 5 绿色版解压到独立目录＋与安装版并存（同数据根互斥：先退一个再启另一个） ---
$portDir = Join-Path $WorkRoot "portable"
Expand-Archive -Path $PortableZip -DestinationPath $portDir -Force
Check "portable-exe" (Test-Path (Join-Path $portDir "ClashBarX.Avalonia.exe"))
# 启安装版（alt）→ 再启绿色版同数据根应互斥退出（第二实例 exit code != 0）
$env:CLASHBARX_DATA_ROOT = $dataRoot
$a = Start-Process -FilePath (Join-Path $altDir "ClashBarX.Avalonia.exe") -PassThru
Start-Sleep -Seconds 3
$b = Start-Process -FilePath (Join-Path $portDir "ClashBarX.Avalonia.exe") -PassThru
Start-Sleep -Seconds 3
Check "coexist-second-instance-mutex" ($b.HasExited)
Stop-VerifyInstances
# 先退安装版再启绿色版应正常
$c = Start-Process -FilePath (Join-Path $portDir "ClashBarX.Avalonia.exe") -PassThru
Start-Sleep -Seconds 4
Check "portable-launch-after-exit" (-not $c.HasExited)
Stop-VerifyInstances

Write-Host ""
Write-Host "=== verify-install: PASS=$($pass.Count) FAIL=$($fail.Count) ==="
if ($fail.Count) { $fail | ForEach-Object { Write-Host "  FAILED: $_" }; exit 1 }
Write-Host "ALL PASS"