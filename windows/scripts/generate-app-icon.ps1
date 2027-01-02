# 从 macOS 线的品牌图标源（Assets.xcassets 的 512px PNG）生成 Windows 侧图标资产：
#   - app.ico      （256/48/32/16 多尺寸；Avalonia 轨不用它——csproj ApplicationIcon 指 Assets\tray.ico，产物可删）
#   - tray.ico     （托盘 Logo，16/32 双帧）
# 帧一律写 BMP（BITMAPINFOHEADER + 自底向上 BGRA + 全零 AND 掩码）：TrayIconNative 用 CreateIconFromResourceEx
# 造 HICON，该 API 只接受 BMP 帧，不接受 PNG 压缩帧。
# 默认输出到 src/ClashBarX/Assets/。用法（仓库根、Windows PowerShell）：
#   powershell -NoProfile -File windows/scripts/generate-app-icon.ps1            # 重写 app.ico 与 Assets/tray.ico
#   powershell -NoProfile -File windows/scripts/generate-app-icon.ps1 -Verify    # 生成到临时目录并与仓库内 ico 比对，不落盘
# 状态图标 tray-run / tray-sleep / tray-tun.ico 是批3 的手工资产（由 logo 派生）；其名义源 BrandRun/BrandSleep/
# BrandTun 是黑色模板图，直接缩放只会得到黑色图形，故脚本不生成、不覆盖这三枚。口径详见 tools/ICONS.md。

param(
    [string]$AppRoot = "$PSScriptRoot\..\src\ClashBarX",
    [switch]$Verify
)

Add-Type -AssemblyName System.Drawing

$macAssets = Join-Path $PSScriptRoot "..\..\Sources\ClashBar\Resources\Assets.xcassets"
$logo = Join-Path $macAssets "BrandLogo.imageset\logo.png"

function New-BmpFrame([System.Drawing.Bitmap]$bitmap) {
    $w = $bitmap.Width
    $h = $bitmap.Height
    $rect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
    $data = $bitmap.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $stride = $data.Stride
    $pixels = New-Object byte[] ($stride * $h)
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $pixels.Length)
    $bitmap.UnlockBits($data)

    $stream = New-Object System.IO.MemoryStream
    $writer = New-Object System.IO.BinaryWriter($stream)
    $writer.Write([uint32]40)                 # biSize
    $writer.Write([int32]$w)                  # biWidth
    $writer.Write([int32]($h * 2))            # biHeight = 像素高 + 掩码高（ico 帧约定）
    $writer.Write([uint16]1)                  # biPlanes
    $writer.Write([uint16]32)                 # biBitCount
    $writer.Write([uint32]0)                  # biCompression = BI_RGB
    $writer.Write([uint32]($w * $h * 4))      # biSizeImage（仅像素数据）
    $writer.Write([int32]0)                   # biXPelsPerMeter
    $writer.Write([int32]0)                   # biYPelsPerMeter
    $writer.Write([uint32]0)                  # biClrUsed
    $writer.Write([uint32]0)                  # biClrImportant
    for ($y = $h - 1; $y -ge 0; $y--) {
        $writer.Write($pixels, $y * $stride, $w * 4)   # 自底向上
    }
    $maskRowBytes = [int][Math]::Ceiling($w / 32) * 4
    $writer.Write((New-Object byte[] ($maskRowBytes * $h)))   # AND 掩码全零
    $writer.Flush()
    $bytes = $stream.ToArray()
    $writer.Dispose()
    return ,$bytes
}

function Convert-PngToIco {
    param(
        [string]$SourcePng,
        [string]$OutputIco,
        [int[]]$Sizes
    )

    $source = [System.Drawing.Image]::FromFile($SourcePng)
    $payloads = @()
    foreach ($size in $Sizes) {
        $bitmap = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.DrawImage($source, 0, 0, $size, $size)
        $graphics.Dispose()
        $payloads += ,(New-BmpFrame $bitmap)
        $bitmap.Dispose()
    }
    $source.Dispose()

    $out = New-Object System.IO.MemoryStream
    $writer = New-Object System.IO.BinaryWriter($out)
    $writer.Write([uint16]0)                 # Reserved
    $writer.Write([uint16]1)                 # Type = icon
    $writer.Write([uint16]$Sizes.Count)      # Count

    $offset = 6 + 16 * $Sizes.Count
    for ($i = 0; $i -lt $Sizes.Count; $i++) {
        $size = $Sizes[$i]
        $payload = $payloads[$i]
        $writer.Write([byte]$(if ($size -ge 256) { 0 } else { $size }))   # Width（256 记为 0）
        $writer.Write([byte]$(if ($size -ge 256) { 0 } else { $size }))   # Height
        $writer.Write([byte]0)               # ColorCount
        $writer.Write([byte]0)               # Reserved
        $writer.Write([uint16]1)             # Planes
        $writer.Write([uint16]32)            # BitCount
        $writer.Write([uint32]$payload.Length)
        $writer.Write([uint32]$offset)
        $offset += $payload.Length
    }
    foreach ($payload in $payloads) {
        $writer.Write($payload)
    }
    $writer.Flush()

    $target = [System.IO.Path]::GetFullPath($OutputIco)
    [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($target)) | Out-Null
    [System.IO.File]::WriteAllBytes($target, $out.ToArray())
    $writer.Dispose()
    Write-Output "已生成 $target（$((Get-Item $target).Length) 字节，尺寸 $($Sizes -join '/')）"
}

