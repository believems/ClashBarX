# ClashBarX 安装器构建 —— Avalonia + NativeAOT 轨（v1.3.0 起）
# 用法：powershell -File build-installer.ps1 [-Version 1.3.0] [-IsccPath <ISCC.exe 路径>]
# 产出：windows-avalonia/dist/ClashBarX-<版本>-setup.exe（Inno Setup；NativeAOT 单文件，零运行时依赖）
# 以 WPF 轨 windows/installer/build-installer.ps1 为底改造：产物切 windows-avalonia AOT publish；lite 档取消。
param(
    [string]$Version = "",
    [string]$IsccPath = ""
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)  # windows-avalonia/installer -> 仓库根
$projectPath = Join-Path $repoRoot "windows-avalonia\src\ClashBarX.Avalonia\ClashBarX.Avalonia.csproj"
$publishDir = Join-Path $repoRoot "windows-avalonia\src\ClashBarX.Avalonia\bin\Release\net8.0\win-x64\publish"
$distDir = Join-Path $repoRoot "windows-avalonia\dist"
$issPath = Join-Path $PSScriptRoot "clashbarx.iss"

# 版本号读 csproj <Version>（统一 1.3.0 口径）；命令行 -Version 优先
if (-not $Version) {
    $m = [regex]::Match((Get-Content $projectPath -Raw), '<Version>([^<]+)</Version>')
    $Version = if ($m.Success) { $m.Groups[1].Value } else { "1.3.0" }
}

Write-Host "[installer] 发布 NativeAOT 构建（win-x64，单文件零运行时依赖）…"
dotnet publish $projectPath -c Release -r win-x64 -p:PublishAot=true /p:Version=$Version
if ($LASTEXITCODE -ne 0) { throw "dotnet publish 失败" }

# 解析 ISCC：优先参数，其次 PATH，再尝试常见安装位置
if (-not $IsccPath) {
    $command = Get-Command "ISCC.exe" -ErrorAction SilentlyContinue
    if ($command) { $IsccPath = $command.Source }
}
if (-not $IsccPath) {
    $candidates = @(
        "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
        "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
    )
    $IsccPath = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $IsccPath -or -not (Test-Path $IsccPath)) {
    throw "未找到 Inno Setup 编译器（ISCC.exe）。安装 Inno Setup 6 或经 -IsccPath 指定；CI 上用 choco install innosetup。"
}

Write-Host "[installer] Inno Setup 编译（版本 $Version）…"
New-Item -ItemType Directory -Force -Path $distDir | Out-Null
$innoArgs = @("/DVersion=$Version", "/DPublishDir=$publishDir", "/O$distDir", $issPath)
& $IsccPath @innoArgs
if ($LASTEXITCODE -ne 0) { throw "ISCC 编译失败" }

$setupPath = Join-Path $distDir "ClashBarX-$Version-setup.exe"
# sha256 分工（T1 P2）：本地构建产 .sha256 供 verify-install.ps1 端到端校验；
# CI 上 release-both.yml 的 Generate sha256 步独立重算覆盖为准（不信任构建内产物，防脚本异常时假绿）。
$hash = (Get-FileHash $setupPath -Algorithm SHA256).Hash
"$hash  $(Split-Path $setupPath -Leaf)" | Set-Content -Path "$setupPath.sha256" -NoNewline
$size = "{0:N1} MB" -f ((Get-Item $setupPath).Length / 1MB)
Write-Host "[installer] 完成：$setupPath（$size）"
Write-Host "[installer] SHA256：$hash"