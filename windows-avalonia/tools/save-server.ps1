# 原型现场取数保存端（仅绑 127.0.0.1；兼作原型静态服务，页面与保存端同源无跨域预检）。
# POST /save?f=prototype-styles.<theme>.json → 写入 SaveDir；其余 GET → ServeDir 静态文件。
param(
    [Parameter(Mandatory = $true)][int]$Port,
    [Parameter(Mandatory = $true)][string]$ServeDir,
    [Parameter(Mandatory = $true)][string]$SaveDir
)
$ErrorActionPreference = 'Continue'
$ServeDir = (Resolve-Path $ServeDir).Path
New-Item -ItemType Directory -Path $SaveDir -Force | Out-Null
$SaveDir = (Resolve-Path $SaveDir).Path
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://127.0.0.1:$Port/")
$listener.Start()
Write-Host "save-server listening 127.0.0.1:$Port serve=$ServeDir save=$SaveDir"
$types = @{
    '.html' = 'text/html; charset=utf-8'; '.js' = 'text/javascript; charset=utf-8'
    '.css' = 'text/css; charset=utf-8'; '.json' = 'application/json; charset=utf-8'
    '.png' = 'image/png'; '.svg' = 'image/svg+xml'; '.ico' = 'image/x-icon'
}
while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    try {
        $path = $ctx.Request.Url.AbsolutePath
        if ($ctx.Request.HttpMethod -eq 'POST' -and $path -eq '/save') {
            $name = $ctx.Request.QueryString['f']
            if ($name -match '^prototype-styles\.(light|dark)\.json$') {
                $reader = New-Object System.IO.StreamReader($ctx.Request.InputStream, [System.Text.Encoding]::UTF8)
                $body = $reader.ReadToEnd()
                $reader.Close()
                [System.IO.File]::WriteAllText((Join-Path $SaveDir $name), $body, (New-Object System.Text.UTF8Encoding($false)))
                $ctx.Response.StatusCode = 200
                $bytes = [System.Text.Encoding]::UTF8.GetBytes('ok')
                $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            } else {
                $ctx.Response.StatusCode = 400
            }
        } else {
            $rel = $path.TrimStart('/')
            if ($rel -eq '') { $rel = 'index.html' }
            $file = Join-Path $ServeDir $rel
            if ((Test-Path $file -PathType Leaf) -and ($file.StartsWith($ServeDir))) {
                $ext = [System.IO.Path]::GetExtension($file).ToLower()
                $ctx.Response.ContentType = if ($types.ContainsKey($ext)) { $types[$ext] } else { 'application/octet-stream' }
                $bytes = [System.IO.File]::ReadAllBytes($file)
                $ctx.Response.ContentLength64 = $bytes.Length
                $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            } else {
                $ctx.Response.StatusCode = 404
            }
        }
    } catch {
        try { $ctx.Response.StatusCode = 500 } catch { }
    } finally {
        try { $ctx.Response.Close() } catch { }
    }
}
