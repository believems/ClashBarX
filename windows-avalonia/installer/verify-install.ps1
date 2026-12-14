# ClashBarX Avalonia 安装器全链验证（T1）：sha256 完整性→干净目录安装（含快捷方式/注册表）→启动→托盘→
# 卸载（杀运行实例＋保用户数据＋清快捷方式/注册表）→非默认路径→同版升级覆盖（文件替换＋数据保留）→
# ＋安装版/绿色版并存（同数据根互斥：先退一个再启另一个）＋portable 无嵌套校验＋末尾清理。
# 用法：powershell -File verify-install.ps1 -SetupExe <setup.exe> -PortableZip <portable.zip> [-WorkRoot <temp>]
#       setup/portable 需带同名 .sha256 侧车文件（build 脚本/CI 产出），缺失或失配即 FAIL。
# 红线：只用临时目录与取证数据根（CLASHBARX_DATA_ROOT），不碰 BOSS 正式数据、不切系统代理、不开 TUN。
#       快捷方式/注册表为安装真实落点（用户开始菜单/桌面/HKCU 卸载键），每段卸载后即清理，脚本末尾兜底。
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

# Inno 卸载注册表键（用户级安装→HKCU；键名=AppId+_is1，对 clashbarx.iss [Setup] AppId）
$uninstallKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{D4E7A1B2-3C5F-4A8E-9B2D-6F1A8C3E5B7D}_is1"
# 快捷方式真实落点（Inno 用户级：{userprograms} 组目录 + {userdesktop} 桌面）
$groupDir = Join-Path ([Environment]::GetFolderPath("Programs")) "ClashBarX"
$groupLnk = Join-Path $groupDir "ClashBarX.lnk"
$groupUninsLnk = Join-Path $groupDir "卸载 ClashBarX.lnk"
$desktopLnk = Join-Path ([Environment]::GetFolderPath("Desktop")) "ClashBarX.lnk"

# --- 0 SHA256 完整性（T1 P0：二进制损坏/篡改不得 ALL PASS 假绿；.sha256 缺失亦 FAIL）---
function Test-ArtifactSha256([string]$file) {
    $shaFile = "$file.sha256"
    if (-not (Test-Path $shaFile)) { Write-Host "  (missing sidecar $shaFile)"; return $false }
    $expected = ((Get-Content $shaFile -Raw).Trim() -split "\s+")[0]
    $actual = (Get-FileHash $file -Algorithm SHA256).Hash
    if ($expected -ne $actual) { Write-Host "  (expected=$expected actual=$actual)" }
    return $expected -eq $actual
}
Check "sha256-setup" (Test-ArtifactSha256 $SetupExe)
Check "sha256-portable" (Test-ArtifactSha256 $PortableZip)

# --- 1 干净目录默认路径安装（用户级 silent；不带 /NOICONS——默认场景须产快捷方式并校验） ---
$installDir = Join-Path $WorkRoot "install-default"
$p = Start-Process -FilePath $SetupExe -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /DIR=`"$installDir`"" -Wait -PassThru
Check "install-default-exit0" ($p.ExitCode -eq 0)
Check "install-default-exe" (Test-Path (Join-Path $installDir "ClashBarX.Avalonia.exe"))
Check "install-default-no-pdb" (-not (Get-ChildItem $installDir -Recurse -Filter "*.pdb" -ErrorAction SilentlyContinue))
# [Icons]/[Tasks] 落点：开始菜单组（主程序＋卸载）＋桌面（desktopicon 任务默认勾选）
Check "install-default-group-lnk" (Test-Path $groupLnk)
Check "install-default-group-uninstall-lnk" (Test-Path $groupUninsLnk)
Check "install-default-desktop-lnk" (Test-Path $desktopLnk)
$sh = New-Object -ComObject WScript.Shell
$lnkTarget = $sh.CreateShortcut($groupLnk).TargetPath
Check "install-default-group-lnk-target" ($lnkTarget -eq (Join-Path $installDir "ClashBarX.Avalonia.exe"))
# 注册表卸载入口（T1 P1）：HKCU 键存在＋DisplayName
$reg = Get-ItemProperty $uninstallKey -ErrorAction SilentlyContinue
Check "registry-uninstall-entry" ($null -ne $reg)
Check "registry-uninstall-displayname" ($reg.DisplayName -eq "ClashBarX")

