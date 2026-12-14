# 视觉比对差异表（两层：属性级对入库基线 / 盒级对 Windows 现场取数）

## 主题 light

自检（现场取数 vs 入库基线属性值）：不一致元素 0 个（一致）

### light / titlebar

映射 16 条；超差 79；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 6 个；豁免 5 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| button.app-logo | font.color | #FFFFFF | #616161 |  | attr |
| button.app-logo | radius.tl | 5.0 | 6 | 1.0 | attr |
| button.app-logo | radius.tr | 5.0 | 6 | 1.0 | attr |
| button.app-logo | radius.br | 5.0 | 6 | 1.0 | attr |
| button.app-logo | radius.bl | 5.0 | 6 | 1.0 | attr |
| button.app-logo | explicit.w | 20.0 | 42 | 22.0 | attr |
| button.app-logo | explicit.h | 20.0 | 32 | 12.0 | attr |
| button.app-logo | box.x | 15 | 786.5 | 771.5 | box |
| button.app-logo | box.y | 12.5 | 6.5 | -6.0 | box |
| span.pill.pill-accent | font.size | 11.0 | 11.5 | 0.5 | attr |
| span.pill.pill-accent | font.color | #0067C0 | #1B1B1B |  | attr |
| span.pill.pill-accent | radius.tl | 9.0 | 0 | -9.0 | attr |
| span.pill.pill-accent | radius.tr | 9.0 | 0 | -9.0 | attr |
| span.pill.pill-accent | radius.br | 9.0 | 0 | -9.0 | attr |
| span.pill.pill-accent | radius.bl | 9.0 | 0 | -9.0 | attr |
| span.pill.pill-accent | border.top | 1.0 | 0 | -1.0 | attr |
| span.pill.pill-accent | border.top.color | #0067C029 | - |  | attr |
| span.pill.pill-accent | border.right | 1.0 | 0 | -1.0 | attr |
| span.pill.pill-accent | border.right.color | #0067C029 | - |  | attr |
| span.pill.pill-accent | border.bottom | 1.0 | 0 | -1.0 | attr |
| span.pill.pill-accent | border.bottom.color | #0067C029 | - |  | attr |
| span.pill.pill-accent | border.left | 1.0 | 0 | -1.0 | attr |
| span.pill.pill-accent | border.left.color | #0067C029 | - |  | attr |
| span.pill.pill-accent | pad.right | 8.0 | 0 | -8.0 | attr |
| span.pill.pill-accent | pad.left | 8.0 | 0 | -8.0 | attr |
| span.pill.pill-accent | explicit.h | 18.0 | None |  | attr |
| span.pill.pill-accent | box.x | 111.5 | 651 | 539.5 | box |
| span.pill.pill-accent | box.w | 78.5 | 23 | -55.5 | box |
| span.pill.pill-accent | text |  | 本机 |  | text |
| span.pill.pill-accent > span | font.lineHeight | 11.0 | None |  | attr |
| span.pill.pill-accent > span | radius.tl | 0.0 | 9 | 9.0 | attr |
| span.pill.pill-accent > span | radius.tr | 0.0 | 9 | 9.0 | attr |
| span.pill.pill-accent > span | radius.br | 0.0 | 9 | 9.0 | attr |
| span.pill.pill-accent > span | radius.bl | 0.0 | 9 | 9.0 | attr |
| span.pill.pill-accent > span | border.top | 0 | 1 | 1 | attr |
| span.pill.pill-accent > span | border.right | 0 | 1 | 1 | attr |
| span.pill.pill-accent > span | border.bottom | 0 | 1 | 1 | attr |
| span.pill.pill-accent > span | border.left | 0 | 1 | 1 | attr |
| span.pill.pill-accent > span | pad.right | 0.0 | 8 | 8.0 | attr |
| span.pill.pill-accent > span | pad.left | 0.0 | 8 | 8.0 | attr |
| span.pill.pill-accent > span | box.x | 136.5 | 113 | -23.5 | box |
| span.pill.pill-accent > span | box.y | 17 | 13 | -4 | box |
| span.pill.pill-accent > span | box.w | 44.5 | 88 | 43.5 | box |
| span.pill.pill-accent > span | box.h | 11 | 18.5 | 7.5 | box |
| span.pill.pill-accent > span | text | 香港 aw2 |  |  | text |
| button.machine-btn | font.size | 11.5 | 12.5 | 1.0 | attr |
| button.machine-btn | radius.tl | 6.0 | 5 | -1.0 | attr |
| button.machine-btn | radius.tr | 6.0 | 5 | -1.0 | attr |
| button.machine-btn | radius.br | 6.0 | 5 | -1.0 | attr |
| button.machine-btn | radius.bl | 6.0 | 5 | -1.0 | attr |
| button.machine-btn | border.top | 1.0 | 0 | -1.0 | attr |
| button.machine-btn | border.top.color | #E5E5E5 | - |  | attr |
| button.machine-btn | border.right | 1.0 | 0 | -1.0 | attr |
| button.machine-btn | border.right.color | #E5E5E5 | - |  | attr |
| button.machine-btn | border.bottom | 1.0 | 0 | -1.0 | attr |
| button.machine-btn | border.bottom.color | #E5E5E5 | - |  | attr |
| button.machine-btn | border.left | 1.0 | 0 | -1.0 | attr |
| button.machine-btn | border.left.color | #E5E5E5 | - |  | attr |
| button.machine-btn | pad.right | 9.0 | 0 | -9.0 | attr |
| button.machine-btn | pad.left | 9.0 | 0 | -9.0 | attr |
| button.machine-btn | explicit.h | 26.0 | 20 | -6.0 | attr |
| button.machine-btn | box.x | 645 | 15 | -630 | box |
| button.machine-btn | box.y | 9.5 | 12 | 2.5 | box |
| button.machine-btn | box.w | 60 | 20 | -40 | box |
| button.machine-btn | text | 本机 |  |  | text |
| button.icon-btn[1] | box.x | 715 | 603 | -112 | box |
| button.icon-btn[2] | box.x | 751 | 723 | -28 | box |
| div.win-controls | font.color | #1B1B1B | #616161 |  | attr |
| div.win-controls | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.win-controls | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.win-controls | radius.br | 0.0 | 6 | 6.0 | attr |
| div.win-controls | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.win-controls | box.w | 84 | 42.5 | -41.5 | box |
| div.win-controls > button.win-btn | explicit.w | 42.0 | None |  | attr |
| div.win-controls > button.win-btn | explicit.h | 32.0 | None |  | attr |
| div.win-controls > button.win-btn.close | explicit.w | 42.0 | None |  | attr |
| div.win-controls > button.win-btn.close | explicit.h | 32.0 | None |  | attr |
| div.win-controls > button.win-btn.close | box.x | 829 | 786.5 | -42.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：Border.-×3, TextBlock.-×1, Border.core-btns×1, Button.machine-btn×1

