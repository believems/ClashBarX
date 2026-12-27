# Windows 发布配图（T3 · IL2SE4）

本目录与 `docs/public/windows-home-{light,dark}.png` 为 v1.3.0 Windows（Avalonia + NativeAOT）发布配图。

## 来源与口径（务必保持）

- **数据＝取证 fixture 假数据**，非任何真实用户数据：由 `windows-avalonia/tools/fixture/materialize.py` 物化
  （配置 `sub-a.yaml`/`sub-b.yaml`、订阅源「云雾订阅」「星辰订阅」、节点「香港 aw2」等，66 节点 / 8 组 / 157 规则）。
  画面不含真实订阅名、公司服务名或真实用户名路径。
- **渲染＝应用内离屏取证渲染**（`CLASHBARX_VISUAL_DUMP` + `CLASHBARX_VISUAL_SCALE=1`）。
  home 两图于 2026-12-15 按 TL-90~107 终视觉重拍（IL2SE4 增量：TL-91/92/102 改了 win-proxy 首页观感），
  取自 `feature/win-visual-align`@cfb5543（含 TL-01~107）干净树在开发机同源重建的 NativeAOT 包
  （exe SHA256 前8 `7b14b1bf`，37,876,736 B 与正式包同字节数）；正式发版包（SHA256 前8 `D4768CA4`）由真机以
  同一 cfb5543 干净树构建，NativeAOT 跨机不比特级可复现故 SHA 不同、源码同一（BOSS 2026-12-15 批准同源重建重拍）。
  其余六图仍为 @d28b705（含 TL-01~89）基线（exe SHA256 前8 `4783c0dc`；其中 win-conn/win-logs 整窗图标题栏
  配置钮为 TL-91 前形态）。
- **每张 1 倍率原始 PNG，不裁剪、不缩放**，全不透明（alpha=255）。本机屏幕 200% 缩放，活窗截屏会得 2x，
  故统一用离屏 1x 渲染保证「1 倍率」口径。
- 说明：home / conn / logs 全窗图含取证强制显示的「代理守护」信息横幅（dump 模式 `EnsureInfobarAsync` 为覆盖
  infobar-guard 面而硬编码显示），属取证渲染产物，展示的是守护功能本身。

## 清单

| 文件 | 面 | 主题 | 尺寸 |
| --- | --- | --- | --- |
| `docs/public/windows-home-light.png` | win-proxy（主窗首页） | 浅色 | 880×600 |
| `docs/public/windows-home-dark.png` | win-proxy（主窗首页） | 深色 | 880×600 |
| `windows-flyout-light.png` | flyout-nodes（托盘左键快速面板） | 浅色 | 360×520 |
| `windows-flyout-dark.png` | flyout-nodes（托盘左键快速面板） | 深色 | 360×520 |
| `windows-traymenu-light.png` | menu-tray（托盘右键菜单） | 浅色 | 169×510 |
| `windows-traymenu-dark.png` | menu-tray（托盘右键菜单） | 深色 | 169×510 |
| `windows-conn-dark.png` | win-conn（连接页） | 深色 | 880×600 |
| `windows-logs-dark.png` | win-logs（日志页） | 深色 | 880×600 |

README 主窗两图引用位置（60–66 行）不变，仅替换 PNG 内容。