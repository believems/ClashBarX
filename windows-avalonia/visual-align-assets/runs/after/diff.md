# 视觉比对差异表（两层：属性级对入库基线 / 盒级对 Windows 现场取数）

## 主题 light

自检（现场取数 vs 入库基线属性值）：不一致元素 0 个（一致）

### light / titlebar

映射 8 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 5 个；豁免 2 条

实现有原型无（类型.类 → 数）：Border.-×3, ComboBox.config-combo×1, TextBlock.-×1

- 豁免 `span.pill.pill-accent > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `span.dot.dot-ok`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / statusbar

映射 10 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）1 组 5 个；豁免 9 条

实现有原型无（类型.类 → 数）：TextBlock.-×5

- 豁免 `div.sb-left > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-left > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-center > span.rate-down`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-center > span.rate-down > span.rate-down-v`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-center > span.rate-up`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-center > span.rate-up > span.rate-up-v`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-right > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-right > span > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-right > button.ver-item`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / infobar-guard

映射 2 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| span.grow | margin.left | 0.0 | 10 | 10.0 | attr |
| span.grow | box.w | 312 | 322 | 10 | box |

### light / tabs

映射 7 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 12 个；豁免 6 条

实现有原型无（类型.类 → 数）：TabItem.-×6, TextBlock.-×6

- 豁免 `button.on`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button[2]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button[3]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button[4]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button[5]`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / page-proxy

映射 84 条；超差 361；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）11 组 109 个；豁免 26 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 611 | 782 | 171 | box |
|  | state | selected | - |  | state |
| div.proxy-toolbar > div.seg | box.w | 168 | 174 | 6 | box |
| div.proxy-toolbar > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > div.seg > button.on | state | selected | checked |  | state |
| div.proxy-toolbar > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | box.x | 121 | 123 | 2 | box |
| div.proxy-toolbar > div.seg > button[1] | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > div.seg > button[2] | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | box.x | 175 | 179 | 4 | box |
| div.proxy-toolbar > div.seg > button[2] | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.x | 683.5 | 708 | 24.5 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | state | checked | - |  | state |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.x | 721.5 | 746 | 24.5 | box |
| div.proxy-toolbar > select.field | explicit.w | 92.0 | None |  | attr |
| div.proxy-toolbar > select.field | explicit.h | 26.0 | None |  | attr |
| div.proxy-toolbar > select.field | box.x | 757 | 776 | 19 | box |
| div.proxy-toolbar > select.field | text |  | mixed |  | text |
| div.zone[1] > div.zone-head > button.btn.btn-sm | box.x | 761 | 771 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.w | 828 | 838 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.h | 130 | 132 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 | box.w | 536 | 50 | -486 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.y | 253.5 | 252 | -1.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.h | 15 | 17 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top.color | #E5E5E5 | - |  | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | box.w | 826 | 836 | 10 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.x | 51 | 53 | 2 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.y | 387.5 | 389 | 1.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.x | 370 | 409 | 39 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.w | 84 | 46 | -38 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.x | 462 | 503 | 41 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.w | 72.5 | 35 | -37.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.x | 462 | 465 | 3 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.x | 542.5 | 586 | 43.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.w | 107 | 69 | -38 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.x | 542.5 | 548 | 5.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.x | 657.5 | 703 | 45.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.w | 95.5 | 58 | -37.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.x | 657.5 | 665 | 7.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.x | 761 | 771 | 10 | box |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.y | 383 | 385 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.y | 417 | 419 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.w | 828 | 838 | 10 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.h | 214 | 246 | 32 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | border.bottom.color | #E5E5E5 | #E5E5E58C |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | box.y | 418 | 420 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | box.w | 826 | 836 | 10 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | box.w | 42 | 25 | -17 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | box.h | 16 | 22 | 6 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | text | 🇭🇰 香港 | 香港 |  | text |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | radius.br | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.top.color | #0067C029 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.right.color | #0067C029 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.bottom.color | #0067C029 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.left.color | #0067C029 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | pad.right | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | pad.left | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | explicit.h | 18.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.x | 116 | 108 | -8 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.y | 430.5 | 434 | 3.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.w | 62.5 | 45 | -17.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > button.btn.btn-sm.g-test | box.x | 779.5 | 789 | 9.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > button.btn.btn-sm.g-test | box.y | 426.5 | 428.5 | 2.0 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | border.top | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | border.right | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | border.bottom | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | border.left | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | pad.right | 12.0 | 10 | -2.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | pad.left | 12.0 | 10 | -2.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | explicit.h | 40.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.x | 26 | 585 | 559 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.y | 466 | 157 | -309 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.w | 818 | 111 | -707 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | radius.br | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.top.color | #61616129 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.right.color | #61616129 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.bottom.color | #61616129 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.left.color | #61616129 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | pad.right | 6.0 | 0 | -6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | pad.left | 6.0 | 0 | -6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | explicit.w | 52.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | explicit.h | 16.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | box.x | 38 | 58.5 | 20.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | box.y | 478 | 481 | 3 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.x | 100 | 90 | -10 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.y | 478 | 479.5 | 1.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.w | 598 | 52 | -546 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | radius.tl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | radius.tr | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | radius.br | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | radius.bl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | explicit.w | 3.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | explicit.h | 4.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | box.x | 770 | 813 | 43 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | box.y | 488 | 481.5 | -6.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | radius.tl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | radius.tr | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | radius.br | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | radius.bl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | explicit.h | 6.0 | 13 | 7.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | box.x | 775 | 813 | 38 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | box.y | 486 | 481.5 | -4.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | font.color | #1B1B1B | #616161 |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | radius.tl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | radius.tr | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | radius.br | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | radius.bl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | explicit.w | 3.0 | 14 | 11.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | explicit.h | 8.0 | 14 | 6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | box.x | 780 | 822 | 42 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | box.y | 484 | 481 | -3 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | radius.tl | 1.0 | 6 | 5.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | radius.tr | 1.0 | 6 | 5.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | radius.br | 1.0 | 6 | 5.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | radius.bl | 1.0 | 6 | 5.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | border.top | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | border.right | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | border.bottom | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | border.left | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | pad.right | 0.0 | 10 | 10.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | pad.left | 0.0 | 10 | 10.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | explicit.w | 3.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | explicit.h | 10.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | box.x | 785 | 585 | -200 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | box.y | 482 | 157 | -325 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | radius.br | 9.0 | 8 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | border.top.color | #0067C040 | #0067C029 |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | border.right.color | #0067C040 | #0067C029 |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | border.bottom.color | #0067C040 | #0067C029 |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | border.left.color | #0067C040 | #0067C029 |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | pad.right | 6.0 | 7 | 1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | pad.left | 6.0 | 7 | 1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | box.y | 518 | 520 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | box.w | 62 | 52 | -10 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | text | Fallback |  |  | text |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.x | 110 | 90 | -20 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.y | 518 | 519.5 | 1.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.w | 547 | 88 | -459 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.sg-cur | box.x | 667 | 413.5 | -253.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.sg-cur | box.y | 519 | 520.5 | 1.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.sg-cur | box.w | 69 | 112 | 43 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | radius.br | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.top.color | #61616129 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.right.color | #61616129 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.bottom.color | #61616129 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.left | 1.0 | 0 | -1.0 | attr |

实现有原型无（类型.类 → 数）：Button.sm×6, TextBlock.-×30, Border.-×38, TextBlock.sub×4, Border.rowdiv×2, ContentControl.pill accent×8, ListBoxItem.-×4, ContentControl.pill type-badge×3, TextBlock.node-name×2, Border.group-head×7, Border.card×5

- 豁免 `div.proxy-toolbar > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > span.quota`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.pill.pill-warn`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > span.quota`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[5]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.lat.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[2]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.pill.type-badge.fb-badge`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.sub.empty-note`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / page-rules

映射 75 条；超差 370；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）14 组 1266 个；豁免 34 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 854 | 6500 | 5646 | box |
|  | state | selected | - |  | state |
| div.rule-stats > span.chip-stat[1] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > span | box.y | 160.5 | 158 | -2.5 | box |
| div.rule-stats > span.chip-stat[1] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] > b | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > b | box.y | 160 | 157.5 | -2.5 | box |
| div.rule-stats > span.chip-stat[2] > b | box.h | 12.5 | 17 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > span | box.y | 160.5 | 158 | -2.5 | box |
| div.rule-stats > span.chip-stat[2] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > label.mini-ctl | box.x | 226.5 | 765 | 538.5 | box |
| div.rule-stats > label.mini-ctl | box.w | 95.5 | 58 | -37.5 | box |
| div.action-row > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[1] | text |  | 全部类型 |  | text |
| div.action-row > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[2] | text |  | 全部策略 |  | text |
| div.action-row > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row > span.pill.pill-muted | box.x | 791 | 801 | 10 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.top.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.right.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.left.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.top.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.right.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.left.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.top.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.right.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.bottom.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.left.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.top.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.right.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.bottom.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.left.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.top.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.right.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.left.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.top.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.right.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.left.color | #0F7B0F29 | - |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |

实现有原型无（类型.类 → 数）：TextBlock.chip-num×1, Border.-×329, TextBlock.-×304, Border.card×1, TextBlock.sub×158, ContentControl.pill ok×40, ContentControl.pill type-badge×157, TextBlock.mono×153, ContentControl.pill accent×114, ContentControl.pill danger×3, Border.card pad×1, Border.seg×1, RadioButton.seg-item×3, Button.sm×1