- 豁免 `span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `span.dot.dot-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `span.core-btns`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `span.core-btns > button.icon-btn[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `span.core-btns > button.icon-btn[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / statusbar

映射 13 条；超差 18；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）1 组 5 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.sb-left | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left | font.color | #616161 | #1B1B1B |  | attr |
| div.sb-left | box.x | 15 | 837 | 822 | box |
| div.sb-left | box.w | 350.5 | 28 | -322.5 | box |
| div.sb-left > span.dot.dot-ok | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left > span.dot.dot-ok | font.color | #616161 | #1B1B1B |  | attr |
| div.sb-left > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.sb-left > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.sb-left > span.dot.dot-ok | box.x | 15 | 791 | 776 | box |
| div.sb-left > span.dot.dot-ok | box.y | 579.5 | 576 | -3.5 | box |
| div.sb-left > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left > span | font.weight | 600 | 400 | -200 | attr |
| div.sb-left > span | box.x | 30 | 15 | -15 | box |
| div.sb-left > span | box.y | 576 | 568 | -8 | box |
| div.sb-left > span | box.w | 130.5 | 849.5 | 719.0 | box |
| div.sb-left > span | box.h | 15 | 31 | 16 | box |
| div.sb-left > span | text | 运行中 · mihomo v1.19.34 |  |  | text |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：TextBlock.-×5

- 豁免 `div.sb-center`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-center > span.rate-down`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-center > span.rate-down > span.rate-down-v`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-center > span.rate-up`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-center > span.rate-up > span.rate-up-v`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-right`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-right > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-right > span > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-right > button.ver-item`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / infobar-guard

映射 3 条；超差 4；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| span.grow | margin.left | 0.0 | 10 | 10.0 | attr |
| span.grow | box.y | 112 | 110.5 | -1.5 | box |
| span.grow | box.w | 312 | 322.5 | 10.5 | box |

未覆盖基线元素：

### light / tabs

映射 7 条；超差 27；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 12 个；豁免 1 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| button[1] | font.weight | 400 | 600 | 200 | attr |
| button[1] | font.color | #616161 | #0067C0 |  | attr |
| button[1] | box.x | 152.5 | 9 | -143.5 | box |
| button[1] | text | 规则 |  |  | text |
| button[2] | font.weight | 400 | 600 | 200 | attr |
| button[2] | font.color | #616161 | #0067C0 |  | attr |
| button[2] | box.x | 296.5 | 9 | -287.5 | box |
| button[2] | text | 连接 |  |  | text |
| button[3] | font.weight | 400 | 600 | 200 | attr |
| button[3] | font.color | #616161 | #0067C0 |  | attr |
| button[3] | box.x | 440 | 9 | -431 | box |
| button[3] | text | 日志 |  |  | text |
| button[4] | font.weight | 400 | 600 | 200 | attr |
| button[4] | font.color | #616161 | #0067C0 |  | attr |
| button[4] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[4] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[4] | box.x | 583.5 | 9 | -574.5 | box |
| button[4] | box.y | 45 | 81 | 36 | box |
| button[4] | box.h | 39 | 3 | -36 | box |
| button[4] | text | 网络 |  |  | text |
| button[5] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[5] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[5] | box.x | 727.5 | 297 | -430.5 | box |
| button[5] | box.y | 45 | 81 | 36 | box |
| button[5] | box.h | 39 | 3 | -36 | box |
| button[5] | text | 设置 |  |  | text |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：TabItem.-×6, TextBlock.-×6

- 豁免 `button.on`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / page-proxy

映射 125 条；超差 1040；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）18 组 141 个；豁免 37 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.proxy-toolbar | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar | radius.br | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar | margin.left | 0.0 | 2 | 2.0 | attr |
| div.proxy-toolbar | box.x | 21 | 702.5 | 681.5 | box |
| div.proxy-toolbar | box.y | 153 | 165 | 12 | box |
| div.proxy-toolbar | box.w | 828 | 10.5 | -817.5 | box |
| div.proxy-toolbar | box.h | 34 | 10.5 | -23.5 | box |
| div.proxy-toolbar > span.page-title | font.size | 15.0 | 12.5 | -2.5 | attr |
| div.proxy-toolbar > span.page-title | font.weight | 600 | 400 | -200 | attr |
| div.proxy-toolbar > span.page-title | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.proxy-toolbar > span.page-title | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.proxy-toolbar > span.page-title | radius.br | 0.0 | 7 | 7.0 | attr |
| div.proxy-toolbar > span.page-title | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.proxy-toolbar > span.page-title | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.page-title | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.page-title | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.page-title | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.page-title | pad.top | 0.0 | 3 | 3.0 | attr |
| div.proxy-toolbar > span.page-title | pad.right | 0.0 | 3 | 3.0 | attr |
| div.proxy-toolbar > span.page-title | pad.bottom | 0.0 | 3 | 3.0 | attr |
| div.proxy-toolbar > span.page-title | pad.left | 0.0 | 3 | 3.0 | attr |
| div.proxy-toolbar > span.page-title | box.x | 21 | 63 | 42 | box |
| div.proxy-toolbar > span.page-title | box.y | 160 | 153 | -7 | box |
| div.proxy-toolbar > span.page-title | box.w | 30 | 175 | 145 | box |
| div.proxy-toolbar > span.page-title | box.h | 20 | 34.5 | 14.5 | box |
| div.proxy-toolbar > span.page-title | text | 代理 |  |  | text |
| div.proxy-toolbar > div.seg | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.proxy-toolbar > div.seg | radius.tl | 7.0 | 6 | -1.0 | attr |
| div.proxy-toolbar > div.seg | radius.tr | 7.0 | 6 | -1.0 | attr |
| div.proxy-toolbar > div.seg | radius.br | 7.0 | 6 | -1.0 | attr |
| div.proxy-toolbar > div.seg | radius.bl | 7.0 | 6 | -1.0 | attr |
| div.proxy-toolbar > div.seg | pad.top | 3.0 | 0 | -3.0 | attr |
| div.proxy-toolbar > div.seg | pad.right | 3.0 | 10 | 7.0 | attr |
| div.proxy-toolbar > div.seg | pad.bottom | 3.0 | 0 | -3.0 | attr |
| div.proxy-toolbar > div.seg | pad.left | 3.0 | 10 | 7.0 | attr |
| div.proxy-toolbar > div.seg | box.x | 63 | 576 | 513 | box |
| div.proxy-toolbar > div.seg | box.y | 153 | 157 | 4 | box |
| div.proxy-toolbar > div.seg | box.w | 168 | 111 | -57 | box |
| div.proxy-toolbar > div.seg | box.h | 34 | 26.5 | -7.5 | box |
| div.proxy-toolbar > div.seg > button.on | font.size | 12.0 | 11.5 | -0.5 | attr |
| div.proxy-toolbar > div.seg > button.on | font.weight | 600 | 400 | -200 | attr |
| div.proxy-toolbar > div.seg > button.on | font.color | #0067C0 | #1B1B1B |  | attr |
| div.proxy-toolbar > div.seg > button.on | radius.tl | 5.0 | 6 | 1.0 | attr |
| div.proxy-toolbar > div.seg > button.on | radius.tr | 5.0 | 6 | 1.0 | attr |
| div.proxy-toolbar > div.seg > button.on | radius.br | 5.0 | 6 | 1.0 | attr |
| div.proxy-toolbar > div.seg > button.on | radius.bl | 5.0 | 6 | 1.0 | attr |
| div.proxy-toolbar > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | pad.right | 14.0 | 10 | -4.0 | attr |
| div.proxy-toolbar > div.seg > button.on | pad.left | 14.0 | 10 | -4.0 | attr |
| div.proxy-toolbar > div.seg > button.on | explicit.h | 26.0 | None |  | attr |
| div.proxy-toolbar > div.seg > button.on | box.x | 67 | 576 | 509 | box |
| div.proxy-toolbar > div.seg > button.on | box.w | 52 | 111 | 59 | box |
| div.proxy-toolbar > div.seg > button.on | text | 规则 |  |  | text |
| div.proxy-toolbar > div.seg > button[1] | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.proxy-toolbar > div.seg > button[1] | font.color | #616161 | #1B1B1B |  | attr |
| div.proxy-toolbar > div.seg > button[1] | radius.tl | 5.0 | 8 | 3.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | radius.tr | 5.0 | 8 | 3.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | radius.br | 5.0 | 8 | 3.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | radius.bl | 5.0 | 8 | 3.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | pad.right | 14.0 | 0 | -14.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | pad.left | 14.0 | 0 | -14.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | explicit.h | 26.0 | None |  | attr |
| div.proxy-toolbar > div.seg > button[1] | box.x | 121 | 21 | -100 | box |
| div.proxy-toolbar > div.seg > button[1] | box.y | 157 | 237.5 | 80.5 | box |
| div.proxy-toolbar > div.seg > button[1] | box.w | 52 | 838.5 | 786.5 | box |
| div.proxy-toolbar > div.seg > button[1] | text | 全局 |  |  | text |
| div.proxy-toolbar > div.seg > button[2] | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.proxy-toolbar > div.seg > button[2] | font.color | #616161 | #1B1B1B |  | attr |
| div.proxy-toolbar > div.seg > button[2] | radius.tl | 5.0 | 0 | -5.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | radius.tr | 5.0 | 0 | -5.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | radius.br | 5.0 | 0 | -5.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | radius.bl | 5.0 | 0 | -5.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | pad.right | 14.0 | 16 | 2.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | pad.left | 14.0 | 16 | 2.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | explicit.h | 26.0 | 64 | 38.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | box.x | 175 | 21.5 | -153.5 | box |
| div.proxy-toolbar > div.seg > button[2] | box.y | 157 | 238.5 | 81.5 | box |
| div.proxy-toolbar > div.seg > button[2] | box.w | 52 | 837 | 785 | box |
| div.proxy-toolbar > div.seg > button[2] | text | 直连 |  |  | text |
| div.proxy-toolbar > span.grow | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.proxy-toolbar > span.grow | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.grow | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.grow | radius.br | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.grow | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.grow | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.grow | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.grow | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.grow | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.grow | pad.right | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.grow | pad.left | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.grow | box.x | 243 | 576 | 333 | box |
| div.proxy-toolbar > span.grow | box.y | 170 | 157 | -13 | box |
| div.proxy-toolbar > span.grow | box.w | 328.5 | 111 | -217.5 | box |
| div.proxy-toolbar > span.grow | box.h | 0 | 26.5 | 26.5 | box |
| div.proxy-toolbar > button.btn.btn-sm | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | radius.br | 6.0 | 0 | -6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.top | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.top.color | #E5E5E5 | - |  | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.right | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.right.color | #E5E5E5 | - |  | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.bottom.color | #E5E5E5 | - |  | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.left | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.left.color | #E5E5E5 | - |  | attr |
| div.proxy-toolbar > button.btn.btn-sm | pad.right | 10.0 | 16 | 6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | pad.left | 10.0 | 16 | 6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | explicit.h | 26.0 | 64 | 38.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | box.x | 583.5 | 21.5 | -562.0 | box |
| div.proxy-toolbar > button.btn.btn-sm | box.y | 157 | 304 | 147 | box |
| div.proxy-toolbar > button.btn.btn-sm | box.w | 88 | 837 | 749 | box |
| div.proxy-toolbar > button.btn.btn-sm | text | 复制命令 |  |  | text |
| div.proxy-toolbar > span.tun-ctl | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl | radius.br | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.tun-ctl | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.tun-ctl | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.tun-ctl | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.tun-ctl | pad.right | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.tun-ctl | pad.left | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.tun-ctl | box.x | 683.5 | 576 | -107.5 | box |
| div.proxy-toolbar > span.tun-ctl | box.y | 162 | 157 | -5 | box |
| div.proxy-toolbar > span.tun-ctl | box.w | 61.5 | 111 | 49.5 | box |
| div.proxy-toolbar > span.tun-ctl | box.h | 16 | 26.5 | 10.5 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.top.color | #0067C0 | #E5E5E5 |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.right.color | #0067C0 | #E5E5E5 |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.bottom.color | #0067C0 | #E5E5E5 |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.left.color | #0067C0 | #E5E5E5 |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | pad.right | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | pad.left | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | explicit.w | 32.0 | None |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | explicit.h | 16.0 | None |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.x | 683.5 | 576 | -107.5 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.y | 162 | 157 | -5 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | state | checked | - |  | state |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | font.weight | 600 | 400 | -200 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | radius.br | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | margin.left | 0.0 | 2 | 2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.x | 721.5 | 702.5 | -19.0 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.y | 162.5 | 165 | 2.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.w | 23.5 | 10.5 | -13.0 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.h | 15 | 10.5 | -4.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | text | TUN |  |  | text |
| div.proxy-toolbar > select.field | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.proxy-toolbar > select.field | border.top | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > select.field | border.top.color | #E5E5E5 | - |  | attr |
| div.proxy-toolbar > select.field | border.right | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > select.field | border.right.color | #E5E5E5 | - |  | attr |
| div.proxy-toolbar > select.field | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > select.field | border.bottom.color | #E5E5E5 | - |  | attr |
| div.proxy-toolbar > select.field | border.left | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > select.field | border.left.color | #E5E5E5 | - |  | attr |
| div.proxy-toolbar > select.field | pad.right | 26.0 | 0 | -26.0 | attr |
| div.proxy-toolbar > select.field | pad.left | 10.0 | 0 | -10.0 | attr |
| div.proxy-toolbar > select.field | margin.left | 0.0 | 2 | 2.0 | attr |
| div.proxy-toolbar > select.field | explicit.w | 92.0 | 10 | -82.0 | attr |
| div.proxy-toolbar > select.field | explicit.h | 26.0 | 10 | -16.0 | attr |
| div.proxy-toolbar > select.field | box.x | 757 | 702.5 | -54.5 | box |
| div.proxy-toolbar > select.field | box.y | 157 | 165 | 8 | box |
| div.zone[1] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.zone[1] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.zone[1] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.zone[1] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.zone[1] | margin.left | 0.0 | 2 | 2.0 | attr |
| div.zone[1] | box.x | 21 | 702.5 | 681.5 | box |
| div.zone[1] | box.y | 203 | 165 | -38 | box |
| div.zone[1] | box.w | 828 | 10.5 | -817.5 | box |
| div.zone[1] | box.h | 164 | 10.5 | -153.5 | box |
| div.zone[1] > div.zone-head | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.zone[1] > div.zone-head | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.zone[1] > div.zone-head | radius.br | 0.0 | 6 | 6.0 | attr |
| div.zone[1] > div.zone-head | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.zone[1] > div.zone-head | margin.left | 0.0 | 2 | 2.0 | attr |
| div.zone[1] > div.zone-head | box.x | 21 | 702.5 | 681.5 | box |
| div.zone[1] > div.zone-head | box.y | 203 | 165 | -38 | box |
| div.zone[1] > div.zone-head | box.w | 828 | 10.5 | -817.5 | box |

实现有原型无（类型.类 → 数）：Button.sm×11, TextBlock.-×43, Border.-×37, ComboBox.sm×1, TextBlock.page-title×1, RadioButton.seg-item×3, TextBlock.card-title×2, TextBlock.sub×9, Border.rowdiv×2, Border.card×5, ContentControl.pill accent×8, ListBoxItem.-×5, ContentControl.pill type-badge×4, TextBlock.node-name selected×1, ContentControl.pill type-badge fb-badge×1, TextBlock.node-name×4, TextBlock.sg-cur×1, Border.group-head×3

- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.lat-txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > button.icon-btn.n-test`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.pill.pill-muted.type-badge`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.lat-txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > button.icon-btn.n-test`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > button.zone-caret.folded`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.g-name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.pill.type-badge.fb-badge`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.pill.pill-accent.g-current`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > button.btn.btn-sm.g-test`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > button.zone-caret.folded`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.g-name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.pill.pill-accent.g-current`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > button.btn.btn-sm.g-test`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.sub.empty-note`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / page-rules

映射 105 条；超差 1411；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）22 组 1304 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.rule-stats | radius.tl | 0.0 | 8 | 8.0 | attr |
| div.rule-stats | radius.tr | 0.0 | 8 | 8.0 | attr |
| div.rule-stats | radius.br | 0.0 | 8 | 8.0 | attr |
| div.rule-stats | radius.bl | 0.0 | 8 | 8.0 | attr |
| div.rule-stats | border.top | 0 | 1 | 1 | attr |
| div.rule-stats | border.right | 0 | 1 | 1 | attr |
| div.rule-stats | border.bottom | 0 | 1 | 1 | attr |
| div.rule-stats | border.left | 0 | 1 | 1 | attr |
| div.rule-stats | box.x | 21 | 725.5 | 704.5 | box |
| div.rule-stats | box.y | 153 | 157.5 | 4.5 | box |
| div.rule-stats | box.w | 828 | 32 | -796 | box |
| div.rule-stats | box.h | 26 | 16 | -10 | box |
| div.rule-stats > span.page-title | font.size | 15.0 | 12.5 | -2.5 | attr |
| div.rule-stats > span.page-title | font.weight | 600 | 400 | -200 | attr |
| div.rule-stats > span.page-title | font.color | #1B1B1B | #616161 |  | attr |
| div.rule-stats > span.page-title | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.page-title | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.page-title | radius.br | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.page-title | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.page-title | box.x | 21 | 833 | 812 | box |
| div.rule-stats > span.page-title | box.y | 156 | 153 | -3 | box |
| div.rule-stats > span.page-title | box.w | 30 | 26.5 | -3.5 | box |
| div.rule-stats > span.page-title | box.h | 20 | 26.5 | 6.5 | box |
| div.rule-stats > span.page-title | text | 规则 |  |  | text |
| div.rule-stats > span.chip-stat[1] | font.color | #1B1B1B | #616161 |  | attr |
| div.rule-stats > span.chip-stat[1] | border.top | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[1] | border.top.color | #E5E5E5 | - |  | attr |
| div.rule-stats > span.chip-stat[1] | border.right | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[1] | border.right.color | #E5E5E5 | - |  | attr |
| div.rule-stats > span.chip-stat[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.rule-stats > span.chip-stat[1] | border.left | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[1] | border.left.color | #E5E5E5 | - |  | attr |
| div.rule-stats > span.chip-stat[1] | pad.right | 10.0 | 0 | -10.0 | attr |
| div.rule-stats > span.chip-stat[1] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.rule-stats > span.chip-stat[1] | explicit.h | 26.0 | None |  | attr |
| div.rule-stats > span.chip-stat[1] | box.x | 61 | 833 | 772 | box |
| div.rule-stats > span.chip-stat[1] | box.w | 68 | 26.5 | -41.5 | box |
| div.rule-stats > span.chip-stat[1] > b | font.weight | 600 | 400 | -200 | attr |
| div.rule-stats > span.chip-stat[1] > b | font.color | #1B1B1B | #616161 |  | attr |
| div.rule-stats > span.chip-stat[1] > b | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > b | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[1] > b | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[1] > b | radius.br | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[1] > b | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[1] > b | box.x | 72 | 833 | 761 | box |
| div.rule-stats > span.chip-stat[1] > b | box.y | 160 | 153 | -7 | box |
| div.rule-stats > span.chip-stat[1] > b | box.w | 19 | 26.5 | 7.5 | box |
| div.rule-stats > span.chip-stat[1] > b | box.h | 12.5 | 26.5 | 14.0 | box |
| div.rule-stats > span.chip-stat[1] > b | text | 146 |  |  | text |
| div.rule-stats > span.chip-stat[1] > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.rule-stats > span.chip-stat[1] > span | font.color | #616161 | #1B1B1B |  | attr |
| div.rule-stats > span.chip-stat[1] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > span | box.x | 95 | 21.5 | -73.5 | box |
| div.rule-stats > span.chip-stat[1] > span | box.y | 160.5 | 242.5 | 82.0 | box |
| div.rule-stats > span.chip-stat[1] > span | box.w | 23 | 837 | 814 | box |
| div.rule-stats > span.chip-stat[1] > span | box.h | 11.5 | 6280 | 6268.5 | box |
| div.rule-stats > span.chip-stat[1] > span | text | 规则 |  |  | text |
| div.rule-stats > span.chip-stat[2] | font.color | #1B1B1B | #616161 |  | attr |
| div.rule-stats > span.chip-stat[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[2] | border.top.color | #E5E5E5 | - |  | attr |
| div.rule-stats > span.chip-stat[2] | border.right | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[2] | border.right.color | #E5E5E5 | - |  | attr |
| div.rule-stats > span.chip-stat[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.rule-stats > span.chip-stat[2] | border.left | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[2] | border.left.color | #E5E5E5 | - |  | attr |
| div.rule-stats > span.chip-stat[2] | pad.right | 10.0 | 0 | -10.0 | attr |
| div.rule-stats > span.chip-stat[2] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.rule-stats > span.chip-stat[2] | explicit.h | 26.0 | None |  | attr |
| div.rule-stats > span.chip-stat[2] | box.x | 139 | 833 | 694 | box |
| div.rule-stats > span.chip-stat[2] | box.w | 67.5 | 26.5 | -41.0 | box |
| div.rule-stats > span.chip-stat[2] > b | font.weight | 600 | 400 | -200 | attr |
| div.rule-stats > span.chip-stat[2] > b | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > b | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | radius.br | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | pad.right | 0.0 | 12 | 12.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | pad.left | 0.0 | 12 | 12.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | box.x | 150 | 21.5 | -128.5 | box |
| div.rule-stats > span.chip-stat[2] > b | box.y | 160 | 282.5 | 122.5 | box |
| div.rule-stats > span.chip-stat[2] > b | box.w | 7 | 837 | 830 | box |
| div.rule-stats > span.chip-stat[2] > b | box.h | 12.5 | 40 | 27.5 | box |
| div.rule-stats > span.chip-stat[2] > b | text | 3 |  |  | text |
| div.rule-stats > span.chip-stat[2] > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.rule-stats > span.chip-stat[2] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > span | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > span | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > span | radius.br | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > span | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > span | box.x | 161 | 833 | 672 | box |
| div.rule-stats > span.chip-stat[2] > span | box.y | 160.5 | 153 | -7.5 | box |
| div.rule-stats > span.chip-stat[2] > span | box.w | 34.5 | 26.5 | -8.0 | box |
| div.rule-stats > span.chip-stat[2] > span | box.h | 11.5 | 26.5 | 15.0 | box |
| div.rule-stats > span.chip-stat[2] > span | text | 规则集 |  |  | text |
| div.rule-stats > label.mini-ctl | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.rule-stats > label.mini-ctl | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > label.mini-ctl | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > label.mini-ctl | radius.br | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > label.mini-ctl | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > label.mini-ctl | box.x | 226.5 | 833 | 606.5 | box |
| div.rule-stats > label.mini-ctl | box.y | 158 | 153 | -5 | box |
| div.rule-stats > label.mini-ctl | box.w | 95.5 | 26.5 | -69.0 | box |
| div.rule-stats > label.mini-ctl | box.h | 16 | 26.5 | 10.5 | box |
| div.rule-stats > label.mini-ctl | text | 按策略分组 |  |  | text |
| div.rule-stats > label.mini-ctl > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | font.color | #616161 | #1B1B1B |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.top.color | #616161 | - |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.right.color | #616161 | - |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.bottom.color | #616161 | - |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.left.color | #616161 | - |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | pad.right | 0.0 | 12 | 12.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | pad.left | 0.0 | 12 | 12.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | explicit.w | 32.0 | None |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | explicit.h | 16.0 | 40 | 24.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | box.x | 226.5 | 21.5 | -205.0 | box |
| div.rule-stats > label.mini-ctl > button.switch.mini | box.y | 158 | 362.5 | 204.5 | box |
| div.rule-stats > label.mini-ctl > button.switch.mini | state | checked | - |  | state |
| div.rule-stats > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.rule-stats > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.rule-stats > button.icon-btn | box.x | 332 | 833 | 501 | box |
| div.action-row | font.color | #1B1B1B | #616161 |  | attr |
| div.action-row | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row | box.x | 21 | 833 | 812 | box |
| div.action-row | box.y | 195 | 153 | -42 | box |
| div.action-row | box.w | 828 | 26.5 | -801.5 | box |
| div.action-row | box.h | 30 | 26.5 | -3.5 | box |
| div.action-row > select.field[1] | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[1] | border.top.color | #E5E5E5 | - |  | attr |
| div.action-row > select.field[1] | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[1] | border.right.color | #E5E5E5 | - |  | attr |
| div.action-row > select.field[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.action-row > select.field[1] | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[1] | border.left.color | #E5E5E5 | - |  | attr |
| div.action-row > select.field[1] | pad.right | 26.0 | 12 | -14.0 | attr |
| div.action-row > select.field[1] | pad.left | 10.0 | 12 | 2.0 | attr |
| div.action-row > select.field[1] | explicit.w | 110.0 | None |  | attr |
| div.action-row > select.field[1] | explicit.h | 30.0 | 40 | 10.0 | attr |
| div.action-row > select.field[1] | box.y | 195 | 442.5 | 247.5 | box |
| div.action-row > select.field[2] | font.color | #1B1B1B | #616161 |  | attr |
| div.action-row > select.field[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[2] | border.top.color | #E5E5E5 | - |  | attr |
| div.action-row > select.field[2] | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[2] | border.right.color | #E5E5E5 | - |  | attr |
| div.action-row > select.field[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.action-row > select.field[2] | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[2] | border.left.color | #E5E5E5 | - |  | attr |
| div.action-row > select.field[2] | pad.right | 26.0 | 0 | -26.0 | attr |
| div.action-row > select.field[2] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.action-row > select.field[2] | explicit.w | 120.0 | None |  | attr |
| div.action-row > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[2] | box.x | 141 | 833 | 692 | box |
| div.action-row > select.field[2] | box.y | 195 | 153 | -42 | box |
| div.action-row > span.search-wrap | font.color | #1B1B1B | #616161 |  | attr |
| div.action-row > span.search-wrap | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | box.x | 271 | 833 | 562 | box |
| div.action-row > span.search-wrap | box.y | 195 | 153 | -42 | box |
| div.action-row > span.search-wrap | box.w | 220 | 26.5 | -193.5 | box |
| div.action-row > span.search-wrap | box.h | 30 | 26.5 | -3.5 | box |
| div.action-row > span.search-wrap > input.field | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row > span.search-wrap > input.field | border.top.color | #E5E5E5 | - |  | attr |
| div.action-row > span.search-wrap > input.field | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row > span.search-wrap > input.field | border.right.color | #E5E5E5 | - |  | attr |
| div.action-row > span.search-wrap > input.field | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row > span.search-wrap > input.field | border.bottom.color | #E5E5E5 | - |  | attr |
| div.action-row > span.search-wrap > input.field | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row > span.search-wrap > input.field | border.left.color | #E5E5E5 | - |  | attr |
| div.action-row > span.search-wrap > input.field | pad.right | 10.0 | 12 | 2.0 | attr |
| div.action-row > span.search-wrap > input.field | pad.left | 30.0 | 12 | -18.0 | attr |
| div.action-row > span.search-wrap > input.field | explicit.w | 220.0 | None |  | attr |
| div.action-row > span.search-wrap > input.field | explicit.h | 30.0 | 40 | 10.0 | attr |
| div.action-row > span.search-wrap > input.field | box.x | 271 | 21.5 | -249.5 | box |
| div.action-row > span.search-wrap > input.field | box.y | 195 | 522.5 | 327.5 | box |
| div.action-row > span.grow | font.color | #1B1B1B | #616161 |  | attr |
| div.action-row > span.grow | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.grow | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.grow | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.grow | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.grow | box.x | 501 | 833 | 332 | box |
| div.action-row > span.grow | box.y | 210 | 153 | -57 | box |
| div.action-row > span.grow | box.w | 280 | 26.5 | -253.5 | box |
| div.action-row > span.grow | box.h | 0 | 26.5 | 26.5 | box |

实现有原型无（类型.类 → 数）：TextBlock.page-title×1, TextBlock.chip-num×2, TextBlock.chip-label×2, Border.chip-stat×1, Border.-×328, TextBlock.sub×159, ComboBox.-×2, TextBlock.-×325, TextBox.search×1, ContentControl.pill×1, Border.card×1, ContentControl.pill ok×40, TextBlock.mono×157, ContentControl.pill type-badge×157, ContentControl.pill accent×114, ContentControl.pill danger×3, Border.card pad×1, TextBlock.card-title×1, Border.seg×1, RadioButton.seg-item×3, Button.sm×3, Button.accent sm×1

### light / page-conn

映射 98 条；超差 478；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）10 组 62 个；豁免 56 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.action-row[1] | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[1] | font.weight | 400 | 600 | 200 | attr |
| div.action-row[1] | font.color | #1B1B1B | #0067C0 |  | attr |
| div.action-row[1] | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] | box.x | 21 | 67 | 46 | box |
| div.action-row[1] | box.y | 153 | 157 | 4 | box |
| div.action-row[1] | box.w | 828 | 78.5 | -749.5 | box |
| div.action-row[1] | box.h | 34 | 26.5 | -7.5 | box |
| div.action-row[1] > span.page-title | font.size | 15.0 | 12 | -3.0 | attr |
| div.action-row[1] > span.page-title | font.color | #1B1B1B | #0067C0 |  | attr |
| div.action-row[1] > span.page-title | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.page-title | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.page-title | box.x | 21 | 67 | 46 | box |
| div.action-row[1] > span.page-title | box.y | 160 | 157 | -3 | box |
| div.action-row[1] > span.page-title | box.w | 30 | 78.5 | 48.5 | box |
| div.action-row[1] > span.page-title | box.h | 20 | 26.5 | 6.5 | box |
| div.action-row[1] > span.page-title | text | 连接 |  |  | text |
| div.action-row[1] > div.seg | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[1] > div.seg | font.weight | 400 | 600 | 200 | attr |
| div.action-row[1] > div.seg | font.color | #1B1B1B | #0067C0 |  | attr |
| div.action-row[1] > div.seg | radius.tl | 7.0 | 5 | -2.0 | attr |
| div.action-row[1] > div.seg | radius.tr | 7.0 | 5 | -2.0 | attr |
| div.action-row[1] > div.seg | radius.br | 7.0 | 5 | -2.0 | attr |
| div.action-row[1] > div.seg | radius.bl | 7.0 | 5 | -2.0 | attr |
| div.action-row[1] > div.seg | pad.top | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg | pad.right | 3.0 | 14 | 11.0 | attr |
| div.action-row[1] > div.seg | pad.bottom | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg | pad.left | 3.0 | 14 | 11.0 | attr |
| div.action-row[1] > div.seg | box.x | 61 | 67 | 6 | box |
| div.action-row[1] > div.seg | box.y | 153 | 157 | 4 | box |
| div.action-row[1] > div.seg | box.w | 162 | 78.5 | -83.5 | box |
| div.action-row[1] > div.seg | box.h | 34 | 26.5 | -7.5 | box |
| div.action-row[1] > div.seg > button.on | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.action-row[1] > div.seg > button.on | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > div.seg > button.on | font.color | #0067C0 | #1B1B1B |  | attr |
| div.action-row[1] > div.seg > button.on | radius.tl | 5.0 | 6 | 1.0 | attr |
| div.action-row[1] > div.seg > button.on | radius.tr | 5.0 | 6 | 1.0 | attr |
| div.action-row[1] > div.seg > button.on | radius.br | 5.0 | 6 | 1.0 | attr |
| div.action-row[1] > div.seg > button.on | radius.bl | 5.0 | 6 | 1.0 | attr |
| div.action-row[1] > div.seg > button.on | pad.right | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg > button.on | pad.left | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg > button.on | margin.left | 0.0 | 18 | 18.0 | attr |
| div.action-row[1] > div.seg > button.on | explicit.h | 26.0 | 10 | -16.0 | attr |
| div.action-row[1] > div.seg > button.on | box.x | 65 | 510.5 | 445.5 | box |
| div.action-row[1] > div.seg > button.on | box.y | 157 | 213.5 | 56.5 | box |
| div.action-row[1] > div.seg > button.on | box.w | 76 | 10.5 | -65.5 | box |
| div.action-row[1] > div.seg > button.on | text | 连接列表 |  |  | text |
| div.action-row[1] > div.seg > button | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.action-row[1] > div.seg > button | font.color | #616161 | #1B1B1B |  | attr |
| div.action-row[1] > div.seg > button | radius.tl | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg > button | radius.tr | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg > button | radius.br | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg > button | radius.bl | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg > button | pad.right | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg > button | pad.left | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg > button | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > div.seg > button | box.x | 143 | 21.5 | -121.5 | box |
| div.action-row[1] > div.seg > button | box.y | 157 | 246.5 | 89.5 | box |
| div.action-row[1] > div.seg > button | box.w | 76 | 837 | 761 | box |
| div.action-row[1] > div.seg > button | text | 流量统计 |  |  | text |
| div.action-row[1] > span.sub | font.size | 11.5 | 12 | 0.5 | attr |
| div.action-row[1] > span.sub | font.weight | 400 | 600 | 200 | attr |
| div.action-row[1] > span.sub | font.color | #616161 | #0067C0 |  | attr |
| div.action-row[1] > span.sub | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.sub | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.sub | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.sub | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.sub | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > span.sub | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > span.sub | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > span.sub | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > span.sub | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.sub | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.sub | box.x | 233 | 67 | -166 | box |
| div.action-row[1] > span.sub | box.y | 162.5 | 157 | -5.5 | box |
| div.action-row[1] > span.sub | box.w | 38.5 | 78.5 | 40.0 | box |
| div.action-row[1] > span.sub | box.h | 15 | 26.5 | 11.5 | box |
| div.action-row[1] > span.sub | text | 42 连接 |  |  | text |
| div.action-row[1] > span.grow | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | pad.top | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | pad.right | 0.0 | 12 | 12.0 | attr |
| div.action-row[1] > span.grow | pad.bottom | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | pad.left | 0.0 | 12 | 12.0 | attr |
| div.action-row[1] > span.grow | box.x | 281.5 | 21.5 | -260.0 | box |
| div.action-row[1] > span.grow | box.y | 170 | 313.5 | 143.5 | box |
| div.action-row[1] > span.grow | box.w | 469.5 | 837 | 367.5 | box |
| div.action-row[1] > span.grow | box.h | 0 | 67 | 67 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | font.size | 11.5 | 12 | 0.5 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | font.weight | 400 | 600 | 200 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | font.color | #C42B1C | #0067C0 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | radius.br | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.top.color | #D9A49F | #E5E5E5 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.right.color | #D9A49F | #E5E5E5 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.bottom.color | #D9A49F | #E5E5E5 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.left.color | #D9A49F | #E5E5E5 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | pad.right | 10.0 | 14 | 4.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | pad.left | 10.0 | 14 | 4.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.x | 761 | 67 | -694 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.w | 88 | 78.5 | -9.5 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | text | 关闭全部 |  |  | text |
| div.action-row[2] | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[2] | font.weight | 400 | 600 | 200 | attr |
| div.action-row[2] | font.color | #1B1B1B | #0067C0 |  | attr |
| div.action-row[2] | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[2] | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[2] | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[2] | box.x | 21 | 67 | 46 | box |
| div.action-row[2] | box.y | 203 | 157 | -46 | box |
| div.action-row[2] | box.w | 828 | 78.5 | -749.5 | box |
| div.action-row[2] | box.h | 30 | 26.5 | -3.5 | box |
| div.action-row[2] > span.search-wrap | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | pad.top | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | pad.right | 0.0 | 12 | 12.0 | attr |
| div.action-row[2] > span.search-wrap | pad.bottom | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | pad.left | 0.0 | 12 | 12.0 | attr |
| div.action-row[2] > span.search-wrap | box.y | 203 | 448 | 245 | box |
| div.action-row[2] > span.search-wrap | box.w | 220 | 837 | 617 | box |
| div.action-row[2] > span.search-wrap | box.h | 30 | 67 | 37 | box |
| div.action-row[2] > span.search-wrap > input.field | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[2] > span.search-wrap > input.field | font.weight | 400 | 600 | 200 | attr |
| div.action-row[2] > span.search-wrap > input.field | font.color | #1B1B1B | #0067C0 |  | attr |
| div.action-row[2] > span.search-wrap > input.field | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | radius.br | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | pad.right | 10.0 | 14 | 4.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | pad.left | 30.0 | 14 | -16.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | explicit.w | 220.0 | None |  | attr |
| div.action-row[2] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > span.search-wrap > input.field | box.x | 21 | 67 | 46 | box |
| div.action-row[2] > span.search-wrap > input.field | box.y | 203 | 157 | -46 | box |
| div.action-row[2] > select.field[1] | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[2] > select.field[1] | font.weight | 400 | 600 | 200 | attr |
| div.action-row[2] > select.field[1] | font.color | #1B1B1B | #0067C0 |  | attr |
| div.action-row[2] > select.field[1] | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > select.field[1] | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > select.field[1] | radius.br | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > select.field[1] | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > select.field[1] | pad.right | 26.0 | 14 | -12.0 | attr |
| div.action-row[2] > select.field[1] | pad.left | 10.0 | 14 | 4.0 | attr |
| div.action-row[2] > select.field[1] | explicit.w | 100.0 | None |  | attr |
| div.action-row[2] > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | box.x | 251 | 67 | -184 | box |
| div.action-row[2] > select.field[1] | box.y | 203 | 157 | -46 | box |
| div.action-row[2] > select.field[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > select.field[2] | border.top.color | #E5E5E5 | - |  | attr |
| div.action-row[2] > select.field[2] | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > select.field[2] | border.right.color | #E5E5E5 | - |  | attr |
| div.action-row[2] > select.field[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > select.field[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.action-row[2] > select.field[2] | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > select.field[2] | border.left.color | #E5E5E5 | - |  | attr |
| div.action-row[2] > select.field[2] | pad.top | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > select.field[2] | pad.right | 26.0 | 12 | -14.0 | attr |
| div.action-row[2] > select.field[2] | pad.bottom | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > select.field[2] | pad.left | 10.0 | 12 | 2.0 | attr |
| div.action-row[2] > select.field[2] | explicit.w | 120.0 | None |  | attr |
| div.action-row[2] > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[2] | box.x | 361 | 21.5 | -339.5 | box |
| div.action-row[2] > select.field[2] | box.y | 203 | 582.5 | 379.5 | box |
| div.action-row[2] > label.mini-ctl | font.size | 11.5 | 12 | 0.5 | attr |
| div.action-row[2] > label.mini-ctl | font.weight | 400 | 600 | 200 | attr |
| div.action-row[2] > label.mini-ctl | font.color | #616161 | #0067C0 |  | attr |
| div.action-row[2] > label.mini-ctl | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] > label.mini-ctl | radius.tr | 0.0 | 5 | 5.0 | attr |

实现有原型无（类型.类 → 数）：TextBlock.page-title×1, RadioButton.seg-item×2, TextBlock.-×22, Border.-×14, TextBlock.sub×10, Button.danger sm×1, TextBox.search×1, ComboBox.-×2, Border.card×1, ContentControl.pill ok×8

- 豁免 `div.card[1] > div.list > div.conn-row2[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > span.pill.pill-danger`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / page-logs

映射 116 条；超差 1681；未覆盖基线元素 0；孤儿（原型有实现无）4；孤儿（实现有原型无，按类型组）13 组 997 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.infobar | font.size | 12.5 | 12 | -0.5 | attr |
| div.infobar | font.color | #1B1B1B | #616161 |  | attr |
| div.infobar | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.infobar | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.infobar | radius.br | 6.0 | 5 | -1.0 | attr |
| div.infobar | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.infobar | border.top.color | #0067C038 | #FFFFFF00 |  | attr |
| div.infobar | border.right.color | #0067C038 | #FFFFFF00 |  | attr |
| div.infobar | border.bottom.color | #0067C038 | #FFFFFF00 |  | attr |
| div.infobar | border.left.color | #0067C038 | #FFFFFF00 |  | attr |
| div.infobar | pad.top | 9.0 | 0 | -9.0 | attr |
| div.infobar | pad.right | 12.0 | 14 | 2.0 | attr |
| div.infobar | pad.bottom | 9.0 | 0 | -9.0 | attr |
| div.infobar | pad.left | 12.0 | 14 | 2.0 | attr |
| div.infobar | box.x | 21 | 65 | 44 | box |
| div.infobar | box.y | 153 | 157 | 4 | box |
| div.infobar | box.w | 828 | 76 | -752 | box |
| div.infobar | box.h | 46 | 26.5 | -19.5 | box |
| div.infobar > span.grow | font.size | 12.5 | 12 | -0.5 | attr |
| div.infobar > span.grow | font.color | #1B1B1B | #616161 |  | attr |
| div.infobar > span.grow | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.infobar > span.grow | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.infobar > span.grow | radius.br | 0.0 | 5 | 5.0 | attr |
| div.infobar > span.grow | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.infobar > span.grow | border.top | 0 | 1 | 1 | attr |
| div.infobar > span.grow | border.right | 0 | 1 | 1 | attr |
| div.infobar > span.grow | border.bottom | 0 | 1 | 1 | attr |
| div.infobar > span.grow | border.left | 0 | 1 | 1 | attr |
| div.infobar > span.grow | pad.right | 0.0 | 14 | 14.0 | attr |
| div.infobar > span.grow | pad.left | 0.0 | 14 | 14.0 | attr |
| div.infobar > span.grow | box.x | 60 | 65 | 5 | box |
| div.infobar > span.grow | box.y | 168 | 157 | -11 | box |
| div.infobar > span.grow | box.w | 740 | 76 | -664 | box |
| div.infobar > span.grow | box.h | 16 | 26.5 | 10.5 | box |
| div.infobar > span.grow | text | 日志实时滚动已开启 · 仅保留最近 500 条 |  |  | text |
| div.infobar > button.icon-btn | font.size | 12.5 | 12 | -0.5 | attr |
| div.infobar > button.icon-btn | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.infobar > button.icon-btn | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.infobar > button.icon-btn | radius.br | 6.0 | 5 | -1.0 | attr |
| div.infobar > button.icon-btn | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.infobar > button.icon-btn | border.top | 0 | 1 | 1 | attr |
| div.infobar > button.icon-btn | border.right | 0 | 1 | 1 | attr |
| div.infobar > button.icon-btn | border.bottom | 0 | 1 | 1 | attr |
| div.infobar > button.icon-btn | border.left | 0 | 1 | 1 | attr |
| div.infobar > button.icon-btn | pad.right | 0.0 | 14 | 14.0 | attr |
| div.infobar > button.icon-btn | pad.left | 0.0 | 14 | 14.0 | attr |
| div.infobar > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.infobar > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.infobar > button.icon-btn | box.x | 810 | 65 | -745 | box |
| div.infobar > button.icon-btn | box.y | 163 | 157 | -6 | box |
| div.action-row[1] | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[1] | font.color | #1B1B1B | #616161 |  | attr |
| div.action-row[1] | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] | box.x | 21 | 65 | 44 | box |
| div.action-row[1] | box.y | 215 | 157 | -58 | box |
| div.action-row[1] | box.w | 828 | 76 | -752 | box |
| div.action-row[1] | box.h | 34 | 26.5 | -7.5 | box |
| div.action-row[1] > span.page-title | font.size | 15.0 | 12 | -3.0 | attr |
| div.action-row[1] > span.page-title | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > span.page-title | font.color | #1B1B1B | #616161 |  | attr |
| div.action-row[1] > span.page-title | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.page-title | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.page-title | box.x | 21 | 65 | 44 | box |
| div.action-row[1] > span.page-title | box.y | 222 | 157 | -65 | box |
| div.action-row[1] > span.page-title | box.w | 30 | 76 | 46 | box |
| div.action-row[1] > span.page-title | box.h | 20 | 26.5 | 6.5 | box |
| div.action-row[1] > span.page-title | text | 日志 |  |  | text |
| div.action-row[1] > div.seg[1] | radius.tl | 7.0 | 8 | 1.0 | attr |
| div.action-row[1] > div.seg[1] | radius.tr | 7.0 | 8 | 1.0 | attr |
| div.action-row[1] > div.seg[1] | radius.br | 7.0 | 8 | 1.0 | attr |
| div.action-row[1] > div.seg[1] | radius.bl | 7.0 | 8 | 1.0 | attr |
| div.action-row[1] > div.seg[1] | pad.top | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg[1] | pad.right | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg[1] | pad.bottom | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg[1] | pad.left | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg[1] | box.x | 61 | 21 | -40 | box |
| div.action-row[1] > div.seg[1] | box.y | 215 | 241.5 | 26.5 | box |
| div.action-row[1] > div.seg[1] | box.w | 166.5 | 838.5 | 672.0 | box |
| div.action-row[1] > div.seg[1] | box.h | 34 | 3777.5 | 3743.5 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | font.color | #0067C0 | #1B1B1B |  | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | radius.tl | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | radius.tr | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | radius.br | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | radius.bl | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | pad.right | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | pad.left | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | box.x | 65 | 21.5 | -43.5 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | box.y | 219 | 274.5 | 55.5 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | box.w | 74 | 837 | 763 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | text | Mihomo |  |  | text |
| div.action-row[1] > div.seg[1] > button.on[2] | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | font.color | #0067C0 | #616161 |  | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | box.x | 141 | 65 | -76 | box |
| div.action-row[1] > div.seg[1] > button.on[2] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[1] > button.on[2] | box.w | 82.5 | 76 | -6.5 | box |
| div.action-row[1] > div.seg[1] > button.on[2] | text | ClashBarX |  |  | text |
| 有 | existence | 有 | 无 |  | map |
| 有 | existence | 有 | 无 |  | map |
| 有 | existence | 有 | 无 |  | map |
| 有 | existence | 有 | 无 |  | map |
| div.action-row[1] > div.seg[2] > button[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > div.seg[2] > button[1] | box.x | 241.5 | 65 | -176.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.w | 55 | 76 | 21 | box |
| div.action-row[1] > div.seg[2] > button[1] | text | INFO |  |  | text |
| div.action-row[1] > div.seg[2] > button[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > div.seg[2] > button[2] | box.x | 298.5 | 65 | -233.5 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.w | 83 | 76 | -7 | box |
| div.action-row[1] > div.seg[2] > button[2] | text | WARNING |  |  | text |
| div.action-row[1] > span.search-wrap | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[1] > span.search-wrap | font.color | #1B1B1B | #616161 |  | attr |
| div.action-row[1] > span.search-wrap | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.search-wrap | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.search-wrap | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.search-wrap | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.search-wrap | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.search-wrap | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.search-wrap | box.x | 462.5 | 65 | -397.5 | box |
| div.action-row[1] > span.search-wrap | box.y | 217 | 157 | -60 | box |
| div.action-row[1] > span.search-wrap | box.w | 220 | 76 | -144 | box |
| div.action-row[1] > span.search-wrap | box.h | 30 | 26.5 | -3.5 | box |
| div.action-row[1] > span.search-wrap > input.field | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[1] > span.search-wrap > input.field | font.color | #1B1B1B | #616161 |  | attr |
| div.action-row[1] > span.search-wrap > input.field | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | radius.br | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | border.top.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.action-row[1] > span.search-wrap > input.field | border.right.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.action-row[1] > span.search-wrap > input.field | border.bottom.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.action-row[1] > span.search-wrap > input.field | border.left.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.action-row[1] > span.search-wrap > input.field | pad.right | 10.0 | 14 | 4.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | pad.left | 30.0 | 14 | -16.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | explicit.w | 220.0 | None |  | attr |
| div.action-row[1] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[1] > span.search-wrap > input.field | box.x | 462.5 | 65 | -397.5 | box |
| div.action-row[1] > span.search-wrap > input.field | box.y | 217 | 157 | -60 | box |
| div.action-row[1] > span.pill.pill-muted | font.size | 11.0 | 12 | 1.0 | attr |
| div.action-row[1] > span.pill.pill-muted | radius.tl | 9.0 | 5 | -4.0 | attr |
| div.action-row[1] > span.pill.pill-muted | radius.tr | 9.0 | 5 | -4.0 | attr |
| div.action-row[1] > span.pill.pill-muted | radius.br | 9.0 | 5 | -4.0 | attr |
| div.action-row[1] > span.pill.pill-muted | radius.bl | 9.0 | 5 | -4.0 | attr |
| div.action-row[1] > span.pill.pill-muted | border.top.color | #61616129 | #FFFFFF00 |  | attr |
| div.action-row[1] > span.pill.pill-muted | border.right.color | #61616129 | #FFFFFF00 |  | attr |
| div.action-row[1] > span.pill.pill-muted | border.bottom.color | #61616129 | #FFFFFF00 |  | attr |
| div.action-row[1] > span.pill.pill-muted | border.left.color | #61616129 | #FFFFFF00 |  | attr |
| div.action-row[1] > span.pill.pill-muted | pad.right | 8.0 | 14 | 6.0 | attr |
| div.action-row[1] > span.pill.pill-muted | pad.left | 8.0 | 14 | 6.0 | attr |
| div.action-row[1] > span.pill.pill-muted | explicit.h | 18.0 | None |  | attr |
| div.action-row[1] > span.pill.pill-muted | box.x | 785 | 65 | -720 | box |
| div.action-row[1] > span.pill.pill-muted | box.y | 223 | 157 | -66 | box |
| div.action-row[1] > span.pill.pill-muted | box.w | 64 | 76 | 12 | box |
| div.action-row[1] > span.pill.pill-muted | text | 128/5000 |  |  | text |
| div.action-row[2] | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[2] | font.color | #1B1B1B | #616161 |  | attr |
| div.action-row[2] | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[2] | border.right | 0 | 1 | 1 | attr |

原型有实现无：div.action-row[1] > div.seg[2], div.action-row[1] > div.seg[2] > button[3], div.action-row[1] > span.grow, div.action-row[2] > span.sub

实现有原型无（类型.类 → 数）：TextBlock.page-title×1, ToggleButton.seg-item×5, TextBlock.-×250, Border.-×250, Border.seg×1, TextBox.search×1, ContentControl.pill×122, TextBlock.sub×5, ComboBox.-×1, Button.sm×2, TextBlock.mono sub×120, ContentControl.pill accent×119, TextBlock.mono log-msg×120

### light / page-net

映射 114 条；超差 1043；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）13 组 119 个；豁免 25 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| span.page-title | box.x | 21 | 22.5 | 1.5 | box |
| span.page-title | box.w | 828 | 830.5 | 2.5 | box |
| div.card.card-pad.net-card[1] | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.card.card-pad.net-card[1] | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.card.card-pad.net-card[1] | radius.br | 8.0 | 6 | -2.0 | attr |
| div.card.card-pad.net-card[1] | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.card.card-pad.net-card[1] | pad.top | 16.0 | 0 | -16.0 | attr |
| div.card.card-pad.net-card[1] | pad.right | 16.0 | 10 | -6.0 | attr |
| div.card.card-pad.net-card[1] | pad.bottom | 16.0 | 0 | -16.0 | attr |
| div.card.card-pad.net-card[1] | pad.left | 16.0 | 10 | -6.0 | attr |
| div.card.card-pad.net-card[1] | box.x | 21 | 39 | 18 | box |
| div.card.card-pad.net-card[1] | box.y | 189 | 258.5 | 69.5 | box |
| div.card.card-pad.net-card[1] | box.w | 828 | 190.5 | -637.5 | box |
| div.card.card-pad.net-card[1] | box.h | 159 | 30.5 | -128.5 | box |
| div.card.card-pad.net-card[1] > div.card-title | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.card.card-pad.net-card[1] > div.card-title | font.weight | 600 | 400 | -200 | attr |
| div.card.card-pad.net-card[1] > div.card-title | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.card-title | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.card-title | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.card-title | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.card-title | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | box.y | 206 | 258.5 | 52.5 | box |
| div.card.card-pad.net-card[1] > div.card-title | box.w | 794 | 190.5 | -603.5 | box |
| div.card.card-pad.net-card[1] > div.card-title | box.h | 17 | 30.5 | 13.5 | box |
| div.card.card-pad.net-card[1] > div.card-title | text | 代理端口 |  |  | text |
| div.card.card-pad.net-card[1] > div.port-grid | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | box.y | 235 | 258.5 | 23.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.w | 794 | 190.5 | -603.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.h | 50 | 30.5 | -19.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | margin.left | 0.0 | 3 | 3.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.x | 38 | 800 | 762 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.y | 235 | 377.5 | 142.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.w | 189.5 | 12 | -177.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.h | 50 | 12 | -38 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | font.color | #616161 | #1B1B1B |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | radius.tl | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | radius.tr | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | radius.br | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | radius.bl | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.x | 38 | 796 | 758 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.y | 235 | 373.5 | 138.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.w | 189.5 | 40 | -149.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.h | 15 | 20 | 5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | text | HTTP 端口 |  |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.top.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.right.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.left.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | pad.right | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | pad.left | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | box.y | 255 | 512 | 257 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | box.w | 189.5 | 797 | 607.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | box.x | 239.5 | 39 | -200.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | box.y | 235 | 258.5 | 23.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | box.h | 50 | 30.5 | -19.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | font.color | #616161 | #1B1B1B |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | pad.right | 0.0 | 4 | 4.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.x | 239.5 | 437.5 | 198.0 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.y | 235 | 512 | 277 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.w | 189.5 | 392 | 202.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.h | 15 | 30.5 | 15.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | text | SOCKS 端口 |  |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | box.x | 239.5 | 39 | -200.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | box.y | 255 | 258.5 | 3.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.x | 441 | 39 | -402 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.y | 235 | 258.5 | 23.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.h | 50 | 30.5 | -19.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | font.color | #616161 | #1B1B1B |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | pad.right | 0.0 | 4 | 4.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.x | 441 | 437.5 | -3.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.y | 235 | 549 | 314 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.w | 189.5 | 392 | 202.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.h | 15 | 30.5 | 15.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | text | 混合端口 |  |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | box.x | 441 | 39 | -402 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | box.y | 255 | 258.5 | 3.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | box.x | 642.5 | 39 | -603.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | box.y | 235 | 258.5 | 23.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | box.h | 50 | 30.5 | -19.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | font.color | #616161 | #1B1B1B |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | pad.right | 0.0 | 4 | 4.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | box.x | 642.5 | 437.5 | -205.0 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | box.y | 235 | 585.5 | 350.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | box.w | 189.5 | 392 | 202.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | box.h | 15 | 30.5 | 15.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | text | 外部控制 |  |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field | box.x | 642.5 | 39 | -603.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field | box.y | 255 | 258.5 | 3.5 | box |
| div.card.card-pad.net-card[1] > div.mini-row | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | pad.left | 0.0 | 10 | 10.0 | attr |

实现有原型无（类型.类 → 数）：TextBlock.card-title×5, TextBlock.sub×17, TextBox.-×9, TextPresenter.-×15, Border.-×25, TextBlock.-×22, Border.card pad×2, Border.bypass-box×4, TextBox.mono bypass-input×8, Button.sm×8, Button.accent sm×2, ListBoxItem.-×1, Button.danger sm×1

- 豁免 `div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.mini-row[2] > span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[4] > span.sub`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.card-title`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.svc-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.svc-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.dot.dot-danger`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.svc-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.svc-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.mini-row`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.mini-row > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / page-settings

映射 142 条；超差 872；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）9 组 121 个；豁免 52 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| span.page-title | box.x | 21 | 22.5 | 1.5 | box |
| span.page-title | box.w | 828 | 830.5 | 2.5 | box |
| div.settings-group[1] | radius.tl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] | radius.tr | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] | radius.br | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] | radius.bl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] | box.x | 21 | 796 | 775 | box |
| div.settings-group[1] | box.y | 189 | 245.5 | 56.5 | box |
| div.settings-group[1] | box.w | 828 | 40 | -788 | box |
| div.settings-group[1] | box.h | 411 | 20 | -391 | box |
| div.settings-group[1] > span.group-label | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.settings-group[1] > span.group-label | font.weight | 600 | 400 | -200 | attr |
| div.settings-group[1] > span.group-label | margin.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[1] > span.group-label | margin.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > span.group-label | box.x | 21 | 39 | 18 | box |
| div.settings-group[1] > span.group-label | box.y | 189 | 287 | 98 | box |
| div.settings-group[1] > span.group-label | box.w | 828 | 797 | -31 | box |
| div.settings-group[1] > span.group-label | box.h | 17 | 1.5 | -15.5 | box |
| div.settings-group[1] > span.group-label | text | 常规 |  |  | text |
| div.settings-group[1] > div.card.scard | radius.tl | 8.0 | 10 | 2.0 | attr |
| div.settings-group[1] > div.card.scard | radius.tr | 8.0 | 10 | 2.0 | attr |
| div.settings-group[1] > div.card.scard | radius.br | 8.0 | 10 | 2.0 | attr |
| div.settings-group[1] > div.card.scard | radius.bl | 8.0 | 10 | 2.0 | attr |
| div.settings-group[1] > div.card.scard | border.top.color | #E5E5E5 | #616161 |  | attr |
| div.settings-group[1] > div.card.scard | border.right.color | #E5E5E5 | #616161 |  | attr |
| div.settings-group[1] > div.card.scard | border.bottom.color | #E5E5E5 | #616161 |  | attr |
| div.settings-group[1] > div.card.scard | border.left.color | #E5E5E5 | #616161 |  | attr |
| div.settings-group[1] > div.card.scard | box.x | 21 | 796 | 775 | box |
| div.settings-group[1] > div.card.scard | box.y | 214 | 245.5 | 31.5 | box |
| div.settings-group[1] > div.card.scard | box.w | 828 | 40 | -788 | box |
| div.settings-group[1] > div.card.scard | box.h | 386 | 20 | -366 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | pad.right | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | margin.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | pad.left | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | margin.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | explicit.h | 64.0 | 1 | -63.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.x | 22 | 39 | 17 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.y | 215 | 353 | 138 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.w | 826 | 797 | -29 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | radius.tl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | radius.tr | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | radius.br | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | radius.bl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | box.x | 66 | 796 | 730 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | box.y | 229.5 | 245.5 | 16.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | box.w | 714 | 40 | -674 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | box.h | 34 | 20 | -14 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | font.weight | 600 | 400 | -200 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | margin.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | margin.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.x | 66 | 39 | -27 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.y | 229.5 | 418.5 | 189.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.w | 714 | 797 | 83 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.h | 16 | 1.5 | -14.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | text | 开机自启 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | font.color | #616161 | #1B1B1B |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | radius.tl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | radius.tr | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | radius.br | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | radius.bl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.x | 66 | 796 | 730 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.y | 248.5 | 245.5 | -3.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.w | 714 | 40 | -674 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.h | 15 | 20 | 5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | text | 登录 Windows 后自动启动 ClashBarX |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.tl | 10.0 | 0 | -10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.tr | 10.0 | 0 | -10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.br | 10.0 | 0 | -10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.bl | 10.0 | 0 | -10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.top.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.right.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.bottom.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.left.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | margin.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | margin.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | explicit.w | 40.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | explicit.h | 20.0 | 1 | -19.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 39 | -753 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.y | 236.5 | 484 | 247.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[2] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | pad.right | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | pad.left | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | explicit.h | 64.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.x | 22 | 685.5 | 663.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.y | 279 | 502.5 | 223.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.w | 826 | 150.5 | -675.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | pad.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | pad.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | box.x | 66 | 23 | -43 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | box.y | 293.5 | 551 | 257.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | box.w | 714 | 829 | 115 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | box.h | 34 | 64 | 30 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | font.weight | 600 | 400 | -200 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | radius.tl | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | radius.tr | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | radius.br | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | radius.bl | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.x | 66 | 22.5 | -43.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.y | 293.5 | 664 | 370.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.w | 714 | 830.5 | 116.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.h | 16 | 65.5 | 49.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | text | 静默启动 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | font.color | #616161 | #1B1B1B |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | radius.br | 0.0 | 7 | 7.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | pad.top | 0.0 | 3 | 3.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | pad.right | 0.0 | 3 | 3.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | pad.bottom | 0.0 | 3 | 3.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | pad.left | 0.0 | 3 | 3.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.x | 66 | 637 | 571 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.y | 312.5 | 679 | 366.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.w | 714 | 199 | -515 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.h | 15 | 34.5 | 19.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | text | 启动时仅驻留托盘，不显示主窗 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.top.color | #0067C0 | #E5E5E5 |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.right.color | #0067C0 | #E5E5E5 |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.bottom.color | #0067C0 | #E5E5E5 |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.left.color | #0067C0 | #E5E5E5 |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | explicit.w | 40.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | explicit.h | 20.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 685.5 | -106.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.y | 300.5 | 502.5 | 202.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[3] | radius.tl | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | radius.tr | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | radius.br | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | radius.bl | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | pad.right | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | pad.left | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | explicit.h | 64.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.y | 343 | 777.5 | 434.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.w | 826 | 830.5 | 4.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | radius.tl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | radius.tr | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | radius.br | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | radius.bl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | box.x | 66 | 796 | 730 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | box.y | 357.5 | 245.5 | -112.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | box.w | 714 | 40 | -674 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | box.h | 34 | 20 | -14 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | font.weight | 600 | 400 | -200 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | margin.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | margin.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.x | 66 | 39 | -27 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.y | 357.5 | 842.5 | 485.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.w | 714 | 797 | 83 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.h | 16 | 1.5 | -14.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | text | 启动时自动开启系统代理 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | font.color | #616161 | #1B1B1B |  | attr |