# --- 2 启动→进程/托盘就绪 ---
$env:CLASHBARX_DATA_ROOT = $dataRoot
$proc = Start-Process -FilePath (Join-Path $installDir "ClashBarX.Avalonia.exe") -PassThru
Start-Sleep -Seconds 4
Check "launch-alive" (-not $proc.HasExited)
Check "single-instance-data-root" ((Get-Process ClashBarX.Avalonia -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$installDir*" } | Measure-Object).Count -eq 1)
Stop-VerifyInstances

# --- 3 卸载（保用户数据；先启动实例——[UninstallRun] CloseApp 须按安装目录路径杀掉它，否则 exe 被锁卸不净） ---
$env:CLASHBARX_DATA_ROOT = $dataRoot
$procU = Start-Process -FilePath (Join-Path $installDir "ClashBarX.Avalonia.exe") -PassThru
Start-Sleep -Seconds 4
$unins = Join-Path $installDir "unins000.exe"
Check "uninstall-exe-present" (Test-Path $unins)
if (Test-Path $unins) {
    $u = Start-Process -FilePath $unins -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART" -Wait -PassThru
    Check "uninstall-exit0" ($u.ExitCode -eq 0)
    Check "uninstall-kills-running-instance" ($procU.HasExited)
    Check "uninstall-app-removed" (-not (Test-Path (Join-Path $installDir "ClashBarX.Avalonia.exe")))
    Check "uninstall-data-kept" (Test-Path $dataRoot)
    Check "uninstall-shortcuts-removed" (-not (Test-Path $groupLnk) -and -not (Test-Path $groupUninsLnk) -and -not (Test-Path $desktopLnk))
    Check "uninstall-registry-removed" ($null -eq (Get-ItemProperty $uninstallKey -ErrorAction SilentlyContinue))
}
if (-not $procU.HasExited) { Stop-Process -Id $procU.Id -Force -ErrorAction SilentlyContinue }

# --- 4 非默认路径安装（保持 /NOICONS：快捷方式落点已由默认场景校验） ---
$altDir = Join-Path $WorkRoot "alt-path\ClashBarX-alt"
$p2 = Start-Process -FilePath $SetupExe -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /DIR=`"$altDir`" /NOICONS" -Wait -PassThru
Check "install-altpath-exit0" ($p2.ExitCode -eq 0)
Check "install-altpath-exe" (Test-Path (Join-Path $altDir "ClashBarX.Avalonia.exe"))
# 卸载键 InstallLocation 指向新安装目录（同 AppId 换目录=迁移升级）
$regAlt = Get-ItemProperty $uninstallKey -ErrorAction SilentlyContinue
Check "install-altpath-registry-location" (($regAlt.InstallLocation -as [string]).TrimEnd("\") -eq $altDir.TrimEnd("\"))
Stop-VerifyInstances

# --- 5 同版升级覆盖安装（T1 P1：setup 装两次——文件替换＋用户数据保留） ---
# 预置用户数据标记，删掉已装 exe 模拟残缺安装；二次安装须还原文件且不动数据
$upgradeMarker = Join-Path $dataRoot "upgrade-marker.txt"
Set-Content -Path $upgradeMarker -Value "keep" -Encoding ASCII
Remove-Item (Join-Path $altDir "ClashBarX.Avalonia.exe") -Force -ErrorAction SilentlyContinue
$p3 = Start-Process -FilePath $SetupExe -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /DIR=`"$altDir`" /NOICONS" -Wait -PassThru
Check "upgrade-reinstall-exit0" ($p3.ExitCode -eq 0)
Check "upgrade-file-restored" (Test-Path (Join-Path $altDir "ClashBarX.Avalonia.exe"))
Check "upgrade-user-data-kept" (Test-Path $upgradeMarker)
$regUp = Get-ItemProperty $uninstallKey -ErrorAction SilentlyContinue
Check "upgrade-uninstall-entry-intact" ($null -ne $regUp)
Stop-VerifyInstances

# --- 6 绿色版解压到独立目录＋无嵌套子目录（exe 应在解压根）＋与安装版并存（同数据根互斥：先退一个再启另一个） ---
$portDir = Join-Path $WorkRoot "portable"
Expand-Archive -Path $PortableZip -DestinationPath $portDir -Force
Check "portable-exe" (Test-Path (Join-Path $portDir "ClashBarX.Avalonia.exe"))
# T1 P2：portable zip 不得嵌套子目录（exe 在根、全树仅此一份——嵌套会出现第二份或根缺失）
$exeCount = @(Get-ChildItem $portDir -Recurse -Filter "ClashBarX.Avalonia.exe")
Check "portable-zip-flat-no-nesting" ((Test-Path (Join-Path $portDir "ClashBarX.Avalonia.exe")) -and ($exeCount.Count -eq 1))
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

# --- 7 清理：卸载 alt 安装（否则 HKCU 卸载键残留指向临时目录，污染后续正式安装的升级判定） ---
$uninsAlt = Join-Path $altDir "unins000.exe"
if (Test-Path $uninsAlt) {
    $u2 = Start-Process -FilePath $uninsAlt -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART" -Wait -PassThru
    Check "cleanup-uninstall-alt-exit0" ($u2.ExitCode -eq 0)
    Check "cleanup-uninstall-alt-registry-removed" ($null -eq (Get-ItemProperty $uninstallKey -ErrorAction SilentlyContinue))
}

Write-Host ""
Write-Host "=== verify-install: PASS=$($pass.Count) FAIL=$($fail.Count) ==="
if ($fail.Count) { $fail | ForEach-Object { Write-Host "  FAILED: $_" }; exit 1 }
Write-Host "ALL PASS"