# 逐帧喂给 CreateIconFromResourceEx：与应用内 TrayIconNative 同一 API，PNG 帧会在这里失败
function Assert-IcoLoadable([string]$Path) {
    if (-not ('ClashBarXIconProbe' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class ClashBarXIconProbe {
    [DllImport("user32.dll", SetLastError = true)]
    public static extern IntPtr CreateIconFromResourceEx(byte[] bits, int size, bool icon, int version, int cx, int cy, uint flags);
    [DllImport("user32.dll")]
    public static extern bool DestroyIcon(IntPtr icon);
}
"@
    }
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $count = [BitConverter]::ToUInt16($bytes, 4)
    if ($count -eq 0) {
        throw "$Path 没有帧"
    }
    for ($i = 0; $i -lt $count; $i++) {
        $entry = 6 + 16 * $i
        $size = [BitConverter]::ToInt32($bytes, $entry + 8)
        $offset = [BitConverter]::ToInt32($bytes, $entry + 12)
        $frame = New-Object byte[] $size
        [Array]::Copy($bytes, $offset, $frame, 0, $size)
        $handle = [ClashBarXIconProbe]::CreateIconFromResourceEx($frame, $size, $true, 0x00030000, 0, 0, 0)
        if ($handle -eq [IntPtr]::Zero) {
            throw "$Path 第 $i 帧不是 CreateIconFromResourceEx 可加载的 BMP 帧"
        }
        [void][ClashBarXIconProbe]::DestroyIcon($handle)
    }
}

function Get-IcoFrames([string]$Path) {
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $count = [BitConverter]::ToUInt16($bytes, 4)
    $frames = @{}
    for ($i = 0; $i -lt $count; $i++) {
        $entry = 6 + 16 * $i
        $width = [int]$bytes[$entry]
        if ($width -eq 0) { $width = 256 }
        $frames[$width] = @{
            Offset = [BitConverter]::ToInt32($bytes, $entry + 12)
            Length = [BitConverter]::ToInt32($bytes, $entry + 8)
            Bytes  = $bytes
        }
    }
    return $frames
}

function Compare-Ico([string]$Generated, [string]$Committed) {
    $name = [System.IO.Path]::GetFileName($Committed)
    $hashGenerated = (Get-FileHash $Generated -Algorithm SHA256).Hash
    $hashCommitted = (Get-FileHash $Committed -Algorithm SHA256).Hash
    if ($hashGenerated -eq $hashCommitted) {
        Write-Output "  ${name}: 与脚本输出逐字节一致"
        return
    }

    Write-Output "  ${name}: 与脚本输出字节不一致（脚本 $($hashGenerated.Substring(0, 12)) / 仓库 $($hashCommitted.Substring(0, 12))）"
    $generatedFrames = Get-IcoFrames $Generated
    $committedFrames = Get-IcoFrames $Committed
    foreach ($width in ($committedFrames.Keys | Sort-Object)) {
        if (-not $generatedFrames.ContainsKey($width)) {
            Write-Output "    ${width}px: 脚本输出没有该帧"
            continue
        }
        $a = $generatedFrames[$width]
        $b = $committedFrames[$width]
        $length = [Math]::Min($a.Length, $b.Length) - 40
        $mismatches = 0
        $maxDelta = 0
        for ($i = 0; $i -lt $length; $i += 4) {
            $delta = 0
            for ($k = 0; $k -lt 4; $k++) {
                $delta = [Math]::Max($delta, [Math]::Abs([int]$a.Bytes[$a.Offset + 40 + $i + $k] - [int]$b.Bytes[$b.Offset + 40 + $i + $k]))
            }
            if ($delta -gt 0) { $mismatches++ }
            if ($delta -gt $maxDelta) { $maxDelta = $delta }
        }
        Write-Output "    ${width}px: 像素差异 $mismatches 处，最大通道差 $maxDelta/255"
    }
}

$appRoot = [System.IO.Path]::GetFullPath($AppRoot)
$assets = Join-Path $appRoot "Assets"

if ($Verify) {
    $tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("clashbarx-icons-" + [Guid]::NewGuid().ToString("N"))
    try {
        $generated = Join-Path $tempRoot "Assets\tray.ico"
        Convert-PngToIco -SourcePng $logo -OutputIco $generated -Sizes @(16, 32)
        Assert-IcoLoadable $generated
        foreach ($name in "tray.ico", "tray-run.ico", "tray-sleep.ico", "tray-tun.ico") {
            $committed = Join-Path $assets $name
            if (-not (Test-Path $committed)) {
                Write-Output "  ${name}: 仓库内不存在，跳过"
                continue
            }
            Assert-IcoLoadable $committed
            if ($name -eq "tray.ico") {
                Compare-Ico $generated $committed
            } else {
                Write-Output "  ${name}: BMP 帧可加载（手工资产，脚本不比对）"
            }
        }
    }
    finally {
        Remove-Item $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
    return
}

Convert-PngToIco -SourcePng $logo -OutputIco (Join-Path $appRoot "app.ico") -Sizes @(256, 48, 32, 16)
Convert-PngToIco -SourcePng $logo -OutputIco (Join-Path $assets "tray.ico") -Sizes @(16, 32)
Assert-IcoLoadable (Join-Path $appRoot "app.ico")
Assert-IcoLoadable (Join-Path $assets "tray.ico")