- 豁免 `div.rule-stats > span.chip-stat[1] > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.rule-stats > label.mini-ctl > button.switch.mini`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[1] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[2] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[2] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[3] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[4] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[5] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[5] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[6] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[6] > span.rule-target > span.pill.pill-muted.rule-type`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[6] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[7] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[7] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[8] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[8] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[9] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[9] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[10] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[10] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[11] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.mini-row[1] > button.switch`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button.on`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button.on > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[1] > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[2]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[2] > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > textarea.code-area`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > button.btn.btn-sm[3]`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / page-conn

映射 53 条；超差 137；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 48 个；豁免 34 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 746 | 570 | -176 | box |
|  | state | selected | - |  | state |
| div.action-row[1] > div.seg | box.x | 61 | 63 | 2 | box |
| div.action-row[1] > div.seg | box.w | 162 | 166 | 4 | box |
| div.action-row[1] > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | box.x | 65 | 67 | 2 | box |
| div.action-row[1] > div.seg > button.on | box.w | 76 | 78 | 2 | box |
| div.action-row[1] > div.seg > button.on | state | selected | checked |  | state |
| div.action-row[1] > div.seg > button | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | box.x | 143 | 147 | 4 | box |
| div.action-row[1] > div.seg > button | box.w | 76 | 78 | 2 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.top.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.right.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.bottom.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.left.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.x | 761 | 771 | 10 | box |
| div.action-row[2] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | text |  | 全部类型 |  | text |
| div.action-row[2] > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[2] | text |  | 默认排序 |  | text |
| div.action-row[2] > label.mini-ctl | box.x | 491 | 529 | 38 | box |
| div.action-row[2] > label.mini-ctl | box.w | 61 | 23 | -38 | box |
| div.card[1] | pad.top | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.bottom | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.left | 4.0 | 0 | -4.0 | attr |
| div.card[1] | box.y | 249 | 245 | -4 | box |
| div.card[1] | box.w | 828 | 838 | 10 | box |
| div.card[1] | box.h | 650 | 530 | -120 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.y | 261 | 318 | 57 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.w | 89 | 65 | -24 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | text | github.com:443 | github.com |  | text |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 135 | 207 | 72 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 260 | 253.5 | -6.5 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.y | 325 | 450 | 125 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.w | 111 | 87 | -24 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | text | api.openai.com:443 | api.openai.com |  | text |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 157.5 | 116 | -41.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 388 | 385.5 | -2.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 173 | 116 | -57 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 644 | 649.5 | 5.5 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 161.5 | 207 | 45.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 708 | 715.5 | 7.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left.color | #0F7B0F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 177 | 227 | 50 | box |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 836 | 583.5 | -252.5 | box |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |

实现有原型无（类型.类 → 数）：Border.-×16, TextBlock.-×15, TextBlock.sub×9, ContentControl.pill ok×8

- 豁免 `div.action-row[1] > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > span.pill.pill-danger`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / page-logs

映射 92 条；超差 268；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）10 组 960 个；豁免 29 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 563 | 3790 | 3227 | box |
|  | state | selected | - |  | state |
| div.infobar | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.infobar | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.infobar | radius.br | 6.0 | 0 | -6.0 | attr |
| div.infobar | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.infobar | border.top | 1.0 | 0 | -1.0 | attr |
| div.infobar | border.top.color | #0067C038 | - |  | attr |
| div.infobar | border.right | 1.0 | 0 | -1.0 | attr |
| div.infobar | border.right.color | #0067C038 | - |  | attr |
| div.infobar | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.infobar | border.bottom.color | #0067C038 | - |  | attr |
| div.infobar | border.left | 1.0 | 0 | -1.0 | attr |
| div.infobar | border.left.color | #0067C038 | - |  | attr |
| div.infobar | pad.top | 9.0 | 0 | -9.0 | attr |
| div.infobar | pad.right | 12.0 | 0 | -12.0 | attr |
| div.infobar | pad.bottom | 9.0 | 0 | -9.0 | attr |
| div.infobar | pad.left | 12.0 | 0 | -12.0 | attr |
| div.infobar | box.w | 828 | 838 | 10 | box |
| div.infobar | box.h | 46 | 34 | -12 | box |
| div.action-row[1] > span.page-title | box.y | 222 | 159.5 | -62.5 | box |
| div.action-row[1] > div.seg[1] | box.y | 215 | 153 | -62 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | font.color | #0067C0 | #616161 |  | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | state | selected | - |  | state |
| div.action-row[1] > div.seg[1] > button.on[2] | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | font.color | #0067C0 | #616161 |  | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[1] > button.on[2] | state | selected | - |  | state |
| div.action-row[1] > div.seg[2] | box.x | 237.5 | 239 | 1.5 | box |
| div.action-row[1] > div.seg[2] | box.y | 215 | 153 | -62 | box |
| div.action-row[1] > div.seg[2] | box.w | 214.5 | 223 | 8.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | box.x | 241.5 | 243 | 1.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.w | 55 | 58 | 3 | box |
| div.action-row[1] > div.seg[2] > button[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | box.x | 298.5 | 303 | 4.5 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.w | 83 | 86 | 3 | box |
| div.action-row[1] > div.seg[2] > button[3] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | box.x | 383.5 | 391 | 7.5 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.w | 64.5 | 67 | 2.5 | box |
| div.action-row[2] > span.sub | box.y | 272.5 | 202 | -70.5 | box |
| div.action-row[2] > button.btn.btn-sm[1] | box.x | 686 | 696 | 10 | box |
| div.action-row[2] > button.btn.btn-sm[1] | box.y | 267 | 197 | -70 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.x | 784 | 794 | 10 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.y | 267 | 197 | -70 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | explicit.w | 72.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.x | 22 | 34 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | explicit.w | 96.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.x | 94 | 106 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | explicit.w | 88.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.x | 278 | 290 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.w | 570 | 556 | -14 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.y | 343.5 | 157 | -186.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.y | 350 | 375.5 | 25.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.y | 343.5 | 157 | -186.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.y | 350 | 344.5 | -5.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.y | 374.5 | 157 | -217.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.y | 381 | 406.5 | 25.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.y | 374.5 | 157 | -217.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.y | 381 | 561.5 | 180.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.y | 405.5 | 157 | -248.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.y | 412 | 437.5 | 25.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.y | 405.5 | 157 | -248.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.y | 412 | 592.5 | 180.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.y | 436.5 | 157 | -279.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.y | 443 | 344.5 | -98.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.w | 64 | 46 | -18 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.y | 436.5 | 157 | -279.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.y | 443 | 623.5 | 180.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.y | 467.5 | 157 | -310.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] > span.pill.pill-muted.src-b | box.x | 106 | 157 | 51 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] > span.pill.pill-muted.src-b | box.y | 474 | 162 | -312 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] > span.pill.pill-muted.src-b | box.w | 64 | 53 | -11 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.y | 467.5 | 157 | -310.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.y | 474 | 654.5 | 180.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.y | 498.5 | 157 | -341.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] > span.pill.pill-muted.src-b | box.y | 505 | 497.5 | -7.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] > span.pill.pill-muted.src-b | box.w | 64 | 58 | -6 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] > span.pill.pill-muted.src-b | text | ClashBarX |  |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.y | 498.5 | 157 | -341.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.y | 505 | 685.5 | 180.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.y | 529.5 | 157 | -372.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.y | 536 | 530.5 | -5.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] | box.x | 190 | 65 | -125 | box |

实现有原型无（类型.类 → 数）：TextBlock.-×230, Border.-×250, TextBox.search×1, ContentControl.pill×113, ComboBox.-×1, Border.card×1, TextBlock.mono sub×120, ContentControl.pill accent×116, ContentControl.pill warn×8, TextBlock.mono log-msg×120

- 豁免 `div.infobar > span.grow`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.action-row[1] > span.search-wrap > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.action-row[1] > span.pill.pill-muted`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.action-row[2] > select.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[8] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[8] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[9] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[9] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[10] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[10] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[11] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[11] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[12] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[12] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / page-net

映射 77 条；超差 145；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）9 组 92 个；豁免 38 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.x | 21 | 23 | 2 | box |
|  | box.w | 828 | 830 | 2 | box |
|  | box.h | 1179 | 1098 | -81 | box |
|  | state | selected | - |  | state |
| span.page-title | box.x | 21 | 23 | 2 | box |
| span.page-title | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[1] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.h | 159 | 163 | 4 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | text |  | 7891 |  | text |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.y | 297 | 300 | 3 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.w | 744 | 756 | 12 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.y | 316 | 320 | 4 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.w | 744 | 756 | 12 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.y | 304 | 308 | 4 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[2] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[2] | box.y | 364 | 369 | 5 | box |
| div.card.card-pad.net-card[2] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[2] | box.h | 273 | 280 | 7 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.x | 38 | 66 | 28 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.y | 382.5 | 386 | 3.5 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.w | 744 | 52 | -692 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.h | 17 | 20 | 3 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.y | 381 | 386 | 5 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[2] > span.sub | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > span.sub | box.y | 413 | 418 | 5 | box |
| div.card.card-pad.net-card[2] > span.sub | box.w | 794 | 796 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.y | 440 | 446 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | box.y | 440 | 446 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.y | 476 | 482 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | box.y | 476 | 482 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.y | 512 | 518 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | box.y | 512 | 518 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.y | 548 | 554 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | box.y | 548 | 554 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[2] | box.x | 709 | 715 | 6 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[2] | box.y | 592 | 604 | 12 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-accent.btn-sm | box.x | 787 | 791 | 4 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-accent.btn-sm | box.y | 592 | 604 | 12 | box |
| div.card.card-pad.net-card[3] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[3] | box.y | 653 | 665 | 12 | box |
| div.card.card-pad.net-card[3] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[3] | box.h | 120 | 108 | -12 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | box.y | 670 | 682 | 12 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | box.x | 38 | 740 | 702 | box |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | box.y | 730 | 716 | -14 | box |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | state | - | disabled |  | state |
| div.card.card-pad.net-card[4] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[4] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[4] | box.h | 266 | 236 | -30 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > input.field | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > input.field | box.w | 618 | 624 | 6 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | font.weight | 400 | 600 | 200 | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | border.top.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | border.right.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | border.bottom.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | border.left.color | #E5E5E5 | #FFFFFF00 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | box.x | 666 | 672 | 6 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | state | - | disabled |  | state |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[2] | box.x | 721 | 725 | 4 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.top | 0.0 | 4 | 4.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.right | 10.0 | 4 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.bottom | 0.0 | 4 | 4.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.left | 10.0 | 4 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | explicit.h | 48.0 | None |  | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | box.x | 30 | 40 | 10 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | box.w | 810 | 796 | -14 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | state | selected | - |  | state |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[1] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[1] | box.y | 985 | 970 | -15 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[2] | box.y | 985 | 970 | -15 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[3] | box.x | 171 | 169 | -2 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[3] | box.y | 985 | 970 | -15 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.top.color | #D9A49F | #C42B1C29 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.right.color | #D9A49F | #C42B1C29 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.bottom.color | #D9A49F | #C42B1C29 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.left.color | #D9A49F | #C42B1C29 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | box.x | 787 | 791 | 4 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | box.y | 985 | 970 | -15 | box |
| div.card.card-pad.net-card[5] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[5] | box.y | 1071 | 1041 | -30 | box |
| div.card.card-pad.net-card[5] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | explicit.w | 8.0 | None |  | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | explicit.h | 8.0 | None |  | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | box.x | 42 | 40 | -2 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | box.y | 1253 | 258 | -995 | box |
| div.card.card-pad.net-card[5] > div.mini-row > button.btn.btn-sm | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[5] > div.mini-row > button.btn.btn-sm | box.y | 1289 | 1260 | -29 | box |

实现有原型无（类型.类 → 数）：TextBlock.card-title×4, TextPresenter.-×14, TextBox.-×6, Border.-×26, TextBlock.sub×11, TextBox.mono bypass-input×8, TextBlock.-×21, Button.sm×1, ListBoxItem.-×1

- 豁免 `div.card.card-pad.net-card[1] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.mini-row[2] > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.mini-row[1] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.mini-row[2] > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.dot.dot-danger`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / page-settings

