# IL3HVE H6②：剪贴板真机占用制造（协调席裁定手法，不涉提权）。
# 另起进程 OpenClipboard 后不释放，使取证 app 的复制失败；到点必释放（try/finally）。
# 红线：只占剪贴板，不碰正式数据、不切系统代理、不开 TUN、不结束任何非取证进程。
param([int]$Seconds = 240)

$ErrorActionPreference = "Stop"
Add-Type -Namespace Native -Name Clip -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool OpenClipboard(IntPtr hWndNewOwner);
[DllImport("user32.dll")] public static extern bool CloseClipboard();
'@

$held = [Native.Clip]::OpenClipboard([IntPtr]::Zero)
Write-Host "[clipboard-hold] held=$held pid=$PID seconds=$Seconds"
if (-not $held) { exit 2 }
try {
    Start-Sleep -Seconds $Seconds
}
finally {
    [Native.Clip]::CloseClipboard() | Out-Null
    Write-Host "[clipboard-hold] released pid=$PID"
}
