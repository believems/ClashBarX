# Windows 图标资产再生成口径（Avalonia 发货轨）

> 背景：WPF 保底轨已退役冻结（IL3HVD，见 `windows/FROZEN.md`），但**图标生成脚本仍可用**——
> `windows/scripts/generate-app-icon.ps1` 已参数化 `-AppRoot`（:9），
> **调用它不算解冻**（调用不修改脚本本身，脚本内容属冻结只读）。

## 资产源

品牌图标源在 **macOS 线**：`Sources/ClashBar/Resources/Assets.xcassets`
（`BrandLogo.imageset/logo.png`、`BrandRun.imageset/icon-run.png`、
`BrandSleep.imageset/icon-sleep.png`、`BrandTun.imageset/icon-tun.png`）。
双平台同源设计，改品牌图标时先改 Mac 侧 imageset，再按下面口径再生 Windows 资产。

## 四个 tray ico（可脚本再生）

在**仓库根**、**Windows PowerShell** 下执行：

```powershell
powershell -NoProfile -File windows/scripts/generate-app-icon.ps1 `
  -AppRoot windows-avalonia/src/ClashBarX.Avalonia
```

产出（与 `ClashBarX.Avalonia.csproj:36-39` 的 `Content` 条目逐名对应）：

| 文件 | 源 imageset | 尺寸 |
|---|---|---|
| `Assets/tray.ico` | BrandLogo | 32 |
| `Assets/tray-run.ico` | BrandRun | 32 |
| `Assets/tray-sleep.ico` | BrandSleep | 32 |
| `Assets/tray-tun.ico` | BrandTun | 32 |

**已知副作用**：脚本还会在 `-AppRoot` 根目录产一个 `app.ico`（256/48/32/16 多尺寸，
原为 WPF 的 exe 嵌入图标）。**Avalonia 不用它**——`ClashBarX.Avalonia.csproj:13` 的
`ApplicationIcon` 指的是 `Assets\tray.ico`。该 `app.ico` 可删或忽略，**不要把它加进 csproj**。

**环境限制**：脚本用 `System.Drawing`，**只能在 Windows 上跑**（macOS/Linux 无该程序集）。
协调席本机为 ARM Mac，无法本机验证，须由 Windows 席实跑（IL3HVD 验收项 V7）。

## `Assets/app.png`（脚本不产，手工口径）

`ClashBarX.Avalonia.csproj:41` 以 `AvaloniaResource` 引入 `Assets\app.png`，
用作**自绘标题栏的 App 图标**（Avalonia `Image` 不能直载 ico 资源）。

其口径＝**`tray.ico` 的 64px 帧转 PNG**。脚本只产 ico 不产 png，故再生步骤：

1. 先按上面命令再生 `Assets/tray.ico`；
2. 从该 ico 取 64px 帧导出为 PNG，覆盖 `Assets/app.png`
   （可用任意图像工具；须保持透明背景与原尺寸一致，避免标题栏图标模糊或带白底）。

**是否补自动化脚本**：BOSS/协调席已定 **不补**（IL3HVD 决策点 D5）——零产品改动优先，
四个 tray ico 已可脚本再生，`app.png` 改动频率极低，手工口径足够。若将来频繁改品牌图标再议。

## 验收口径

再生后须核：四个 ico 与现资产**字节一致**（同源同尺寸同编码路径应一致），
或差异可解释（如源 imageset 已更新）。差异不可解释时不得提交。
