# Windows 图标资产生成脚本（基于 System.Drawing，只能在 Windows 上跑）。三种模式：
#   1) 默认：从 macOS 线品牌图标源（Assets.xcassets 的 512px PNG）生成 app.ico 与 Assets/tray.ico
#   2) -Verify：生成到临时目录与仓库内 ico 比对，并校验仓库 ico 与样图的结构，不写仓库
#   3) -StateSamples：生成托盘四态样图与预览图到 windows/tray-state-samples/，不碰 Assets/
# 帧一律写 BMP（BITMAPINFOHEADER + 自底向上 BGRA + 全零 AND 掩码）：TrayIconNative 用 CreateIconFromResourceEx
# 造 HICON，该 API 只接受 BMP 帧，不接受 PNG 压缩帧。
# 用法（仓库根、Windows PowerShell）：
#   powershell -NoProfile -File windows/scripts/generate-app-icon.ps1
#   powershell -NoProfile -File windows/scripts/generate-app-icon.ps1 -Verify
#   powershell -NoProfile -File windows/scripts/generate-app-icon.ps1 -StateSamples
# Assets 内的 tray-run / tray-sleep / tray-tun.ico 目前仍是批3 的手工资产，定稿前脚本不生成、不覆盖。口径详见 tools/ICONS.md。

param(
    [string]$AppRoot = "$PSScriptRoot\..\src\ClashBarX",
    [string]$SampleDir = "$PSScriptRoot\..\tray-state-samples",
    [switch]$Verify,
    [switch]$StateSamples
)

Add-Type -AssemblyName System.Drawing

$macAssets = Join-Path $PSScriptRoot "..\..\Sources\ClashBar\Resources\Assets.xcassets"
$logo = Join-Path $macAssets "BrandLogo.imageset\logo.png"

# 样图配色：运行中＝绿色圆点，TUN＝蓝色盾牌（备选绿色盾牌只进预览图）
$RunningColor = [System.Drawing.Color]::FromArgb(0x22, 0xC5, 0x5E)
$TunColor = [System.Drawing.Color]::FromArgb(0x3B, 0x82, 0xF6)
$TunAltColor = [System.Drawing.Color]::FromArgb(0x22, 0xC5, 0x5E)

# ---------------- BMP 帧与 ico 写入 ----------------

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