映射 106 条；超差 277；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 84 个；豁免 27 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.x | 21 | 23 | 2 | box |
|  | box.w | 828 | 830 | 2 | box |
|  | box.h | 1750 | 1765 | 15 | box |
|  | state | selected | - |  | state |
| span.page-title | box.x | 21 | 23 | 2 | box |
| span.page-title | box.w | 828 | 830 | 2 | box |
| div.settings-group[1] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[1] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[1] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[1] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[1] > span.group-label | box.y | 189 | 194 | 5 | box |
| div.settings-group[1] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[1] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[1] > div.card.scard | box.y | 214 | 222 | 8 | box |
| div.settings-group[1] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[1] > div.card.scard | box.h | 386 | 326 | -60 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.y | 215 | 223 | 8 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.y | 229.5 | 237.5 | 8.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.w | 714 | 188 | -526 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.y | 236.5 | 245 | 8.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.y | 279 | 288 | 9 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.y | 293.5 | 302.5 | 9.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.w | 714 | 518 | -196 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.y | 300.5 | 310 | 9.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.y | 343 | 353 | 10 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.y | 357.5 | 367.5 | 10.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.w | 714 | 519 | -195 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.y | 364.5 | 375 | 10.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.y | 407 | 418 | 11 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.y | 421.5 | 432.5 | 11.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.w | 714 | 230 | -484 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.y | 440.5 | 451.5 | 11.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.w | 714 | 230 | -484 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | box.y | 428.5 | 440 | 11.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.y | 471 | 483 | 12 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.y | 485.5 | 497.5 | 12.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.w | 624 | 161 | -463 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.y | 504.5 | 516.5 | 12.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.w | 624 | 161 | -463 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.w | 130.0 | 150 | 20.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.h | 30.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.x | 702 | 686 | -16 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.y | 487.5 | 500 | 12.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | text |  | 简体中文 |  | text |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | font.weight | 600 | 400 | -200 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.x | 66 | 779 | 713 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.y | 550 | 1470 | 920 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.w | 580 | 46 | -534 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.y | 569 | 1479.5 | 910.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.w | 580 | 172 | -408 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.x | 764 | 768 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.y | 554 | 1465 | 911 | box |
| div.settings-group[2] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[2] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[2] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[2] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[2] > span.group-label | box.y | 616 | 568 | -48 | box |
| div.settings-group[2] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[2] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[2] > div.card.scard | box.y | 641 | 596 | -45 | box |
| div.settings-group[2] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.y | 657 | 611.5 | -45.5 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.w | 562 | 215 | -347 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.y | 676 | 630.5 | -45.5 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.w | 562 | 215 | -347 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.x | 640 | 638 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.y | 657 | 612 | -45 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.w | 192 | 198 | 6 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.x | 644 | 642 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.y | 661 | 616 | -45 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | state | selected | checked |  | state |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.y | 661 | 616 | -45 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.x | 752 | 754 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.y | 661 | 616 | -45 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.w | 76 | 78 | 2 | box |
| div.settings-group[3] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[3] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[3] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[3] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[3] > span.group-label | box.y | 723 | 682 | -41 | box |
| div.settings-group[3] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[3] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[3] > div.card.scard | box.y | 748 | 710 | -38 | box |
| div.settings-group[3] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[3] > div.card.scard | box.h | 194 | 261 | 67 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[3] > div.card.scard > div.srow[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.y | 749 | 776 | 27 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > span | box.y | 782.5 | 744.5 | -38.0 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > span | box.w | 714 | 196 | -518 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | box.y | 770.5 | 798 | 27.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[3] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[3] > div.card.scard > div.srow[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.y | 813 | 841 | 28 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > span | box.y | 846.5 | 874.5 | 28.0 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > span | box.w | 714 | 219 | -495 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | box.y | 834.5 | 863 | 28.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | state | checked | - |  | state |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > b | box.y | 892 | 920.5 | 28.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > b | box.w | 624 | 127 | -497 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > span | box.y | 911 | 939.5 | 28.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > span | box.w | 624 | 127 | -497 | box |
| div.settings-group[4] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[4] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[4] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[4] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[4] > span.group-label | box.y | 958 | 991 | 33 | box |
| div.settings-group[4] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[4] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[4] > div.card.scard | box.y | 983 | 1019 | 36 | box |
| div.settings-group[4] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[4] > div.card.scard > div.srow[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.y | 984 | 1020 | 36 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > b | box.y | 998.5 | 1034.5 | 36.0 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > b | box.w | 659 | 345 | -314 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > b | box.y | 1063 | 1099.5 | 36.5 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > b | box.w | 709 | 172 | -537 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > span | box.y | 1082 | 1118.5 | 36.5 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > span | box.w | 709 | 172 | -537 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > button.btn.btn-sm | box.x | 787 | 791 | 4 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > button.btn.btn-sm | box.y | 1067 | 1104 | 37 | box |
| div.settings-group[5] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[5] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[5] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[5] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[5] > span.group-label | box.y | 1129 | 1170 | 41 | box |
| div.settings-group[5] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[5] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[5] > div.card.scard | box.y | 1154 | 1198 | 44 | box |
| div.settings-group[5] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[5] > div.card.scard | box.h | 258 | 199 | -59 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[5] > div.card.scard > div.srow[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[5] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] | box.y | 1155 | 1199 | 44 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] > div.txt > b | box.y | 1169.5 | 1213.5 | 44.0 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] > div.txt > b | box.w | 714 | 260 | -454 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] > button.switch | box.y | 1176.5 | 1221 | 44.5 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[5] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[5] > div.card.scard > div.srow[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[5] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[5] > div.card.scard > div.srow[2] | box.y | 1219 | 1264 | 45 | box |
| div.settings-group[5] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[5] > div.card.scard > div.srow[2] > div.txt > b | box.y | 1233.5 | 1287.5 | 54.0 | box |
| div.settings-group[5] > div.card.scard > div.srow[2] > div.txt > b | box.w | 695.5 | 54 | -641.5 | box |

实现有原型无（类型.类 → 数）：Border.-×32, TextBlock.sub×10, Border.rowdiv×16, TextBlock.-×22, ComboBox.-×1, Button.sm×3

- 豁免 `div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[3] > div.card.scard > div.srow[3] > select.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[4] > div.card.scard > div.srow[1] > span.adv-ctl > button.switch`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[4] > div.card.scard > div.srow[1] > span.adv-ctl > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[2] > span.ver-note`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > button.btn.btn-sm.ssid-unbind`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > span > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / flyout-nodes

映射 43 条；超差 165；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 35 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.fly-head > span.app-logo | font.color | #FFFFFF | #1B1B1B |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.w | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.h | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 22.5 | -4.5 | box |
| div.fly-head > span.pill.pill-ok > span | font.lineHeight | 11.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 22.5 | -2.0 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 15 | 4 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-node | pad.top | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.right | 12.0 | 10 | -2.0 | attr |
| div.fly-node | pad.bottom | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.left | 12.0 | 10 | -2.0 | attr |
| div.fly-node | box.h | 57 | 62 | 5 | box |
| div.fly-node > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | box.x | 30 | 34 | 4 | box |
| div.fly-node > span.dot.dot-ok | box.y | 79.5 | 82 | 2.5 | box |
| div.fly-node > div.meta > b | box.x | 48 | 52 | 4 | box |
| div.fly-node > div.meta > b | box.y | 66 | 68 | 2 | box |
| div.fly-node > div.meta > b | box.w | 176 | 53 | -123 | box |
| div.fly-node > div.meta > span.sub | box.x | 48 | 52 | 4 | box |
| div.fly-node > div.meta > span.sub | box.y | 86 | 88 | 2 | box |
| div.fly-node > div.meta > span.sub | box.w | 176 | 53 | -123 | box |
| div.fly-node > button.btn-link | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.br | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | box.x | 294 | 278 | -16 | box |
| div.fly-node > button.btn-link | box.y | 70.5 | 73 | 2.5 | box |
| div.fly-node > button.btn-link | box.w | 36 | 54 | 18 | box |
| div.fly-rates > div.line.down > span.arr | margin.top | 0.0 | 4 | 4.0 | attr |
| div.fly-rates > div.line.down > span.arr | box.y | 130 | 133 | 3 | box |
| div.fly-rates > div.line.down > span.arr | box.h | 20 | 18 | -2 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.y | 124 | 129 | 5 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.w | 38 | 24 | -14 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.h | 27 | 23 | -4 | box |
| div.fly-rates > div.line.down > span.rate-down-v | text | 11.5 | 1.5 |  | text |
| div.fly-rates > div.line.down > span.unit | margin.top | 0.0 | 8 | 8.0 | attr |
| div.fly-rates > div.line.down > span.unit | box.x | 74 | 61 | -13 | box |
| div.fly-rates > div.line.down > span.unit | box.y | 134 | 137 | 3 | box |
| div.fly-rates > div.line.down > span.unit | box.h | 15 | 13 | -2 | box |
| div.fly-rates > div.line.up > span.arr | margin.top | 0.0 | 4 | 4.0 | attr |
| div.fly-rates > div.line.up > span.arr | box.h | 20 | 18 | -2 | box |
| div.fly-rates > div.line.up > span.rate-up-v | box.w | 27 | 12 | -15 | box |
| div.fly-rates > div.line.up > span.rate-up-v | box.h | 27 | 23 | -4 | box |
| div.fly-rates > div.line.up > span.rate-up-v | text | 2.0 | 0 |  | text |
| div.fly-rates > div.line.up > span.unit | margin.top | 0.0 | 8 | 8.0 | attr |
| div.fly-rates > div.line.up > span.unit | box.x | 63 | 49 | -14 | box |
| div.fly-rates > div.line.up > span.unit | box.w | 26.5 | 16 | -10.5 | box |
| div.fly-rates > div.line.up > span.unit | box.h | 15 | 13 | -2 | box |
| div.fly-rates > div.line.up > span.unit | text | MB/s | B/s |  | text |
| svg > path[1] | box.x | 20 | 17 | -3 | box |
| svg > path[1] | box.y | 200 | 189 | -11 | box |
| svg > path[1] | box.w | 320 | 326 | 6 | box |
| svg > path[1] | box.h | 37 | 46 | 9 | box |
| svg > path[2] | box.x | 20 | 17 | -3 | box |
| svg > path[2] | box.y | 200 | 189 | -11 | box |
| svg > path[2] | box.w | 320 | 326 | 6 | box |
| svg > path[2] | box.h | 18 | 46 | 28 | box |
| div.fly-tabrow > div.fly-tabs | box.y | 250 | 247 | -3 | box |
| div.fly-tabrow > div.fly-tabs | box.w | 256 | 118 | -138 | box |
| div.fly-tabrow > div.fly-tabs > button.on | border.top | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.right | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.left | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | pad.right | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | pad.left | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | box.y | 254 | 251 | -3 | box |
| div.fly-tabrow > div.fly-tabs > button.on | box.w | 123 | 54 | -69 | box |
| div.fly-tabrow > div.fly-tabs > button.on | state | selected | checked |  | state |
| div.fly-tabrow > div.fly-tabs > button | border.top | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.right | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.bottom | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.left | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | pad.right | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button | pad.left | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button | box.x | 146 | 77 | -69 | box |
| div.fly-tabrow > div.fly-tabs > button | box.y | 254 | 251 | -3 | box |
| div.fly-tabrow > div.fly-tabs > button | box.w | 123 | 54 | -69 | box |
| div.fly-tabrow > button.fly-speed | border.top.color | #0067C04C | #0067C029 |  | attr |
| div.fly-tabrow > button.fly-speed | border.right.color | #0067C04C | #0067C029 |  | attr |
| div.fly-tabrow > button.fly-speed | border.bottom.color | #0067C04C | #0067C029 |  | attr |
| div.fly-tabrow > button.fly-speed | border.left.color | #0067C04C | #0067C029 |  | attr |
| div.fly-tabrow > button.fly-speed | box.y | 254 | 251 | -3 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | font.weight | 400 | 600 | 200 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | font.color | #1B1B1B | #FFFFFF |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | radius.tl | 6.0 | 7 | 1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | radius.tr | 6.0 | 7 | 1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | radius.br | 6.0 | 7 | 1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | radius.bl | 6.0 | 7 | 1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | border.top | 0 | 1 | 1 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | border.right | 0 | 1 | 1 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | border.bottom | 0 | 1 | 1 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | border.left | 0 | 1 | 1 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | pad.right | 10.0 | 12 | 2.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | pad.left | 10.0 | 12 | 2.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | explicit.h | 38.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | box.y | 296 | 469 | 173 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | box.w | 316 | 326 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | state | selected | - |  | state |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.dot.dot-ok | box.y | 311 | 304.5 | -6.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.x | 45 | 38 | -7 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.y | 307 | 304.5 | -2.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.w | 208 | 51 | -157 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | font.color | #0F7B0F | #9D5D00 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | border.top.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | border.right.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | border.bottom.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | border.left.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | box.x | 263 | 273 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | box.y | 306 | 304 | -2 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | font.size | 11.0 | 10 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.br | 9.0 | 8 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.top.color | #0067C040 | #0067C029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.right.color | #0067C040 | #0067C029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.bottom.color | #0067C040 | #0067C029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.left.color | #0067C040 | #0067C029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | pad.right | 8.0 | 7 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | pad.left | 8.0 | 7 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | explicit.h | 18.0 | 16 | -2.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | box.w | 69.5 | 52 | -17.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | text | Fallback |  |  | text |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.name | box.x | 106.5 | 79 | -27.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.name | box.w | 67.5 | 88 | 20.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.sg-cur | box.x | 184 | 170 | -14 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | font.color | #0F7B0F | #9D5D00 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | border.top.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | border.right.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | border.bottom.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | border.left.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | box.x | 263 | 273 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.dot.dot-ok | box.y | 387 | 384.5 | -2.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | font.color | #0F7B0F | #9D5D00 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | border.top.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | border.right.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | border.bottom.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | border.left.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | box.x | 263 | 273 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | box.y | 382 | 384 | 2 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | font.color | #0F7B0F | #9D5D00 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | border.top.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | border.right.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | border.bottom.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | border.left.color | #0F7B0F29 | #9D5D0029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | box.x | 263 | 273 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | box.y | 420 | 424 | 4 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.dot.dot-warn | explicit.w | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.dot.dot-warn | explicit.h | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.dot.dot-warn | box.y | 463 | 464.5 | 1.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.pill.pill-warn.lat | box.x | 263 | 273 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.pill.pill-warn.lat | box.y | 458 | 464 | 6 | box |
| button.btn.btn-accent.fly-open-btn | radius.tl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.tr | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.br | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.bl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | margin.top | 0.0 | 12 | 12.0 | attr |

实现有原型无（类型.类 → 数）：TextBlock.-×11, Border.-×17, ContentControl.pill warn×1, ListBoxItem.-×5, Thumb.-×1

- 豁免 `div.fly-node > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / flyout-hist

映射 38 条；超差 114；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 25 个；豁免 6 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.fly-head > span.app-logo | font.color | #FFFFFF | #1B1B1B |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.w | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.h | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 22.5 | -4.5 | box |
| div.fly-head > span.pill.pill-ok > span | font.lineHeight | 11.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 22.5 | -2.0 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 15 | 4 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-node | pad.top | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.right | 12.0 | 10 | -2.0 | attr |
| div.fly-node | pad.bottom | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.left | 12.0 | 10 | -2.0 | attr |
| div.fly-node | box.h | 57 | 62 | 5 | box |
| div.fly-node > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | box.x | 30 | 34 | 4 | box |
| div.fly-node > span.dot.dot-ok | box.y | 79.5 | 82 | 2.5 | box |
| div.fly-node > div.meta > b | box.x | 48 | 52 | 4 | box |
| div.fly-node > div.meta > b | box.y | 66 | 68 | 2 | box |
| div.fly-node > div.meta > b | box.w | 176 | 53 | -123 | box |
| div.fly-node > div.meta > span.sub | box.x | 48 | 52 | 4 | box |
| div.fly-node > div.meta > span.sub | box.y | 86 | 88 | 2 | box |
| div.fly-node > div.meta > span.sub | box.w | 176 | 53 | -123 | box |
| div.fly-node > button.btn-link | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.br | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | box.x | 294 | 278 | -16 | box |
| div.fly-node > button.btn-link | box.y | 70.5 | 73 | 2.5 | box |
| div.fly-node > button.btn-link | box.w | 36 | 54 | 18 | box |
| div.fly-rates > div.line.down > span.arr | margin.top | 0.0 | 4 | 4.0 | attr |
| div.fly-rates > div.line.down > span.arr | box.y | 130 | 133 | 3 | box |
| div.fly-rates > div.line.down > span.arr | box.h | 20 | 18 | -2 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.y | 124 | 129 | 5 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.w | 38 | 24 | -14 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.h | 27 | 23 | -4 | box |
| div.fly-rates > div.line.down > span.rate-down-v | text | 11.5 | 1.5 |  | text |
| div.fly-rates > div.line.down > span.unit | margin.top | 0.0 | 8 | 8.0 | attr |
| div.fly-rates > div.line.down > span.unit | box.x | 74 | 61 | -13 | box |
| div.fly-rates > div.line.down > span.unit | box.y | 134 | 137 | 3 | box |
| div.fly-rates > div.line.down > span.unit | box.h | 15 | 13 | -2 | box |
| div.fly-rates > div.line.up > span.arr | margin.top | 0.0 | 4 | 4.0 | attr |
| div.fly-rates > div.line.up > span.arr | box.h | 20 | 18 | -2 | box |
| div.fly-rates > div.line.up > span.rate-up-v | box.w | 27 | 12 | -15 | box |
| div.fly-rates > div.line.up > span.rate-up-v | box.h | 27 | 23 | -4 | box |
| div.fly-rates > div.line.up > span.rate-up-v | text | 2.0 | 0 |  | text |
| div.fly-rates > div.line.up > span.unit | margin.top | 0.0 | 8 | 8.0 | attr |
| div.fly-rates > div.line.up > span.unit | box.x | 63 | 49 | -14 | box |
| div.fly-rates > div.line.up > span.unit | box.w | 26.5 | 16 | -10.5 | box |
| div.fly-rates > div.line.up > span.unit | box.h | 15 | 13 | -2 | box |
| div.fly-rates > div.line.up > span.unit | text | MB/s | B/s |  | text |
| svg > path[1] | box.x | 20 | 17 | -3 | box |
| svg > path[1] | box.y | 200 | 189 | -11 | box |
| svg > path[1] | box.w | 320 | 326 | 6 | box |
| svg > path[1] | box.h | 37 | 46 | 9 | box |
| svg > path[2] | box.x | 20 | 17 | -3 | box |
| svg > path[2] | box.y | 200 | 189 | -11 | box |
| svg > path[2] | box.w | 320 | 326 | 6 | box |
| svg > path[2] | box.h | 18 | 46 | 28 | box |
| div.fly-tabrow > div.fly-tabs | box.y | 250 | 247 | -3 | box |
| div.fly-tabrow > div.fly-tabs | box.w | 256 | 118 | -138 | box |
| div.fly-tabrow > div.fly-tabs > button | border.top | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.right | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.bottom | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.left | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | pad.right | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button | pad.left | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button | box.y | 254 | 251 | -3 | box |
| div.fly-tabrow > div.fly-tabs > button | box.w | 123 | 54 | -69 | box |
| div.fly-tabrow > div.fly-tabs > button.on | border.top | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.right | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.left | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | pad.right | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | pad.left | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | box.x | 146 | 77 | -69 | box |
| div.fly-tabrow > div.fly-tabs > button.on | box.y | 254 | 251 | -3 | box |
| div.fly-tabrow > div.fly-tabs > button.on | box.w | 123 | 54 | -69 | box |
| div.fly-tabrow > div.fly-tabs > button.on | state | selected | checked |  | state |
| div.fly-tabrow > button.fly-speed | border.top.color | #0067C04C | #0067C029 |  | attr |
| div.fly-tabrow > button.fly-speed | border.right.color | #0067C04C | #0067C029 |  | attr |
| div.fly-tabrow > button.fly-speed | border.bottom.color | #0067C04C | #0067C029 |  | attr |
| div.fly-tabrow > button.fly-speed | border.left.color | #0067C04C | #0067C029 |  | attr |
| div.fly-tabrow > button.fly-speed | box.y | 254 | 251 | -3 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > b | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > b | box.y | 305 | 411 | 106 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > b | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > span | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > span | box.y | 324 | 484 | 160 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > span | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > time | box.x | 297 | 307 | 10 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > time | box.y | 305 | 519 | 214 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > b | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > b | box.y | 357 | 465 | 108 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > b | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > span | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > span | box.y | 376 | 322 | -54 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > span | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > span | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > span | box.y | 428 | 430 | 2 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > span | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | font.size | 11.0 | 12 | 1.0 | attr |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | font.weight | 400 | 600 | 200 | attr |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | font.color | #616161 | #1B1B1B |  | attr |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | box.y | 480 | 519 | 39 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | box.h | 15 | 17 | 2 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | text | 测速优选 | 测速优选 · 香港 aw2 |  | text |
| button.btn.btn-accent.fly-open-btn | radius.tl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.tr | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.br | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.bl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | margin.top | 0.0 | 12 | 12.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×10, TextBlock.-×7, ContentControl.pill warn×1, TextBlock.sub×6, Thumb.-×1

- 豁免 `div.fly-node > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2] > time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > time`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-tray

映射 20 条；超差 65；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 35 个；豁免 14 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 169 | -47 | box |
| div.ctx-head > span.dot.dot-ok | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-head > span.dot.dot-ok | explicit.w | 7.0 | None |  | attr |
| div.ctx-head > span.dot.dot-ok | explicit.h | 7.0 | None |  | attr |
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
| div.ctx-sep[3] | state | - | disabled |  | state |
| div.ctx-sep[4] | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.ctx-sep[4] | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep[4] | font.color | #1B1B1B | #616161 |  | attr |
| div.ctx-sep[4] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[4] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[4] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[4] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[4] | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[4] | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[4] | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[4] | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[4] | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[4] | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[4] | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep[4] | state | - | disabled |  | state |

实现有原型无（类型.类 → 数）：Border.-×5, MenuItem.ctxhead×1, AccessText.-×13, MenuItem.-×10, Separator.-×4, MenuItem.hassubmenu×2

- 豁免 `div.ctx-head`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[4] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[5] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[6] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[7] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[8] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[9] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[10] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[10] > span.kbd`：TL-09 BOSS 定值：托盘统一不带快捷键提示（设置项 InputGesture 去除）
- 豁免 `button.ctx-item[11] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[12] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-tray-tun

映射 7 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 10 个；豁免 6 条

实现有原型无（类型.类 → 数）：MenuItem.-×4, AccessText.-×5, MenuItem.mips-gate×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[4] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[5] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[5] > span.kbd`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-tray-copy

