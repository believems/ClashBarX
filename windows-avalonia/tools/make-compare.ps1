# 原型无头截图 + 左原型右实现并排图（VISUAL_ALIGN_PLAN §4.2/§4.4）。
# 尺寸取页面自报 data-shot-ready（Windows 现场盒尺寸，不用 macOS 基线当尺子）。
# 通道：Edge 159 的 --dump-dom/--screenshot 在本机静默失效（launcher 立即退出、stdout 不回传），
#       统一走 --remote-debugging-port + CDP（tools/proto-cdp.py）。
# 入库并排图为 1 倍率（逻辑像素）；原始单边图留在 ProtoDir/ImplShotsDir（开发机）。
# 前置：BaseUrl 指向运行中的 save-server.ps1（静态服务 design-mockup）。
param(
    [Parameter(Mandatory = $true)][string]$RepoRoot,
    [Parameter(Mandatory = $true)][string]$ImplShotsDir,
    [Parameter(Mandatory = $true)][string]$ProtoDir,
    [Parameter(Mandatory = $true)][string]$OutDir,
    [Parameter(Mandatory = $true)][string]$BaseUrl,
    [int]$CdpPort = 9333,
    [double]$Scale = 1
)
$ErrorActionPreference = 'Continue'
# 解释器解析：stitch 依赖 PIL；默认 python 缺 PIL 时回退带 PIL 的本地 Python（如 Python312）。
$PyExe = 'python'
& python -I -c "import PIL" 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    $cand = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python312\python.exe'
    if (Test-Path $cand) { $PyExe = $cand }
    else { Write-Host 'FATAL: no python with PIL available'; exit 1 }
}
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

function Test-Cdp([int]$Port) {
    try { $null = Invoke-RestMethod "http://127.0.0.1:$Port/json/version" -TimeoutSec 2; return $true } catch { return $false }
}
$edgeProc = $null
if (-not (Test-Cdp $CdpPort)) {
    $edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
    if (-not (Test-Path $edge)) { $edge = 'C:\Program Files\Google\Chrome\Application\chrome.exe' }
    $profileDir = Join-Path $env:TEMP "cbx-edge-cdp-$CdpPort-$([guid]::NewGuid().ToString('N').Substring(0,8))"
    $edgeProc = Start-Process $edge -ArgumentList '--headless=new', '--disable-gpu', '--no-first-run', '--no-default-browser-check', "--remote-debugging-port=$CdpPort", "--user-data-dir=$profileDir", 'about:blank' -WindowStyle Hidden -PassThru
    $deadline = [DateTime]::UtcNow.AddSeconds(20)
    while (-not (Test-Cdp $CdpPort) -and [DateTime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 300 }
    if (-not (Test-Cdp $CdpPort)) { throw "CDP Edge not ready on $CdpPort" }
}

& $PyExe -I (Join-Path $PSScriptRoot 'proto-cdp.py') shot-all --base $BaseUrl --out-dir $ProtoDir --port $CdpPort --scale $Scale
if ($LASTEXITCODE -ne 0) { Write-Host 'WARN: shot-all reported failures (see output above)' }

$surfaces = @(
    'titlebar', 'tabs', 'statusbar', 'infobar-guard',
    'page-proxy', 'page-rules', 'page-conn', 'page-logs', 'page-net', 'page-settings',
    'win-proxy', 'win-rules', 'win-conn', 'win-logs', 'win-net', 'win-settings',
    'win-proxy-full', 'win-net-full', 'win-settings-full',
    'flyout-nodes', 'flyout-hist',
    'menu-tray', 'menu-tray-tun', 'menu-tray-copy',
    'menu-node', 'menu-sub', 'menu-conn', 'menu-log',
    'menu-copycmd', 'menu-machine', 'menu-app',
    'modal-about', 'modal-merge'
)
$missing = @()
foreach ($theme in @('light', 'dark')) {
    foreach ($s in $surfaces) {
        $protoShot = Join-Path $ProtoDir "$theme\$s.png"
        $implShot = Join-Path $ImplShotsDir "$theme\$s.png"
        if (-not (Test-Path $protoShot)) { $missing += "$theme/$s(proto)"; continue }
        if (-not (Test-Path $implShot)) { $missing += "$theme/$s(impl)" }
        $out = Join-Path $OutDir "$theme-$s.png"
        $rightBg = if ($theme -eq 'light') { '#F3F3F3' } else { '#202020' }
        & $PyExe -I (Join-Path $PSScriptRoot 'stitch.py') --left $protoShot --right $implShot --out $out --right-bg $rightBg
    }
}
Write-Host ("compare done: {0} images; missing: {1}" -f (Get-ChildItem $OutDir -Filter *.png).Count, ($missing -join ', '))
if ($edgeProc -and -not $edgeProc.HasExited) {
    # 只清理本脚本拉起的 CDP Edge（按 user-data-dir 凭据，不碰日常浏览器）
    Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" |
        Where-Object { $_.CommandLine -like "*cbx-edge-cdp-$CdpPort*" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}