function Write-Ico([System.Drawing.Bitmap[]]$Bitmaps, [string]$Path) {
    $payloads = @()
    foreach ($bitmap in $Bitmaps) {
        $payloads += ,(New-BmpFrame $bitmap)
    }

    $out = New-Object System.IO.MemoryStream
    $writer = New-Object System.IO.BinaryWriter($out)
    $writer.Write([uint16]0)                 # Reserved
    $writer.Write([uint16]1)                 # Type = icon
    $writer.Write([uint16]$payloads.Count)   # Count

    $offset = 6 + 16 * $payloads.Count
    for ($i = 0; $i -lt $payloads.Count; $i++) {
        $size = $Bitmaps[$i].Width
        $payload = $payloads[$i]
        $dim = [byte]$(if ($size -ge 256) { 0 } else { $size })   # 256 记为 0
        $writer.Write($dim)                  # Width
        $writer.Write($dim)                  # Height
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

    $target = [System.IO.Path]::GetFullPath($Path)
    [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($target)) | Out-Null
    [System.IO.File]::WriteAllBytes($target, $out.ToArray())
    $writer.Dispose()
    Write-Output "已生成 $target（$((Get-Item $target).Length) 字节，尺寸 $(($Bitmaps | ForEach-Object { $_.Width }) -join '/')）"
}

function Convert-PngToIco {
    param(
        [string]$SourcePng,
        [string]$OutputIco,
        [int[]]$Sizes
    )

    $source = [System.Drawing.Image]::FromFile($SourcePng)
    $bitmaps = @()
    foreach ($size in $Sizes) {
        $bitmap = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.DrawImage($source, 0, 0, $size, $size)
        $graphics.Dispose()
        $bitmaps += $bitmap
    }
    $source.Dispose()
    Write-Ico $bitmaps $OutputIco
    foreach ($bitmap in $bitmaps) { $bitmap.Dispose() }
}

function Read-IcoFrameBitmap([string]$Path, [int]$Size) {
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $count = [BitConverter]::ToUInt16($bytes, 4)
    for ($i = 0; $i -lt $count; $i++) {
        $entry = 6 + 16 * $i
        if ([int]$bytes[$entry] -eq $Size) {
            $offset = [BitConverter]::ToInt32($bytes, $entry + 12)
            $bitmap = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $rect = New-Object System.Drawing.Rectangle(0, 0, $Size, $Size)
            $data = $bitmap.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            for ($y = 0; $y -lt $Size; $y++) {
                $sourceRow = $offset + 40 + ($Size - 1 - $y) * $Size * 4
                [System.Runtime.InteropServices.Marshal]::Copy($bytes, $sourceRow, [IntPtr]::Add($data.Scan0, $y * $data.Stride), $Size * 4)
            }
            $bitmap.UnlockBits($data)
            return $bitmap
        }
    }
    throw "$Path 没有 ${Size}px 帧"
}

# ---------------- 托盘状态角标 ----------------

function New-BadgeGraphics([System.Drawing.Bitmap]$bitmap) {
    $g = [System.Drawing.Graphics]::FromImage($bitmap)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    return $g
}

function Add-DotBadge([System.Drawing.Bitmap]$bitmap, [System.Drawing.Color]$color) {
    $size = $bitmap.Width
    $g = New-BadgeGraphics $bitmap
    if ($size -eq 32) { $outer = 11; $ring = 2 } else { $outer = 7; $ring = 1 }
    $x = $size - $outer
    $y = $size - $outer
    $g.FillEllipse([System.Drawing.Brushes]::White, $x, $y, $outer, $outer)
    $inner = $outer - 2 * $ring
    $brush = New-Object System.Drawing.SolidBrush($color)
    $g.FillEllipse($brush, $x + $ring, $y + $ring, $inner, $inner)
    $brush.Dispose()
    $g.Dispose()
}

function Get-ShieldPath([single]$x, [single]$y, [single]$w, [single]$h) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddLine([System.Drawing.PointF]::new($x, $y + 0.12 * $h), [System.Drawing.PointF]::new($x + $w, $y + 0.12 * $h))
    $path.AddLine([System.Drawing.PointF]::new($x + $w, $y + 0.12 * $h), [System.Drawing.PointF]::new($x + $w, $y + 0.50 * $h))
    $path.AddBezier(
        [System.Drawing.PointF]::new($x + $w, $y + 0.50 * $h), [System.Drawing.PointF]::new($x + $w, $y + 0.80 * $h),
        [System.Drawing.PointF]::new($x + 0.72 * $w, $y + $h), [System.Drawing.PointF]::new($x + 0.5 * $w, $y + $h))
    $path.AddBezier(
        [System.Drawing.PointF]::new($x + 0.5 * $w, $y + $h), [System.Drawing.PointF]::new($x + 0.28 * $w, $y + $h),
        [System.Drawing.PointF]::new($x, $y + 0.80 * $h), [System.Drawing.PointF]::new($x, $y + 0.50 * $h))
    $path.CloseFigure()
    return $path
}

function Add-ShieldBadge([System.Drawing.Bitmap]$bitmap, [System.Drawing.Color]$color) {
    $size = $bitmap.Width
    $g = New-BadgeGraphics $bitmap
    if ($size -eq 32) { $w = 10; $h = 12; $ring = 1.5 } else { $w = 6; $h = 7; $ring = 1 }
    $x = $size - $w - 1
    $y = $size - $h - 1
    $outer = Get-ShieldPath ($x - $ring) ($y - $ring) ($w + 2 * $ring) ($h + 2 * $ring)
    $g.FillPath([System.Drawing.Brushes]::White, $outer)
    $outer.Dispose()
    $brush = New-Object System.Drawing.SolidBrush($color)
    $inner = Get-ShieldPath $x $y $w $h
    $g.FillPath($brush, $inner)
    $inner.Dispose()
    $brush.Dispose()
    $g.Dispose()
}