映射 4 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 6 个；豁免 3 条

实现有原型无（类型.类 → 数）：MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-node

映射 6 条；超差 8；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 6 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 173 | -43 | box |
|  | box.h | 127 | 82 | -45 | box |
| button.ctx-item[2] > span.kbd | font.family | segoe ui variable text | inter |  | attr |
| button.ctx-item[2] > span.kbd | pad.left | 18.0 | 0 | -18.0 | attr |
| button.ctx-item[2] > span.kbd | box.x | 149.5 | 156 | 6.5 | box |
| button.ctx-item[2] > span.kbd | box.y | 51.5 | 15.5 | -36.0 | box |
| button.ctx-item[2] > span.kbd | box.w | 49.5 | 0 | -49.5 | box |
| button.ctx-item[2] > span.kbd | text | Ctrl+C |  |  | text |

实现有原型无（类型.类 → 数）：Border.-×1, MenuItem.-×2, AccessText.-×2, TextBlock.-×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.ctx-sep`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item.disabled > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-sub

映射 6 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 9 个；豁免 5 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 175 | -41 | box |
|  | box.h | 163 | 127 | -36 | box |

实现有原型无（类型.类 → 数）：Border.-×2, MenuItem.-×2, AccessText.-×3, Separator.-×1, MenuItem.danger×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.ctx-sep`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item.danger > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-conn

映射 4 条；超差 1；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 7 个；豁免 3 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 160 | -56 | box |

实现有原型无（类型.类 → 数）：Border.-×1, MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-log

映射 3 条；超差 1；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 5 个；豁免 2 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 160 | -56 | box |

实现有原型无（类型.类 → 数）：Border.-×1, MenuItem.-×2, AccessText.-×2

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-copycmd

映射 4 条；超差 1；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 7 个；豁免 3 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 160 | -56 | box |

实现有原型无（类型.类 → 数）：Border.-×1, MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-machine

映射 5 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 7 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 160 | -56 | box |
|  | box.h | 127 | 91 | -36 | box |

实现有原型无（类型.类 → 数）：Border.-×2, MenuItem.-×2, AccessText.-×2, Separator.-×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.ctx-sep`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-app

映射 4 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 9 个；豁免 3 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 162 | -54 | box |
|  | box.h | 118 | 127 | 9 | box |

实现有原型无（类型.类 → 数）：Border.-×2, MenuItem.-×3, AccessText.-×3, Separator.-×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / modal-about

映射 12 条；超差 3；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 11 个；豁免 6 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 746 | 438 | -308 | box |
|  | box.h | 483 | 230 | -253 | box |
| div.modal > div.modal-head > b | margin.left | 0.0 | 9 | 9.0 | attr |

实现有原型无（类型.类 → 数）：Border.modal-head×1, Border.-×4, TextBlock.sub×1, TextBox.field×1, TextPresenter.-×1, Border.modal-foot×1, TextBlock.-×2

- 豁免 `div.modal`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal > div.modal-head`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal > div.modal-head > span.app-logo`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal > div.modal-body > div.about-ver > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal > div.modal-body > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal > div.modal-foot`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / modal-merge

映射 10 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 13 个；豁免 6 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 746 | 560 | -186 | box |
|  | box.h | 483 | 366 | -117 | box |

实现有原型无（类型.类 → 数）：Border.modal-head×1, TextBlock.-×4, Border.modal-foot×1, Border.-×4, TextBox.code-area×1, TextPresenter.-×1, TextBlock.sub×1

- 豁免 `div.modal.wide`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal.wide > div.modal-head`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal.wide > div.modal-head > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal.wide > div.modal-body > textarea.code-area`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal.wide > div.modal-body > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal.wide > div.modal-foot`：实现无对应元素（结构差异/未取证），收尾映射登记


## 主题 dark

自检（现场取数 vs 入库基线属性值）：不一致元素 0 个（一致）

### dark / titlebar

映射 8 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 5 个；豁免 2 条

实现有原型无（类型.类 → 数）：Border.-×3, ComboBox.config-combo×1, TextBlock.-×1

- 豁免 `span.pill.pill-accent > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `span.dot.dot-ok`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / statusbar

映射 10 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）1 组 5 个；豁免 9 条

实现有原型无（类型.类 → 数）：TextBlock.-×5

- 豁免 `div.sb-left > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-left > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-center > span.rate-down`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-center > span.rate-down > span.rate-down-v`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-center > span.rate-up`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-center > span.rate-up > span.rate-up-v`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-right > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-right > span > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.sb-right > button.ver-item`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / infobar-guard

映射 2 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| span.grow | margin.left | 0.0 | 10 | 10.0 | attr |
| span.grow | box.w | 312 | 322 | 10 | box |

### dark / tabs

映射 7 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 12 个；豁免 6 条

实现有原型无（类型.类 → 数）：TabItem.-×6, TextBlock.-×6