实现有原型无（类型.类 → 数）：TextBlock.-×45, TextBlock.sub×23, Border.-×30, ComboBox.-×2, Border.rowdiv×5, Button.sm×10, RadioButton.seg-item×3, Border.card×2, Button.danger-text×1

- 豁免 `div.settings-group[5] > div.card.scard > div.srow[2] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[2] > span.ver-note`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > button.btn.btn-sm.ssid-unbind`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > span.group-label`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > span > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[3] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[3] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[3] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[3] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[6]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[6] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[6] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[6] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[6] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[7]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[7] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[7] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[7] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[7] > button.btn-danger-text`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / flyout-nodes

映射 58 条；超差 471；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）15 组 61 个；豁免 14 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.fly-head | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.br | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.fly-head | box.y | 17 | 20 | 3 | box |
| div.fly-head | box.w | 326 | 20 | -306 | box |
| div.fly-head | box.h | 26 | 20 | -6 | box |
| div.fly-head > span.app-logo | font.color | #FFFFFF | #1B1B1B |  | attr |
| div.fly-head > span.app-logo | radius.tl | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.tr | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.br | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.bl | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | explicit.w | 20.0 | 48 | 28.0 | attr |
| div.fly-head > span.app-logo | explicit.h | 20.0 | 24 | 4.0 | attr |
| div.fly-head > span.app-logo | box.x | 17 | 261 | 244 | box |
| div.fly-head > span.app-logo | box.y | 20 | 17.5 | -2.5 | box |
| div.fly-head > span.app-name | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.fly-head > span.app-name | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.fly-head > span.app-name | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.app-name | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.app-name | box.x | 45 | 17 | -28 | box |
| div.fly-head > span.app-name | box.y | 21.5 | 469 | 447.5 | box |
| div.fly-head > span.app-name | box.w | 59 | 326.5 | 267.5 | box |
| div.fly-head > span.app-name | box.h | 17 | 34.5 | 17.5 | box |
| div.fly-head > span.app-name | text | ClashBarX |  |  | text |
| div.fly-head > span.pill.pill-ok | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok | font.color | #0F7B0F | #1B1B1B |  | attr |
| div.fly-head > span.pill.pill-ok | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.br | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.top.color | #0F7B0F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.right.color | #0F7B0F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.left.color | #0F7B0F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | margin.top | 0.0 | -12 | -12.0 | attr |
| div.fly-head > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.right | 0.0 | -2 | -2.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.bottom | 0.0 | -12 | -12.0 | attr |
| div.fly-head > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.left | 0.0 | -10 | -10.0 | attr |
| div.fly-head > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok | box.x | 112 | 17.5 | -94.5 | box |
| div.fly-head > span.pill.pill-ok | box.y | 21 | 56 | 35 | box |
| div.fly-head > span.pill.pill-ok | box.w | 62 | 3 | -59 | box |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.color | #0F7B0F | #FFFFFF |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.w | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.h | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.x | 121 | 17 | -104 | box |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 469 | 442 | box |
| div.fly-head > span.pill.pill-ok > span | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok > span | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.pill.pill-ok > span | font.color | #0F7B0F | #FFFFFF |  | attr |
| div.fly-head > span.pill.pill-ok > span | font.lineHeight | 11.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span | box.x | 132 | 17 | -115 | box |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 469 | 444.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.w | 33 | 326.5 | 293.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 34.5 | 23.5 | box |
| div.fly-head > span.pill.pill-ok > span | text | 运行中 |  |  | text |
| div.fly-head > span.grow | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.grow | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.fly-head > span.grow | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.grow | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.grow | box.x | 182 | 17 | -165 | box |
| div.fly-head > span.grow | box.y | 30 | 469 | 439 | box |
| div.fly-head > span.grow | box.w | 71 | 326.5 | 255.5 | box |
| div.fly-head > span.grow | box.h | 0 | 34.5 | 34.5 | box |
| div.fly-head > button.switch.big | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > button.switch.big | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.fly-head > button.switch.big | radius.tl | 12.0 | 7 | -5.0 | attr |
| div.fly-head > button.switch.big | radius.tr | 12.0 | 7 | -5.0 | attr |
| div.fly-head > button.switch.big | radius.br | 12.0 | 7 | -5.0 | attr |
| div.fly-head > button.switch.big | radius.bl | 12.0 | 7 | -5.0 | attr |
| div.fly-head > button.switch.big | border.top.color | #0067C0 | #FFFFFF00 |  | attr |
| div.fly-head > button.switch.big | border.right.color | #0067C0 | #FFFFFF00 |  | attr |
| div.fly-head > button.switch.big | border.bottom.color | #0067C0 | #FFFFFF00 |  | attr |
| div.fly-head > button.switch.big | border.left.color | #0067C0 | #FFFFFF00 |  | attr |
| div.fly-head > button.switch.big | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > button.switch.big | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > button.switch.big | explicit.w | 48.0 | None |  | attr |
| div.fly-head > button.switch.big | explicit.h | 24.0 | None |  | attr |
| div.fly-head > button.switch.big | box.x | 261 | 17 | -244 | box |
| div.fly-head > button.switch.big | box.y | 18 | 469 | 451 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-head > button.icon-btn | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > button.icon-btn | font.color | #616161 | #FFFFFF |  | attr |
| div.fly-head > button.icon-btn | radius.tl | 6.0 | 7 | 1.0 | attr |
| div.fly-head > button.icon-btn | radius.tr | 6.0 | 7 | 1.0 | attr |
| div.fly-head > button.icon-btn | radius.br | 6.0 | 7 | 1.0 | attr |
| div.fly-head > button.icon-btn | radius.bl | 6.0 | 7 | 1.0 | attr |
| div.fly-head > button.icon-btn | border.top | 0 | 1 | 1 | attr |
| div.fly-head > button.icon-btn | border.right | 0 | 1 | 1 | attr |
| div.fly-head > button.icon-btn | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > button.icon-btn | border.left | 0 | 1 | 1 | attr |
| div.fly-head > button.icon-btn | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > button.icon-btn | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.fly-head > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.fly-head > button.icon-btn | box.x | 317 | 17 | -300 | box |
| div.fly-head > button.icon-btn | box.y | 17 | 469 | 452 | box |
| div.fly-node | font.weight | 400 | 600 | 200 | attr |
| div.fly-node | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.fly-node | radius.tl | 8.0 | 7 | -1.0 | attr |
| div.fly-node | radius.tr | 8.0 | 7 | -1.0 | attr |
| div.fly-node | radius.br | 8.0 | 7 | -1.0 | attr |
| div.fly-node | radius.bl | 8.0 | 7 | -1.0 | attr |
| div.fly-node | border.top.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.fly-node | border.right.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.fly-node | border.bottom.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.fly-node | border.left.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.fly-node | pad.top | 10.0 | 0 | -10.0 | attr |
| div.fly-node | pad.bottom | 10.0 | 0 | -10.0 | attr |
| div.fly-node | box.y | 55 | 469 | 414 | box |
| div.fly-node | box.h | 57 | 34.5 | -22.5 | box |
| div.fly-node > span.dot.dot-ok | font.weight | 400 | 600 | 200 | attr |
| div.fly-node > span.dot.dot-ok | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.fly-node > span.dot.dot-ok | border.top | 0 | 1 | 1 | attr |
| div.fly-node > span.dot.dot-ok | border.right | 0 | 1 | 1 | attr |
| div.fly-node > span.dot.dot-ok | border.bottom | 0 | 1 | 1 | attr |
| div.fly-node > span.dot.dot-ok | border.left | 0 | 1 | 1 | attr |
| div.fly-node > span.dot.dot-ok | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-node > span.dot.dot-ok | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-node > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | box.x | 30 | 17 | -13 | box |
| div.fly-node > span.dot.dot-ok | box.y | 79.5 | 469 | 389.5 | box |
| div.fly-node > div.meta | font.weight | 400 | 600 | 200 | attr |
| div.fly-node > div.meta | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.fly-node > div.meta | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta | border.top | 0 | 1 | 1 | attr |
| div.fly-node > div.meta | border.right | 0 | 1 | 1 | attr |
| div.fly-node > div.meta | border.bottom | 0 | 1 | 1 | attr |
| div.fly-node > div.meta | border.left | 0 | 1 | 1 | attr |
| div.fly-node > div.meta | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-node > div.meta | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-node > div.meta | box.x | 48 | 17 | -31 | box |
| div.fly-node > div.meta | box.y | 66 | 469 | 403 | box |
| div.fly-node > div.meta | box.w | 176 | 326.5 | 150.5 | box |
| div.fly-node > div.meta > b | font.weight | 700 | 600 | -100 | attr |
| div.fly-node > div.meta > b | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.fly-node > div.meta > b | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta > b | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta > b | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta > b | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta > b | border.top | 0 | 1 | 1 | attr |
| div.fly-node > div.meta > b | border.right | 0 | 1 | 1 | attr |
| div.fly-node > div.meta > b | border.bottom | 0 | 1 | 1 | attr |
| div.fly-node > div.meta > b | border.left | 0 | 1 | 1 | attr |
| div.fly-node > div.meta > b | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-node > div.meta > b | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-node > div.meta > b | box.x | 48 | 17 | -31 | box |
| div.fly-node > div.meta > b | box.y | 66 | 469 | 403 | box |
| div.fly-node > div.meta > b | box.w | 176 | 326.5 | 150.5 | box |
| div.fly-node > div.meta > b | box.h | 16 | 34.5 | 18.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：TextBlock.-×25, ContentControl.pill ok×1, Border.-×14, Border.fly-node×1, TextBlock.sub×1, ContentControl.pill warn×1, Button.link×1, Border.fly-tabs×1, RadioButton.seg-item×2, Button.fly-speed×1, ListBoxItem.-×5, ContentControl.pill warn lat×5, ContentControl.pill type-badge fb-badge×1, TextBlock.sg-cur×1, Thumb.-×1

- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.sg-cur`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.dot.dot-warn`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.pill.pill-warn.lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / flyout-hist

映射 56 条；超差 364；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）11 组 49 个；豁免 20 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.fly-head | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.br | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.fly-head | box.y | 17 | 20 | 3 | box |
| div.fly-head | box.w | 326 | 20 | -306 | box |
| div.fly-head | box.h | 26 | 20 | -6 | box |
| div.fly-head > span.app-logo | font.color | #FFFFFF | #1B1B1B |  | attr |
| div.fly-head > span.app-logo | radius.tl | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.tr | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.br | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.bl | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | explicit.w | 20.0 | 48 | 28.0 | attr |
| div.fly-head > span.app-logo | explicit.h | 20.0 | 24 | 4.0 | attr |
| div.fly-head > span.app-logo | box.x | 17 | 261 | 244 | box |
| div.fly-head > span.app-logo | box.y | 20 | 17.5 | -2.5 | box |
| div.fly-head > span.app-name | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.fly-head > span.app-name | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.fly-head > span.app-name | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.app-name | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.app-name | box.x | 45 | 17 | -28 | box |
| div.fly-head > span.app-name | box.y | 21.5 | 469 | 447.5 | box |
| div.fly-head > span.app-name | box.w | 59 | 326.5 | 267.5 | box |
| div.fly-head > span.app-name | box.h | 17 | 34.5 | 17.5 | box |
| div.fly-head > span.app-name | text | ClashBarX |  |  | text |
| div.fly-head > span.pill.pill-ok | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok | font.color | #0F7B0F | #1B1B1B |  | attr |
| div.fly-head > span.pill.pill-ok | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.br | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.top.color | #0F7B0F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.right.color | #0F7B0F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.left.color | #0F7B0F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | margin.top | 0.0 | -12 | -12.0 | attr |
| div.fly-head > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.right | 0.0 | -2 | -2.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.bottom | 0.0 | -12 | -12.0 | attr |
| div.fly-head > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.left | 0.0 | -10 | -10.0 | attr |
| div.fly-head > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok | box.x | 112 | 17.5 | -94.5 | box |
| div.fly-head > span.pill.pill-ok | box.y | 21 | 56 | 35 | box |
| div.fly-head > span.pill.pill-ok | box.w | 62 | 3 | -59 | box |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.color | #0F7B0F | #FFFFFF |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.w | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.h | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.x | 121 | 17 | -104 | box |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 469 | 442 | box |
| div.fly-head > span.pill.pill-ok > span | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok > span | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.pill.pill-ok > span | font.color | #0F7B0F | #FFFFFF |  | attr |
| div.fly-head > span.pill.pill-ok > span | font.lineHeight | 11.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span | box.x | 132 | 17 | -115 | box |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 469 | 444.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.w | 33 | 326.5 | 293.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 34.5 | 23.5 | box |
| div.fly-head > span.pill.pill-ok > span | text | 运行中 |  |  | text |
| div.fly-head > span.grow | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.grow | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.fly-head > span.grow | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.grow | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.grow | box.x | 182 | 17 | -165 | box |
| div.fly-head > span.grow | box.y | 30 | 469 | 439 | box |
| div.fly-head > span.grow | box.w | 71 | 326.5 | 255.5 | box |
| div.fly-head > span.grow | box.h | 0 | 34.5 | 34.5 | box |
| div.fly-head > button.switch.big | radius.tl | 12.0 | 6 | -6.0 | attr |
| div.fly-head > button.switch.big | radius.tr | 12.0 | 6 | -6.0 | attr |
| div.fly-head > button.switch.big | radius.br | 12.0 | 6 | -6.0 | attr |
| div.fly-head > button.switch.big | radius.bl | 12.0 | 6 | -6.0 | attr |
| div.fly-head > button.switch.big | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-head > button.switch.big | border.top.color | #0067C0 | - |  | attr |
| div.fly-head > button.switch.big | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-head > button.switch.big | border.right.color | #0067C0 | - |  | attr |
| div.fly-head > button.switch.big | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-head > button.switch.big | border.bottom.color | #0067C0 | - |  | attr |
| div.fly-head > button.switch.big | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-head > button.switch.big | border.left.color | #0067C0 | - |  | attr |
| div.fly-head > button.switch.big | pad.top | 0.0 | 10 | 10.0 | attr |
| div.fly-head > button.switch.big | pad.right | 0.0 | 9 | 9.0 | attr |
| div.fly-head > button.switch.big | pad.bottom | 0.0 | 10 | 10.0 | attr |
| div.fly-head > button.switch.big | pad.left | 0.0 | 9 | 9.0 | attr |
| div.fly-head > button.switch.big | explicit.w | 48.0 | None |  | attr |
| div.fly-head > button.switch.big | explicit.h | 24.0 | None |  | attr |
| div.fly-head > button.switch.big | box.x | 261 | 17 | -244 | box |
| div.fly-head > button.switch.big | box.y | 18 | 295 | 277 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-head > button.icon-btn | font.color | #616161 | #1B1B1B |  | attr |
| div.fly-head > button.icon-btn | pad.top | 0.0 | 10 | 10.0 | attr |
| div.fly-head > button.icon-btn | pad.right | 0.0 | 9 | 9.0 | attr |
| div.fly-head > button.icon-btn | pad.bottom | 0.0 | 10 | 10.0 | attr |
| div.fly-head > button.icon-btn | pad.left | 0.0 | 9 | 9.0 | attr |
| div.fly-head > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.fly-head > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.fly-head > button.icon-btn | box.x | 317 | 17 | -300 | box |
| div.fly-head > button.icon-btn | box.y | 17 | 404 | 387 | box |
| div.fly-node | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.fly-node | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.fly-node | radius.br | 8.0 | 6 | -2.0 | attr |
| div.fly-node | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.fly-node | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-node | border.top.color | #E5E5E5 | - |  | attr |
| div.fly-node | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-node | border.right.color | #E5E5E5 | - |  | attr |
| div.fly-node | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-node | border.bottom.color | #E5E5E5 | - |  | attr |
| div.fly-node | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-node | border.left.color | #E5E5E5 | - |  | attr |
| div.fly-node | pad.right | 12.0 | 9 | -3.0 | attr |
| div.fly-node | pad.left | 12.0 | 9 | -3.0 | attr |
| div.fly-node | box.y | 55 | 513 | 458 | box |
| div.fly-node | box.h | 57 | 54.5 | -2.5 | box |
| div.fly-node > span.dot.dot-ok | font.color | #1B1B1B | #FFFFFF00 |  | attr |
| div.fly-node > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | box.x | 30 | 340 | 310 | box |
| div.fly-node > span.dot.dot-ok | box.y | 79.5 | 313 | 233.5 | box |
| div.fly-node > div.meta | box.x | 48 | 27 | -21 | box |
| div.fly-node > div.meta | box.y | 66 | 68 | 2 | box |
| div.fly-node > div.meta | box.w | 176 | 305.5 | 129.5 | box |
| div.fly-node > div.meta | box.h | 35 | 37 | 2 | box |
| div.fly-node > div.meta > b | font.weight | 700 | 400 | -300 | attr |
| div.fly-node > div.meta > b | font.color | #1B1B1B | #FFFFFF00 |  | attr |
| div.fly-node > div.meta > b | box.x | 48 | 327 | 279 | box |
| div.fly-node > div.meta > b | box.y | 66 | 295 | 229 | box |
| div.fly-node > div.meta > b | box.w | 176 | 16 | -160 | box |
| div.fly-node > div.meta > b | box.h | 16 | 161.5 | 145.5 | box |
| div.fly-node > div.meta > b | text | 香港 aw2 |  |  | text |
| div.fly-node > div.meta > span.sub | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.fly-node > div.meta > span.sub | font.weight | 400 | 600 | 200 | attr |
| div.fly-node > div.meta > span.sub | font.color | #616161 | #FFFFFF |  | attr |
| div.fly-node > div.meta > span.sub | box.x | 48 | 145 | 97 | box |
| div.fly-node > div.meta > span.sub | box.y | 86 | 477 | 391 | box |
| div.fly-node > div.meta > span.sub | box.w | 176 | 71 | -105 | box |
| div.fly-node > div.meta > span.sub | box.h | 15 | 17.5 | 2.5 | box |
| div.fly-node > div.meta > span.sub | text | 当前节点 |  |  | text |
| div.fly-node > span.pill.pill-ok | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-node > span.pill.pill-ok | font.color | #0F7B0F | #1B1B1B |  | attr |
| div.fly-node > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.fly-node > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.fly-node > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.fly-node > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.fly-node > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-node > span.pill.pill-ok | border.top.color | #0F7B0F29 | - |  | attr |
| div.fly-node > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-node > span.pill.pill-ok | border.right.color | #0F7B0F29 | - |  | attr |
| div.fly-node > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-node > span.pill.pill-ok | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.fly-node > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-node > span.pill.pill-ok | border.left.color | #0F7B0F29 | - |  | attr |
| div.fly-node > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.fly-node > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.fly-node > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.fly-node > span.pill.pill-ok | box.x | 234 | 17 | -217 | box |
| div.fly-node > span.pill.pill-ok | box.y | 74.5 | 17 | -57.5 | box |
| div.fly-node > span.pill.pill-ok | box.w | 50 | 158.5 | 108.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：TextBlock.-×21, ContentControl.pill ok×1, Border.-×6, Border.fly-node×1, TextBlock.sub×13, ContentControl.pill warn×1, Button.link×1, Border.fly-tabs×1, RadioButton.seg-item×2, Button.fly-speed×1, Thumb.-×1

- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[1] > time`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2] > time`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > time`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > time`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / menu-tray

映射 46 条；超差 76；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 34 个；豁免 39 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.ctx-head | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-head | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-head | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-head | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-head | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-head | explicit.h | 32.0 | None |  | attr |
| div.ctx-head | text | 运行中 · 香港 aw2 · 120ms |  |  | text |
| div.ctx-head | state | - | disabled |  | state |
| div.ctx-head > span.dot.dot-ok | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-head > span.dot.dot-ok | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-head > span.dot.dot-ok | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-head > span.dot.dot-ok | explicit.w | 7.0 | None |  | attr |
| div.ctx-head > span.dot.dot-ok | explicit.h | 7.0 | None |  | attr |
| div.ctx-head > span.dot.dot-ok | box.x | 17 | 5 | -12 | box |
| div.ctx-head > span.dot.dot-ok | box.y | 17.5 | 5 | -12.5 | box |
| div.ctx-head > span.dot.dot-ok | state | - | disabled |  | state |
| div.ctx-sep[1] | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.ctx-sep[1] | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep[1] | font.color | #1B1B1B | #616161 |  | attr |
| div.ctx-sep[1] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[1] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[1] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[1] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[1] | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[1] | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[1] | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[1] | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[1] | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[1] | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[1] | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep[1] | box.x | 13 | 5 | -8 | box |
| div.ctx-sep[1] | box.y | 149 | 5 | -144 | box |
| div.ctx-sep[1] | box.w | 190 | 206.5 | 16.5 | box |
| div.ctx-sep[1] | state | - | disabled |  | state |
| div.ctx-sep[2] | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.ctx-sep[2] | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep[2] | font.color | #1B1B1B | #616161 |  | attr |
| div.ctx-sep[2] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[2] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[2] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[2] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[2] | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[2] | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[2] | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[2] | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[2] | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[2] | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[2] | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep[2] | box.x | 13 | 5 | -8 | box |
| div.ctx-sep[2] | box.y | 266 | 5 | -261 | box |
| div.ctx-sep[2] | box.w | 190 | 206.5 | 16.5 | box |
| div.ctx-sep[2] | state | - | disabled |  | state |
| div.ctx-sep[3] | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.ctx-sep[3] | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep[3] | font.color | #1B1B1B | #616161 |  | attr |
| div.ctx-sep[3] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[3] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[3] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[3] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[3] | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[3] | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[3] | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[3] | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[3] | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[3] | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[3] | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep[3] | box.x | 13 | 5 | -8 | box |
| div.ctx-sep[3] | box.y | 347 | 5 | -342 | box |
| div.ctx-sep[3] | box.w | 190 | 206.5 | 16.5 | box |
| div.ctx-sep[3] | state | - | disabled |  | state |
| div.ctx-sep[4] | font.size | 12.5 | 14 | 1.5 | attr |
| div.ctx-sep[4] | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep[4] | box.x | 13 | 21 | 8 | box |
| div.ctx-sep[4] | box.y | 464 | 351 | -113 | box |
| div.ctx-sep[4] | box.w | 190 | 174.5 | -15.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.ctxhead×1, AccessText.-×13, MenuItem.-×10, Separator.-×4, Border.-×3, MenuItem.hassubmenu×2

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead.checked`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4] > span.ctx-lead.checked`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span.sub-arrow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[6]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[6] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[6] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[6] > span.sub-arrow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[7]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[7] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[7] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[8]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[8] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[8] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[9]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[9] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[9] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[10]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[10] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[10] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[10] > span.kbd`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[11]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[11] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[11] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[12]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[12] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[12] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / menu-tray-tun