# ---------------- 校验 ----------------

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

# 与 ClashBarX.Tests 的 TrayIconNativeTests 同一口径：16/32 双帧、BMP 头、掩码全零
function Assert-IcoStructure([string]$Path) {
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $count = [BitConverter]::ToUInt16($bytes, 4)
    $widths = @()
    for ($i = 0; $i -lt $count; $i++) {
        $width = [int]$bytes[6 + 16 * $i]
        if ($width -eq 0) { $width = 256 }
        $widths += $width
    }
    if (($widths -join ',') -ne '16,32') {
        throw "$Path 的帧尺寸应为 16,32，实际为 $($widths -join ',')"
    }
    for ($i = 0; $i -lt $count; $i++) {
        $entry = 6 + 16 * $i
        $width = [int]$bytes[$entry]
        $size = [BitConverter]::ToInt32($bytes, $entry + 8)
        $offset = [BitConverter]::ToInt32($bytes, $entry + 12)
        $xor = $width * $width * 4
        $mask = [int][Math]::Ceiling($width / 32) * 4 * $width
        $ok = [BitConverter]::ToInt32($bytes, $offset) -eq 40 -and
            [BitConverter]::ToInt32($bytes, $offset + 4) -eq $width -and
            [BitConverter]::ToInt32($bytes, $offset + 8) -eq $width * 2 -and
            [BitConverter]::ToUInt16($bytes, $offset + 14) -eq 32 -and
            [BitConverter]::ToInt32($bytes, $offset + 16) -eq 0 -and
            $size -eq (40 + $xor + $mask)
        if (-not $ok) {
            throw "$Path 第 $i 帧不是 BMP 帧（应为 40 字节头、高为两倍像素高、32bpp、未压缩）"
        }
        for ($k = $offset + 40 + $xor; $k -lt $offset + $size; $k++) {
            if ($bytes[$k] -ne 0) {
                throw "$Path 第 $i 帧的 AND 掩码应为全零"
            }
        }
    }
}

# ---------------- 与仓库资产比对 ----------------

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

# ---------------- 预览图 ----------------

function Draw-IconScaled([System.Drawing.Graphics]$g, [System.Drawing.Bitmap]$icon, [int]$scale, [System.Drawing.Color]$background, [int]$x0, [int]$y0) {
    $size = $icon.Width
    $rect = New-Object System.Drawing.Rectangle(0, 0, $size, $size)
    $data = $icon.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $buffer = New-Object byte[] ($data.Stride * $size)
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buffer, 0, $buffer.Length)
    $stride = $data.Stride
    $icon.UnlockBits($data)

    # 逐像素按 alpha 合成到任务栏底色，再按 scale 放大填充（最近邻，便于看清像素）
    $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Black)
    for ($y = 0; $y -lt $size; $y++) {
        for ($x = 0; $x -lt $size; $x++) {
            $o = $y * $stride + $x * 4
            $a = [int]$buffer[$o + 3]
            $r = [int](([int]$buffer[$o + 2] * $a + $background.R * (255 - $a)) / 255)
            $gChannel = [int](([int]$buffer[$o + 1] * $a + $background.G * (255 - $a)) / 255)
            $b = [int](([int]$buffer[$o] * $a + $background.B * (255 - $a)) / 255)
            $brush.Color = [System.Drawing.Color]::FromArgb($r, $gChannel, $b)
            $g.FillRectangle($brush, $x0 + $x * $scale, $y0 + $y * $scale, $scale, $scale)
        }
    }
    $brush.Dispose()
}

