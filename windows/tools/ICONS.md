# Windows 图标资产再生成口径（Avalonia 发货轨）

> 脚本：`windows/scripts/generate-app-icon.ps1`（基于 System.Drawing，只能在 Windows 上跑）。
> 帧一律写 **BMP**（BITMAPINFOHEADER + 自底向上 BGRA + 全零 AND 掩码）：应用内 `TrayIconNative`
> 用 `CreateIconFromResourceEx` 造 HICON，该 API 只接受 BMP 帧，PNG 压缩帧会在运行时加载失败。

## 资产源

品牌图标源在 **macOS 线**：`Sources/ClashBar/Resources/Assets.xcassets`
（`BrandLogo.imageset/logo.png`、`BrandRun.imageset/icon-run.png`、
`BrandSleep.imageset/icon-sleep.png`、`BrandTun.imageset/icon-tun.png`）。

BrandLogo 是品牌图标（白猫）；BrandRun / BrandSleep / BrandTun 是**黑色模板图**（RGB 全 0、仅带 alpha，
macOS 按菜单栏明暗自动着色）——直接缩放只会得到黑色图形，不能原样用作 Windows 托盘图标。

## tray.ico（可脚本再生）

在**仓库根**、Windows PowerShell 下执行：

```powershell
# 重写 src/ClashBarX/app.ico 与 src/ClashBarX/Assets/tray.ico
powershell -NoProfile -File windows/scripts/generate-app-icon.ps1

# 生成到临时目录并与仓库内 ico 比对、逐帧校验可加载，不写仓库
powershell -NoProfile -File windows/scripts/generate-app-icon.ps1 -Verify
```

- 默认输出 `windows/src/ClashBarX/Assets/tray.ico`（16/32 双帧）；可用 `-AppRoot` 改目录。
- 副作用：工程根多出一个 `app.ico`（256/48/32/16）。csproj 不用它（`ApplicationIcon` 指
  `Assets\tray.ico`），可删，**不要加进 csproj**。
- 脚本写完后逐帧调用 `CreateIconFromResourceEx` 自检；`-Verify` 还会校验仓库内四枚 ico 的帧均可加载。

### 与仓库内 tray.ico 的字节差异（已知、可解释）

仓库内 `Assets/tray.ico` 是 2026-12-13 批3（`7b0fceb`）用未记录的临时工具生成的，不是本脚本的产物。2027-01-03 实测：

- **结构逐字节一致**：目录、各帧 BITMAPINFOHEADER、AND 掩码、帧长度全部相同（5430 字节）。
- **像素差异来自缩放内核不同**：32px 帧 101/1024 个像素有差，通道差 ≤ 2/255；16px 帧 101/256 个像素有差，
  其中通道差 > 16 的 7 处全部是 alpha ≤ 13 的透明边缘像素（颜色残留），肉眼不可辨。
- 已排除 GDI+ 的其他插值模式、WPF 的三种缩放模式与 Pillow，精确内核未知，因此**不承诺逐字节一致**。
- 品牌 logo 更新时，直接用脚本重生成 `tray.ico` 即可；以 `-Verify` 报告确认结构一致。

## 三个状态 ico（手工资产，脚本不生成、不覆盖）

`tray-run.ico` / `tray-sleep.ico` / `tray-tun.ico` 同样产自批3，是由 **logo 派生**的手工资产：
`tray-run.ico` 与 `tray.ico` 字节相同；`tray-tun.ico` 与 logo 仅个别像素不同；
`tray-sleep.ico` 是淡化后的 logo（没有完全不透明的像素）。

它们**不是**从名义源 BrandRun / BrandSleep / BrandTun 派生的（见上，那三张是黑色模板图）。
现状：Logo 与运行中两态相同，TUN 右下角带一块粗糙的黑底白纹角标，只有「睡眠」是独立形态。

**2027-01-03 起按「出样图后定稿」推进**：`generate-app-icon.ps1 -StateSamples` 在 `windows/tray-state-samples/`
生成四态样图与预览图（运行中＝绿色圆点角标，TUN＝蓝色盾牌角标，睡眠沿用现有淡化形态），口径见该目录 README。
样图不进 `Assets/`，BOSS 看图定稿后再出一版「替换资产」提交；在此之前脚本不会动 `Assets/` 内这三枚文件。

## `Assets/app.png`（脚本不产，手工口径）

`ClashBarX.csproj` 以 `AvaloniaResource` 引入 `Assets\app.png`，用作**自绘标题栏的 App 图标**
（Avalonia `Image` 不能直载 ico 资源）。其口径＝`tray.ico` 的 32px 帧转 PNG（32×32）。再生步骤：

1. 先按上面命令再生 `Assets/tray.ico`；
2. 从该 ico 取 32px 帧导出为 PNG，覆盖 `Assets/app.png`
   （可用任意图像工具；须保持透明背景与原尺寸一致，避免标题栏图标模糊或带白底）。

是否补自动化脚本：已定**不补**（WPF 退役决策 D5）——`app.png` 改动频率极低，手工口径足够。

## 验收口径

- 仓库内四枚 ico 的每一帧都必须是 `CreateIconFromResourceEx` 可加载的 BMP 帧。
  `generate-app-icon.ps1 -Verify` 与 `ClashBarX.Tests` 的 `TrayIconNativeTests` 都会校验。
- 样图目录 `windows/tray-state-samples/` 内的四枚 ico 同样受上述两项校验覆盖。
- 重生成 `tray.ico` 后以 `-Verify` 报告为准：结构一致、像素差异在上文范围内即可提交；
  结构不一致或任一帧不可加载时不得提交。
