# 视觉取证启动器（VISUAL_ALIGN_PLAN §4.1 外部启动器，顺序固定）：
#   1. 预检端口组（被占整体 +10000）；只清理数据根为取证目录的残留取证进程（pidfile 凭据）
#   2. 物化取证数据根 → 设环境变量 → 启动 AOT 包 → 制造运行期数据 → 等其退出
#   3. 起本地保存端并调起无头浏览器，产出原型侧截图与现场取数
#   4. 汇总产物目录并跑比对
# 红线：不触碰正式数据目录（core/ 只读复制）、不切换系统代理、不开 TUN、不改自启动、
#       不结束任何非取证进程。
# Usage: powershell -File tools\collect-visual.ps1 -ExePath <AOT exe> -RunName before|after [-Scale 1] [-SkipApp] [-SkipPrototype]
param(
    [Parameter(Mandatory = $true)][string]$ExePath,
    [Parameter(Mandatory = $true)][string]$RunName,   # before/after 入库；g1..g8 等中间取证组留开发机
    [double]$Scale = 1,
    [switch]$SkipApp,
    [switch]$SkipPrototype,
    [string]$AsyncFaults = ''   # IL3HVE H5：门内强制抛点清单（逗号分隔），空＝一切行为逐字不变
)
$ErrorActionPreference = 'Continue'
# 解释器解析：stitch/fidelity 依赖 PIL；默认 python 若缺 PIL 回退到带 PIL 的本地 Python（如 Python312）。
$PyExe = 'python'
& $PyExe -I -c "import PIL" 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    $cand = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python312\python.exe'
    if (Test-Path $cand) { $PyExe = $cand }
    else { Write-Host 'FATAL: no python with PIL available'; exit 1 }
}
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$toolsDir = Join-Path $repoRoot 'windows-avalonia\tools'
$assetsDir = Join-Path $repoRoot 'windows-avalonia\visual-align-assets'
$runDir = Join-Path $assetsDir "runs\$RunName"
$protoDir = Join-Path $assetsDir 'runs\prototype'
$workDir = Join-Path $env:TEMP "cbx-visual-work-$RunName"
$implDir = Join-Path $workDir 'impl'
New-Item -ItemType Directory -Path $runDir, $protoDir, $implDir -Force | Out-Null
Start-Transcript -Path (Join-Path $runDir 'collect-log.txt') -Append | Out-Null

$sha = (& git -C $repoRoot rev-parse --short HEAD).Trim()
$fixtureName = "cbx-visual-$sha"
$dataRoot = Join-Path $env:TEMP $fixtureName
$ExePath = (Resolve-Path $ExePath).Path
Write-Host "=== collect-visual run=$RunName sha=$sha fixture=$fixtureName ==="

