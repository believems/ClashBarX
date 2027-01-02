# Windows 托盘四态图标样图（待 BOSS 看图定稿）

BOSS 2027-01-03 拍板「出样图后定稿」。本目录是样图，**不是**应用使用的资产——`src/ClashBarX/Assets/`
内的四枚 ico 在定稿前保持原样，应用仍使用它们。

## 口径

| 状态 | 样图做法 |
|---|---|
| Logo | 现有品牌图标原样（复制 `Assets/tray.ico`） |
| 运行中 | 现有图标右下角加绿色圆点角标（16px：含白边 7px；32px：含白边 11px） |
| TUN | 现有图标右下角加蓝色盾牌角标；预览图另附绿色盾牌备选 |
| 睡眠 | 保持现有淡化形态（复制 `Assets/tray-sleep.ico`） |

角标直接画在现有 16px / 32px 帧的像素上，logo 本身不重采样、像素不变；白边用于在深色任务栏与白色猫身之间分界。

## 预览图

- `preview-8x.png`：四态（加 TUN 绿盾备选）× 16px / 32px × 浅色 / 深色任务栏底色，放大 8 倍（最近邻，便于看清像素）。
- `preview-1x.png`：原始尺寸，模拟浅色与深色任务栏条，每条含 16px 行与 32px 行。

## 再生成

仓库根、Windows PowerShell：

```powershell
powershell -NoProfile -File windows/scripts/generate-app-icon.ps1 -StateSamples
```

脚本只写本目录，不碰 `Assets/`；生成后逐枚校验帧结构与可加载性。定稿后，再出一版「替换资产」提交，
把选定的样图接入 `Assets/` 与 `generate-app-icon.ps1` 的默认生成流程。