function New-StatePreview($Rows, [string]$Path8x, [string]$Path1x) {
    $light = [System.Drawing.Color]::FromArgb(242, 242, 242)
    $dark = [System.Drawing.Color]::FromArgb(32, 32, 32)
    $font = New-Object System.Drawing.Font('Microsoft YaHei UI', 11)
    $text = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(40, 40, 40))
    $border = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(200, 200, 200))

    # 8 倍放大：行＝状态，列＝16px/32px × 浅色/深色任务栏底色
    $scale = 8
    $cell = 32 * $scale
    $labelWidth = 150
    $headerHeight = 34
    $columns = @(
        @('16px · 浅色任务栏', 16, $light),
        @('16px · 深色任务栏', 16, $dark),
        @('32px · 浅色任务栏', 32, $light),
        @('32px · 深色任务栏', 32, $dark)
    )
    $width = $labelWidth + $columns.Count * $cell
    $height = $headerHeight + $Rows.Count * $cell
    $bitmap = New-Object System.Drawing.Bitmap($width, $height)
    $g = [System.Drawing.Graphics]::FromImage($bitmap)
    $g.Clear([System.Drawing.Color]::White)
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    for ($c = 0; $c -lt $columns.Count; $c++) {
        $g.DrawString($columns[$c][0], $font, $text, $labelWidth + $c * $cell + 6, 8)
    }
    for ($r = 0; $r -lt $Rows.Count; $r++) {
        $y = $headerHeight + $r * $cell
        $g.DrawString($Rows[$r].Label, $font, $text, 6, $y + $cell / 2 - 11)
        for ($c = 0; $c -lt $columns.Count; $c++) {
            $x = $labelWidth + $c * $cell
            $background = $columns[$c][2]
            $bgBrush = New-Object System.Drawing.SolidBrush($background)
            $g.FillRectangle($bgBrush, $x, $y, $cell, $cell)
            $bgBrush.Dispose()
            $size = $columns[$c][1]
            $icon = $Rows[$r].Icons[$size]
            $offset = ($cell - $size * $scale) / 2
            Draw-IconScaled $g $icon $scale $background ($x + $offset) ($y + $offset)
            $g.DrawRectangle($border, $x, $y, $cell - 1, $cell - 1)
        }
    }
    $g.Dispose()
    $bitmap.Save($Path8x, [System.Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()

    # 原始尺寸：模拟任务栏条，浅色与深色各一条，每条含 16px 行与 32px 行
    $stripHeight = 8 + 16 + 12 + 32 + 8
    $stripWidth = $labelWidth + $Rows.Count * 40 + 16
    $totalHeight = 2 * $stripHeight + 16
    $bitmap = New-Object System.Drawing.Bitmap($stripWidth, $totalHeight)
    $g = [System.Drawing.Graphics]::FromImage($bitmap)
    $g.Clear([System.Drawing.Color]::White)
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    $y0 = 6
    foreach ($entry in @(@('浅色任务栏', $light), @('深色任务栏', $dark))) {
        $background = $entry[1]
        $bgBrush = New-Object System.Drawing.SolidBrush($background)
        $g.FillRectangle($bgBrush, 0, $y0, $stripWidth, $stripHeight)
        $bgBrush.Dispose()
        $labelBrush = New-Object System.Drawing.SolidBrush($(if ($background -eq $light) { [System.Drawing.Color]::FromArgb(40, 40, 40) } else { [System.Drawing.Color]::FromArgb(230, 230, 230) }))
        $g.DrawString($entry[0], $font, $labelBrush, 6, ($y0 + 24))
        $labelBrush.Dispose()
        $x = $labelWidth
        foreach ($row in $Rows) {
            Draw-IconScaled $g $row.Icons[16] 1 $background $x ($y0 + 10)
            Draw-IconScaled $g $row.Icons[32] 1 $background $x ($y0 + 8 + 16 + 12)
            $x += 40
        }
        $y0 += $stripHeight + 4
    }
    $g.Dispose()
    $bitmap.Save($Path1x, [System.Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()
    $font.Dispose()
    $text.Dispose()
    $border.Dispose()
    Write-Output "已生成 $Path8x"
    Write-Output "已生成 $Path1x"
}

# ---------------- 模式 ----------------

$appRoot = [System.IO.Path]::GetFullPath($AppRoot)
$assets = Join-Path $appRoot "Assets"

if ($StateSamples) {
    # 基底用仓库内现有图标：Logo 与睡眠原样复制，运行中 / TUN 在现有帧像素上叠角标（不重采样）
    $committedLogo = Join-Path $assets "tray.ico"
    $committedSleep = Join-Path $assets "tray-sleep.ico"
    $sampleDir = [System.IO.Path]::GetFullPath($SampleDir)
    $rows = @(
        @{ Label = 'Logo'; Icons = @{} },
        @{ Label = '运行中（绿色圆点）'; Icons = @{} },
        @{ Label = '睡眠（现有淡化形态）'; Icons = @{} },
        @{ Label = 'TUN（蓝色盾牌）'; Icons = @{} },
        @{ Label = 'TUN 备选（绿色盾牌）'; Icons = @{} }
    )
    $runBitmaps = @()
    $tunBitmaps = @()
    foreach ($size in 16, 32) {
        $logoBitmap = Read-IcoFrameBitmap $committedLogo $size
        $rows[0].Icons[$size] = $logoBitmap

        $runBitmap = Read-IcoFrameBitmap $committedLogo $size
        Add-DotBadge $runBitmap $RunningColor
        $rows[1].Icons[$size] = $runBitmap
        $runBitmaps += $runBitmap

        $rows[2].Icons[$size] = Read-IcoFrameBitmap $committedSleep $size

        $tunBitmap = Read-IcoFrameBitmap $committedLogo $size
        Add-ShieldBadge $tunBitmap $TunColor
        $rows[3].Icons[$size] = $tunBitmap
        $tunBitmaps += $tunBitmap

        $tunAltBitmap = Read-IcoFrameBitmap $committedLogo $size
        Add-ShieldBadge $tunAltBitmap $TunAltColor
        $rows[4].Icons[$size] = $tunAltBitmap
    }

    New-Item -ItemType Directory -Path $sampleDir -Force | Out-Null
    Copy-Item $committedLogo (Join-Path $sampleDir "tray.ico") -Force
    Copy-Item $committedSleep (Join-Path $sampleDir "tray-sleep.ico") -Force
    Write-Ico $runBitmaps (Join-Path $sampleDir "tray-run.ico")
    Write-Ico $tunBitmaps (Join-Path $sampleDir "tray-tun.ico")
    foreach ($name in "tray.ico", "tray-run.ico", "tray-sleep.ico", "tray-tun.ico") {
        $path = Join-Path $sampleDir $name
        Assert-IcoStructure $path
        Assert-IcoLoadable $path
        Write-Output "  ${name}: 结构与可加载校验通过"
    }
    New-StatePreview $rows (Join-Path $sampleDir "preview-8x.png") (Join-Path $sampleDir "preview-1x.png")
    foreach ($row in $rows) { foreach ($bitmap in $row.Icons.Values) { $bitmap.Dispose() } }
    return
}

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
            Assert-IcoStructure $committed
            Assert-IcoLoadable $committed
            if ($name -eq "tray.ico") {
                Compare-Ico $generated $committed
            } else {
                Write-Output "  ${name}: BMP 帧结构正确且可加载（手工资产，脚本不比对）"
            }
        }
        if (Test-Path $SampleDir) {
            foreach ($name in "tray.ico", "tray-run.ico", "tray-sleep.ico", "tray-tun.ico") {
                $sample = Join-Path $SampleDir $name
                if (Test-Path $sample) {
                    Assert-IcoStructure $sample
                    Assert-IcoLoadable $sample
                    Write-Output "  样图 ${name}: 结构与可加载校验通过"
                }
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
Assert-IcoStructure (Join-Path $assets "tray.ico")
Assert-IcoLoadable (Join-Path $assets "tray.ico")