- 豁免 `button.on`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button[2]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button[3]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button[4]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button[5]`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / page-proxy

映射 84 条；超差 377；未覆盖基线元素 0；孤儿（原型有实现无）1；孤儿（实现有原型无，按类型组）11 组 102 个；豁免 26 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 611 | 782 | 171 | box |
|  | state | selected | - |  | state |
| div.proxy-toolbar > div.seg | box.w | 168 | 174 | 6 | box |
| div.proxy-toolbar > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > div.seg > button.on | state | selected | checked |  | state |
| div.proxy-toolbar > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | box.x | 121 | 123 | 2 | box |
| div.proxy-toolbar > div.seg > button[1] | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > div.seg > button[2] | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | box.x | 175 | 179 | 4 | box |
| div.proxy-toolbar > div.seg > button[2] | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.x | 683.5 | 708 | 24.5 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | state | checked | - |  | state |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.x | 721.5 | 746 | 24.5 | box |
| div.proxy-toolbar > select.field | explicit.w | 92.0 | None |  | attr |
| div.proxy-toolbar > select.field | explicit.h | 26.0 | None |  | attr |
| div.proxy-toolbar > select.field | box.x | 757 | 776 | 19 | box |
| div.proxy-toolbar > select.field | text |  | mixed |  | text |
| div.zone[1] > div.zone-head > button.btn.btn-sm | box.x | 761 | 771 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.w | 828 | 838 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.h | 130 | 132 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 | box.w | 536 | 50 | -486 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.y | 253.5 | 252 | -1.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.h | 15 | 17 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top.color | #383838 | - |  | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | box.w | 826 | 836 | 10 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.x | 51 | 53 | 2 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.y | 387.5 | 389 | 1.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.x | 370 | 409 | 39 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.w | 84 | 46 | -38 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.x | 462 | 503 | 41 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.w | 72.5 | 35 | -37.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.x | 462 | 465 | 3 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.x | 542.5 | 586 | 43.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.w | 107 | 69 | -38 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.x | 542.5 | 548 | 5.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.x | 657.5 | 703 | 45.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.w | 95.5 | 58 | -37.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.x | 657.5 | 665 | 7.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.x | 761 | 771 | 10 | box |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.y | 383 | 385 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.y | 417 | 419 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.w | 828 | 838 | 10 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.h | 214 | 246 | 32 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | border.bottom.color | #383838 | #3838388C |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | box.y | 418 | 420 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | box.w | 826 | 836 | 10 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | box.w | 42 | 25 | -17 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | box.h | 16 | 22 | 6 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | text | 🇭🇰 香港 | 香港 |  | text |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | radius.br | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.top.color | #4CC2FF29 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.right.color | #4CC2FF29 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.bottom.color | #4CC2FF29 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | border.left.color | #4CC2FF29 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | pad.right | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | pad.left | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | explicit.h | 18.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.x | 116 | 108 | -8 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.y | 430.5 | 434 | 3.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.w | 62.5 | 45 | -17.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > button.btn.btn-sm.g-test | box.x | 779.5 | 789 | 9.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > button.btn.btn-sm.g-test | box.y | 426.5 | 428.5 | 2.0 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | border.top | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | border.right | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | border.bottom | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | border.left | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | pad.right | 12.0 | 10 | -2.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | pad.left | 12.0 | 10 | -2.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | explicit.h | 40.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.x | 26 | 585 | 559 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.y | 466 | 157 | -309 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.w | 818 | 111 | -707 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | radius.br | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.top.color | #C8C8C829 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.right.color | #C8C8C829 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.bottom.color | #C8C8C829 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | border.left.color | #C8C8C829 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | pad.right | 6.0 | 0 | -6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | pad.left | 6.0 | 0 | -6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | explicit.w | 52.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | explicit.h | 16.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | box.x | 38 | 58.5 | 20.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | box.y | 478 | 481 | 3 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.x | 100 | 90 | -10 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.y | 478 | 479.5 | 1.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.w | 598 | 52 | -546 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | radius.tl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | radius.tr | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | radius.br | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | radius.bl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | explicit.w | 3.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | explicit.h | 4.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | box.x | 770 | 813 | 43 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | box.y | 488 | 481.5 | -6.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | radius.tl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | radius.tr | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | radius.br | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | radius.bl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | explicit.h | 6.0 | 13 | 7.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | box.x | 775 | 813 | 38 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | box.y | 486 | 481.5 | -4.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | radius.tl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | radius.tr | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | radius.br | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | radius.bl | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | explicit.w | 3.0 | 14 | 11.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | explicit.h | 8.0 | 14 | 6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | box.x | 780 | 822 | 42 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | box.y | 484 | 481 | -3 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | radius.tl | 1.0 | 6 | 5.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | radius.tr | 1.0 | 6 | 5.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | radius.br | 1.0 | 6 | 5.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | radius.bl | 1.0 | 6 | 5.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | border.top | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | border.right | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | border.bottom | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | border.left | 0 | 1 | 1 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | pad.right | 0.0 | 10 | 10.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | pad.left | 0.0 | 10 | 10.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | explicit.w | 3.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | explicit.h | 10.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | box.x | 785 | 585 | -200 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | box.y | 482 | 157 | -325 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | radius.br | 9.0 | 8 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | border.top.color | #4CC2FF40 | #4CC2FF29 |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | border.right.color | #4CC2FF40 | #4CC2FF29 |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | border.bottom.color | #4CC2FF40 | #4CC2FF29 |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | border.left.color | #4CC2FF40 | #4CC2FF29 |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | pad.right | 6.0 | 7 | 1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | pad.left | 6.0 | 7 | 1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | box.y | 518 | 520 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | box.w | 62 | 52 | -10 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | text | Fallback |  |  | text |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.x | 110 | 90 | -20 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.y | 518 | 519.5 | 1.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.w | 547 | 88 | -459 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.sg-cur | box.x | 667 | 413.5 | -253.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.sg-cur | box.y | 519 | 520.5 | 1.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.sg-cur | box.w | 69 | 112 | 43 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | radius.br | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.top.color | #C8C8C829 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.right.color | #C8C8C829 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.bottom.color | #C8C8C829 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.pill.pill-muted.type-badge | border.left | 1.0 | 0 | -1.0 | attr |

原型有实现无：div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[2]

实现有原型无（类型.类 → 数）：Button.sm×6, TextBlock.-×28, Border.-×36, TextBlock.sub×4, Border.rowdiv×2, ContentControl.pill accent×8, ListBoxItem.-×3, ContentControl.pill type-badge×2, TextBlock.node-name×1, Border.group-head×7, Border.card×5

- 豁免 `div.proxy-toolbar > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > span.quota`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.pill.pill-warn`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > span.quota`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[5]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.lat.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[2]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.pill.type-badge.fb-badge`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.sub.empty-note`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / page-rules

映射 75 条；超差 370；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）14 组 1266 个；豁免 34 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 854 | 6500 | 5646 | box |
|  | state | selected | - |  | state |
| div.rule-stats > span.chip-stat[1] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > span | box.y | 160.5 | 158 | -2.5 | box |
| div.rule-stats > span.chip-stat[1] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] > b | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > b | box.y | 160 | 157.5 | -2.5 | box |
| div.rule-stats > span.chip-stat[2] > b | box.h | 12.5 | 17 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > span | box.y | 160.5 | 158 | -2.5 | box |
| div.rule-stats > span.chip-stat[2] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > label.mini-ctl | box.x | 226.5 | 765 | 538.5 | box |
| div.rule-stats > label.mini-ctl | box.w | 95.5 | 58 | -37.5 | box |
| div.action-row > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[1] | text |  | 全部类型 |  | text |
| div.action-row > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[2] | text |  | 全部策略 |  | text |
| div.action-row > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row > span.pill.pill-muted | box.x | 791 | 801 | 10 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.top.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.right.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.left.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.top.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.right.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.left.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.top.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.right.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.bottom.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | border.left.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[3] > span.pill.pill-accent.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[4] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.top.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.right.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.bottom.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | border.left.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[4] > span.pill.pill-accent.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[5] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.top.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.right.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | border.left.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[5] > span.pill.pill-ok.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.top.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.right.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | border.left.color | #6CCB5F29 | - |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[6] > span.pill.pill-ok.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |

实现有原型无（类型.类 → 数）：TextBlock.chip-num×1, Border.-×329, TextBlock.-×304, Border.card×1, TextBlock.sub×158, ContentControl.pill ok×40, ContentControl.pill type-badge×157, TextBlock.mono×153, ContentControl.pill accent×114, ContentControl.pill danger×3, Border.card pad×1, Border.seg×1, RadioButton.seg-item×3, Button.sm×1

- 豁免 `div.rule-stats > span.chip-stat[1] > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.rule-stats > label.mini-ctl > button.switch.mini`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[1] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[2] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[2] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[3] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[4] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[5] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[5] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[6] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[6] > span.rule-target > span.pill.pill-muted.rule-type`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[6] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[7] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[7] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[8] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[8] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[9] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[9] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[10] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[10] > span.rule-setcol`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.list > div.row.rule-row[11] > span.rule-target > span.rule-match`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.mini-row[1] > button.switch`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button.on`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button.on > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[1] > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[2]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[2] > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > textarea.code-area`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > button.btn.btn-sm[3]`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / page-conn

映射 53 条；超差 137；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 48 个；豁免 34 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 746 | 570 | -176 | box |
|  | state | selected | - |  | state |
| div.action-row[1] > div.seg | box.x | 61 | 63 | 2 | box |
| div.action-row[1] > div.seg | box.w | 162 | 166 | 4 | box |
| div.action-row[1] > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | box.x | 65 | 67 | 2 | box |
| div.action-row[1] > div.seg > button.on | box.w | 76 | 78 | 2 | box |
| div.action-row[1] > div.seg > button.on | state | selected | checked |  | state |
| div.action-row[1] > div.seg > button | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | box.x | 143 | 147 | 4 | box |
| div.action-row[1] > div.seg > button | box.w | 76 | 78 | 2 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.top.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.right.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.bottom.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.left.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.x | 761 | 771 | 10 | box |
| div.action-row[2] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | text |  | 全部类型 |  | text |
| div.action-row[2] > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[2] | text |  | 默认排序 |  | text |
| div.action-row[2] > label.mini-ctl | box.x | 491 | 529 | 38 | box |
| div.action-row[2] > label.mini-ctl | box.w | 61 | 23 | -38 | box |
| div.card[1] | pad.top | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.bottom | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.left | 4.0 | 0 | -4.0 | attr |
| div.card[1] | box.y | 249 | 245 | -4 | box |
| div.card[1] | box.w | 828 | 838 | 10 | box |
| div.card[1] | box.h | 650 | 530 | -120 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.y | 261 | 318 | 57 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.w | 89 | 65 | -24 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | text | github.com:443 | github.com |  | text |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 135 | 207 | 72 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 260 | 253.5 | -6.5 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.y | 325 | 450 | 125 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.w | 111 | 87 | -24 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | text | api.openai.com:443 | api.openai.com |  | text |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 157.5 | 116 | -41.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 388 | 385.5 | -2.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 173 | 116 | -57 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 644 | 649.5 | 5.5 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 161.5 | 207 | 45.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 708 | 715.5 | 7.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.top.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.right.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.bottom.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | border.left.color | #6CCB5F29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 177 | 227 | 50 | box |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 836 | 583.5 | -252.5 | box |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |

实现有原型无（类型.类 → 数）：Border.-×16, TextBlock.-×15, TextBlock.sub×9, ContentControl.pill ok×8

- 豁免 `div.action-row[1] > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[4] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[5] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l1 > span.pill.pill-accent`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[6] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > span.pill.pill-danger`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l3`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / page-logs