function Get-EnvSnapshot {
    $settingsPath = Join-Path $env:APPDATA 'ClashBarX\settings.json'
    $run = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue
    $inet = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
    [pscustomobject]@{
        settingsLastWrite = if (Test-Path $settingsPath) { (Get-Item $settingsPath).LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss.fff') } else { $null }
        autostart = $run.ClashBarX
        proxyEnable = $inet.ProxyEnable
        proxyServer = $inet.ProxyServer
        proxyOverride = $inet.ProxyOverride
        takenUtc = [DateTime]::UtcNow.ToString('yyyy-MM-dd HH:mm:ss')
    }
}
$envBefore = Get-EnvSnapshot
$envBefore | ConvertTo-Json | Set-Content (Join-Path $runDir 'environment-before.json') -Encoding UTF8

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

# --- 1. 预检 ---
$offset = 0
foreach ($p in @(7890, 7891, 7892, 9090)) {
    if (Test-Port $p) { $offset = 10000; break }
}
$mixed = 7890 + $offset; $ctl = 9090 + $offset
$slowPort = 8321; while (Test-Port $slowPort) { $slowPort++ }
$savePort = 8322; while (Test-Port $savePort -or $slowPort -eq $savePort) { $savePort++ }
Write-Host "ports offset=$offset mixed=$mixed ctl=$ctl slow=$slowPort save=$savePort"

# 只清理数据根为取证目录的残留取证进程（pidfile 凭据 + exe 路径双校验）
$pidFile = Join-Path $dataRoot 'instance.pid'
if (Test-Path $pidFile) {
    $oldPid = 0
    if ([int]::TryParse((Get-Content $pidFile -Raw).Trim(), [ref]$oldPid) -and $oldPid -gt 0) {
        $proc = Get-Process -Id $oldPid -ErrorAction SilentlyContinue
        if ($proc -and $proc.Path -eq $ExePath) {
            Write-Host "stopping residual forensic instance pid=$oldPid"
            Stop-Process -Id $oldPid -Force
            Start-Sleep -Milliseconds 800
        }
    }
}
if (Test-Path $dataRoot) { Remove-Item $dataRoot -Recurse -Force }

# --- 2. 物化 + 启动 ---
$slowServer = $null
$app = $null
$curls = @()
try {
    & $PyExe -I (Join-Path $toolsDir 'fixture\materialize.py') --data-root $dataRoot --port-offset $offset --slow-port $slowPort --fixture-name $fixtureName
    if ($LASTEXITCODE -ne 0) { throw "materialize failed exit=$LASTEXITCODE" }

    $slowServer = Start-Process $PyExe -ArgumentList '-I', (Join-Path $toolsDir 'fixture\slow-server.py'), '--port', "$slowPort" -WindowStyle Hidden -PassThru
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    while (-not (Test-Port $slowPort) -and [DateTime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 200 }
    if (-not (Test-Port $slowPort)) { throw 'slow-server did not listen' }

    if (-not $SkipApp) {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $ExePath
        $psi.UseShellExecute = $false
        $psi.WorkingDirectory = (Split-Path $ExePath)
        $psi.EnvironmentVariables['CLASHBARX_DATA_ROOT'] = $dataRoot
        $psi.EnvironmentVariables['CLASHBARX_VISUAL_DUMP'] = $implDir
        $psi.EnvironmentVariables['CLASHBARX_VISUAL_SCALE'] = "$Scale"
        $psi.EnvironmentVariables['CLASHBARX_VISUAL_COMMIT'] = $sha
        $psi.EnvironmentVariables['CLASHBARX_SETTLE_SELFTEST'] = '1'
        $psi.EnvironmentVariables['CLASHBARX_CONTROLLER'] = "127.0.0.1:$ctl"
        if ($AsyncFaults) { $psi.EnvironmentVariables['CLASHBARX_ASYNC_FAULT'] = $AsyncFaults }
        $app = [System.Diagnostics.Process]::Start($psi)
        Write-Host "app started pid=$($app.Id)"

        # 等内核 API 就绪
        $deadline = [DateTime]::UtcNow.AddSeconds(60)
        $apiOk = $false
        while ([DateTime]::UtcNow -lt $deadline) {
            try {
                $null = Invoke-RestMethod "http://127.0.0.1:$ctl/version" -TimeoutSec 2
                $apiOk = $true; break
            } catch { Start-Sleep -Milliseconds 500 }
        }
        if (-not $apiOk) { throw 'core API not ready in 60s' }
        Write-Host 'core API ready'

        # 运行期数据：8 条限速下载（经取证代理、主机名目标、hosts 映射 127.0.0.1）+ 160 次短请求
        $downloads = @(
            "http://github.com:$slowPort/slow/1",
            "http://github.com:$slowPort/slow/2",
            "http://github.com:$slowPort/slow/3",
            "http://raw.githubusercontent.com:$slowPort/slow/4",
            "http://raw.githubusercontent.com:$slowPort/slow/5",
            "http://objects.githubusercontent.com:$slowPort/slow/6",
            "http://objects.githubusercontent.com:$slowPort/slow/7",
            "http://api.openai.com:$slowPort/slow/8"
        )
        foreach ($url in $downloads) {
            $curls += Start-Process curl.exe -ArgumentList '-s', '-x', "http://127.0.0.1:$mixed", '-o', 'NUL', '--max-time', '420', $url -WindowStyle Hidden -PassThru
        }
        $shortDomains = @('api.openai.com', 'github.com', 'ads.example.com', 'raw.githubusercontent.com')
        # E6（§4.3 目标 ≥200 日志）：短请求 160→230；另发闭合端口请求凑 WARNING/ERROR 样本（§13.6 fixture 补充）
        for ($i = 0; $i -lt 300; $i++) {
            $d = $shortDomains[$i % 4]
            & curl.exe -s -x "http://127.0.0.1:$mixed" -o NUL --max-time 5 "http://${d}:$slowPort/short" 2>$null
        }
        for ($i = 0; $i -lt 16; $i++) {
            $d = $shortDomains[$i % 4]
            & curl.exe -s -x "http://127.0.0.1:$mixed" -o NUL --max-time 3 "http://${d}:1/refused" 2>$null
        }
        # C（§14.3）：DNS 失败域（不在 hosts 映射）→ mihomo 解析失败产 ERROR 日志样本
        for ($i = 0; $i -lt 12; $i++) {
            & curl.exe -s -x "http://127.0.0.1:$mixed" -o NUL --max-time 3 "http://nx-$i.invalid/" 2>$null
        }
        Write-Host 'traffic generated (8 slow downloads + 300 short requests + 16 refused + 12 dns-fail)'

        # 等连接数达标（取证就绪判据之一）
        $deadline = [DateTime]::UtcNow.AddSeconds(30)
        while ([DateTime]::UtcNow -lt $deadline) {
            try {
                $conn = Invoke-RestMethod "http://127.0.0.1:$ctl/connections" -TimeoutSec 2
                if (@($conn.connections).Count -ge 4) { break }
            } catch { }
            Start-Sleep -Milliseconds 500
        }

        # 等取证完成自退出（封顶 10 分钟）
        if (-not $app.WaitForExit(600000)) {
            Write-Host 'WARN: app did not exit in 600s; stopping forensic instance'
            Stop-Process -Id $app.Id -Force
        }
        Write-Host "app exited code=$($app.ExitCode)"
    }
} catch {
    Write-Host "ERROR: $($_.Exception.Message)"
} finally {
    foreach ($c in $curls) { if ($c -and -not $c.HasExited) { Stop-Process -Id $c.Id -Force -ErrorAction SilentlyContinue } }
    if ($slowServer -and -not $slowServer.HasExited) { Stop-Process -Id $slowServer.Id -Force -ErrorAction SilentlyContinue }
}

# 汇总实现侧产物：dump/manifest 入库；原始单边图留开发机
# 注意 Copy-Item 目录到已存在目录会嵌套（dump\dump）——复制内容而非目录本身
if (Test-Path (Join-Path $implDir 'dump')) {
    New-Item -ItemType Directory -Path (Join-Path $runDir 'dump') -Force | Out-Null
    Copy-Item (Join-Path $implDir 'dump\*') (Join-Path $runDir 'dump') -Recurse -Force
}
if (Test-Path (Join-Path $implDir 'manifest.json')) {
    Copy-Item (Join-Path $implDir 'manifest.json') (Join-Path $runDir 'manifest.json') -Force
}
# TL-112 项1：settle 遥测入库——summary 复制入 runs/after＋逐事件 Write-Host（transcript→collect-log）
if (Test-Path (Join-Path $implDir 'settle-summary.json')) {
    Copy-Item (Join-Path $implDir 'settle-summary.json') (Join-Path $runDir 'settle-summary.json') -Force
    # TL-112：逐事件 Write-Host（transcript→collect-log；native python stdout 不被 transcript 收录）
    $sum = Get-Content (Join-Path $implDir 'settle-summary.json') -Raw | ConvertFrom-Json
    foreach ($e in $sum.events) {
        Write-Host ("settle {0}: initial={1} ms={2} timeout={3}" -f $e.what, $e.initial, $e.ms, $e.timeout)
    }
}
$fatalLog = Join-Path $dataRoot 'logs\shell-fatal.log'
if (Test-Path $fatalLog) {
    Get-Content $fatalLog | Where-Object { $_ -like '*settle-selftest*' } | ForEach-Object { Write-Host $_ }
}
Write-Host "impl raw shots (not committed): $implDir\shots"

# --- 3. 原型侧（Windows 现场产出，只存一份；CDP 通道，--dump-dom 在本机 Edge 159 静默失效） ---
if (-not $SkipPrototype) {
    $saveServer = Start-Process powershell -ArgumentList '-NoProfile', '-File', (Join-Path $toolsDir 'save-server.ps1'), '-Port', "$savePort", '-ServeDir', (Join-Path $repoRoot 'design-mockup'), '-SaveDir', $protoDir -WindowStyle Hidden -PassThru
    $cdpPort = 9333; while (Test-Port $cdpPort) { $cdpPort++ }
    # 唯一 profile：残留实例锁 profile 时新 Edge 会委托旧进程退出、CDP 端口永不监听（before3 实证）
    $edgeProfile = Join-Path $env:TEMP "cbx-visual-edge-$RunName-$([guid]::NewGuid().ToString('N').Substring(0,8))"
    $edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
    if (-not (Test-Path $edge)) { $edge = 'C:\Program Files\Google\Chrome\Application\chrome.exe' }
    $edgeProc = Start-Process $edge -ArgumentList '--headless=new', '--disable-gpu', '--no-first-run', '--no-default-browser-check', "--remote-debugging-port=$cdpPort", "--user-data-dir=$edgeProfile", 'about:blank' -WindowStyle Hidden -PassThru
    try {
        $deadline = [DateTime]::UtcNow.AddSeconds(15)
        while (-not (Test-Port $savePort) -and [DateTime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 200 }
        $deadline = [DateTime]::UtcNow.AddSeconds(20)
        $cdpOk = $false
        while ([DateTime]::UtcNow -lt $deadline) {
            try { $null = Invoke-RestMethod "http://127.0.0.1:$cdpPort/json/version" -TimeoutSec 2; $cdpOk = $true; break } catch { Start-Sleep -Milliseconds 300 }
        }
        if (-not $cdpOk) { throw "CDP Edge not ready on $cdpPort" }
        $baseUrl = "http://127.0.0.1:$savePort"
        & $PyExe -I (Join-Path $toolsDir 'proto-cdp.py') extract --base $baseUrl --save "$baseUrl/save" --port $cdpPort
        foreach ($t in @('light', 'dark')) {
            $src = Join-Path $protoDir "prototype-styles.$t.json"
            if (Test-Path $src) { Move-Item $src (Join-Path $protoDir "styles.$t.json") -Force }
            else { Write-Host "WARN: prototype extract $t missing" }
        }
        & powershell -NoProfile -File (Join-Path $toolsDir 'make-compare.ps1') -RepoRoot $repoRoot -ImplShotsDir (Join-Path $implDir 'shots') -ProtoDir $protoDir -OutDir (Join-Path $runDir 'compare') -BaseUrl $baseUrl -CdpPort $cdpPort -Scale $Scale
    } finally {
        # 只清理本脚本拉起的进程（save-server + 按 user-data-dir 凭据的 CDP Edge）
        if ($saveServer -and -not $saveServer.HasExited) { Stop-Process -Id $saveServer.Id -Force -ErrorAction SilentlyContinue }
        Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" |
            Where-Object { $_.CommandLine -like "*cbx-visual-edge-$RunName*" } |
            ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    }
}

# --- 4. 比对 ---
$envAfter = Get-EnvSnapshot
$envAfter | ConvertTo-Json | Set-Content (Join-Path $runDir 'environment-after.json') -Encoding UTF8
& $PyExe -I (Join-Path $toolsDir 'diff-styles.py') --baseline-dir (Join-Path $repoRoot 'design-mockup\baseline') --proto-dir $protoDir --run-dir $runDir --map (Join-Path $toolsDir 'visual-map.json') --src-dir (Join-Path $repoRoot 'windows-avalonia\src\ClashBarX.Avalonia')

# --- 4b. 取证保真自检（§13.4 E3/E4）---
& $PyExe -I (Join-Path $toolsDir 'fidelity-check.py') --run-dir $runDir --impl-shots (Join-Path $implDir 'shots') --proto-dir $protoDir --scale $Scale
Write-Host "fidelity exit=$LASTEXITCODE"

# --- 4c. TL-112 锚点自检（文件+符号存在性，缺失即 FAIL）---
& $PyExe -I (Join-Path $toolsDir 'check-anchors.py') --repo $repoRoot
Write-Host "anchor-check exit=$LASTEXITCODE"

# --- 4c. §4.4 自第二轮起 dump/ 与 diff.json gzip 入库（diff.md/manifest/compare 明文）---
foreach ($f in @('dump/light.json', 'dump/dark.json')) {
    $p = Join-Path $runDir $f
    if (Test-Path $p) {
        $before = (Get-Item $p).Length
        & $PyExe -I -c "import gzip,shutil,sys; shutil.copyfileobj(open(sys.argv[1],'rb'), gzip.open(sys.argv[2],'wb',compresslevel=9))" $p "$p.gz"
        $after = (Get-Item "$p.gz").Length
        Remove-Item $p
        Write-Host ("gzip {0}: {1} -> {2} bytes" -f $f, $before, $after)
    }
}
Write-Host "=== collect-visual done run=$RunName ==="
Stop-Transcript | Out-Null