映射 17 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 10 个；豁免 16 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：MenuItem.-×4, AccessText.-×5, MenuItem.mips-gate×1

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4] > span.ctx-lead.checked`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span.kbd`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / menu-tray-copy

映射 10 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 6 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / menu-node

映射 12 条；超差 16；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 6 个；豁免 10 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.ctx-sep | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 81 | 5 | -76 | box |
| div.ctx-sep | box.w | 190 | 206.5 | 16.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×2, AccessText.-×2, TextBlock.-×1

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.kbd`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.disabled`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.disabled > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.disabled > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / menu-sub

映射 14 条；超差 16；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 9 个；豁免 12 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.ctx-sep | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 117 | 5 | -112 | box |
| div.ctx-sep | box.w | 190 | 206.5 | 16.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×2, AccessText.-×3, Separator.-×1, Border.-×1, MenuItem.danger×1

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.danger`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.danger > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.danger > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / menu-conn

映射 10 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 7 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / menu-log

映射 7 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 5 个；豁免 6 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×2, AccessText.-×2

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / menu-copycmd

映射 10 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 7 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / menu-machine

映射 11 条；超差 16；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 9 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.ctx-sep | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 81 | 5 | -76 | box |
| div.ctx-sep | box.w | 190 | 206.5 | 16.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×3, AccessText.-×3, Separator.-×1, Border.-×1

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead.checked`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / menu-app

映射 10 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 9 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×3, AccessText.-×3, Separator.-×1, Border.-×1

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / modal-about

映射 17 条；超差 68；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 13 个；豁免 8 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.modal | radius.tl | 8.0 | 5 | -3.0 | attr |
| div.modal | radius.tr | 8.0 | 5 | -3.0 | attr |
| div.modal | radius.br | 8.0 | 5 | -3.0 | attr |
| div.modal | radius.bl | 8.0 | 5 | -3.0 | attr |
| div.modal | border.top | 1.0 | 0 | -1.0 | attr |
| div.modal | border.top.color | #E5E5E5 | - |  | attr |
| div.modal | border.right | 1.0 | 0 | -1.0 | attr |
| div.modal | border.right.color | #E5E5E5 | - |  | attr |
| div.modal | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.modal | border.bottom.color | #E5E5E5 | - |  | attr |
| div.modal | border.left | 1.0 | 0 | -1.0 | attr |
| div.modal | border.left.color | #E5E5E5 | - |  | attr |
| div.modal | explicit.w | 440.0 | 20 | -420.0 | attr |
| div.modal | box.x | 153 | 16 | -137 | box |
| div.modal | box.y | 119.5 | 17.5 | -102.0 | box |
| div.modal | box.h | 244 | 20 | -224 | box |
| div.modal > div.modal-head | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal > div.modal-head | border.top | 0 | 1 | 1 | attr |
| div.modal > div.modal-head | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.modal > div.modal-head | pad.top | 14.0 | 12 | -2.0 | attr |
| div.modal > div.modal-head | pad.bottom | 14.0 | 12 | -2.0 | attr |
| div.modal > div.modal-head | box.x | 154 | 0 | -154 | box |
| div.modal > div.modal-head | box.y | 120.5 | 193 | 72.5 | box |
| div.modal > div.modal-head | box.h | 55 | 51 | -4 | box |
| div.modal > div.modal-head > span.app-logo | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal > div.modal-head > span.app-logo | font.color | #FFFFFF | #616161 |  | attr |
| div.modal > div.modal-head > span.app-logo | radius.tl | 5.0 | 6 | 1.0 | attr |
| div.modal > div.modal-head > span.app-logo | radius.tr | 5.0 | 6 | 1.0 | attr |
| div.modal > div.modal-head > span.app-logo | radius.br | 5.0 | 6 | 1.0 | attr |
| div.modal > div.modal-head > span.app-logo | radius.bl | 5.0 | 6 | 1.0 | attr |
| div.modal > div.modal-head > span.app-logo | explicit.w | 20.0 | None |  | attr |
| div.modal > div.modal-head > span.app-logo | explicit.h | 20.0 | None |  | attr |
| div.modal > div.modal-head > span.app-logo | box.x | 170 | 396 | 226 | box |
| div.modal > div.modal-head > span.app-logo | box.y | 137.5 | 14.5 | -123.0 | box |
| div.modal > div.modal-head > b | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal > div.modal-head > b | font.weight | 700 | 400 | -300 | attr |
| div.modal > div.modal-head > b | box.x | 199 | 26.5 | -172.5 | box |
| div.modal > div.modal-head > b | box.y | 139 | 147 | 8 | box |
| div.modal > div.modal-head > b | box.w | 91 | 385.5 | 294.5 | box |
| div.modal > div.modal-head > b | box.h | 17 | 29 | 12 | box |
| div.modal > div.modal-head > b | text | 关于 ClashBarX |  |  | text |
| div.modal > div.modal-head > span.grow | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal > div.modal-head > span.grow | box.x | 299 | 0 | -299 | box |
| div.modal > div.modal-head > span.grow | box.y | 147.5 | 0 | -147.5 | box |
| div.modal > div.modal-head > span.grow | box.w | 242 | 438.5 | 196.5 | box |
| div.modal > div.modal-head > span.grow | box.h | 0 | 244 | 244 | box |
| div.modal > div.modal-head > button.icon-btn | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal > div.modal-head > button.icon-btn | font.color | #616161 | #1B1B1B |  | attr |
| div.modal > div.modal-head > button.icon-btn | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.modal > div.modal-head > button.icon-btn | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.modal > div.modal-head > button.icon-btn | radius.br | 6.0 | 0 | -6.0 | attr |
| div.modal > div.modal-head > button.icon-btn | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.modal > div.modal-head > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.modal > div.modal-head > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.modal > div.modal-head > button.icon-btn | box.x | 550 | 16 | -534 | box |
| div.modal > div.modal-head > button.icon-btn | box.y | 134.5 | 72 | -62.5 | box |
| div.modal > div.modal-body | pad.top | 16.0 | 0 | -16.0 | attr |
| div.modal > div.modal-body | pad.right | 16.0 | 0 | -16.0 | attr |
| div.modal > div.modal-body | pad.bottom | 16.0 | 0 | -16.0 | attr |
| div.modal > div.modal-body | pad.left | 16.0 | 0 | -16.0 | attr |
| div.modal > div.modal-body | box.x | 154 | 16 | -138 | box |
| div.modal > div.modal-body | box.y | 175.5 | 146.5 | -29.0 | box |
| div.modal > div.modal-body | box.w | 438 | 406.5 | -31.5 | box |
| div.modal > div.modal-body | box.h | 136 | 30.5 | -105.5 | box |
| div.modal > div.modal-body > div.about-ver | box.x | 170 | 16 | -154 | box |
| div.modal > div.modal-body > div.about-ver | box.y | 191.5 | 14.5 | -177.0 | box |
| div.modal > div.modal-body > div.about-ver | box.h | 39 | 26.5 | -12.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：TextBlock.-×4, TextBlock.sub×2, TextBox.field×1, Border.-×3, TextPresenter.-×1, Button.sm×1, Button.accent sm×1

