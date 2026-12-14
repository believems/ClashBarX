# ClashBarX 绿色便携版构建 —— Avalonia + NativeAOT 轨（v1.3.0 起）
# 用法：powershell -File build-portable.ps1 [-Version 1.3.0] [-DotNet <dotnet.exe>]
# 产出：windows-avalonia/dist/ClashBarX-<版本>-portable-win-x64.zip（NativeAOT 单文件，解压即用、免安装免管理员）
# 以 WPF 轨 windows/installer/build-portable.ps1 为底改造：产物切 windows-avalonia AOT publish；lite 档取消。
param(
    [string]$Version = "",
    [string]$DotNet = ""
)

$ErrorActionPreference = "Stop"

# 开发机 SDK 为用户级便携安装（不在 PATH）——脚本内定位便携 SDK，CI 上 PATH 的 dotnet 直接可用
if (-not $DotNet) {
    $portable = Join-Path $env:LOCALAPPDATA "Microsoft\dotnet\dotnet.exe"
    $DotNet = if (Test-Path $portable) { $portable } else { "dotnet" }
}

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)  # windows-avalonia/installer -> 仓库根
$projectPath = Join-Path $repoRoot "windows-avalonia\src\ClashBarX.Avalonia\ClashBarX.Avalonia.csproj"
$publishDir = Join-Path $repoRoot "windows-avalonia\src\ClashBarX.Avalonia\bin\Release\net8.0\win-x64\publish"
$distDir = Join-Path $repoRoot "windows-avalonia\dist"
$zipPath = Join-Path $distDir "ClashBarX-$Version-portable-win-x64.zip"

if (-not $Version) {
    $m = [regex]::Match((Get-Content $projectPath -Raw), '<Version>([^<]+)</Version>')
    $Version = if ($m.Success) { $m.Groups[1].Value } else { "1.3.0" }
    $zipPath = Join-Path $distDir "ClashBarX-$Version-portable-win-x64.zip"
}

Write-Host "[portable] 发布 NativeAOT 构建（win-x64，单文件零运行时依赖）…"
& $DotNet publish $projectPath -c Release -r win-x64 -p:PublishAot=true /p:Version=$Version
if ($LASTEXITCODE -ne 0) { throw "dotnet publish 失败" }

New-Item -ItemType Directory -Force -Path $distDir | Out-Null
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }

#  staging 剔 pdb 调试符号后打 zip（绿色包不带调试符号）
$staging = Join-Path $env:TEMP "cbx-portable-staging-$Version"
if (Test-Path $staging) { Remove-Item $staging -Recurse -Force }
New-Item -ItemType Directory -Force -Path $staging | Out-Null
Copy-Item -Path (Join-Path $publishDir "*") -Destination $staging -Recurse -Force -Exclude "*.pdb"

Write-Host "[portable] 打包 zip（解压到任意目录即可运行；数据在 %APPDATA%\ClashBarX）…"
Compress-Archive -Path (Join-Path $staging "*") -DestinationPath $zipPath -CompressionLevel Optimal
Remove-Item $staging -Recurse -Force

# sha256 分工（T1 P2）：本地构建产 .sha256 供 verify-install.ps1 端到端校验；
# CI 上 release-both.yml 的 Generate sha256 步独立重算覆盖为准（不信任构建内产物，防脚本异常时假绿）。
$hash = (Get-FileHash $zipPath -Algorithm SHA256).Hash
"$hash  $(Split-Path $zipPath -Leaf)" | Set-Content -Path "$zipPath.sha256" -NoNewline

$size = "{0:N1} MB" -f ((Get-Item $zipPath).Length / 1MB)
Write-Host "[portable] 完成：$zipPath（$size）"
Write-Host "[portable] SHA256：$hash"