映射 92 条；超差 268；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）10 组 960 个；豁免 29 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 563 | 3790 | 3227 | box |
|  | state | selected | - |  | state |
| div.infobar | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.infobar | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.infobar | radius.br | 6.0 | 0 | -6.0 | attr |
| div.infobar | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.infobar | border.top | 1.0 | 0 | -1.0 | attr |
| div.infobar | border.top.color | #4CC2FF38 | - |  | attr |
| div.infobar | border.right | 1.0 | 0 | -1.0 | attr |
| div.infobar | border.right.color | #4CC2FF38 | - |  | attr |
| div.infobar | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.infobar | border.bottom.color | #4CC2FF38 | - |  | attr |
| div.infobar | border.left | 1.0 | 0 | -1.0 | attr |
| div.infobar | border.left.color | #4CC2FF38 | - |  | attr |
| div.infobar | pad.top | 9.0 | 0 | -9.0 | attr |
| div.infobar | pad.right | 12.0 | 0 | -12.0 | attr |
| div.infobar | pad.bottom | 9.0 | 0 | -9.0 | attr |
| div.infobar | pad.left | 12.0 | 0 | -12.0 | attr |
| div.infobar | box.w | 828 | 838 | 10 | box |
| div.infobar | box.h | 46 | 34 | -12 | box |
| div.action-row[1] > span.page-title | box.y | 222 | 159.5 | -62.5 | box |
| div.action-row[1] > div.seg[1] | box.y | 215 | 153 | -62 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | font.color | #4CC2FF | #C8C8C8 |  | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[1] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | state | selected | - |  | state |
| div.action-row[1] > div.seg[1] > button.on[2] | font.weight | 600 | 400 | -200 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | font.color | #4CC2FF | #C8C8C8 |  | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[1] > button.on[2] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[1] > button.on[2] | state | selected | - |  | state |
| div.action-row[1] > div.seg[2] | box.x | 237.5 | 239 | 1.5 | box |
| div.action-row[1] > div.seg[2] | box.y | 215 | 153 | -62 | box |
| div.action-row[1] > div.seg[2] | box.w | 214.5 | 223 | 8.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | box.x | 241.5 | 243 | 1.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.w | 55 | 58 | 3 | box |
| div.action-row[1] > div.seg[2] > button[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | box.x | 298.5 | 303 | 4.5 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.w | 83 | 86 | 3 | box |
| div.action-row[1] > div.seg[2] > button[3] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | box.x | 383.5 | 391 | 7.5 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.w | 64.5 | 67 | 2.5 | box |
| div.action-row[2] > span.sub | box.y | 272.5 | 202 | -70.5 | box |
| div.action-row[2] > button.btn.btn-sm[1] | box.x | 686 | 696 | 10 | box |
| div.action-row[2] > button.btn.btn-sm[1] | box.y | 267 | 197 | -70 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.x | 784 | 794 | 10 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.y | 267 | 197 | -70 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | explicit.w | 72.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.x | 22 | 34 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | explicit.w | 96.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.x | 94 | 106 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | explicit.w | 88.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.x | 278 | 290 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.w | 570 | 556 | -14 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.y | 343.5 | 157 | -186.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.y | 350 | 375.5 | 25.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.y | 343.5 | 157 | -186.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.y | 350 | 344.5 | -5.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.y | 374.5 | 157 | -217.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.y | 381 | 406.5 | 25.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.y | 374.5 | 157 | -217.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.y | 381 | 561.5 | 180.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.y | 405.5 | 157 | -248.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.y | 412 | 437.5 | 25.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.y | 405.5 | 157 | -248.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.y | 412 | 592.5 | 180.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.y | 436.5 | 157 | -279.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.y | 443 | 344.5 | -98.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.w | 64 | 46 | -18 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.y | 436.5 | 157 | -279.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.y | 443 | 623.5 | 180.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.y | 467.5 | 157 | -310.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] > span.pill.pill-muted.src-b | box.x | 106 | 157 | 51 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] > span.pill.pill-muted.src-b | box.y | 474 | 162 | -312 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] > span.pill.pill-muted.src-b | box.w | 64 | 53 | -11 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.y | 467.5 | 157 | -310.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.y | 474 | 654.5 | 180.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.y | 498.5 | 157 | -341.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] > span.pill.pill-muted.src-b | box.y | 505 | 497.5 | -7.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] > span.pill.pill-muted.src-b | box.w | 64 | 58 | -6 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] > span.pill.pill-muted.src-b | text | ClashBarX |  |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.x | 190 | 65 | -125 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.y | 498.5 | 157 | -341.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.w | 88 | 75 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.y | 505 | 685.5 | 180.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.x | 94 | 65 | -29 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.y | 529.5 | 157 | -372.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.w | 96 | 75 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.h | 31 | 26 | -5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.y | 536 | 530.5 | -5.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] | box.x | 190 | 65 | -125 | box |

实现有原型无（类型.类 → 数）：TextBlock.-×230, Border.-×250, TextBox.search×1, ContentControl.pill×113, ComboBox.-×1, Border.card×1, TextBlock.mono sub×120, ContentControl.pill accent×116, ContentControl.pill warn×8, TextBlock.mono log-msg×120