- 豁免 `div.modal > div.modal-body > div.about-ver > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-body > div.about-ver > span.sub`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-body > label.sub`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-body > input.field`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-foot`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-foot > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-foot > span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-foot > button.btn.btn-accent.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### light / modal-merge

映射 15 条；超差 115；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）9 组 16 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.modal.wide | font.color | #1B1B1B | #616161 |  | attr |
| div.modal.wide | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.modal.wide | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.modal.wide | radius.br | 8.0 | 6 | -2.0 | attr |
| div.modal.wide | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.modal.wide | border.top | 1.0 | 0 | -1.0 | attr |
| div.modal.wide | border.top.color | #E5E5E5 | - |  | attr |
| div.modal.wide | border.right | 1.0 | 0 | -1.0 | attr |
| div.modal.wide | border.right.color | #E5E5E5 | - |  | attr |
| div.modal.wide | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.modal.wide | border.bottom.color | #E5E5E5 | - |  | attr |
| div.modal.wide | border.left | 1.0 | 0 | -1.0 | attr |
| div.modal.wide | border.left.color | #E5E5E5 | - |  | attr |
| div.modal.wide | explicit.w | 560.0 | None |  | attr |
| div.modal.wide | box.x | 93 | 517 | 424 | box |
| div.modal.wide | box.y | 59 | 15 | -44 | box |
| div.modal.wide | box.h | 365 | 26.5 | -338.5 | box |
| div.modal.wide > div.modal-head | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal.wide > div.modal-head | font.color | #1B1B1B | #616161 |  | attr |
| div.modal.wide > div.modal-head | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head | radius.br | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-head | border.bottom.color | #E5E5E5 | - |  | attr |
| div.modal.wide > div.modal-head | pad.top | 14.0 | 0 | -14.0 | attr |
| div.modal.wide > div.modal-head | pad.right | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-head | pad.bottom | 14.0 | 0 | -14.0 | attr |
| div.modal.wide > div.modal-head | pad.left | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-head | box.x | 94 | 517 | 423 | box |
| div.modal.wide > div.modal-head | box.y | 60 | 15 | -45 | box |
| div.modal.wide > div.modal-head | box.w | 558 | 26.5 | -531.5 | box |
| div.modal.wide > div.modal-head | box.h | 55 | 26.5 | -28.5 | box |
| div.modal.wide > div.modal-head > span.diamond-badge | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | font.color | #0067C0 | #616161 |  | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | radius.br | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | box.x | 110 | 517 | 407 | box |
| div.modal.wide > div.modal-head > span.diamond-badge | box.y | 81 | 15 | -66 | box |
| div.modal.wide > div.modal-head > span.diamond-badge | box.w | 12 | 26.5 | 14.5 | box |
| div.modal.wide > div.modal-head > span.diamond-badge | box.h | 12 | 26.5 | 14.5 | box |
| div.modal.wide > div.modal-head > b | font.size | 13.0 | 11.5 | -1.5 | attr |
| div.modal.wide > div.modal-head > b | font.weight | 700 | 400 | -300 | attr |
| div.modal.wide > div.modal-head > b | font.family | segoe ui variable text | cascadia code |  | attr |
| div.modal.wide > div.modal-head > b | box.x | 131 | 29.5 | -101.5 | box |
| div.modal.wide > div.modal-head > b | box.y | 78.5 | 83 | 4.5 | box |
| div.modal.wide > div.modal-head > b | box.w | 127.5 | 501 | 373.5 | box |
| div.modal.wide > div.modal-head > b | box.h | 17 | 179 | 162 | box |
| div.modal.wide > div.modal-head > b | text | 个性化合并 · 云雾订阅 |  |  | text |
| div.modal.wide > div.modal-head > span.grow | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal.wide > div.modal-head > span.grow | box.x | 267.5 | 17 | -250.5 | box |
| div.modal.wide > div.modal-head > span.grow | box.y | 87 | 19 | -68 | box |
| div.modal.wide > div.modal-head > span.grow | box.w | 333.5 | 500 | 166.5 | box |
| div.modal.wide > div.modal-head > span.grow | box.h | 0 | 18.5 | 18.5 | box |
| div.modal.wide > div.modal-head > button.icon-btn | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | font.color | #616161 | #1B1B1B |  | attr |
| div.modal.wide > div.modal-head > button.icon-btn | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | radius.br | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | margin.top | 0.0 | 16 | 16.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | margin.right | 0.0 | 16 | 16.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | margin.bottom | 0.0 | 16 | 16.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | margin.left | 0.0 | 16 | 16.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.modal.wide > div.modal-head > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.modal.wide > div.modal-head > button.icon-btn | box.x | 610 | 17 | -593 | box |
| div.modal.wide > div.modal-body | pad.top | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-body | pad.right | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-body | pad.bottom | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-body | pad.left | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-body | box.x | 94 | 61 | -33 | box |
| div.modal.wide > div.modal-body | box.y | 115 | 326.5 | 211.5 | box |
| div.modal.wide > div.modal-body | box.w | 558 | 351 | -207 | box |
| div.modal.wide > div.modal-body | box.h | 257 | 26.5 | -230.5 | box |
| div.modal.wide > div.modal-body > textarea.code-area | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | radius.br | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.top | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.top.color | #E5E5E5 | - |  | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.right | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.right.color | #E5E5E5 | - |  | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.bottom.color | #E5E5E5 | - |  | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.left | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.left.color | #E5E5E5 | - |  | attr |
| div.modal.wide > div.modal-body > textarea.code-area | pad.top | 10.0 | 0 | -10.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | pad.right | 12.0 | 0 | -12.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | pad.bottom | 10.0 | 0 | -10.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | pad.left | 12.0 | 0 | -12.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | explicit.h | 200.0 | None |  | attr |
| div.modal.wide > div.modal-body > textarea.code-area | box.x | 110 | 29.5 | -80.5 | box |
| div.modal.wide > div.modal-body > textarea.code-area | box.y | 131 | 83 | -48 | box |
| div.modal.wide > div.modal-body > textarea.code-area | box.w | 526 | 501 | -25 | box |
| div.modal.wide > div.modal-body > span.sub | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.modal.wide > div.modal-body > span.sub | font.color | #616161 | #1B1B1B |  | attr |
| div.modal.wide > div.modal-body > span.sub | box.x | 110 | 1 | -109 | box |
| div.modal.wide > div.modal-body > span.sub | box.y | 341 | 1 | -340 | box |
| div.modal.wide > div.modal-body > span.sub | box.w | 526 | 558.5 | 32.5 | box |
| div.modal.wide > div.modal-body > span.sub | box.h | 15 | 364 | 349 | box |
| div.modal.wide > div.modal-body > span.sub | text | 已加载 · 12-12 09:41 |  |  | text |
| div.modal.wide > div.modal-foot | border.top | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-foot | border.top.color | #E5E5E5 | - |  | attr |
| div.modal.wide > div.modal-foot | pad.top | 12.0 | 0 | -12.0 | attr |
| div.modal.wide > div.modal-foot | pad.right | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-foot | pad.bottom | 12.0 | 0 | -12.0 | attr |
| div.modal.wide > div.modal-foot | pad.left | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-foot | box.x | 94 | 17 | -77 | box |
| div.modal.wide > div.modal-foot | box.y | 372 | 326.5 | -45.5 | box |
| div.modal.wide > div.modal-foot | box.w | 558 | 526.5 | -31.5 | box |
| div.modal.wide > div.modal-foot | box.h | 51 | 26.5 | -24.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：Border.modal-head×1, TextBlock.-×4, Border.modal-foot×1, Button.sm×2, Border.-×4, Button.accent sm×1, TextBox.code-area×1, TextPresenter.-×1, TextBlock.sub×1

- 豁免 `div.modal.wide > div.modal-foot > button.btn.btn-sm[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal.wide > div.modal-foot > span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal.wide > div.modal-foot > button.btn.btn-accent.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal.wide > div.modal-foot > button.btn.btn-sm[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记


## 主题 dark

自检（现场取数 vs 入库基线属性值）：不一致元素 0 个（一致）

### dark / titlebar

映射 16 条；超差 79；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 6 个；豁免 5 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| button.app-logo | font.color | #0B2536 | #C8C8C8 |  | attr |
| button.app-logo | radius.tl | 5.0 | 6 | 1.0 | attr |
| button.app-logo | radius.tr | 5.0 | 6 | 1.0 | attr |
| button.app-logo | radius.br | 5.0 | 6 | 1.0 | attr |
| button.app-logo | radius.bl | 5.0 | 6 | 1.0 | attr |
| button.app-logo | explicit.w | 20.0 | 42 | 22.0 | attr |
| button.app-logo | explicit.h | 20.0 | 32 | 12.0 | attr |
| button.app-logo | box.x | 15 | 786.5 | 771.5 | box |
| button.app-logo | box.y | 12.5 | 6.5 | -6.0 | box |
| span.pill.pill-accent | font.size | 11.0 | 11.5 | 0.5 | attr |
| span.pill.pill-accent | font.color | #4CC2FF | #FFFFFF |  | attr |
| span.pill.pill-accent | radius.tl | 9.0 | 0 | -9.0 | attr |
| span.pill.pill-accent | radius.tr | 9.0 | 0 | -9.0 | attr |
| span.pill.pill-accent | radius.br | 9.0 | 0 | -9.0 | attr |
| span.pill.pill-accent | radius.bl | 9.0 | 0 | -9.0 | attr |
| span.pill.pill-accent | border.top | 1.0 | 0 | -1.0 | attr |
| span.pill.pill-accent | border.top.color | #4CC2FF29 | - |  | attr |
| span.pill.pill-accent | border.right | 1.0 | 0 | -1.0 | attr |
| span.pill.pill-accent | border.right.color | #4CC2FF29 | - |  | attr |
| span.pill.pill-accent | border.bottom | 1.0 | 0 | -1.0 | attr |
| span.pill.pill-accent | border.bottom.color | #4CC2FF29 | - |  | attr |
| span.pill.pill-accent | border.left | 1.0 | 0 | -1.0 | attr |
| span.pill.pill-accent | border.left.color | #4CC2FF29 | - |  | attr |
| span.pill.pill-accent | pad.right | 8.0 | 0 | -8.0 | attr |
| span.pill.pill-accent | pad.left | 8.0 | 0 | -8.0 | attr |
| span.pill.pill-accent | explicit.h | 18.0 | None |  | attr |
| span.pill.pill-accent | box.x | 111.5 | 651 | 539.5 | box |
| span.pill.pill-accent | box.w | 78.5 | 23 | -55.5 | box |
| span.pill.pill-accent | text |  | 本机 |  | text |
| span.pill.pill-accent > span | font.lineHeight | 11.0 | None |  | attr |
| span.pill.pill-accent > span | radius.tl | 0.0 | 9 | 9.0 | attr |
| span.pill.pill-accent > span | radius.tr | 0.0 | 9 | 9.0 | attr |
| span.pill.pill-accent > span | radius.br | 0.0 | 9 | 9.0 | attr |
| span.pill.pill-accent > span | radius.bl | 0.0 | 9 | 9.0 | attr |
| span.pill.pill-accent > span | border.top | 0 | 1 | 1 | attr |
| span.pill.pill-accent > span | border.right | 0 | 1 | 1 | attr |
| span.pill.pill-accent > span | border.bottom | 0 | 1 | 1 | attr |
| span.pill.pill-accent > span | border.left | 0 | 1 | 1 | attr |
| span.pill.pill-accent > span | pad.right | 0.0 | 8 | 8.0 | attr |
| span.pill.pill-accent > span | pad.left | 0.0 | 8 | 8.0 | attr |
| span.pill.pill-accent > span | box.x | 136.5 | 113 | -23.5 | box |
| span.pill.pill-accent > span | box.y | 17 | 13 | -4 | box |
| span.pill.pill-accent > span | box.w | 44.5 | 88 | 43.5 | box |
| span.pill.pill-accent > span | box.h | 11 | 18.5 | 7.5 | box |
| span.pill.pill-accent > span | text | 香港 aw2 |  |  | text |
| button.machine-btn | font.size | 11.5 | 12.5 | 1.0 | attr |
| button.machine-btn | radius.tl | 6.0 | 5 | -1.0 | attr |
| button.machine-btn | radius.tr | 6.0 | 5 | -1.0 | attr |
| button.machine-btn | radius.br | 6.0 | 5 | -1.0 | attr |
| button.machine-btn | radius.bl | 6.0 | 5 | -1.0 | attr |
| button.machine-btn | border.top | 1.0 | 0 | -1.0 | attr |
| button.machine-btn | border.top.color | #383838 | - |  | attr |
| button.machine-btn | border.right | 1.0 | 0 | -1.0 | attr |
| button.machine-btn | border.right.color | #383838 | - |  | attr |
| button.machine-btn | border.bottom | 1.0 | 0 | -1.0 | attr |
| button.machine-btn | border.bottom.color | #383838 | - |  | attr |
| button.machine-btn | border.left | 1.0 | 0 | -1.0 | attr |
| button.machine-btn | border.left.color | #383838 | - |  | attr |
| button.machine-btn | pad.right | 9.0 | 0 | -9.0 | attr |
| button.machine-btn | pad.left | 9.0 | 0 | -9.0 | attr |
| button.machine-btn | explicit.h | 26.0 | 20 | -6.0 | attr |
| button.machine-btn | box.x | 645 | 15 | -630 | box |
| button.machine-btn | box.y | 9.5 | 12 | 2.5 | box |
| button.machine-btn | box.w | 60 | 20 | -40 | box |
| button.machine-btn | text | 本机 |  |  | text |
| button.icon-btn[1] | box.x | 715 | 603 | -112 | box |
| button.icon-btn[2] | box.x | 751 | 723 | -28 | box |
| div.win-controls | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.win-controls | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.win-controls | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.win-controls | radius.br | 0.0 | 6 | 6.0 | attr |
| div.win-controls | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.win-controls | box.w | 84 | 42.5 | -41.5 | box |
| div.win-controls > button.win-btn | explicit.w | 42.0 | None |  | attr |
| div.win-controls > button.win-btn | explicit.h | 32.0 | None |  | attr |
| div.win-controls > button.win-btn.close | explicit.w | 42.0 | None |  | attr |
| div.win-controls > button.win-btn.close | explicit.h | 32.0 | None |  | attr |
| div.win-controls > button.win-btn.close | box.x | 829 | 786.5 | -42.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：Border.-×3, TextBlock.-×1, Border.core-btns×1, Button.machine-btn×1

- 豁免 `span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `span.dot.dot-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `span.core-btns`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `span.core-btns > button.icon-btn[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `span.core-btns > button.icon-btn[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / statusbar

映射 13 条；超差 18；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）1 组 5 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.sb-left | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.sb-left | box.x | 15 | 837 | 822 | box |
| div.sb-left | box.w | 350 | 28 | -322 | box |
| div.sb-left > span.dot.dot-ok | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left > span.dot.dot-ok | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.sb-left > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.sb-left > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.sb-left > span.dot.dot-ok | box.x | 15 | 791 | 776 | box |
| div.sb-left > span.dot.dot-ok | box.y | 579.5 | 576 | -3.5 | box |
| div.sb-left > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left > span | font.weight | 600 | 400 | -200 | attr |
| div.sb-left > span | box.x | 30 | 15 | -15 | box |
| div.sb-left > span | box.y | 576 | 568 | -8 | box |
| div.sb-left > span | box.w | 130.5 | 849.5 | 719.0 | box |
| div.sb-left > span | box.h | 15 | 31 | 16 | box |
| div.sb-left > span | text | 运行中 · mihomo v1.19.34 |  |  | text |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：TextBlock.-×5

- 豁免 `div.sb-center`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-center > span.rate-down`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-center > span.rate-down > span.rate-down-v`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-center > span.rate-up`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-center > span.rate-up > span.rate-up-v`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-right`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-right > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-right > span > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.sb-right > button.ver-item`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / infobar-guard

映射 3 条；超差 4；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| span.grow | margin.left | 0.0 | 10 | 10.0 | attr |
| span.grow | box.y | 112 | 110.5 | -1.5 | box |
| span.grow | box.w | 312 | 322.5 | 10.5 | box |

未覆盖基线元素：

### dark / tabs

映射 7 条；超差 27；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 12 个；豁免 1 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| button[1] | font.weight | 400 | 600 | 200 | attr |
| button[1] | font.color | #C8C8C8 | #4CC2FF |  | attr |
| button[1] | box.x | 152.5 | 9 | -143.5 | box |
| button[1] | text | 规则 |  |  | text |
| button[2] | font.weight | 400 | 600 | 200 | attr |
| button[2] | font.color | #C8C8C8 | #4CC2FF |  | attr |
| button[2] | box.x | 296.5 | 9 | -287.5 | box |
| button[2] | text | 连接 |  |  | text |
| button[3] | font.weight | 400 | 600 | 200 | attr |
| button[3] | font.color | #C8C8C8 | #4CC2FF |  | attr |
| button[3] | box.x | 440 | 9 | -431 | box |
| button[3] | text | 日志 |  |  | text |
| button[4] | font.weight | 400 | 600 | 200 | attr |
| button[4] | font.color | #C8C8C8 | #4CC2FF |  | attr |
| button[4] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[4] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[4] | box.x | 583.5 | 9 | -574.5 | box |
| button[4] | box.y | 45 | 81 | 36 | box |
| button[4] | box.h | 39 | 3 | -36 | box |
| button[4] | text | 网络 |  |  | text |
| button[5] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[5] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[5] | box.x | 727.5 | 297 | -430.5 | box |
| button[5] | box.y | 45 | 81 | 36 | box |
| button[5] | box.h | 39 | 3 | -36 | box |
| button[5] | text | 设置 |  |  | text |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：TabItem.-×6, TextBlock.-×6

- 豁免 `button.on`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / page-proxy

映射 125 条；超差 1039；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）18 组 129 个；豁免 37 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.proxy-toolbar | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar | radius.br | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar | margin.left | 0.0 | 2 | 2.0 | attr |
| div.proxy-toolbar | box.x | 21 | 702.5 | 681.5 | box |
| div.proxy-toolbar | box.y | 153 | 165 | 12 | box |
| div.proxy-toolbar | box.w | 828 | 10.5 | -817.5 | box |
| div.proxy-toolbar | box.h | 34 | 10.5 | -23.5 | box |
| div.proxy-toolbar > span.page-title | font.size | 15.0 | 12.5 | -2.5 | attr |
| div.proxy-toolbar > span.page-title | font.weight | 600 | 400 | -200 | attr |
| div.proxy-toolbar > span.page-title | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.proxy-toolbar > span.page-title | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.proxy-toolbar > span.page-title | radius.br | 0.0 | 7 | 7.0 | attr |
| div.proxy-toolbar > span.page-title | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.proxy-toolbar > span.page-title | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.page-title | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.page-title | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.page-title | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.page-title | pad.top | 0.0 | 3 | 3.0 | attr |
| div.proxy-toolbar > span.page-title | pad.right | 0.0 | 3 | 3.0 | attr |
| div.proxy-toolbar > span.page-title | pad.bottom | 0.0 | 3 | 3.0 | attr |
| div.proxy-toolbar > span.page-title | pad.left | 0.0 | 3 | 3.0 | attr |
| div.proxy-toolbar > span.page-title | box.x | 21 | 63 | 42 | box |
| div.proxy-toolbar > span.page-title | box.y | 160 | 153 | -7 | box |
| div.proxy-toolbar > span.page-title | box.w | 30 | 175 | 145 | box |
| div.proxy-toolbar > span.page-title | box.h | 20 | 34.5 | 14.5 | box |
| div.proxy-toolbar > span.page-title | text | 代理 |  |  | text |
| div.proxy-toolbar > div.seg | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.proxy-toolbar > div.seg | radius.tl | 7.0 | 6 | -1.0 | attr |
| div.proxy-toolbar > div.seg | radius.tr | 7.0 | 6 | -1.0 | attr |
| div.proxy-toolbar > div.seg | radius.br | 7.0 | 6 | -1.0 | attr |
| div.proxy-toolbar > div.seg | radius.bl | 7.0 | 6 | -1.0 | attr |
| div.proxy-toolbar > div.seg | pad.top | 3.0 | 0 | -3.0 | attr |
| div.proxy-toolbar > div.seg | pad.right | 3.0 | 10 | 7.0 | attr |
| div.proxy-toolbar > div.seg | pad.bottom | 3.0 | 0 | -3.0 | attr |
| div.proxy-toolbar > div.seg | pad.left | 3.0 | 10 | 7.0 | attr |
| div.proxy-toolbar > div.seg | box.x | 63 | 576 | 513 | box |
| div.proxy-toolbar > div.seg | box.y | 153 | 157 | 4 | box |
| div.proxy-toolbar > div.seg | box.w | 168 | 111 | -57 | box |
| div.proxy-toolbar > div.seg | box.h | 34 | 26.5 | -7.5 | box |
| div.proxy-toolbar > div.seg > button.on | font.size | 12.0 | 11.5 | -0.5 | attr |
| div.proxy-toolbar > div.seg > button.on | font.weight | 600 | 400 | -200 | attr |
| div.proxy-toolbar > div.seg > button.on | font.color | #4CC2FF | #FFFFFF |  | attr |
| div.proxy-toolbar > div.seg > button.on | radius.tl | 5.0 | 6 | 1.0 | attr |
| div.proxy-toolbar > div.seg > button.on | radius.tr | 5.0 | 6 | 1.0 | attr |
| div.proxy-toolbar > div.seg > button.on | radius.br | 5.0 | 6 | 1.0 | attr |
| div.proxy-toolbar > div.seg > button.on | radius.bl | 5.0 | 6 | 1.0 | attr |
| div.proxy-toolbar > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | pad.right | 14.0 | 10 | -4.0 | attr |
| div.proxy-toolbar > div.seg > button.on | pad.left | 14.0 | 10 | -4.0 | attr |
| div.proxy-toolbar > div.seg > button.on | explicit.h | 26.0 | None |  | attr |
| div.proxy-toolbar > div.seg > button.on | box.x | 67 | 576 | 509 | box |
| div.proxy-toolbar > div.seg > button.on | box.w | 52 | 111 | 59 | box |
| div.proxy-toolbar > div.seg > button.on | text | 规则 |  |  | text |
| div.proxy-toolbar > div.seg > button[1] | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.proxy-toolbar > div.seg > button[1] | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.proxy-toolbar > div.seg > button[1] | radius.tl | 5.0 | 8 | 3.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | radius.tr | 5.0 | 8 | 3.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | radius.br | 5.0 | 8 | 3.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | radius.bl | 5.0 | 8 | 3.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | pad.right | 14.0 | 0 | -14.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | pad.left | 14.0 | 0 | -14.0 | attr |
| div.proxy-toolbar > div.seg > button[1] | explicit.h | 26.0 | None |  | attr |
| div.proxy-toolbar > div.seg > button[1] | box.x | 121 | 21 | -100 | box |
| div.proxy-toolbar > div.seg > button[1] | box.y | 157 | 237.5 | 80.5 | box |
| div.proxy-toolbar > div.seg > button[1] | box.w | 52 | 838.5 | 786.5 | box |
| div.proxy-toolbar > div.seg > button[1] | text | 全局 |  |  | text |
| div.proxy-toolbar > div.seg > button[2] | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.proxy-toolbar > div.seg > button[2] | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.proxy-toolbar > div.seg > button[2] | radius.tl | 5.0 | 0 | -5.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | radius.tr | 5.0 | 0 | -5.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | radius.br | 5.0 | 0 | -5.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | radius.bl | 5.0 | 0 | -5.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | pad.right | 14.0 | 16 | 2.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | pad.left | 14.0 | 16 | 2.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | explicit.h | 26.0 | 64 | 38.0 | attr |
| div.proxy-toolbar > div.seg > button[2] | box.x | 175 | 21.5 | -153.5 | box |
| div.proxy-toolbar > div.seg > button[2] | box.y | 157 | 238.5 | 81.5 | box |
| div.proxy-toolbar > div.seg > button[2] | box.w | 52 | 837 | 785 | box |
| div.proxy-toolbar > div.seg > button[2] | text | 直连 |  |  | text |
| div.proxy-toolbar > span.grow | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.proxy-toolbar > span.grow | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.grow | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.grow | radius.br | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.grow | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.grow | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.grow | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.grow | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.grow | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.grow | pad.right | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.grow | pad.left | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.grow | box.x | 243 | 576 | 333 | box |
| div.proxy-toolbar > span.grow | box.y | 170 | 157 | -13 | box |
| div.proxy-toolbar > span.grow | box.w | 328.5 | 111 | -217.5 | box |
| div.proxy-toolbar > span.grow | box.h | 0 | 26.5 | 26.5 | box |
| div.proxy-toolbar > button.btn.btn-sm | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | radius.br | 6.0 | 0 | -6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.top | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.top.color | #383838 | - |  | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.right | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.right.color | #383838 | - |  | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.bottom.color | #383838 | - |  | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.left | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | border.left.color | #383838 | - |  | attr |
| div.proxy-toolbar > button.btn.btn-sm | pad.right | 10.0 | 16 | 6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | pad.left | 10.0 | 16 | 6.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | explicit.h | 26.0 | 64 | 38.0 | attr |
| div.proxy-toolbar > button.btn.btn-sm | box.x | 583.5 | 21.5 | -562.0 | box |
| div.proxy-toolbar > button.btn.btn-sm | box.y | 157 | 304 | 147 | box |
| div.proxy-toolbar > button.btn.btn-sm | box.w | 88 | 837 | 749 | box |
| div.proxy-toolbar > button.btn.btn-sm | text | 复制命令 |  |  | text |
| div.proxy-toolbar > span.tun-ctl | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl | radius.br | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.tun-ctl | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.tun-ctl | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.tun-ctl | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > span.tun-ctl | pad.right | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.tun-ctl | pad.left | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.tun-ctl | box.x | 683.5 | 576 | -107.5 | box |
| div.proxy-toolbar > span.tun-ctl | box.y | 162 | 157 | -5 | box |
| div.proxy-toolbar > span.tun-ctl | box.w | 61.5 | 111 | 49.5 | box |
| div.proxy-toolbar > span.tun-ctl | box.h | 16 | 26.5 | 10.5 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.top.color | #4CC2FF | #383838 |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.right.color | #4CC2FF | #383838 |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.bottom.color | #4CC2FF | #383838 |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.left.color | #4CC2FF | #383838 |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | pad.right | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | pad.left | 0.0 | 10 | 10.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | explicit.w | 32.0 | None |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | explicit.h | 16.0 | None |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.x | 683.5 | 576 | -107.5 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.y | 162 | 157 | -5 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | state | checked | - |  | state |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | font.weight | 600 | 400 | -200 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | radius.br | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | margin.left | 0.0 | 2 | 2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.x | 721.5 | 702.5 | -19.0 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.y | 162.5 | 165 | 2.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.w | 23.5 | 10.5 | -13.0 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.h | 15 | 10.5 | -4.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | text | TUN |  |  | text |
| div.proxy-toolbar > select.field | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.proxy-toolbar > select.field | border.top | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > select.field | border.top.color | #383838 | - |  | attr |
| div.proxy-toolbar > select.field | border.right | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > select.field | border.right.color | #383838 | - |  | attr |
| div.proxy-toolbar > select.field | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > select.field | border.bottom.color | #383838 | - |  | attr |
| div.proxy-toolbar > select.field | border.left | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > select.field | border.left.color | #383838 | - |  | attr |
| div.proxy-toolbar > select.field | pad.right | 26.0 | 0 | -26.0 | attr |
| div.proxy-toolbar > select.field | pad.left | 10.0 | 0 | -10.0 | attr |
| div.proxy-toolbar > select.field | margin.left | 0.0 | 2 | 2.0 | attr |
| div.proxy-toolbar > select.field | explicit.w | 92.0 | 10 | -82.0 | attr |
| div.proxy-toolbar > select.field | explicit.h | 26.0 | 10 | -16.0 | attr |
| div.proxy-toolbar > select.field | box.x | 757 | 702.5 | -54.5 | box |
| div.proxy-toolbar > select.field | box.y | 157 | 165 | 8 | box |
| div.zone[1] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.zone[1] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.zone[1] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.zone[1] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.zone[1] | margin.left | 0.0 | 2 | 2.0 | attr |
| div.zone[1] | box.x | 21 | 702.5 | 681.5 | box |
| div.zone[1] | box.y | 203 | 165 | -38 | box |
| div.zone[1] | box.w | 828 | 10.5 | -817.5 | box |
| div.zone[1] | box.h | 164 | 10.5 | -153.5 | box |
| div.zone[1] > div.zone-head | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.zone[1] > div.zone-head | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.zone[1] > div.zone-head | radius.br | 0.0 | 6 | 6.0 | attr |
| div.zone[1] > div.zone-head | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.zone[1] > div.zone-head | margin.left | 0.0 | 2 | 2.0 | attr |
| div.zone[1] > div.zone-head | box.x | 21 | 702.5 | 681.5 | box |
| div.zone[1] > div.zone-head | box.y | 203 | 165 | -38 | box |
| div.zone[1] > div.zone-head | box.w | 828 | 10.5 | -817.5 | box |

实现有原型无（类型.类 → 数）：Button.sm×11, TextBlock.-×39, Border.-×35, ComboBox.sm×1, TextBlock.page-title×1, RadioButton.seg-item×3, TextBlock.card-title×2, TextBlock.sub×9, Border.rowdiv×2, Border.card×5, ContentControl.pill accent×8, ListBoxItem.-×3, ContentControl.pill type-badge×2, TextBlock.node-name selected×1, ContentControl.pill type-badge fb-badge×1, TextBlock.node-name×2, TextBlock.sg-cur×1, Border.group-head×3

- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.lat-txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > button.icon-btn.n-test`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.pill.pill-muted.type-badge`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.lat-txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > button.icon-btn.n-test`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > button.zone-caret.folded`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.g-name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.pill.type-badge.fb-badge`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.pill.pill-accent.g-current`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > button.btn.btn-sm.g-test`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > button.zone-caret.folded`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.g-name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.pill.pill-accent.g-current`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > button.btn.btn-sm.g-test`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.zone[2] > div.zone-body > div.sub.empty-note`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / page-rules

映射 105 条；超差 1411；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）22 组 1304 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.rule-stats | radius.tl | 0.0 | 8 | 8.0 | attr |
| div.rule-stats | radius.tr | 0.0 | 8 | 8.0 | attr |
| div.rule-stats | radius.br | 0.0 | 8 | 8.0 | attr |
| div.rule-stats | radius.bl | 0.0 | 8 | 8.0 | attr |
| div.rule-stats | border.top | 0 | 1 | 1 | attr |
| div.rule-stats | border.right | 0 | 1 | 1 | attr |
| div.rule-stats | border.bottom | 0 | 1 | 1 | attr |
| div.rule-stats | border.left | 0 | 1 | 1 | attr |
| div.rule-stats | box.x | 21 | 725.5 | 704.5 | box |
| div.rule-stats | box.y | 153 | 157.5 | 4.5 | box |
| div.rule-stats | box.w | 828 | 32 | -796 | box |
| div.rule-stats | box.h | 26 | 16 | -10 | box |
| div.rule-stats > span.page-title | font.size | 15.0 | 12.5 | -2.5 | attr |
| div.rule-stats > span.page-title | font.weight | 600 | 400 | -200 | attr |
| div.rule-stats > span.page-title | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.rule-stats > span.page-title | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.page-title | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.page-title | radius.br | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.page-title | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.page-title | box.x | 21 | 833 | 812 | box |
| div.rule-stats > span.page-title | box.y | 156 | 153 | -3 | box |
| div.rule-stats > span.page-title | box.w | 30 | 26.5 | -3.5 | box |
| div.rule-stats > span.page-title | box.h | 20 | 26.5 | 6.5 | box |
| div.rule-stats > span.page-title | text | 规则 |  |  | text |
| div.rule-stats > span.chip-stat[1] | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.rule-stats > span.chip-stat[1] | border.top | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[1] | border.top.color | #383838 | - |  | attr |
| div.rule-stats > span.chip-stat[1] | border.right | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[1] | border.right.color | #383838 | - |  | attr |
| div.rule-stats > span.chip-stat[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[1] | border.bottom.color | #383838 | - |  | attr |
| div.rule-stats > span.chip-stat[1] | border.left | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[1] | border.left.color | #383838 | - |  | attr |
| div.rule-stats > span.chip-stat[1] | pad.right | 10.0 | 0 | -10.0 | attr |
| div.rule-stats > span.chip-stat[1] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.rule-stats > span.chip-stat[1] | explicit.h | 26.0 | None |  | attr |
| div.rule-stats > span.chip-stat[1] | box.x | 61 | 833 | 772 | box |
| div.rule-stats > span.chip-stat[1] | box.w | 68 | 26.5 | -41.5 | box |
| div.rule-stats > span.chip-stat[1] > b | font.weight | 600 | 400 | -200 | attr |
| div.rule-stats > span.chip-stat[1] > b | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.rule-stats > span.chip-stat[1] > b | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > b | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[1] > b | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[1] > b | radius.br | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[1] > b | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[1] > b | box.x | 72 | 833 | 761 | box |
| div.rule-stats > span.chip-stat[1] > b | box.y | 160 | 153 | -7 | box |
| div.rule-stats > span.chip-stat[1] > b | box.w | 19 | 26.5 | 7.5 | box |
| div.rule-stats > span.chip-stat[1] > b | box.h | 12.5 | 26.5 | 14.0 | box |
| div.rule-stats > span.chip-stat[1] > b | text | 146 |  |  | text |
| div.rule-stats > span.chip-stat[1] > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.rule-stats > span.chip-stat[1] > span | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.rule-stats > span.chip-stat[1] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > span | box.x | 95 | 21.5 | -73.5 | box |
| div.rule-stats > span.chip-stat[1] > span | box.y | 160.5 | 242.5 | 82.0 | box |
| div.rule-stats > span.chip-stat[1] > span | box.w | 23 | 837 | 814 | box |
| div.rule-stats > span.chip-stat[1] > span | box.h | 11.5 | 6280 | 6268.5 | box |
| div.rule-stats > span.chip-stat[1] > span | text | 规则 |  |  | text |
| div.rule-stats > span.chip-stat[2] | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.rule-stats > span.chip-stat[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[2] | border.top.color | #383838 | - |  | attr |
| div.rule-stats > span.chip-stat[2] | border.right | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[2] | border.right.color | #383838 | - |  | attr |
| div.rule-stats > span.chip-stat[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[2] | border.bottom.color | #383838 | - |  | attr |
| div.rule-stats > span.chip-stat[2] | border.left | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > span.chip-stat[2] | border.left.color | #383838 | - |  | attr |
| div.rule-stats > span.chip-stat[2] | pad.right | 10.0 | 0 | -10.0 | attr |
| div.rule-stats > span.chip-stat[2] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.rule-stats > span.chip-stat[2] | explicit.h | 26.0 | None |  | attr |
| div.rule-stats > span.chip-stat[2] | box.x | 139 | 833 | 694 | box |
| div.rule-stats > span.chip-stat[2] | box.w | 67.5 | 26.5 | -41.0 | box |
| div.rule-stats > span.chip-stat[2] > b | font.weight | 600 | 400 | -200 | attr |
| div.rule-stats > span.chip-stat[2] > b | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > b | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | radius.br | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | pad.right | 0.0 | 12 | 12.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | pad.left | 0.0 | 12 | 12.0 | attr |
| div.rule-stats > span.chip-stat[2] > b | box.x | 150 | 21.5 | -128.5 | box |
| div.rule-stats > span.chip-stat[2] > b | box.y | 160 | 282.5 | 122.5 | box |
| div.rule-stats > span.chip-stat[2] > b | box.w | 7 | 837 | 830 | box |
| div.rule-stats > span.chip-stat[2] > b | box.h | 12.5 | 40 | 27.5 | box |
| div.rule-stats > span.chip-stat[2] > b | text | 3 |  |  | text |
| div.rule-stats > span.chip-stat[2] > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.rule-stats > span.chip-stat[2] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > span | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > span | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > span | radius.br | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > span | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > span.chip-stat[2] > span | box.x | 161 | 833 | 672 | box |
| div.rule-stats > span.chip-stat[2] > span | box.y | 160.5 | 153 | -7.5 | box |
| div.rule-stats > span.chip-stat[2] > span | box.w | 34.5 | 26.5 | -8.0 | box |
| div.rule-stats > span.chip-stat[2] > span | box.h | 11.5 | 26.5 | 15.0 | box |
| div.rule-stats > span.chip-stat[2] > span | text | 规则集 |  |  | text |
| div.rule-stats > label.mini-ctl | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.rule-stats > label.mini-ctl | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > label.mini-ctl | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > label.mini-ctl | radius.br | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > label.mini-ctl | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.rule-stats > label.mini-ctl | box.x | 226.5 | 833 | 606.5 | box |
| div.rule-stats > label.mini-ctl | box.y | 158 | 153 | -5 | box |
| div.rule-stats > label.mini-ctl | box.w | 95.5 | 26.5 | -69.0 | box |
| div.rule-stats > label.mini-ctl | box.h | 16 | 26.5 | 10.5 | box |
| div.rule-stats > label.mini-ctl | text | 按策略分组 |  |  | text |
| div.rule-stats > label.mini-ctl > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.top.color | #C8C8C8 | - |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.right.color | #C8C8C8 | - |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.bottom.color | #C8C8C8 | - |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | border.left.color | #C8C8C8 | - |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | pad.right | 0.0 | 12 | 12.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | pad.left | 0.0 | 12 | 12.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | explicit.w | 32.0 | None |  | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | explicit.h | 16.0 | 40 | 24.0 | attr |
| div.rule-stats > label.mini-ctl > button.switch.mini | box.x | 226.5 | 21.5 | -205.0 | box |
| div.rule-stats > label.mini-ctl > button.switch.mini | box.y | 158 | 362.5 | 204.5 | box |
| div.rule-stats > label.mini-ctl > button.switch.mini | state | checked | - |  | state |
| div.rule-stats > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.rule-stats > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.rule-stats > button.icon-btn | box.x | 332 | 833 | 501 | box |
| div.action-row | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.action-row | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row | box.x | 21 | 833 | 812 | box |
| div.action-row | box.y | 195 | 153 | -42 | box |
| div.action-row | box.w | 828 | 26.5 | -801.5 | box |
| div.action-row | box.h | 30 | 26.5 | -3.5 | box |
| div.action-row > select.field[1] | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[1] | border.top.color | #383838 | - |  | attr |
| div.action-row > select.field[1] | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[1] | border.right.color | #383838 | - |  | attr |
| div.action-row > select.field[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[1] | border.bottom.color | #383838 | - |  | attr |
| div.action-row > select.field[1] | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[1] | border.left.color | #383838 | - |  | attr |
| div.action-row > select.field[1] | pad.right | 26.0 | 12 | -14.0 | attr |
| div.action-row > select.field[1] | pad.left | 10.0 | 12 | 2.0 | attr |
| div.action-row > select.field[1] | explicit.w | 110.0 | None |  | attr |
| div.action-row > select.field[1] | explicit.h | 30.0 | 40 | 10.0 | attr |
| div.action-row > select.field[1] | box.y | 195 | 442.5 | 247.5 | box |
| div.action-row > select.field[2] | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.action-row > select.field[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[2] | border.top.color | #383838 | - |  | attr |
| div.action-row > select.field[2] | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[2] | border.right.color | #383838 | - |  | attr |
| div.action-row > select.field[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[2] | border.bottom.color | #383838 | - |  | attr |
| div.action-row > select.field[2] | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row > select.field[2] | border.left.color | #383838 | - |  | attr |
| div.action-row > select.field[2] | pad.right | 26.0 | 0 | -26.0 | attr |
| div.action-row > select.field[2] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.action-row > select.field[2] | explicit.w | 120.0 | None |  | attr |
| div.action-row > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[2] | box.x | 141 | 833 | 692 | box |
| div.action-row > select.field[2] | box.y | 195 | 153 | -42 | box |
| div.action-row > span.search-wrap | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.action-row > span.search-wrap | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | box.x | 271 | 833 | 562 | box |
| div.action-row > span.search-wrap | box.y | 195 | 153 | -42 | box |
| div.action-row > span.search-wrap | box.w | 220 | 26.5 | -193.5 | box |
| div.action-row > span.search-wrap | box.h | 30 | 26.5 | -3.5 | box |
| div.action-row > span.search-wrap > input.field | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row > span.search-wrap > input.field | border.top.color | #383838 | - |  | attr |
| div.action-row > span.search-wrap > input.field | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row > span.search-wrap > input.field | border.right.color | #383838 | - |  | attr |
| div.action-row > span.search-wrap > input.field | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row > span.search-wrap > input.field | border.bottom.color | #383838 | - |  | attr |
| div.action-row > span.search-wrap > input.field | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row > span.search-wrap > input.field | border.left.color | #383838 | - |  | attr |
| div.action-row > span.search-wrap > input.field | pad.right | 10.0 | 12 | 2.0 | attr |
| div.action-row > span.search-wrap > input.field | pad.left | 30.0 | 12 | -18.0 | attr |
| div.action-row > span.search-wrap > input.field | explicit.w | 220.0 | None |  | attr |
| div.action-row > span.search-wrap > input.field | explicit.h | 30.0 | 40 | 10.0 | attr |
| div.action-row > span.search-wrap > input.field | box.x | 271 | 21.5 | -249.5 | box |
| div.action-row > span.search-wrap > input.field | box.y | 195 | 522.5 | 327.5 | box |
| div.action-row > span.grow | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.action-row > span.grow | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.grow | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.grow | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.grow | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.grow | box.x | 501 | 833 | 332 | box |
| div.action-row > span.grow | box.y | 210 | 153 | -57 | box |
| div.action-row > span.grow | box.w | 280 | 26.5 | -253.5 | box |
| div.action-row > span.grow | box.h | 0 | 26.5 | 26.5 | box |

实现有原型无（类型.类 → 数）：TextBlock.page-title×1, TextBlock.chip-num×2, TextBlock.chip-label×2, Border.chip-stat×1, Border.-×328, TextBlock.sub×159, ComboBox.-×2, TextBlock.-×325, TextBox.search×1, ContentControl.pill×1, Border.card×1, ContentControl.pill ok×40, TextBlock.mono×157, ContentControl.pill type-badge×157, ContentControl.pill accent×114, ContentControl.pill danger×3, Border.card pad×1, TextBlock.card-title×1, Border.seg×1, RadioButton.seg-item×3, Button.sm×3, Button.accent sm×1

### dark / page-conn

映射 98 条；超差 478；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）10 组 62 个；豁免 56 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.action-row[1] | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[1] | font.weight | 400 | 600 | 200 | attr |
| div.action-row[1] | font.color | #FFFFFF | #4CC2FF |  | attr |
| div.action-row[1] | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] | box.x | 21 | 67 | 46 | box |
| div.action-row[1] | box.y | 153 | 157 | 4 | box |
| div.action-row[1] | box.w | 828 | 78.5 | -749.5 | box |
| div.action-row[1] | box.h | 34 | 26.5 | -7.5 | box |
| div.action-row[1] > span.page-title | font.size | 15.0 | 12 | -3.0 | attr |
| div.action-row[1] > span.page-title | font.color | #FFFFFF | #4CC2FF |  | attr |
| div.action-row[1] > span.page-title | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.page-title | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.page-title | box.x | 21 | 67 | 46 | box |
| div.action-row[1] > span.page-title | box.y | 160 | 157 | -3 | box |
| div.action-row[1] > span.page-title | box.w | 30 | 78.5 | 48.5 | box |
| div.action-row[1] > span.page-title | box.h | 20 | 26.5 | 6.5 | box |
| div.action-row[1] > span.page-title | text | 连接 |  |  | text |
| div.action-row[1] > div.seg | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[1] > div.seg | font.weight | 400 | 600 | 200 | attr |
| div.action-row[1] > div.seg | font.color | #FFFFFF | #4CC2FF |  | attr |
| div.action-row[1] > div.seg | radius.tl | 7.0 | 5 | -2.0 | attr |
| div.action-row[1] > div.seg | radius.tr | 7.0 | 5 | -2.0 | attr |
| div.action-row[1] > div.seg | radius.br | 7.0 | 5 | -2.0 | attr |
| div.action-row[1] > div.seg | radius.bl | 7.0 | 5 | -2.0 | attr |
| div.action-row[1] > div.seg | pad.top | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg | pad.right | 3.0 | 14 | 11.0 | attr |
| div.action-row[1] > div.seg | pad.bottom | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg | pad.left | 3.0 | 14 | 11.0 | attr |
| div.action-row[1] > div.seg | box.x | 61 | 67 | 6 | box |
| div.action-row[1] > div.seg | box.y | 153 | 157 | 4 | box |
| div.action-row[1] > div.seg | box.w | 162 | 78.5 | -83.5 | box |
| div.action-row[1] > div.seg | box.h | 34 | 26.5 | -7.5 | box |
| div.action-row[1] > div.seg > button.on | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.action-row[1] > div.seg > button.on | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > div.seg > button.on | font.color | #4CC2FF | #FFFFFF |  | attr |
| div.action-row[1] > div.seg > button.on | radius.tl | 5.0 | 6 | 1.0 | attr |
| div.action-row[1] > div.seg > button.on | radius.tr | 5.0 | 6 | 1.0 | attr |
| div.action-row[1] > div.seg > button.on | radius.br | 5.0 | 6 | 1.0 | attr |
| div.action-row[1] > div.seg > button.on | radius.bl | 5.0 | 6 | 1.0 | attr |
| div.action-row[1] > div.seg > button.on | pad.right | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg > button.on | pad.left | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg > button.on | margin.left | 0.0 | 18 | 18.0 | attr |
| div.action-row[1] > div.seg > button.on | explicit.h | 26.0 | 10 | -16.0 | attr |
| div.action-row[1] > div.seg > button.on | box.x | 65 | 510.5 | 445.5 | box |
| div.action-row[1] > div.seg > button.on | box.y | 157 | 213.5 | 56.5 | box |
| div.action-row[1] > div.seg > button.on | box.w | 76 | 10.5 | -65.5 | box |
| div.action-row[1] > div.seg > button.on | text | 连接列表 |  |  | text |
| div.action-row[1] > div.seg > button | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.action-row[1] > div.seg > button | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.action-row[1] > div.seg > button | radius.tl | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg > button | radius.tr | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg > button | radius.br | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg > button | radius.bl | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg > button | pad.right | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg > button | pad.left | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg > button | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > div.seg > button | box.x | 143 | 21.5 | -121.5 | box |
| div.action-row[1] > div.seg > button | box.y | 157 | 246.5 | 89.5 | box |
| div.action-row[1] > div.seg > button | box.w | 76 | 837 | 761 | box |
| div.action-row[1] > div.seg > button | text | 流量统计 |  |  | text |
| div.action-row[1] > span.sub | font.size | 11.5 | 12 | 0.5 | attr |
| div.action-row[1] > span.sub | font.weight | 400 | 600 | 200 | attr |
| div.action-row[1] > span.sub | font.color | #C8C8C8 | #4CC2FF |  | attr |
| div.action-row[1] > span.sub | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.sub | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.sub | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.sub | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.sub | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > span.sub | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > span.sub | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > span.sub | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > span.sub | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.sub | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.sub | box.x | 233 | 67 | -166 | box |
| div.action-row[1] > span.sub | box.y | 162.5 | 157 | -5.5 | box |
| div.action-row[1] > span.sub | box.w | 38.5 | 78.5 | 40.0 | box |
| div.action-row[1] > span.sub | box.h | 15 | 26.5 | 11.5 | box |
| div.action-row[1] > span.sub | text | 42 连接 |  |  | text |
| div.action-row[1] > span.grow | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | pad.top | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | pad.right | 0.0 | 12 | 12.0 | attr |
| div.action-row[1] > span.grow | pad.bottom | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.grow | pad.left | 0.0 | 12 | 12.0 | attr |
| div.action-row[1] > span.grow | box.x | 281.5 | 21.5 | -260.0 | box |
| div.action-row[1] > span.grow | box.y | 170 | 313.5 | 143.5 | box |
| div.action-row[1] > span.grow | box.w | 469.5 | 837 | 367.5 | box |
| div.action-row[1] > span.grow | box.h | 0 | 67 | 67 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | font.size | 11.5 | 12 | 0.5 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | font.weight | 400 | 600 | 200 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | font.color | #FF99A4 | #4CC2FF |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | radius.br | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.top.color | #7E5A5E | #383838 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.right.color | #7E5A5E | #383838 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.bottom.color | #7E5A5E | #383838 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.left.color | #7E5A5E | #383838 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | pad.right | 10.0 | 14 | 4.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | pad.left | 10.0 | 14 | 4.0 | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.x | 761 | 67 | -694 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.w | 88 | 78.5 | -9.5 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | text | 关闭全部 |  |  | text |
| div.action-row[2] | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[2] | font.weight | 400 | 600 | 200 | attr |
| div.action-row[2] | font.color | #FFFFFF | #4CC2FF |  | attr |
| div.action-row[2] | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[2] | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[2] | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[2] | box.x | 21 | 67 | 46 | box |
| div.action-row[2] | box.y | 203 | 157 | -46 | box |
| div.action-row[2] | box.w | 828 | 78.5 | -749.5 | box |
| div.action-row[2] | box.h | 30 | 26.5 | -3.5 | box |
| div.action-row[2] > span.search-wrap | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | pad.top | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | pad.right | 0.0 | 12 | 12.0 | attr |
| div.action-row[2] > span.search-wrap | pad.bottom | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | pad.left | 0.0 | 12 | 12.0 | attr |
| div.action-row[2] > span.search-wrap | box.y | 203 | 448 | 245 | box |
| div.action-row[2] > span.search-wrap | box.w | 220 | 837 | 617 | box |
| div.action-row[2] > span.search-wrap | box.h | 30 | 67 | 37 | box |
| div.action-row[2] > span.search-wrap > input.field | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[2] > span.search-wrap > input.field | font.weight | 400 | 600 | 200 | attr |
| div.action-row[2] > span.search-wrap > input.field | font.color | #FFFFFF | #4CC2FF |  | attr |
| div.action-row[2] > span.search-wrap > input.field | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | radius.br | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | pad.right | 10.0 | 14 | 4.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | pad.left | 30.0 | 14 | -16.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | explicit.w | 220.0 | None |  | attr |
| div.action-row[2] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > span.search-wrap > input.field | box.x | 21 | 67 | 46 | box |
| div.action-row[2] > span.search-wrap > input.field | box.y | 203 | 157 | -46 | box |
| div.action-row[2] > select.field[1] | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[2] > select.field[1] | font.weight | 400 | 600 | 200 | attr |
| div.action-row[2] > select.field[1] | font.color | #FFFFFF | #4CC2FF |  | attr |
| div.action-row[2] > select.field[1] | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > select.field[1] | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > select.field[1] | radius.br | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > select.field[1] | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.action-row[2] > select.field[1] | pad.right | 26.0 | 14 | -12.0 | attr |
| div.action-row[2] > select.field[1] | pad.left | 10.0 | 14 | 4.0 | attr |
| div.action-row[2] > select.field[1] | explicit.w | 100.0 | None |  | attr |
| div.action-row[2] > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | box.x | 251 | 67 | -184 | box |
| div.action-row[2] > select.field[1] | box.y | 203 | 157 | -46 | box |
| div.action-row[2] > select.field[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > select.field[2] | border.top.color | #383838 | - |  | attr |
| div.action-row[2] > select.field[2] | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > select.field[2] | border.right.color | #383838 | - |  | attr |
| div.action-row[2] > select.field[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > select.field[2] | border.bottom.color | #383838 | - |  | attr |
| div.action-row[2] > select.field[2] | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > select.field[2] | border.left.color | #383838 | - |  | attr |
| div.action-row[2] > select.field[2] | pad.top | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > select.field[2] | pad.right | 26.0 | 12 | -14.0 | attr |
| div.action-row[2] > select.field[2] | pad.bottom | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > select.field[2] | pad.left | 10.0 | 12 | 2.0 | attr |
| div.action-row[2] > select.field[2] | explicit.w | 120.0 | None |  | attr |
| div.action-row[2] > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[2] | box.x | 361 | 21.5 | -339.5 | box |
| div.action-row[2] > select.field[2] | box.y | 203 | 582.5 | 379.5 | box |
| div.action-row[2] > label.mini-ctl | font.size | 11.5 | 12 | 0.5 | attr |
| div.action-row[2] > label.mini-ctl | font.weight | 400 | 600 | 200 | attr |
| div.action-row[2] > label.mini-ctl | font.color | #C8C8C8 | #4CC2FF |  | attr |
| div.action-row[2] > label.mini-ctl | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[2] > label.mini-ctl | radius.tr | 0.0 | 5 | 5.0 | attr |

实现有原型无（类型.类 → 数）：TextBlock.page-title×1, RadioButton.seg-item×2, TextBlock.-×22, Border.-×14, TextBlock.sub×10, Button.danger sm×1, TextBox.search×1, ComboBox.-×2, Border.card×1, ContentControl.pill ok×8

- 豁免 `div.card[1] > div.list > div.conn-row2[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > span.pill.pill-danger`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > button.icon-btn.c-close`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / page-logs

映射 116 条；超差 1730；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）14 组 997 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.infobar | font.size | 12.5 | 12 | -0.5 | attr |
| div.infobar | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.infobar | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.infobar | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.infobar | radius.br | 6.0 | 5 | -1.0 | attr |
| div.infobar | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.infobar | border.top.color | #4CC2FF38 | #FFFFFF00 |  | attr |
| div.infobar | border.right.color | #4CC2FF38 | #FFFFFF00 |  | attr |
| div.infobar | border.bottom.color | #4CC2FF38 | #FFFFFF00 |  | attr |
| div.infobar | border.left.color | #4CC2FF38 | #FFFFFF00 |  | attr |
| div.infobar | pad.top | 9.0 | 0 | -9.0 | attr |
| div.infobar | pad.right | 12.0 | 14 | 2.0 | attr |
| div.infobar | pad.bottom | 9.0 | 0 | -9.0 | attr |
| div.infobar | pad.left | 12.0 | 14 | 2.0 | attr |
| div.infobar | box.x | 21 | 65 | 44 | box |
| div.infobar | box.y | 153 | 157 | 4 | box |
| div.infobar | box.w | 828 | 76 | -752 | box |
| div.infobar | box.h | 46 | 26.5 | -19.5 | box |
| div.infobar > span.grow | font.size | 12.5 | 12 | -0.5 | attr |
| div.infobar > span.grow | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.infobar > span.grow | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.infobar > span.grow | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.infobar > span.grow | radius.br | 0.0 | 5 | 5.0 | attr |
| div.infobar > span.grow | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.infobar > span.grow | border.top | 0 | 1 | 1 | attr |
| div.infobar > span.grow | border.right | 0 | 1 | 1 | attr |
| div.infobar > span.grow | border.bottom | 0 | 1 | 1 | attr |
| div.infobar > span.grow | border.left | 0 | 1 | 1 | attr |
| div.infobar > span.grow | pad.right | 0.0 | 14 | 14.0 | attr |
| div.infobar > span.grow | pad.left | 0.0 | 14 | 14.0 | attr |
| div.infobar > span.grow | box.x | 60 | 65 | 5 | box |
| div.infobar > span.grow | box.y | 168 | 157 | -11 | box |
| div.infobar > span.grow | box.w | 740 | 76 | -664 | box |
| div.infobar > span.grow | box.h | 16 | 26.5 | 10.5 | box |
| div.infobar > span.grow | text | 日志实时滚动已开启 · 仅保留最近 500 条 |  |  | text |
| div.infobar > button.icon-btn | font.size | 12.5 | 12 | -0.5 | attr |
| div.infobar > button.icon-btn | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.infobar > button.icon-btn | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.infobar > button.icon-btn | radius.br | 6.0 | 5 | -1.0 | attr |
| div.infobar > button.icon-btn | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.infobar > button.icon-btn | border.top | 0 | 1 | 1 | attr |
| div.infobar > button.icon-btn | border.right | 0 | 1 | 1 | attr |
| div.infobar > button.icon-btn | border.bottom | 0 | 1 | 1 | attr |
| div.infobar > button.icon-btn | border.left | 0 | 1 | 1 | attr |
| div.infobar > button.icon-btn | pad.right | 0.0 | 14 | 14.0 | attr |
| div.infobar > button.icon-btn | pad.left | 0.0 | 14 | 14.0 | attr |
| div.infobar > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.infobar > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.infobar > button.icon-btn | box.x | 810 | 65 | -745 | box |
| div.infobar > button.icon-btn | box.y | 163 | 157 | -6 | box |
| div.action-row[1] | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[1] | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.action-row[1] | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] | box.x | 21 | 65 | 44 | box |
| div.action-row[1] | box.y | 215 | 157 | -58 | box |
| div.action-row[1] | box.w | 828 | 76 | -752 | box |
| div.action-row[1] | box.h | 34 | 26.5 | -7.5 | box |
| div.action-row[1] > span.page-title | font.size | 15.0 | 12 | -3.0 | attr |
| div.action-row[1] > span.page-title | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > span.page-title | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.action-row[1] > span.page-title | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.page-title | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > span.page-title | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.page-title | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.page-title | box.x | 21 | 65 | 44 | box |
| div.action-row[1] > span.page-title | box.y | 222 | 157 | -65 | box |
| div.action-row[1] > span.page-title | box.w | 30 | 76 | 46 | box |
| div.action-row[1] > span.page-title | box.h | 20 | 26.5 | 6.5 | box |
| div.action-row[1] > span.page-title | text | 日志 |  |  | text |
| div.action-row[1] > div.seg[1] | radius.tl | 7.0 | 8 | 1.0 | attr |
| div.action-row[1] > div.seg[1] | radius.tr | 7.0 | 8 | 1.0 | attr |
| div.action-row[1] > div.seg[1] | radius.br | 7.0 | 8 | 1.0 | attr |
| div.action-row[1] > div.seg[1] | radius.bl | 7.0 | 8 | 1.0 | attr |
| div.action-row[1] > div.seg[1] | pad.top | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg[1] | pad.right | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg[1] | pad.bottom | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg[1] | pad.left | 3.0 | 0 | -3.0 | attr |
| div.action-row[1] > div.seg[1] | box.x | 61 | 21 | -40 | box |
| div.action-row[1] > div.seg[1] | box.y | 215 | 241.5 | 26.5 | box |
| div.action-row[1] > div.seg[1] | box.w | 166.5 | 838.5 | 672.0 | box |
| div.action-row[1] > div.seg[1] | box.h | 34 | 3777.5 | 3743.5 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | font.color | #4CC2FF | #FFFFFF |  | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | radius.tl | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | radius.tr | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | radius.br | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | radius.bl | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | pad.right | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | pad.left | 14.0 | 0 | -14.0 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | box.x | 65 | 21.5 | -43.5 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | box.y | 219 | 274.5 | 55.5 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | box.w | 74 | 837 | 763 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | text | Mihomo |  |  | text |
| div.action-row[1] > div.seg[1] > button.on[2] | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | font.color | #4CC2FF | #C8C8C8 |  | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | box.x | 141 | 65 | -76 | box |
| div.action-row[1] > div.seg[1] > button.on[2] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[1] > button.on[2] | box.w | 82.5 | 76 | -6.5 | box |
| div.action-row[1] > div.seg[1] > button.on[2] | text | ClashBarX |  |  | text |
| div.action-row[1] > div.seg[2] | radius.tl | 7.0 | 0 | -7.0 | attr |
| div.action-row[1] > div.seg[2] | radius.tr | 7.0 | 0 | -7.0 | attr |
| div.action-row[1] > div.seg[2] | radius.br | 7.0 | 0 | -7.0 | attr |
| div.action-row[1] > div.seg[2] | radius.bl | 7.0 | 0 | -7.0 | attr |
| div.action-row[1] > div.seg[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row[1] > div.seg[2] | border.top.color | #383838 | - |  | attr |
| div.action-row[1] > div.seg[2] | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row[1] > div.seg[2] | border.right.color | #383838 | - |  | attr |
| div.action-row[1] > div.seg[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row[1] > div.seg[2] | border.bottom.color | #383838 | - |  | attr |
| div.action-row[1] > div.seg[2] | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row[1] > div.seg[2] | border.left.color | #383838 | - |  | attr |
| div.action-row[1] > div.seg[2] | pad.top | 3.0 | 6 | 3.0 | attr |
| div.action-row[1] > div.seg[2] | pad.right | 3.0 | 12 | 9.0 | attr |
| div.action-row[1] > div.seg[2] | pad.bottom | 3.0 | 6 | 3.0 | attr |
| div.action-row[1] > div.seg[2] | pad.left | 3.0 | 12 | 9.0 | attr |
| div.action-row[1] > div.seg[2] | box.x | 237.5 | 21.5 | -216.0 | box |
| div.action-row[1] > div.seg[2] | box.y | 215 | 305.5 | 90.5 | box |
| div.action-row[1] > div.seg[2] | box.w | 214.5 | 837 | 622.5 | box |
| div.action-row[1] > div.seg[2] | box.h | 34 | 31 | -3 | box |
| div.action-row[1] > div.seg[2] > button[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > div.seg[2] > button[1] | box.x | 241.5 | 65 | -176.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.w | 55 | 76 | 21 | box |
| div.action-row[1] > div.seg[2] > button[1] | text | INFO |  |  | text |
| div.action-row[1] > div.seg[2] > button[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | explicit.h | 26.0 | None |  | attr |
| div.action-row[1] > div.seg[2] > button[2] | box.x | 298.5 | 65 | -233.5 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.w | 83 | 76 | -7 | box |
| div.action-row[1] > div.seg[2] > button[2] | text | WARNING |  |  | text |
| div.action-row[1] > div.seg[2] > button[3] | font.size | 12.0 | 12.5 | 0.5 | attr |
| div.action-row[1] > div.seg[2] > button[3] | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.action-row[1] > div.seg[2] > button[3] | radius.tl | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[2] > button[3] | radius.tr | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[2] > button[3] | radius.br | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[2] > button[3] | radius.bl | 5.0 | 0 | -5.0 | attr |
| div.action-row[1] > div.seg[2] > button[3] | pad.top | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > div.seg[2] > button[3] | pad.right | 14.0 | 12 | -2.0 | attr |
| div.action-row[1] > div.seg[2] > button[3] | pad.bottom | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > div.seg[2] > button[3] | pad.left | 14.0 | 12 | -2.0 | attr |
| div.action-row[1] > div.seg[2] > button[3] | explicit.h | 26.0 | 31 | 5.0 | attr |
| div.action-row[1] > div.seg[2] > button[3] | box.x | 383.5 | 21.5 | -362.0 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.y | 219 | 368 | 149 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.w | 64.5 | 837 | 772.5 | box |
| div.action-row[1] > div.seg[2] > button[3] | text | ERROR |  |  | text |
| div.action-row[1] > span.search-wrap | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[1] > span.search-wrap | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.action-row[1] > span.search-wrap | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.search-wrap | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.search-wrap | radius.br | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.search-wrap | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.action-row[1] > span.search-wrap | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | pad.right | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.search-wrap | pad.left | 0.0 | 14 | 14.0 | attr |
| div.action-row[1] > span.search-wrap | box.x | 462.5 | 65 | -397.5 | box |
| div.action-row[1] > span.search-wrap | box.y | 217 | 157 | -60 | box |
| div.action-row[1] > span.search-wrap | box.w | 220 | 76 | -144 | box |
| div.action-row[1] > span.search-wrap | box.h | 30 | 26.5 | -3.5 | box |
| div.action-row[1] > span.search-wrap > input.field | font.size | 12.5 | 12 | -0.5 | attr |
| div.action-row[1] > span.search-wrap > input.field | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.action-row[1] > span.search-wrap > input.field | radius.tl | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | radius.tr | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | radius.br | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | radius.bl | 6.0 | 5 | -1.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | border.top.color | #383838 | #FFFFFF00 |  | attr |
| div.action-row[1] > span.search-wrap > input.field | border.right.color | #383838 | #FFFFFF00 |  | attr |
| div.action-row[1] > span.search-wrap > input.field | border.bottom.color | #383838 | #FFFFFF00 |  | attr |

实现有原型无（类型.类 → 数）：TextBlock.page-title×1, ToggleButton.seg-item×5, TextBlock.-×250, Border.-×250, Border.seg×1, TextBox.search×1, ContentControl.pill×92, TextBlock.sub×5, ComboBox.-×1, Button.sm×2, TextBlock.mono sub×120, ContentControl.pill accent×120, ContentControl.pill warn×29, TextBlock.mono log-msg×120

### dark / page-net

映射 114 条；超差 1043；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）13 组 119 个；豁免 25 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| span.page-title | box.x | 21 | 22.5 | 1.5 | box |
| span.page-title | box.w | 828 | 830.5 | 2.5 | box |
| div.card.card-pad.net-card[1] | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.card.card-pad.net-card[1] | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.card.card-pad.net-card[1] | radius.br | 8.0 | 6 | -2.0 | attr |
| div.card.card-pad.net-card[1] | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.card.card-pad.net-card[1] | pad.top | 16.0 | 0 | -16.0 | attr |
| div.card.card-pad.net-card[1] | pad.right | 16.0 | 10 | -6.0 | attr |
| div.card.card-pad.net-card[1] | pad.bottom | 16.0 | 0 | -16.0 | attr |
| div.card.card-pad.net-card[1] | pad.left | 16.0 | 10 | -6.0 | attr |
| div.card.card-pad.net-card[1] | box.x | 21 | 39 | 18 | box |
| div.card.card-pad.net-card[1] | box.y | 189 | 258.5 | 69.5 | box |
| div.card.card-pad.net-card[1] | box.w | 828 | 190.5 | -637.5 | box |
| div.card.card-pad.net-card[1] | box.h | 159 | 30.5 | -128.5 | box |
| div.card.card-pad.net-card[1] > div.card-title | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.card.card-pad.net-card[1] > div.card-title | font.weight | 600 | 400 | -200 | attr |
| div.card.card-pad.net-card[1] > div.card-title | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.card-title | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.card-title | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.card-title | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.card-title | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.card-title | box.y | 206 | 258.5 | 52.5 | box |
| div.card.card-pad.net-card[1] > div.card-title | box.w | 794 | 190.5 | -603.5 | box |
| div.card.card-pad.net-card[1] > div.card-title | box.h | 17 | 30.5 | 13.5 | box |
| div.card.card-pad.net-card[1] > div.card-title | text | 代理端口 |  |  | text |
| div.card.card-pad.net-card[1] > div.port-grid | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid | box.y | 235 | 258.5 | 23.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.w | 794 | 190.5 | -603.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.h | 50 | 30.5 | -19.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | margin.left | 0.0 | 3 | 3.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.x | 38 | 800 | 762 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.y | 235 | 377.5 | 142.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.w | 189.5 | 12 | -177.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.h | 50 | 12 | -38 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | radius.tl | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | radius.tr | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | radius.br | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | radius.bl | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.x | 38 | 796 | 758 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.y | 235 | 373.5 | 138.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.w | 189.5 | 40 | -149.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.h | 15 | 20 | 5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | text | HTTP 端口 |  |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.top.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.right.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.bottom.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | border.left.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | pad.right | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | pad.left | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | box.y | 255 | 512 | 257 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | box.w | 189.5 | 797 | 607.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | box.x | 239.5 | 39 | -200.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | box.y | 235 | 258.5 | 23.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | box.h | 50 | 30.5 | -19.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | pad.right | 0.0 | 4 | 4.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.x | 239.5 | 437.5 | 198.0 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.y | 235 | 512 | 277 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.w | 189.5 | 392 | 202.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.h | 15 | 30.5 | 15.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | text | SOCKS 端口 |  |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | box.x | 239.5 | 39 | -200.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | box.y | 255 | 258.5 | 3.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.x | 441 | 39 | -402 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.y | 235 | 258.5 | 23.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.h | 50 | 30.5 | -19.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | pad.right | 0.0 | 4 | 4.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.x | 441 | 437.5 | -3.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.y | 235 | 549 | 314 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.w | 189.5 | 392 | 202.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.h | 15 | 30.5 | 15.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | text | 混合端口 |  |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | box.x | 441 | 39 | -402 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | box.y | 255 | 258.5 | 3.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | box.x | 642.5 | 39 | -603.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | box.y | 235 | 258.5 | 23.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] | box.h | 50 | 30.5 | -19.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | pad.right | 0.0 | 4 | 4.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | box.x | 642.5 | 437.5 | -205.0 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | box.y | 235 | 585.5 | 350.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | box.w | 189.5 | 392 | 202.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | box.h | 15 | 30.5 | 15.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label | text | 外部控制 |  |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field | box.x | 642.5 | 39 | -603.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field | box.y | 255 | 258.5 | 3.5 | box |
| div.card.card-pad.net-card[1] > div.mini-row | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | pad.left | 0.0 | 10 | 10.0 | attr |

实现有原型无（类型.类 → 数）：TextBlock.card-title×5, TextBlock.sub×17, TextBox.-×9, TextPresenter.-×15, Border.-×25, TextBlock.-×22, Border.card pad×2, Border.bypass-box×4, TextBox.mono bypass-input×8, Button.sm×8, Button.accent sm×2, ListBoxItem.-×1, Button.danger sm×1

- 豁免 `div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.mini-row[2] > span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[4] > span.sub`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.card-title`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.svc-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.svc-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.dot.dot-danger`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.svc-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.svc-lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.mini-row`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.mini-row > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / page-settings

映射 142 条；超差 872；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）9 组 121 个；豁免 52 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| span.page-title | box.x | 21 | 22.5 | 1.5 | box |
| span.page-title | box.w | 828 | 830.5 | 2.5 | box |
| div.settings-group[1] | radius.tl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] | radius.tr | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] | radius.br | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] | radius.bl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] | box.x | 21 | 796 | 775 | box |
| div.settings-group[1] | box.y | 189 | 245.5 | 56.5 | box |
| div.settings-group[1] | box.w | 828 | 40 | -788 | box |
| div.settings-group[1] | box.h | 411 | 20 | -391 | box |
| div.settings-group[1] > span.group-label | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.settings-group[1] > span.group-label | font.weight | 600 | 400 | -200 | attr |
| div.settings-group[1] > span.group-label | margin.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[1] > span.group-label | margin.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > span.group-label | box.x | 21 | 39 | 18 | box |
| div.settings-group[1] > span.group-label | box.y | 189 | 287 | 98 | box |
| div.settings-group[1] > span.group-label | box.w | 828 | 797 | -31 | box |
| div.settings-group[1] > span.group-label | box.h | 17 | 1.5 | -15.5 | box |
| div.settings-group[1] > span.group-label | text | 常规 |  |  | text |
| div.settings-group[1] > div.card.scard | radius.tl | 8.0 | 10 | 2.0 | attr |
| div.settings-group[1] > div.card.scard | radius.tr | 8.0 | 10 | 2.0 | attr |
| div.settings-group[1] > div.card.scard | radius.br | 8.0 | 10 | 2.0 | attr |
| div.settings-group[1] > div.card.scard | radius.bl | 8.0 | 10 | 2.0 | attr |
| div.settings-group[1] > div.card.scard | border.top.color | #383838 | #C8C8C8 |  | attr |
| div.settings-group[1] > div.card.scard | border.right.color | #383838 | #C8C8C8 |  | attr |
| div.settings-group[1] > div.card.scard | border.bottom.color | #383838 | #C8C8C8 |  | attr |
| div.settings-group[1] > div.card.scard | border.left.color | #383838 | #C8C8C8 |  | attr |
| div.settings-group[1] > div.card.scard | box.x | 21 | 796 | 775 | box |
| div.settings-group[1] > div.card.scard | box.y | 214 | 245.5 | 31.5 | box |
| div.settings-group[1] > div.card.scard | box.w | 828 | 40 | -788 | box |
| div.settings-group[1] > div.card.scard | box.h | 386 | 20 | -366 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | pad.right | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | margin.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | pad.left | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | margin.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | explicit.h | 64.0 | 1 | -63.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.x | 22 | 39 | 17 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.y | 215 | 353 | 138 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.w | 826 | 797 | -29 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | radius.tl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | radius.tr | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | radius.br | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | radius.bl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | box.x | 66 | 796 | 730 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | box.y | 229.5 | 245.5 | 16.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | box.w | 714 | 40 | -674 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt | box.h | 34 | 20 | -14 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | font.weight | 600 | 400 | -200 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | margin.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | margin.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.x | 66 | 39 | -27 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.y | 229.5 | 418.5 | 189.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.w | 714 | 797 | 83 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.h | 16 | 1.5 | -14.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | text | 开机自启 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | radius.tl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | radius.tr | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | radius.br | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | radius.bl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.x | 66 | 796 | 730 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.y | 248.5 | 245.5 | -3.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.w | 714 | 40 | -674 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.h | 15 | 20 | 5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | text | 登录 Windows 后自动启动 ClashBarX |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.tl | 10.0 | 0 | -10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.tr | 10.0 | 0 | -10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.br | 10.0 | 0 | -10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.bl | 10.0 | 0 | -10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.top.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.right.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.bottom.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.left.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | margin.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | margin.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | explicit.w | 40.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | explicit.h | 20.0 | 1 | -19.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 39 | -753 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.y | 236.5 | 484 | 247.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[2] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | pad.right | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | pad.left | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | explicit.h | 64.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.x | 22 | 685.5 | 663.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.y | 279 | 502.5 | 223.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.w | 826 | 150.5 | -675.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | pad.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | pad.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | box.x | 66 | 23 | -43 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | box.y | 293.5 | 551 | 257.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | box.w | 714 | 829 | 115 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt | box.h | 34 | 64 | 30 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | font.weight | 600 | 400 | -200 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | radius.tl | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | radius.tr | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | radius.br | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | radius.bl | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.x | 66 | 22.5 | -43.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.y | 293.5 | 664 | 370.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.w | 714 | 830.5 | 116.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.h | 16 | 65.5 | 49.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | text | 静默启动 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | radius.br | 0.0 | 7 | 7.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | pad.top | 0.0 | 3 | 3.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | pad.right | 0.0 | 3 | 3.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | pad.bottom | 0.0 | 3 | 3.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | pad.left | 0.0 | 3 | 3.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.x | 66 | 637 | 571 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.y | 312.5 | 679 | 366.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.w | 714 | 199 | -515 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.h | 15 | 34.5 | 19.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | text | 启动时仅驻留托盘，不显示主窗 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.top.color | #4CC2FF | #383838 |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.right.color | #4CC2FF | #383838 |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.bottom.color | #4CC2FF | #383838 |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.left.color | #4CC2FF | #383838 |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | explicit.w | 40.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | explicit.h | 20.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 685.5 | -106.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.y | 300.5 | 502.5 | 202.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[3] | radius.tl | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | radius.tr | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | radius.br | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | radius.bl | 0.0 | 8 | 8.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | pad.right | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | pad.left | 16.0 | 0 | -16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | explicit.h | 64.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.y | 343 | 777.5 | 434.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.w | 826 | 830.5 | 4.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | radius.tl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | radius.tr | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | radius.br | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | radius.bl | 0.0 | 10 | 10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | box.x | 66 | 796 | 730 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | box.y | 357.5 | 245.5 | -112.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | box.w | 714 | 40 | -674 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt | box.h | 34 | 20 | -14 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | font.weight | 600 | 400 | -200 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | margin.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | margin.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.x | 66 | 39 | -27 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.y | 357.5 | 842.5 | 485.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.w | 714 | 797 | 83 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.h | 16 | 1.5 | -14.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | text | 启动时自动开启系统代理 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | font.color | #C8C8C8 | #FFFFFF |  | attr |

实现有原型无（类型.类 → 数）：TextBlock.-×45, TextBlock.sub×23, Border.-×30, ComboBox.-×2, Border.rowdiv×5, Button.sm×10, RadioButton.seg-item×3, Border.card×2, Button.danger-text×1

- 豁免 `div.settings-group[5] > div.card.scard > div.srow[2] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[2] > span.ver-note`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > button.btn.btn-sm.ssid-unbind`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > span.group-label`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > span > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[3] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[3] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[3] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[3] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[6]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[6] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[6] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[6] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[6] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[7]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[7] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[7] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[7] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[7] > button.btn-danger-text`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / flyout-nodes

映射 58 条；超差 471；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）15 组 61 个；豁免 14 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.fly-head | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.br | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.fly-head | box.y | 17 | 20 | 3 | box |
| div.fly-head | box.w | 326 | 20 | -306 | box |
| div.fly-head | box.h | 26 | 20 | -6 | box |
| div.fly-head > span.app-logo | font.color | #0B2536 | #FFFFFF |  | attr |
| div.fly-head > span.app-logo | radius.tl | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.tr | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.br | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.bl | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | explicit.w | 20.0 | 48 | 28.0 | attr |
| div.fly-head > span.app-logo | explicit.h | 20.0 | 24 | 4.0 | attr |
| div.fly-head > span.app-logo | box.x | 17 | 261 | 244 | box |
| div.fly-head > span.app-logo | box.y | 20 | 17.5 | -2.5 | box |
| div.fly-head > span.app-name | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.fly-head > span.app-name | font.color | #FFFFFF | #0B2536 |  | attr |
| div.fly-head > span.app-name | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.app-name | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.app-name | box.x | 45 | 17 | -28 | box |
| div.fly-head > span.app-name | box.y | 21.5 | 469 | 447.5 | box |
| div.fly-head > span.app-name | box.w | 59 | 326.5 | 267.5 | box |
| div.fly-head > span.app-name | box.h | 17 | 34.5 | 17.5 | box |
| div.fly-head > span.app-name | text | ClashBarX |  |  | text |
| div.fly-head > span.pill.pill-ok | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok | font.color | #6CCB5F | #FFFFFF |  | attr |
| div.fly-head > span.pill.pill-ok | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.br | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.top.color | #6CCB5F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.right.color | #6CCB5F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.left.color | #6CCB5F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | margin.top | 0.0 | -12 | -12.0 | attr |
| div.fly-head > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.right | 0.0 | -2 | -2.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.bottom | 0.0 | -12 | -12.0 | attr |
| div.fly-head > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.left | 0.0 | -10 | -10.0 | attr |
| div.fly-head > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok | box.x | 112 | 17.5 | -94.5 | box |
| div.fly-head > span.pill.pill-ok | box.y | 21 | 56 | 35 | box |
| div.fly-head > span.pill.pill-ok | box.w | 62 | 3 | -59 | box |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.color | #6CCB5F | #0B2536 |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.w | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.h | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.x | 121 | 17 | -104 | box |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 469 | 442 | box |
| div.fly-head > span.pill.pill-ok > span | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok > span | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.pill.pill-ok > span | font.color | #6CCB5F | #0B2536 |  | attr |
| div.fly-head > span.pill.pill-ok > span | font.lineHeight | 11.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span | box.x | 132 | 17 | -115 | box |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 469 | 444.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.w | 33 | 326.5 | 293.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 34.5 | 23.5 | box |
| div.fly-head > span.pill.pill-ok > span | text | 运行中 |  |  | text |
| div.fly-head > span.grow | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.grow | font.color | #FFFFFF | #0B2536 |  | attr |
| div.fly-head > span.grow | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.grow | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.grow | box.x | 182 | 17 | -165 | box |
| div.fly-head > span.grow | box.y | 30 | 469 | 439 | box |
| div.fly-head > span.grow | box.w | 71 | 326.5 | 255.5 | box |
| div.fly-head > span.grow | box.h | 0 | 34.5 | 34.5 | box |
| div.fly-head > button.switch.big | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > button.switch.big | font.color | #FFFFFF | #0B2536 |  | attr |
| div.fly-head > button.switch.big | radius.tl | 12.0 | 7 | -5.0 | attr |
| div.fly-head > button.switch.big | radius.tr | 12.0 | 7 | -5.0 | attr |
| div.fly-head > button.switch.big | radius.br | 12.0 | 7 | -5.0 | attr |
| div.fly-head > button.switch.big | radius.bl | 12.0 | 7 | -5.0 | attr |
| div.fly-head > button.switch.big | border.top.color | #4CC2FF | #FFFFFF00 |  | attr |
| div.fly-head > button.switch.big | border.right.color | #4CC2FF | #FFFFFF00 |  | attr |
| div.fly-head > button.switch.big | border.bottom.color | #4CC2FF | #FFFFFF00 |  | attr |
| div.fly-head > button.switch.big | border.left.color | #4CC2FF | #FFFFFF00 |  | attr |
| div.fly-head > button.switch.big | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > button.switch.big | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > button.switch.big | explicit.w | 48.0 | None |  | attr |
| div.fly-head > button.switch.big | explicit.h | 24.0 | None |  | attr |
| div.fly-head > button.switch.big | box.x | 261 | 17 | -244 | box |
| div.fly-head > button.switch.big | box.y | 18 | 469 | 451 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-head > button.icon-btn | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > button.icon-btn | font.color | #C8C8C8 | #0B2536 |  | attr |
| div.fly-head > button.icon-btn | radius.tl | 6.0 | 7 | 1.0 | attr |
| div.fly-head > button.icon-btn | radius.tr | 6.0 | 7 | 1.0 | attr |
| div.fly-head > button.icon-btn | radius.br | 6.0 | 7 | 1.0 | attr |
| div.fly-head > button.icon-btn | radius.bl | 6.0 | 7 | 1.0 | attr |
| div.fly-head > button.icon-btn | border.top | 0 | 1 | 1 | attr |
| div.fly-head > button.icon-btn | border.right | 0 | 1 | 1 | attr |
| div.fly-head > button.icon-btn | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > button.icon-btn | border.left | 0 | 1 | 1 | attr |
| div.fly-head > button.icon-btn | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > button.icon-btn | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.fly-head > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.fly-head > button.icon-btn | box.x | 317 | 17 | -300 | box |
| div.fly-head > button.icon-btn | box.y | 17 | 469 | 452 | box |
| div.fly-node | font.weight | 400 | 600 | 200 | attr |
| div.fly-node | font.color | #FFFFFF | #0B2536 |  | attr |
| div.fly-node | radius.tl | 8.0 | 7 | -1.0 | attr |
| div.fly-node | radius.tr | 8.0 | 7 | -1.0 | attr |
| div.fly-node | radius.br | 8.0 | 7 | -1.0 | attr |
| div.fly-node | radius.bl | 8.0 | 7 | -1.0 | attr |
| div.fly-node | border.top.color | #383838 | #FFFFFF00 |  | attr |
| div.fly-node | border.right.color | #383838 | #FFFFFF00 |  | attr |
| div.fly-node | border.bottom.color | #383838 | #FFFFFF00 |  | attr |
| div.fly-node | border.left.color | #383838 | #FFFFFF00 |  | attr |
| div.fly-node | pad.top | 10.0 | 0 | -10.0 | attr |
| div.fly-node | pad.bottom | 10.0 | 0 | -10.0 | attr |
| div.fly-node | box.y | 55 | 469 | 414 | box |
| div.fly-node | box.h | 57 | 34.5 | -22.5 | box |
| div.fly-node > span.dot.dot-ok | font.weight | 400 | 600 | 200 | attr |
| div.fly-node > span.dot.dot-ok | font.color | #FFFFFF | #0B2536 |  | attr |
| div.fly-node > span.dot.dot-ok | border.top | 0 | 1 | 1 | attr |
| div.fly-node > span.dot.dot-ok | border.right | 0 | 1 | 1 | attr |
| div.fly-node > span.dot.dot-ok | border.bottom | 0 | 1 | 1 | attr |
| div.fly-node > span.dot.dot-ok | border.left | 0 | 1 | 1 | attr |
| div.fly-node > span.dot.dot-ok | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-node > span.dot.dot-ok | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-node > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | box.x | 30 | 17 | -13 | box |
| div.fly-node > span.dot.dot-ok | box.y | 79.5 | 469 | 389.5 | box |
| div.fly-node > div.meta | font.weight | 400 | 600 | 200 | attr |
| div.fly-node > div.meta | font.color | #FFFFFF | #0B2536 |  | attr |
| div.fly-node > div.meta | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta | border.top | 0 | 1 | 1 | attr |
| div.fly-node > div.meta | border.right | 0 | 1 | 1 | attr |
| div.fly-node > div.meta | border.bottom | 0 | 1 | 1 | attr |
| div.fly-node > div.meta | border.left | 0 | 1 | 1 | attr |
| div.fly-node > div.meta | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-node > div.meta | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-node > div.meta | box.x | 48 | 17 | -31 | box |
| div.fly-node > div.meta | box.y | 66 | 469 | 403 | box |
| div.fly-node > div.meta | box.w | 176 | 326.5 | 150.5 | box |
| div.fly-node > div.meta > b | font.weight | 700 | 600 | -100 | attr |
| div.fly-node > div.meta > b | font.color | #FFFFFF | #0B2536 |  | attr |
| div.fly-node > div.meta > b | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta > b | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta > b | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta > b | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-node > div.meta > b | border.top | 0 | 1 | 1 | attr |
| div.fly-node > div.meta > b | border.right | 0 | 1 | 1 | attr |
| div.fly-node > div.meta > b | border.bottom | 0 | 1 | 1 | attr |
| div.fly-node > div.meta > b | border.left | 0 | 1 | 1 | attr |
| div.fly-node > div.meta > b | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-node > div.meta > b | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-node > div.meta > b | box.x | 48 | 17 | -31 | box |
| div.fly-node > div.meta > b | box.y | 66 | 469 | 403 | box |
| div.fly-node > div.meta > b | box.w | 176 | 326.5 | 150.5 | box |
| div.fly-node > div.meta > b | box.h | 16 | 34.5 | 18.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：TextBlock.-×25, ContentControl.pill ok×1, Border.-×14, Border.fly-node×1, TextBlock.sub×1, ContentControl.pill warn×1, Button.link×1, Border.fly-tabs×1, RadioButton.seg-item×2, Button.fly-speed×1, ListBoxItem.-×5, ContentControl.pill warn lat×5, ContentControl.pill type-badge fb-badge×1, TextBlock.sg-cur×1, Thumb.-×1

- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.sg-cur`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.dot.dot-warn`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.name`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.pill.pill-warn.lat`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / flyout-hist

映射 56 条；超差 364；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）11 组 49 个；豁免 20 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.fly-head | radius.tl | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.tr | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.br | 0.0 | 5 | 5.0 | attr |
| div.fly-head | radius.bl | 0.0 | 5 | 5.0 | attr |
| div.fly-head | box.y | 17 | 20 | 3 | box |
| div.fly-head | box.w | 326 | 20 | -306 | box |
| div.fly-head | box.h | 26 | 20 | -6 | box |
| div.fly-head > span.app-logo | font.color | #0B2536 | #FFFFFF |  | attr |
| div.fly-head > span.app-logo | radius.tl | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.tr | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.br | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | radius.bl | 5.0 | 12 | 7.0 | attr |
| div.fly-head > span.app-logo | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.app-logo | explicit.w | 20.0 | 48 | 28.0 | attr |
| div.fly-head > span.app-logo | explicit.h | 20.0 | 24 | 4.0 | attr |
| div.fly-head > span.app-logo | box.x | 17 | 261 | 244 | box |
| div.fly-head > span.app-logo | box.y | 20 | 17.5 | -2.5 | box |
| div.fly-head > span.app-name | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.fly-head > span.app-name | font.color | #FFFFFF | #0B2536 |  | attr |
| div.fly-head > span.app-name | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.app-name | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.app-name | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.app-name | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.app-name | box.x | 45 | 17 | -28 | box |
| div.fly-head > span.app-name | box.y | 21.5 | 469 | 447.5 | box |
| div.fly-head > span.app-name | box.w | 59 | 326.5 | 267.5 | box |
| div.fly-head > span.app-name | box.h | 17 | 34.5 | 17.5 | box |
| div.fly-head > span.app-name | text | ClashBarX |  |  | text |
| div.fly-head > span.pill.pill-ok | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok | font.color | #6CCB5F | #FFFFFF |  | attr |
| div.fly-head > span.pill.pill-ok | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.br | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.top.color | #6CCB5F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.right.color | #6CCB5F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-head > span.pill.pill-ok | border.left.color | #6CCB5F29 | - |  | attr |
| div.fly-head > span.pill.pill-ok | margin.top | 0.0 | -12 | -12.0 | attr |
| div.fly-head > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.right | 0.0 | -2 | -2.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.bottom | 0.0 | -12 | -12.0 | attr |
| div.fly-head > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.fly-head > span.pill.pill-ok | margin.left | 0.0 | -10 | -10.0 | attr |
| div.fly-head > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok | box.x | 112 | 17.5 | -94.5 | box |
| div.fly-head > span.pill.pill-ok | box.y | 21 | 56 | 35 | box |
| div.fly-head > span.pill.pill-ok | box.w | 62 | 3 | -59 | box |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | font.color | #6CCB5F | #0B2536 |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.w | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.h | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.x | 121 | 17 | -104 | box |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 469 | 442 | box |
| div.fly-head > span.pill.pill-ok > span | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-head > span.pill.pill-ok > span | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.pill.pill-ok > span | font.color | #6CCB5F | #0B2536 |  | attr |
| div.fly-head > span.pill.pill-ok > span | font.lineHeight | 11.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.pill.pill-ok > span | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.pill.pill-ok > span | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.pill.pill-ok > span | box.x | 132 | 17 | -115 | box |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 469 | 444.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.w | 33 | 326.5 | 293.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 34.5 | 23.5 | box |
| div.fly-head > span.pill.pill-ok > span | text | 运行中 |  |  | text |
| div.fly-head > span.grow | font.weight | 400 | 600 | 200 | attr |
| div.fly-head > span.grow | font.color | #FFFFFF | #0B2536 |  | attr |
| div.fly-head > span.grow | radius.tl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.tr | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.br | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | radius.bl | 0.0 | 7 | 7.0 | attr |
| div.fly-head > span.grow | border.top | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.right | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.bottom | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | border.left | 0 | 1 | 1 | attr |
| div.fly-head > span.grow | pad.right | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.grow | pad.left | 0.0 | 12 | 12.0 | attr |
| div.fly-head > span.grow | box.x | 182 | 17 | -165 | box |
| div.fly-head > span.grow | box.y | 30 | 469 | 439 | box |
| div.fly-head > span.grow | box.w | 71 | 326.5 | 255.5 | box |
| div.fly-head > span.grow | box.h | 0 | 34.5 | 34.5 | box |
| div.fly-head > button.switch.big | radius.tl | 12.0 | 6 | -6.0 | attr |
| div.fly-head > button.switch.big | radius.tr | 12.0 | 6 | -6.0 | attr |
| div.fly-head > button.switch.big | radius.br | 12.0 | 6 | -6.0 | attr |
| div.fly-head > button.switch.big | radius.bl | 12.0 | 6 | -6.0 | attr |
| div.fly-head > button.switch.big | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-head > button.switch.big | border.top.color | #4CC2FF | - |  | attr |
| div.fly-head > button.switch.big | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-head > button.switch.big | border.right.color | #4CC2FF | - |  | attr |
| div.fly-head > button.switch.big | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-head > button.switch.big | border.bottom.color | #4CC2FF | - |  | attr |
| div.fly-head > button.switch.big | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-head > button.switch.big | border.left.color | #4CC2FF | - |  | attr |
| div.fly-head > button.switch.big | pad.top | 0.0 | 10 | 10.0 | attr |
| div.fly-head > button.switch.big | pad.right | 0.0 | 9 | 9.0 | attr |
| div.fly-head > button.switch.big | pad.bottom | 0.0 | 10 | 10.0 | attr |
| div.fly-head > button.switch.big | pad.left | 0.0 | 9 | 9.0 | attr |
| div.fly-head > button.switch.big | explicit.w | 48.0 | None |  | attr |
| div.fly-head > button.switch.big | explicit.h | 24.0 | None |  | attr |
| div.fly-head > button.switch.big | box.x | 261 | 17 | -244 | box |
| div.fly-head > button.switch.big | box.y | 18 | 295 | 277 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-head > button.icon-btn | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.fly-head > button.icon-btn | pad.top | 0.0 | 10 | 10.0 | attr |
| div.fly-head > button.icon-btn | pad.right | 0.0 | 9 | 9.0 | attr |
| div.fly-head > button.icon-btn | pad.bottom | 0.0 | 10 | 10.0 | attr |
| div.fly-head > button.icon-btn | pad.left | 0.0 | 9 | 9.0 | attr |
| div.fly-head > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.fly-head > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.fly-head > button.icon-btn | box.x | 317 | 17 | -300 | box |
| div.fly-head > button.icon-btn | box.y | 17 | 404 | 387 | box |
| div.fly-node | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.fly-node | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.fly-node | radius.br | 8.0 | 6 | -2.0 | attr |
| div.fly-node | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.fly-node | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-node | border.top.color | #383838 | - |  | attr |
| div.fly-node | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-node | border.right.color | #383838 | - |  | attr |
| div.fly-node | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-node | border.bottom.color | #383838 | - |  | attr |
| div.fly-node | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-node | border.left.color | #383838 | - |  | attr |
| div.fly-node | pad.right | 12.0 | 9 | -3.0 | attr |
| div.fly-node | pad.left | 12.0 | 9 | -3.0 | attr |
| div.fly-node | box.y | 55 | 513 | 458 | box |
| div.fly-node | box.h | 57 | 54.5 | -2.5 | box |
| div.fly-node > span.dot.dot-ok | font.color | #FFFFFF | #FFFFFF00 |  | attr |
| div.fly-node > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | box.x | 30 | 340 | 310 | box |
| div.fly-node > span.dot.dot-ok | box.y | 79.5 | 313 | 233.5 | box |
| div.fly-node > div.meta | box.x | 48 | 27 | -21 | box |
| div.fly-node > div.meta | box.y | 66 | 68 | 2 | box |
| div.fly-node > div.meta | box.w | 176 | 305.5 | 129.5 | box |
| div.fly-node > div.meta | box.h | 35 | 37 | 2 | box |
| div.fly-node > div.meta > b | font.weight | 700 | 400 | -300 | attr |
| div.fly-node > div.meta > b | font.color | #FFFFFF | #FFFFFF00 |  | attr |
| div.fly-node > div.meta > b | box.x | 48 | 327 | 279 | box |
| div.fly-node > div.meta > b | box.y | 66 | 295 | 229 | box |
| div.fly-node > div.meta > b | box.w | 176 | 16 | -160 | box |
| div.fly-node > div.meta > b | box.h | 16 | 161.5 | 145.5 | box |
| div.fly-node > div.meta > b | text | 香港 aw2 |  |  | text |
| div.fly-node > div.meta > span.sub | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.fly-node > div.meta > span.sub | font.weight | 400 | 600 | 200 | attr |
| div.fly-node > div.meta > span.sub | font.color | #C8C8C8 | #0B2536 |  | attr |
| div.fly-node > div.meta > span.sub | box.x | 48 | 145 | 97 | box |
| div.fly-node > div.meta > span.sub | box.y | 86 | 477 | 391 | box |
| div.fly-node > div.meta > span.sub | box.w | 176 | 71 | -105 | box |
| div.fly-node > div.meta > span.sub | box.h | 15 | 17.5 | 2.5 | box |
| div.fly-node > div.meta > span.sub | text | 当前节点 |  |  | text |
| div.fly-node > span.pill.pill-ok | font.size | 11.0 | 12.5 | 1.5 | attr |
| div.fly-node > span.pill.pill-ok | font.color | #6CCB5F | #FFFFFF |  | attr |
| div.fly-node > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.fly-node > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.fly-node > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.fly-node > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.fly-node > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-node > span.pill.pill-ok | border.top.color | #6CCB5F29 | - |  | attr |
| div.fly-node > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-node > span.pill.pill-ok | border.right.color | #6CCB5F29 | - |  | attr |
| div.fly-node > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-node > span.pill.pill-ok | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.fly-node > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-node > span.pill.pill-ok | border.left.color | #6CCB5F29 | - |  | attr |
| div.fly-node > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.fly-node > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.fly-node > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.fly-node > span.pill.pill-ok | box.x | 234 | 17 | -217 | box |
| div.fly-node > span.pill.pill-ok | box.y | 74.5 | 17 | -57.5 | box |
| div.fly-node > span.pill.pill-ok | box.w | 50 | 158.5 | 108.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：TextBlock.-×21, ContentControl.pill ok×1, Border.-×6, Border.fly-node×1, TextBlock.sub×13, ContentControl.pill warn×1, Button.link×1, Border.fly-tabs×1, RadioButton.seg-item×2, Button.fly-speed×1, Thumb.-×1

- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[1] > time`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2] > time`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > time`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > time`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / menu-tray

映射 46 条；超差 76；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 34 个；豁免 39 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.ctx-head | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-head | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-head | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-head | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-head | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-head | explicit.h | 32.0 | None |  | attr |
| div.ctx-head | text | 运行中 · 香港 aw2 · 120ms |  |  | text |
| div.ctx-head | state | - | disabled |  | state |
| div.ctx-head > span.dot.dot-ok | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-head > span.dot.dot-ok | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-head > span.dot.dot-ok | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-head > span.dot.dot-ok | explicit.w | 7.0 | None |  | attr |
| div.ctx-head > span.dot.dot-ok | explicit.h | 7.0 | None |  | attr |
| div.ctx-head > span.dot.dot-ok | box.x | 17 | 5 | -12 | box |
| div.ctx-head > span.dot.dot-ok | box.y | 17.5 | 5 | -12.5 | box |
| div.ctx-head > span.dot.dot-ok | state | - | disabled |  | state |
| div.ctx-sep[1] | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.ctx-sep[1] | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep[1] | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.ctx-sep[1] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[1] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[1] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[1] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[1] | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[1] | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[1] | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[1] | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[1] | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[1] | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[1] | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep[1] | box.x | 13 | 5 | -8 | box |
| div.ctx-sep[1] | box.y | 149 | 5 | -144 | box |
| div.ctx-sep[1] | box.w | 190 | 206.5 | 16.5 | box |
| div.ctx-sep[1] | state | - | disabled |  | state |
| div.ctx-sep[2] | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.ctx-sep[2] | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep[2] | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.ctx-sep[2] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[2] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[2] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[2] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[2] | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[2] | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[2] | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[2] | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[2] | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[2] | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[2] | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep[2] | box.x | 13 | 5 | -8 | box |
| div.ctx-sep[2] | box.y | 266 | 5 | -261 | box |
| div.ctx-sep[2] | box.w | 190 | 206.5 | 16.5 | box |
| div.ctx-sep[2] | state | - | disabled |  | state |
| div.ctx-sep[3] | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.ctx-sep[3] | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep[3] | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.ctx-sep[3] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[3] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[3] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[3] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[3] | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[3] | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[3] | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[3] | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[3] | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[3] | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[3] | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep[3] | box.x | 13 | 5 | -8 | box |
| div.ctx-sep[3] | box.y | 347 | 5 | -342 | box |
| div.ctx-sep[3] | box.w | 190 | 206.5 | 16.5 | box |
| div.ctx-sep[3] | state | - | disabled |  | state |
| div.ctx-sep[4] | font.size | 12.5 | 14 | 1.5 | attr |
| div.ctx-sep[4] | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep[4] | box.x | 13 | 21 | 8 | box |
| div.ctx-sep[4] | box.y | 464 | 351 | -113 | box |
| div.ctx-sep[4] | box.w | 190 | 174.5 | -15.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.ctxhead×1, AccessText.-×13, MenuItem.-×10, Separator.-×4, Border.-×3, MenuItem.hassubmenu×2

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead.checked`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4] > span.ctx-lead.checked`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span.sub-arrow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[6]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[6] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[6] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[6] > span.sub-arrow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[7]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[7] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[7] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[8]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[8] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[8] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[9]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[9] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[9] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[10]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[10] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[10] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[10] > span.kbd`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[11]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[11] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[11] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[12]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[12] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[12] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / menu-tray-tun

映射 17 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 10 个；豁免 16 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：MenuItem.-×4, AccessText.-×5, MenuItem.mips-gate×1

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4] > span.ctx-lead.checked`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[4] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[5] > span.kbd`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / menu-tray-copy

映射 10 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 6 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / menu-node

映射 12 条；超差 16；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 6 个；豁免 10 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.ctx-sep | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 81 | 5 | -76 | box |
| div.ctx-sep | box.w | 190 | 206.5 | 16.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×2, AccessText.-×2, TextBlock.-×1

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.kbd`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.disabled`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.disabled > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.disabled > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / menu-sub

映射 14 条；超差 16；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 9 个；豁免 12 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.ctx-sep | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 117 | 5 | -112 | box |
| div.ctx-sep | box.w | 190 | 206.5 | 16.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×2, AccessText.-×3, Separator.-×1, Border.-×1, MenuItem.danger×1

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.danger`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.danger > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item.danger > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / menu-conn

映射 10 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 7 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / menu-log

映射 7 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 6 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / menu-copycmd

映射 10 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 7 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / menu-machine

映射 11 条；超差 16；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 9 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.ctx-sep | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 81 | 5 | -76 | box |
| div.ctx-sep | box.w | 190 | 206.5 | 16.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×3, AccessText.-×3, Separator.-×1, Border.-×1

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead.checked`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / menu-app

映射 10 条；超差 1；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 9 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：ContextMenu.-×1, MenuItem.-×3, AccessText.-×3, Separator.-×1, Border.-×1

- 豁免 `button.ctx-item[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span.ctx-lead`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / modal-about

映射 17 条；超差 68；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 13 个；豁免 8 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.modal | radius.tl | 8.0 | 5 | -3.0 | attr |
| div.modal | radius.tr | 8.0 | 5 | -3.0 | attr |
| div.modal | radius.br | 8.0 | 5 | -3.0 | attr |
| div.modal | radius.bl | 8.0 | 5 | -3.0 | attr |
| div.modal | border.top | 1.0 | 0 | -1.0 | attr |
| div.modal | border.top.color | #383838 | - |  | attr |
| div.modal | border.right | 1.0 | 0 | -1.0 | attr |
| div.modal | border.right.color | #383838 | - |  | attr |
| div.modal | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.modal | border.bottom.color | #383838 | - |  | attr |
| div.modal | border.left | 1.0 | 0 | -1.0 | attr |
| div.modal | border.left.color | #383838 | - |  | attr |
| div.modal | explicit.w | 440.0 | 20 | -420.0 | attr |
| div.modal | box.x | 153 | 16 | -137 | box |
| div.modal | box.y | 119.5 | 17.5 | -102.0 | box |
| div.modal | box.h | 244 | 20 | -224 | box |
| div.modal > div.modal-head | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal > div.modal-head | border.top | 0 | 1 | 1 | attr |
| div.modal > div.modal-head | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.modal > div.modal-head | pad.top | 14.0 | 12 | -2.0 | attr |
| div.modal > div.modal-head | pad.bottom | 14.0 | 12 | -2.0 | attr |
| div.modal > div.modal-head | box.x | 154 | 0 | -154 | box |
| div.modal > div.modal-head | box.y | 120.5 | 193 | 72.5 | box |
| div.modal > div.modal-head | box.h | 55 | 51 | -4 | box |
| div.modal > div.modal-head > span.app-logo | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal > div.modal-head > span.app-logo | font.color | #0B2536 | #C8C8C8 |  | attr |
| div.modal > div.modal-head > span.app-logo | radius.tl | 5.0 | 6 | 1.0 | attr |
| div.modal > div.modal-head > span.app-logo | radius.tr | 5.0 | 6 | 1.0 | attr |
| div.modal > div.modal-head > span.app-logo | radius.br | 5.0 | 6 | 1.0 | attr |
| div.modal > div.modal-head > span.app-logo | radius.bl | 5.0 | 6 | 1.0 | attr |
| div.modal > div.modal-head > span.app-logo | explicit.w | 20.0 | None |  | attr |
| div.modal > div.modal-head > span.app-logo | explicit.h | 20.0 | None |  | attr |
| div.modal > div.modal-head > span.app-logo | box.x | 170 | 396 | 226 | box |
| div.modal > div.modal-head > span.app-logo | box.y | 137.5 | 14.5 | -123.0 | box |
| div.modal > div.modal-head > b | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal > div.modal-head > b | font.weight | 700 | 400 | -300 | attr |
| div.modal > div.modal-head > b | box.x | 199 | 26.5 | -172.5 | box |
| div.modal > div.modal-head > b | box.y | 139 | 147 | 8 | box |
| div.modal > div.modal-head > b | box.w | 91 | 385.5 | 294.5 | box |
| div.modal > div.modal-head > b | box.h | 17 | 29 | 12 | box |
| div.modal > div.modal-head > b | text | 关于 ClashBarX |  |  | text |
| div.modal > div.modal-head > span.grow | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal > div.modal-head > span.grow | box.x | 299 | 0 | -299 | box |
| div.modal > div.modal-head > span.grow | box.y | 147.5 | 0 | -147.5 | box |
| div.modal > div.modal-head > span.grow | box.w | 242 | 438.5 | 196.5 | box |
| div.modal > div.modal-head > span.grow | box.h | 0 | 244 | 244 | box |
| div.modal > div.modal-head > button.icon-btn | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal > div.modal-head > button.icon-btn | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.modal > div.modal-head > button.icon-btn | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.modal > div.modal-head > button.icon-btn | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.modal > div.modal-head > button.icon-btn | radius.br | 6.0 | 0 | -6.0 | attr |
| div.modal > div.modal-head > button.icon-btn | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.modal > div.modal-head > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.modal > div.modal-head > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.modal > div.modal-head > button.icon-btn | box.x | 550 | 16 | -534 | box |
| div.modal > div.modal-head > button.icon-btn | box.y | 134.5 | 72 | -62.5 | box |
| div.modal > div.modal-body | pad.top | 16.0 | 0 | -16.0 | attr |
| div.modal > div.modal-body | pad.right | 16.0 | 0 | -16.0 | attr |
| div.modal > div.modal-body | pad.bottom | 16.0 | 0 | -16.0 | attr |
| div.modal > div.modal-body | pad.left | 16.0 | 0 | -16.0 | attr |
| div.modal > div.modal-body | box.x | 154 | 16 | -138 | box |
| div.modal > div.modal-body | box.y | 175.5 | 146.5 | -29.0 | box |
| div.modal > div.modal-body | box.w | 438 | 406.5 | -31.5 | box |
| div.modal > div.modal-body | box.h | 136 | 30.5 | -105.5 | box |
| div.modal > div.modal-body > div.about-ver | box.x | 170 | 16 | -154 | box |
| div.modal > div.modal-body > div.about-ver | box.y | 191.5 | 14.5 | -177.0 | box |
| div.modal > div.modal-body > div.about-ver | box.h | 39 | 26.5 | -12.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：TextBlock.-×4, TextBlock.sub×2, TextBox.field×1, Border.-×3, TextPresenter.-×1, Button.sm×1, Button.accent sm×1

- 豁免 `div.modal > div.modal-body > div.about-ver > b`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-body > div.about-ver > span.sub`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-body > label.sub`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-body > input.field`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-foot`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-foot > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-foot > span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal > div.modal-foot > button.btn.btn-accent.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记

### dark / modal-merge

映射 15 条；超差 115；未覆盖基线元素 1；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）9 组 16 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| (基线无此路径) | existence | (基线无此路径) |  |  | map |
| div.modal.wide | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.modal.wide | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.modal.wide | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.modal.wide | radius.br | 8.0 | 6 | -2.0 | attr |
| div.modal.wide | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.modal.wide | border.top | 1.0 | 0 | -1.0 | attr |
| div.modal.wide | border.top.color | #383838 | - |  | attr |
| div.modal.wide | border.right | 1.0 | 0 | -1.0 | attr |
| div.modal.wide | border.right.color | #383838 | - |  | attr |
| div.modal.wide | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.modal.wide | border.bottom.color | #383838 | - |  | attr |
| div.modal.wide | border.left | 1.0 | 0 | -1.0 | attr |
| div.modal.wide | border.left.color | #383838 | - |  | attr |
| div.modal.wide | explicit.w | 560.0 | None |  | attr |
| div.modal.wide | box.x | 93 | 517 | 424 | box |
| div.modal.wide | box.y | 59 | 15 | -44 | box |
| div.modal.wide | box.h | 365 | 26.5 | -338.5 | box |
| div.modal.wide > div.modal-head | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal.wide > div.modal-head | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.modal.wide > div.modal-head | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head | radius.br | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-head | border.bottom.color | #383838 | - |  | attr |
| div.modal.wide > div.modal-head | pad.top | 14.0 | 0 | -14.0 | attr |
| div.modal.wide > div.modal-head | pad.right | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-head | pad.bottom | 14.0 | 0 | -14.0 | attr |
| div.modal.wide > div.modal-head | pad.left | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-head | box.x | 94 | 517 | 423 | box |
| div.modal.wide > div.modal-head | box.y | 60 | 15 | -45 | box |
| div.modal.wide > div.modal-head | box.w | 558 | 26.5 | -531.5 | box |
| div.modal.wide > div.modal-head | box.h | 55 | 26.5 | -28.5 | box |
| div.modal.wide > div.modal-head > span.diamond-badge | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | font.color | #4CC2FF | #C8C8C8 |  | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | radius.br | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.modal.wide > div.modal-head > span.diamond-badge | box.x | 110 | 517 | 407 | box |
| div.modal.wide > div.modal-head > span.diamond-badge | box.y | 81 | 15 | -66 | box |
| div.modal.wide > div.modal-head > span.diamond-badge | box.w | 12 | 26.5 | 14.5 | box |
| div.modal.wide > div.modal-head > span.diamond-badge | box.h | 12 | 26.5 | 14.5 | box |
| div.modal.wide > div.modal-head > b | font.size | 13.0 | 11.5 | -1.5 | attr |
| div.modal.wide > div.modal-head > b | font.weight | 700 | 400 | -300 | attr |
| div.modal.wide > div.modal-head > b | font.family | segoe ui variable text | cascadia code |  | attr |
| div.modal.wide > div.modal-head > b | box.x | 131 | 29.5 | -101.5 | box |
| div.modal.wide > div.modal-head > b | box.y | 78.5 | 83 | 4.5 | box |
| div.modal.wide > div.modal-head > b | box.w | 127.5 | 501 | 373.5 | box |
| div.modal.wide > div.modal-head > b | box.h | 17 | 179 | 162 | box |
| div.modal.wide > div.modal-head > b | text | 个性化合并 · 云雾订阅 |  |  | text |
| div.modal.wide > div.modal-head > span.grow | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal.wide > div.modal-head > span.grow | box.x | 267.5 | 17 | -250.5 | box |
| div.modal.wide > div.modal-head > span.grow | box.y | 87 | 19 | -68 | box |
| div.modal.wide > div.modal-head > span.grow | box.w | 333.5 | 500 | 166.5 | box |
| div.modal.wide > div.modal-head > span.grow | box.h | 0 | 18.5 | 18.5 | box |
| div.modal.wide > div.modal-head > button.icon-btn | font.size | 13.0 | 12.5 | -0.5 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.modal.wide > div.modal-head > button.icon-btn | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | radius.br | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | margin.top | 0.0 | 16 | 16.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | margin.right | 0.0 | 16 | 16.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | margin.bottom | 0.0 | 16 | 16.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | margin.left | 0.0 | 16 | 16.0 | attr |
| div.modal.wide > div.modal-head > button.icon-btn | explicit.w | 26.0 | None |  | attr |
| div.modal.wide > div.modal-head > button.icon-btn | explicit.h | 26.0 | None |  | attr |
| div.modal.wide > div.modal-head > button.icon-btn | box.x | 610 | 17 | -593 | box |
| div.modal.wide > div.modal-body | pad.top | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-body | pad.right | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-body | pad.bottom | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-body | pad.left | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-body | box.x | 94 | 61 | -33 | box |
| div.modal.wide > div.modal-body | box.y | 115 | 326.5 | 211.5 | box |
| div.modal.wide > div.modal-body | box.w | 558 | 351 | -207 | box |
| div.modal.wide > div.modal-body | box.h | 257 | 26.5 | -230.5 | box |
| div.modal.wide > div.modal-body > textarea.code-area | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | radius.br | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.top | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.top.color | #383838 | - |  | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.right | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.right.color | #383838 | - |  | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.bottom.color | #383838 | - |  | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.left | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | border.left.color | #383838 | - |  | attr |
| div.modal.wide > div.modal-body > textarea.code-area | pad.top | 10.0 | 0 | -10.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | pad.right | 12.0 | 0 | -12.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | pad.bottom | 10.0 | 0 | -10.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | pad.left | 12.0 | 0 | -12.0 | attr |
| div.modal.wide > div.modal-body > textarea.code-area | explicit.h | 200.0 | None |  | attr |
| div.modal.wide > div.modal-body > textarea.code-area | box.x | 110 | 29.5 | -80.5 | box |
| div.modal.wide > div.modal-body > textarea.code-area | box.y | 131 | 83 | -48 | box |
| div.modal.wide > div.modal-body > textarea.code-area | box.w | 526 | 501 | -25 | box |
| div.modal.wide > div.modal-body > span.sub | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.modal.wide > div.modal-body > span.sub | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.modal.wide > div.modal-body > span.sub | box.x | 110 | 1 | -109 | box |
| div.modal.wide > div.modal-body > span.sub | box.y | 341 | 1 | -340 | box |
| div.modal.wide > div.modal-body > span.sub | box.w | 526 | 558.5 | 32.5 | box |
| div.modal.wide > div.modal-body > span.sub | box.h | 15 | 364 | 349 | box |
| div.modal.wide > div.modal-body > span.sub | text | 已加载 · 12-12 09:41 |  |  | text |
| div.modal.wide > div.modal-foot | border.top | 1.0 | 0 | -1.0 | attr |
| div.modal.wide > div.modal-foot | border.top.color | #383838 | - |  | attr |
| div.modal.wide > div.modal-foot | pad.top | 12.0 | 0 | -12.0 | attr |
| div.modal.wide > div.modal-foot | pad.right | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-foot | pad.bottom | 12.0 | 0 | -12.0 | attr |
| div.modal.wide > div.modal-foot | pad.left | 16.0 | 0 | -16.0 | attr |
| div.modal.wide > div.modal-foot | box.x | 94 | 17 | -77 | box |
| div.modal.wide > div.modal-foot | box.y | 372 | 326.5 | -45.5 | box |
| div.modal.wide > div.modal-foot | box.w | 558 | 526.5 | -31.5 | box |
| div.modal.wide > div.modal-foot | box.h | 51 | 26.5 | -24.5 | box |

未覆盖基线元素：

实现有原型无（类型.类 → 数）：Border.modal-head×1, TextBlock.-×4, Border.modal-foot×1, Button.sm×2, Border.-×4, Button.accent sm×1, TextBox.code-area×1, TextPresenter.-×1, TextBlock.sub×1

- 豁免 `div.modal.wide > div.modal-foot > button.btn.btn-sm[1]`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal.wide > div.modal-foot > span.grow`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal.wide > div.modal-foot > button.btn.btn-accent.btn-sm`：实现无对应元素（结构差异/未取证），C 组自动映射登记
- 豁免 `div.modal.wide > div.modal-foot > button.btn.btn-sm[2]`：实现无对应元素（结构差异/未取证），C 组自动映射登记


## 静态检查（§13.6①：横向 StackPanel 裸 Panel / Geo 路径当文字）

通过（0 违规）

## 系统性偏差组（面×原型路径×维度，≥3 实例且 ≥80% 同向偏离 ≥1；§14.3 E8）

无

## 总计：超差 15650；未覆盖 36；原型孤儿 4；实现孤儿 5999