- 豁免 `div.infobar > span.grow`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.action-row[1] > span.search-wrap > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.action-row[1] > span.pill.pill-muted`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.action-row[2] > select.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[8] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[8] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[9] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[9] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[10] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[10] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[11] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[11] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[12] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[12] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / page-net

映射 77 条；超差 145；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）9 组 95 个；豁免 38 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.x | 21 | 23 | 2 | box |
|  | box.w | 828 | 830 | 2 | box |
|  | box.h | 1179 | 1098 | -81 | box |
|  | state | selected | - |  | state |
| span.page-title | box.x | 21 | 23 | 2 | box |
| span.page-title | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[1] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.h | 159 | 163 | 4 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | text |  | 7891 |  | text |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.y | 297 | 300 | 3 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.w | 744 | 756 | 12 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.y | 316 | 320 | 4 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.w | 744 | 756 | 12 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.y | 304 | 308 | 4 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[2] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[2] | box.y | 364 | 369 | 5 | box |
| div.card.card-pad.net-card[2] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[2] | box.h | 273 | 280 | 7 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.x | 38 | 66 | 28 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.y | 382.5 | 386 | 3.5 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.w | 744 | 52 | -692 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.h | 17 | 20 | 3 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.y | 381 | 386 | 5 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[2] > span.sub | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > span.sub | box.y | 413 | 418 | 5 | box |
| div.card.card-pad.net-card[2] > span.sub | box.w | 794 | 796 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.y | 440 | 446 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | box.y | 440 | 446 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.y | 476 | 482 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | box.y | 476 | 482 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.y | 512 | 518 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | box.y | 512 | 518 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.y | 548 | 554 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | margin.right | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | margin.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | box.y | 548 | 554 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | box.w | 394 | 392 | -2 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[2] | box.x | 709 | 715 | 6 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[2] | box.y | 592 | 604 | 12 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-accent.btn-sm | box.x | 787 | 791 | 4 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-accent.btn-sm | box.y | 592 | 604 | 12 | box |
| div.card.card-pad.net-card[3] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[3] | box.y | 653 | 665 | 12 | box |
| div.card.card-pad.net-card[3] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[3] | box.h | 120 | 108 | -12 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | box.y | 670 | 682 | 12 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | box.x | 38 | 740 | 702 | box |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | box.y | 730 | 716 | -14 | box |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | state | - | disabled |  | state |
| div.card.card-pad.net-card[4] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[4] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[4] | box.h | 266 | 236 | -30 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > input.field | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > input.field | box.w | 618 | 624 | 6 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | font.weight | 400 | 600 | 200 | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | font.color | #FFFFFF | #0B2536 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | border.top.color | #383838 | #FFFFFF00 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | border.right.color | #383838 | #FFFFFF00 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | border.bottom.color | #383838 | #FFFFFF00 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | border.left.color | #383838 | #FFFFFF00 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | box.x | 666 | 672 | 6 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | state | - | disabled |  | state |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[2] | box.x | 721 | 725 | 4 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.top | 0.0 | 4 | 4.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.right | 10.0 | 4 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.bottom | 0.0 | 4 | 4.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.left | 10.0 | 4 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | explicit.h | 48.0 | None |  | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | box.x | 30 | 40 | 10 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | box.w | 810 | 796 | -14 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | state | selected | - |  | state |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[1] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[1] | box.y | 985 | 970 | -15 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[2] | box.y | 985 | 970 | -15 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[3] | box.x | 171 | 169 | -2 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[3] | box.y | 985 | 970 | -15 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.top.color | #7E5A5E | #FF99A429 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.right.color | #7E5A5E | #FF99A429 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.bottom.color | #7E5A5E | #FF99A429 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.left.color | #7E5A5E | #FF99A429 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | box.x | 787 | 791 | 4 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | box.y | 985 | 970 | -15 | box |
| div.card.card-pad.net-card[5] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[5] | box.y | 1071 | 1041 | -30 | box |
| div.card.card-pad.net-card[5] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | border.top | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | border.right | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | border.bottom | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | border.left | 0 | 1 | 1 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | pad.right | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | pad.left | 0.0 | 10 | 10.0 | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | explicit.w | 8.0 | None |  | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | explicit.h | 8.0 | None |  | attr |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | box.x | 42 | 40 | -2 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted | box.y | 1253 | 258 | -995 | box |
| div.card.card-pad.net-card[5] > div.mini-row > button.btn.btn-sm | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[5] > div.mini-row > button.btn.btn-sm | box.y | 1289 | 1260 | -29 | box |

实现有原型无（类型.类 → 数）：TextBlock.card-title×4, TextPresenter.-×14, TextBox.-×6, Border.-×26, TextBlock.sub×12, TextBox.mono bypass-input×8, TextBlock.-×22, Button.sm×1, ListBoxItem.-×2

- 豁免 `div.card.card-pad.net-card[1] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.mini-row[2] > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.mini-row[1] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.mini-row[2] > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.dot.dot-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.dot.dot-danger`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / page-settings

映射 106 条；超差 277；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 84 个；豁免 27 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.x | 21 | 23 | 2 | box |
|  | box.w | 828 | 830 | 2 | box |
|  | box.h | 1750 | 1765 | 15 | box |
|  | state | selected | - |  | state |
| span.page-title | box.x | 21 | 23 | 2 | box |
| span.page-title | box.w | 828 | 830 | 2 | box |
| div.settings-group[1] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[1] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[1] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[1] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[1] > span.group-label | box.y | 189 | 194 | 5 | box |
| div.settings-group[1] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[1] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[1] > div.card.scard | box.y | 214 | 222 | 8 | box |
| div.settings-group[1] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[1] > div.card.scard | box.h | 386 | 326 | -60 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.y | 215 | 223 | 8 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.y | 229.5 | 237.5 | 8.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.w | 714 | 188 | -526 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.y | 236.5 | 245 | 8.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.y | 279 | 288 | 9 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.y | 293.5 | 302.5 | 9.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.w | 714 | 518 | -196 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.y | 300.5 | 310 | 9.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.y | 343 | 353 | 10 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.y | 357.5 | 367.5 | 10.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.w | 714 | 519 | -195 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.y | 364.5 | 375 | 10.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.y | 407 | 418 | 11 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.y | 421.5 | 432.5 | 11.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.w | 714 | 230 | -484 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.y | 440.5 | 451.5 | 11.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.w | 714 | 230 | -484 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | box.y | 428.5 | 440 | 11.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.y | 471 | 483 | 12 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.y | 485.5 | 497.5 | 12.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.w | 624 | 161 | -463 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.y | 504.5 | 516.5 | 12.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.w | 624 | 161 | -463 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.w | 130.0 | 150 | 20.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.h | 30.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.x | 702 | 686 | -16 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.y | 487.5 | 500 | 12.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | text |  | 简体中文 |  | text |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | font.weight | 600 | 400 | -200 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.x | 66 | 779 | 713 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.y | 550 | 1470 | 920 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.w | 580 | 46 | -534 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.y | 569 | 1479.5 | 910.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.w | 580 | 172 | -408 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.x | 764 | 768 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.y | 554 | 1465 | 911 | box |
| div.settings-group[2] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[2] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[2] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[2] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[2] > span.group-label | box.y | 616 | 568 | -48 | box |
| div.settings-group[2] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[2] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[2] > div.card.scard | box.y | 641 | 596 | -45 | box |
| div.settings-group[2] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.y | 657 | 611.5 | -45.5 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.w | 562 | 215 | -347 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.y | 676 | 630.5 | -45.5 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.w | 562 | 215 | -347 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.x | 640 | 638 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.y | 657 | 612 | -45 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.w | 192 | 198 | 6 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.x | 644 | 642 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.y | 661 | 616 | -45 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | state | selected | checked |  | state |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.y | 661 | 616 | -45 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.x | 752 | 754 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.y | 661 | 616 | -45 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.w | 76 | 78 | 2 | box |
| div.settings-group[3] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[3] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[3] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[3] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[3] > span.group-label | box.y | 723 | 682 | -41 | box |
| div.settings-group[3] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[3] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[3] > div.card.scard | box.y | 748 | 710 | -38 | box |
| div.settings-group[3] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[3] > div.card.scard | box.h | 194 | 261 | 67 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[3] > div.card.scard > div.srow[1] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.y | 749 | 776 | 27 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > span | box.y | 782.5 | 744.5 | -38.0 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > span | box.w | 714 | 196 | -518 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | box.y | 770.5 | 798 | 27.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[3] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[3] > div.card.scard > div.srow[2] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.y | 813 | 841 | 28 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > span | box.y | 846.5 | 874.5 | 28.0 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > span | box.w | 714 | 219 | -495 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | box.y | 834.5 | 863 | 28.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | state | checked | - |  | state |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > b | box.y | 892 | 920.5 | 28.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > b | box.w | 624 | 127 | -497 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > span | box.y | 911 | 939.5 | 28.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > span | box.w | 624 | 127 | -497 | box |
| div.settings-group[4] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[4] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[4] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[4] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[4] > span.group-label | box.y | 958 | 991 | 33 | box |
| div.settings-group[4] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[4] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[4] > div.card.scard | box.y | 983 | 1019 | 36 | box |
| div.settings-group[4] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[4] > div.card.scard > div.srow[1] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.y | 984 | 1020 | 36 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > b | box.y | 998.5 | 1034.5 | 36.0 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > b | box.w | 659 | 345 | -314 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > b | box.y | 1063 | 1099.5 | 36.5 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > b | box.w | 709 | 172 | -537 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > span | box.y | 1082 | 1118.5 | 36.5 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > span | box.w | 709 | 172 | -537 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > button.btn.btn-sm | box.x | 787 | 791 | 4 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > button.btn.btn-sm | box.y | 1067 | 1104 | 37 | box |
| div.settings-group[5] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[5] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[5] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[5] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[5] > span.group-label | box.y | 1129 | 1170 | 41 | box |
| div.settings-group[5] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[5] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[5] > div.card.scard | box.y | 1154 | 1198 | 44 | box |
| div.settings-group[5] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[5] > div.card.scard | box.h | 258 | 199 | -59 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[5] > div.card.scard > div.srow[1] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[5] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] | box.y | 1155 | 1199 | 44 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] > div.txt > b | box.y | 1169.5 | 1213.5 | 44.0 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] > div.txt > b | box.w | 714 | 260 | -454 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] > button.switch | box.y | 1176.5 | 1221 | 44.5 | box |
| div.settings-group[5] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[5] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[5] > div.card.scard > div.srow[2] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[5] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[5] > div.card.scard > div.srow[2] | box.y | 1219 | 1264 | 45 | box |
| div.settings-group[5] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[5] > div.card.scard > div.srow[2] > div.txt > b | box.y | 1233.5 | 1287.5 | 54.0 | box |
| div.settings-group[5] > div.card.scard > div.srow[2] > div.txt > b | box.w | 695.5 | 54 | -641.5 | box |

实现有原型无（类型.类 → 数）：Border.-×32, TextBlock.sub×10, Border.rowdiv×16, TextBlock.-×22, ComboBox.-×1, Button.sm×3

- 豁免 `div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[3] > div.card.scard > div.srow[3] > select.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[4] > div.card.scard > div.srow[1] > span.adv-ctl > button.switch`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[4] > div.card.scard > div.srow[1] > span.adv-ctl > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[2] > span.ver-note`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow.ssid-bind > button.btn.btn-sm.ssid-unbind`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[5] > div.card.scard > div.srow[3] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > span > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[4] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[6] > div.card.scard > div.srow[5] > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / flyout-nodes

映射 43 条；超差 165；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 35 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.fly-head > span.app-logo | font.color | #0B2536 | #FFFFFF |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.w | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.h | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 22.5 | -4.5 | box |
| div.fly-head > span.pill.pill-ok > span | font.lineHeight | 11.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 22.5 | -2.0 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 15 | 4 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-node | pad.top | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.right | 12.0 | 10 | -2.0 | attr |
| div.fly-node | pad.bottom | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.left | 12.0 | 10 | -2.0 | attr |
| div.fly-node | box.h | 57 | 62 | 5 | box |
| div.fly-node > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | box.x | 30 | 34 | 4 | box |
| div.fly-node > span.dot.dot-ok | box.y | 79.5 | 82 | 2.5 | box |
| div.fly-node > div.meta > b | box.x | 48 | 52 | 4 | box |
| div.fly-node > div.meta > b | box.y | 66 | 68 | 2 | box |
| div.fly-node > div.meta > b | box.w | 176 | 53 | -123 | box |
| div.fly-node > div.meta > span.sub | box.x | 48 | 52 | 4 | box |
| div.fly-node > div.meta > span.sub | box.y | 86 | 88 | 2 | box |
| div.fly-node > div.meta > span.sub | box.w | 176 | 53 | -123 | box |
| div.fly-node > button.btn-link | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.br | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | box.x | 294 | 278 | -16 | box |
| div.fly-node > button.btn-link | box.y | 70.5 | 73 | 2.5 | box |
| div.fly-node > button.btn-link | box.w | 36 | 54 | 18 | box |
| div.fly-rates > div.line.down > span.arr | margin.top | 0.0 | 4 | 4.0 | attr |
| div.fly-rates > div.line.down > span.arr | box.y | 130 | 133 | 3 | box |
| div.fly-rates > div.line.down > span.arr | box.h | 20 | 18 | -2 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.y | 124 | 129 | 5 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.w | 38 | 24 | -14 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.h | 27 | 23 | -4 | box |
| div.fly-rates > div.line.down > span.rate-down-v | text | 12.8 | 1.5 |  | text |
| div.fly-rates > div.line.down > span.unit | margin.top | 0.0 | 8 | 8.0 | attr |
| div.fly-rates > div.line.down > span.unit | box.x | 74 | 61 | -13 | box |
| div.fly-rates > div.line.down > span.unit | box.y | 134 | 137 | 3 | box |
| div.fly-rates > div.line.down > span.unit | box.h | 15 | 13 | -2 | box |
| div.fly-rates > div.line.up > span.arr | margin.top | 0.0 | 4 | 4.0 | attr |
| div.fly-rates > div.line.up > span.arr | box.h | 20 | 18 | -2 | box |
| div.fly-rates > div.line.up > span.rate-up-v | box.w | 27 | 12 | -15 | box |
| div.fly-rates > div.line.up > span.rate-up-v | box.h | 27 | 23 | -4 | box |
| div.fly-rates > div.line.up > span.rate-up-v | text | 2.0 | 0 |  | text |
| div.fly-rates > div.line.up > span.unit | margin.top | 0.0 | 8 | 8.0 | attr |
| div.fly-rates > div.line.up > span.unit | box.x | 63 | 49 | -14 | box |
| div.fly-rates > div.line.up > span.unit | box.w | 26.5 | 16 | -10.5 | box |
| div.fly-rates > div.line.up > span.unit | box.h | 15 | 13 | -2 | box |
| div.fly-rates > div.line.up > span.unit | text | MB/s | B/s |  | text |
| svg > path[1] | box.x | 20 | 17 | -3 | box |
| svg > path[1] | box.y | 200 | 189 | -11 | box |
| svg > path[1] | box.w | 320 | 326 | 6 | box |
| svg > path[1] | box.h | 37 | 46 | 9 | box |
| svg > path[2] | box.x | 20 | 17 | -3 | box |
| svg > path[2] | box.y | 200 | 189 | -11 | box |
| svg > path[2] | box.w | 320 | 326 | 6 | box |
| svg > path[2] | box.h | 8 | 46 | 38 | box |
| div.fly-tabrow > div.fly-tabs | box.y | 250 | 247 | -3 | box |
| div.fly-tabrow > div.fly-tabs | box.w | 256 | 118 | -138 | box |
| div.fly-tabrow > div.fly-tabs > button.on | border.top | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.right | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.left | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | pad.right | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | pad.left | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | box.y | 254 | 251 | -3 | box |
| div.fly-tabrow > div.fly-tabs > button.on | box.w | 123 | 54 | -69 | box |
| div.fly-tabrow > div.fly-tabs > button.on | state | selected | checked |  | state |
| div.fly-tabrow > div.fly-tabs > button | border.top | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.right | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.bottom | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.left | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | pad.right | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button | pad.left | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button | box.x | 146 | 77 | -69 | box |
| div.fly-tabrow > div.fly-tabs > button | box.y | 254 | 251 | -3 | box |
| div.fly-tabrow > div.fly-tabs > button | box.w | 123 | 54 | -69 | box |
| div.fly-tabrow > button.fly-speed | border.top.color | #4CC2FF4C | #4CC2FF29 |  | attr |
| div.fly-tabrow > button.fly-speed | border.right.color | #4CC2FF4C | #4CC2FF29 |  | attr |
| div.fly-tabrow > button.fly-speed | border.bottom.color | #4CC2FF4C | #4CC2FF29 |  | attr |
| div.fly-tabrow > button.fly-speed | border.left.color | #4CC2FF4C | #4CC2FF29 |  | attr |
| div.fly-tabrow > button.fly-speed | box.y | 254 | 251 | -3 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | font.weight | 400 | 600 | 200 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | font.color | #FFFFFF | #0B2536 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | radius.tl | 6.0 | 7 | 1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | radius.tr | 6.0 | 7 | 1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | radius.br | 6.0 | 7 | 1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | radius.bl | 6.0 | 7 | 1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | border.top | 0 | 1 | 1 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | border.right | 0 | 1 | 1 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | border.bottom | 0 | 1 | 1 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | border.left | 0 | 1 | 1 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | pad.right | 10.0 | 12 | 2.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | pad.left | 10.0 | 12 | 2.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | explicit.h | 38.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | box.y | 296 | 469 | 173 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | box.w | 316 | 326 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | state | selected | - |  | state |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.dot.dot-ok | box.y | 311 | 304.5 | -6.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.x | 45 | 38 | -7 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.y | 307 | 304.5 | -2.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.w | 208 | 51 | -157 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | font.color | #6CCB5F | #FCE100 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | border.top.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | border.right.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | border.bottom.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | border.left.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | box.x | 263 | 273 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat | box.y | 306 | 304 | -2 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | font.size | 11.0 | 10 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.br | 9.0 | 8 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.top.color | #4CC2FF40 | #4CC2FF29 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.right.color | #4CC2FF40 | #4CC2FF29 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.bottom.color | #4CC2FF40 | #4CC2FF29 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.left.color | #4CC2FF40 | #4CC2FF29 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | pad.right | 8.0 | 7 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | pad.left | 8.0 | 7 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | explicit.h | 18.0 | 16 | -2.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | box.w | 69.5 | 52 | -17.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | text | Fallback |  |  | text |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.name | box.x | 106.5 | 79 | -27.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.name | box.w | 67.5 | 88 | 20.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.sg-cur | box.x | 184 | 170 | -14 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | font.color | #6CCB5F | #FCE100 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | border.top.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | border.right.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | border.bottom.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | border.left.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat | box.x | 263 | 273 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.dot.dot-ok | box.y | 387 | 384.5 | -2.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | font.color | #6CCB5F | #FCE100 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | border.top.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | border.right.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | border.bottom.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | border.left.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | box.x | 263 | 273 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat | box.y | 382 | 384 | 2 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | font.color | #6CCB5F | #FCE100 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | border.top.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | border.right.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | border.bottom.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | border.left.color | #6CCB5F29 | #FCE10029 |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | box.x | 263 | 273 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat | box.y | 420 | 424 | 4 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.dot.dot-warn | explicit.w | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.dot.dot-warn | explicit.h | 8.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.dot.dot-warn | box.y | 463 | 464.5 | 1.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.pill.pill-warn.lat | box.x | 263 | 273 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.pill.pill-warn.lat | box.y | 458 | 464 | 6 | box |
| button.btn.btn-accent.fly-open-btn | radius.tl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.tr | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.br | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.bl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | margin.top | 0.0 | 12 | 12.0 | attr |

实现有原型无（类型.类 → 数）：TextBlock.-×11, Border.-×17, ContentControl.pill warn×1, ListBoxItem.-×5, Thumb.-×1

- 豁免 `div.fly-node > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / flyout-hist

映射 38 条；超差 114；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 25 个；豁免 6 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.fly-head > span.app-logo | font.color | #0B2536 | #FFFFFF |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.w | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | explicit.h | 6.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 22.5 | -4.5 | box |
| div.fly-head > span.pill.pill-ok > span | font.lineHeight | 11.0 | None |  | attr |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 22.5 | -2.0 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 15 | 4 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-node | pad.top | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.right | 12.0 | 10 | -2.0 | attr |
| div.fly-node | pad.bottom | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.left | 12.0 | 10 | -2.0 | attr |
| div.fly-node | box.h | 57 | 62 | 5 | box |
| div.fly-node > span.dot.dot-ok | explicit.w | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | explicit.h | 8.0 | None |  | attr |
| div.fly-node > span.dot.dot-ok | box.x | 30 | 34 | 4 | box |
| div.fly-node > span.dot.dot-ok | box.y | 79.5 | 82 | 2.5 | box |
| div.fly-node > div.meta > b | box.x | 48 | 52 | 4 | box |
| div.fly-node > div.meta > b | box.y | 66 | 68 | 2 | box |
| div.fly-node > div.meta > b | box.w | 176 | 53 | -123 | box |
| div.fly-node > div.meta > span.sub | box.x | 48 | 52 | 4 | box |
| div.fly-node > div.meta > span.sub | box.y | 86 | 88 | 2 | box |
| div.fly-node > div.meta > span.sub | box.w | 176 | 53 | -123 | box |
| div.fly-node > button.btn-link | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.br | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.fly-node > button.btn-link | box.x | 294 | 278 | -16 | box |
| div.fly-node > button.btn-link | box.y | 70.5 | 73 | 2.5 | box |
| div.fly-node > button.btn-link | box.w | 36 | 54 | 18 | box |
| div.fly-rates > div.line.down > span.arr | margin.top | 0.0 | 4 | 4.0 | attr |
| div.fly-rates > div.line.down > span.arr | box.y | 130 | 133 | 3 | box |
| div.fly-rates > div.line.down > span.arr | box.h | 20 | 18 | -2 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.y | 124 | 129 | 5 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.w | 38 | 24 | -14 | box |
| div.fly-rates > div.line.down > span.rate-down-v | box.h | 27 | 23 | -4 | box |
| div.fly-rates > div.line.down > span.rate-down-v | text | 12.8 | 1.5 |  | text |
| div.fly-rates > div.line.down > span.unit | margin.top | 0.0 | 8 | 8.0 | attr |
| div.fly-rates > div.line.down > span.unit | box.x | 74 | 61 | -13 | box |
| div.fly-rates > div.line.down > span.unit | box.y | 134 | 137 | 3 | box |
| div.fly-rates > div.line.down > span.unit | box.h | 15 | 13 | -2 | box |
| div.fly-rates > div.line.up > span.arr | margin.top | 0.0 | 4 | 4.0 | attr |
| div.fly-rates > div.line.up > span.arr | box.h | 20 | 18 | -2 | box |
| div.fly-rates > div.line.up > span.rate-up-v | box.w | 27 | 12 | -15 | box |
| div.fly-rates > div.line.up > span.rate-up-v | box.h | 27 | 23 | -4 | box |
| div.fly-rates > div.line.up > span.rate-up-v | text | 2.0 | 0 |  | text |
| div.fly-rates > div.line.up > span.unit | margin.top | 0.0 | 8 | 8.0 | attr |
| div.fly-rates > div.line.up > span.unit | box.x | 63 | 49 | -14 | box |
| div.fly-rates > div.line.up > span.unit | box.w | 26.5 | 16 | -10.5 | box |
| div.fly-rates > div.line.up > span.unit | box.h | 15 | 13 | -2 | box |
| div.fly-rates > div.line.up > span.unit | text | MB/s | B/s |  | text |
| svg > path[1] | box.x | 20 | 17 | -3 | box |
| svg > path[1] | box.y | 200 | 189 | -11 | box |
| svg > path[1] | box.w | 320 | 326 | 6 | box |
| svg > path[1] | box.h | 37 | 46 | 9 | box |
| svg > path[2] | box.x | 20 | 17 | -3 | box |
| svg > path[2] | box.y | 200 | 189 | -11 | box |
| svg > path[2] | box.w | 320 | 326 | 6 | box |
| svg > path[2] | box.h | 8 | 46 | 38 | box |
| div.fly-tabrow > div.fly-tabs | box.y | 250 | 247 | -3 | box |
| div.fly-tabrow > div.fly-tabs | box.w | 256 | 118 | -138 | box |
| div.fly-tabrow > div.fly-tabs > button | border.top | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.right | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.bottom | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | border.left | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button | pad.right | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button | pad.left | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button | box.y | 254 | 251 | -3 | box |
| div.fly-tabrow > div.fly-tabs > button | box.w | 123 | 54 | -69 | box |
| div.fly-tabrow > div.fly-tabs > button.on | border.top | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.right | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | border.left | 0 | 1 | 1 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | pad.right | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | pad.left | 0.0 | 14 | 14.0 | attr |
| div.fly-tabrow > div.fly-tabs > button.on | box.x | 146 | 77 | -69 | box |
| div.fly-tabrow > div.fly-tabs > button.on | box.y | 254 | 251 | -3 | box |
| div.fly-tabrow > div.fly-tabs > button.on | box.w | 123 | 54 | -69 | box |
| div.fly-tabrow > div.fly-tabs > button.on | state | selected | checked |  | state |
| div.fly-tabrow > button.fly-speed | border.top.color | #4CC2FF4C | #4CC2FF29 |  | attr |
| div.fly-tabrow > button.fly-speed | border.right.color | #4CC2FF4C | #4CC2FF29 |  | attr |
| div.fly-tabrow > button.fly-speed | border.bottom.color | #4CC2FF4C | #4CC2FF29 |  | attr |
| div.fly-tabrow > button.fly-speed | border.left.color | #4CC2FF4C | #4CC2FF29 |  | attr |
| div.fly-tabrow > button.fly-speed | box.y | 254 | 251 | -3 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > b | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > b | box.y | 305 | 411 | 106 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > b | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > span | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > span | box.y | 324 | 484 | 160 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > div.txt > span | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > time | box.x | 297 | 307 | 10 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[1] > time | box.y | 305 | 519 | 214 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > b | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > b | box.y | 357 | 465 | 108 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > b | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > span | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > span | box.y | 376 | 322 | -54 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[2] > div.txt > span | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > span | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > span | box.y | 428 | 430 | 2 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > span | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | font.size | 11.0 | 12 | 1.0 | attr |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | font.weight | 400 | 600 | 200 | attr |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | box.x | 50 | 44 | -6 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | box.y | 480 | 519 | 39 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | box.w | 238 | 255 | 17 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | box.h | 15 | 17 | 2 | box |
| div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > span | text | 测速优选 | 测速优选 · 香港 aw2 |  | text |
| button.btn.btn-accent.fly-open-btn | radius.tl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.tr | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.br | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.bl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | margin.top | 0.0 | 12 | 12.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×10, TextBlock.-×7, ContentControl.pill warn×1, TextBlock.sub×6, Thumb.-×1

- 豁免 `div.fly-node > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[2] > time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[3] > time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.hist-item[4] > time`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-tray

映射 20 条；超差 65；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 35 个；豁免 14 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 169 | -47 | box |
| div.ctx-head > span.dot.dot-ok | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-head > span.dot.dot-ok | explicit.w | 7.0 | None |  | attr |
| div.ctx-head > span.dot.dot-ok | explicit.h | 7.0 | None |  | attr |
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
| div.ctx-sep[3] | state | - | disabled |  | state |
| div.ctx-sep[4] | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.ctx-sep[4] | font.family | segoe ui variable text | inter |  | attr |
| div.ctx-sep[4] | font.color | #FFFFFF | #C8C8C8 |  | attr |
| div.ctx-sep[4] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[4] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[4] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[4] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.ctx-sep[4] | margin.top | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[4] | pad.right | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[4] | margin.right | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[4] | margin.bottom | 4.0 | 0 | -4.0 | attr |
| div.ctx-sep[4] | pad.left | 0.0 | 12 | 12.0 | attr |
| div.ctx-sep[4] | margin.left | 8.0 | 0 | -8.0 | attr |
| div.ctx-sep[4] | explicit.h | 1.0 | None |  | attr |
| div.ctx-sep[4] | state | - | disabled |  | state |

实现有原型无（类型.类 → 数）：Border.-×5, MenuItem.ctxhead×1, AccessText.-×13, MenuItem.-×10, Separator.-×4, MenuItem.hassubmenu×2

- 豁免 `div.ctx-head`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[4] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[5] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[6] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[7] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[8] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[9] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[10] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[10] > span.kbd`：TL-09 BOSS 定值：托盘统一不带快捷键提示（设置项 InputGesture 去除）
- 豁免 `button.ctx-item[11] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[12] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-tray-tun

映射 7 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 10 个；豁免 6 条

实现有原型无（类型.类 → 数）：MenuItem.-×4, AccessText.-×5, MenuItem.mips-gate×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[4] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[5] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[5] > span.kbd`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-tray-copy

映射 4 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 6 个；豁免 3 条

实现有原型无（类型.类 → 数）：MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-node

映射 6 条；超差 8；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 6 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 173 | -43 | box |
|  | box.h | 127 | 82 | -45 | box |
| button.ctx-item[2] > span.kbd | font.family | segoe ui variable text | inter |  | attr |
| button.ctx-item[2] > span.kbd | pad.left | 18.0 | 0 | -18.0 | attr |
| button.ctx-item[2] > span.kbd | box.x | 149.5 | 156 | 6.5 | box |
| button.ctx-item[2] > span.kbd | box.y | 51.5 | 15.5 | -36.0 | box |
| button.ctx-item[2] > span.kbd | box.w | 49.5 | 0 | -49.5 | box |
| button.ctx-item[2] > span.kbd | text | Ctrl+C |  |  | text |

实现有原型无（类型.类 → 数）：Border.-×1, MenuItem.-×2, AccessText.-×2, TextBlock.-×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.ctx-sep`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item.disabled > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-sub

映射 6 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 9 个；豁免 5 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 175 | -41 | box |
|  | box.h | 163 | 127 | -36 | box |

实现有原型无（类型.类 → 数）：Border.-×2, MenuItem.-×2, AccessText.-×3, Separator.-×1, MenuItem.danger×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.ctx-sep`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item.danger > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-conn

映射 4 条；超差 1；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 7 个；豁免 3 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 160 | -56 | box |

实现有原型无（类型.类 → 数）：Border.-×1, MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-log

映射 3 条；超差 1；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 5 个；豁免 2 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 160 | -56 | box |

实现有原型无（类型.类 → 数）：Border.-×1, MenuItem.-×2, AccessText.-×2

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-copycmd

映射 4 条；超差 1；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 7 个；豁免 3 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 160 | -56 | box |

实现有原型无（类型.类 → 数）：Border.-×1, MenuItem.-×3, AccessText.-×3

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-machine

映射 5 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 7 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 160 | -56 | box |
|  | box.h | 127 | 91 | -36 | box |

实现有原型无（类型.类 → 数）：Border.-×2, MenuItem.-×2, AccessText.-×2, Separator.-×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.ctx-sep`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-app

映射 4 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 9 个；豁免 3 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 162 | -54 | box |
|  | box.h | 118 | 127 | 9 | box |

实现有原型无（类型.类 → 数）：Border.-×2, MenuItem.-×3, AccessText.-×3, Separator.-×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / modal-about

映射 12 条；超差 3；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 11 个；豁免 6 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 746 | 438 | -308 | box |
|  | box.h | 483 | 230 | -253 | box |
| div.modal > div.modal-head > b | margin.left | 0.0 | 9 | 9.0 | attr |

实现有原型无（类型.类 → 数）：Border.modal-head×1, Border.-×4, TextBlock.sub×1, TextBox.field×1, TextPresenter.-×1, Border.modal-foot×1, TextBlock.-×2

- 豁免 `div.modal`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal > div.modal-head`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal > div.modal-head > span.app-logo`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal > div.modal-body > div.about-ver > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal > div.modal-body > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal > div.modal-foot`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / modal-merge

映射 10 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 13 个；豁免 6 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 746 | 560 | -186 | box |
|  | box.h | 483 | 366 | -117 | box |

实现有原型无（类型.类 → 数）：Border.modal-head×1, TextBlock.-×4, Border.modal-foot×1, Border.-×4, TextBox.code-area×1, TextPresenter.-×1, TextBlock.sub×1

- 豁免 `div.modal.wide`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal.wide > div.modal-head`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal.wide > div.modal-head > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal.wide > div.modal-body > textarea.code-area`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal.wide > div.modal-body > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.modal.wide > div.modal-foot`：实现无对应元素（结构差异/未取证），收尾映射登记


## 静态检查（§13.6①：横向 StackPanel 裸 Panel / Geo 路径当文字）

通过（0 违规）

## 系统性偏差组（面×原型路径×维度，≥3 实例且 ≥80% 同向偏离 ≥1；§14.3 E8）

无

## 总计：超差 3868；未覆盖 0；原型孤儿 1；实现孤儿 5528