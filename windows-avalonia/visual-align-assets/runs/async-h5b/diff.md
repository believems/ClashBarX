# 视觉比对差异表（两层：属性级对入库基线 / 盒级对 Windows 现场取数）

## 主题 light

自检（现场取数 vs 入库基线属性值）：不一致元素 0 个（一致）

### light / titlebar

映射 8 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 5 个；豁免 1 条

实现有原型无（类型.类 → 数）：Border.-×2, Button.machine-btn×1, TextBlock.-×2

- 豁免 `span.pill.pill-accent > span`：实现无对应元素（结构差异/未取证），收尾映射登记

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

映射 84 条；超差 278；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）15 组 113 个；豁免 21 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 611 | 882 | 271 | box |
|  | state | selected | - |  | state |
| div.proxy-toolbar > span.page-title | box.y | 160 | 111.5 | -48.5 | box |
| div.proxy-toolbar > div.seg | box.y | 153 | 105 | -48 | box |
| div.proxy-toolbar > div.seg | box.w | 168 | 174 | 6 | box |
| div.proxy-toolbar > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | box.y | 157 | 109 | -48 | box |
| div.proxy-toolbar > div.seg > button.on | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > div.seg > button.on | state | selected | checked |  | state |
| div.proxy-toolbar > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | box.x | 121 | 123 | 2 | box |
| div.proxy-toolbar > div.seg > button[1] | box.y | 157 | 109 | -48 | box |
| div.proxy-toolbar > div.seg > button[1] | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > div.seg > button[2] | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | box.x | 175 | 179 | 4 | box |
| div.proxy-toolbar > div.seg > button[2] | box.y | 157 | 109 | -48 | box |
| div.proxy-toolbar > div.seg > button[2] | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.x | 683.5 | 708 | 24.5 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.y | 162 | 114 | -48 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | state | checked | - |  | state |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.x | 721.5 | 746 | 24.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.y | 162.5 | 114 | -48.5 | box |
| div.proxy-toolbar > select.field | explicit.w | 92.0 | None |  | attr |
| div.proxy-toolbar > select.field | explicit.h | 26.0 | None |  | attr |
| div.proxy-toolbar > select.field | box.x | 757 | 776 | 19 | box |
| div.proxy-toolbar > select.field | box.y | 157 | 109 | -48 | box |
| div.proxy-toolbar > select.field | text |  | mixed |  | text |
| div.zone[1] > div.zone-head > span.zone-title | box.y | 207.5 | 159 | -48.5 | box |
| div.zone[1] > div.zone-head > button.btn.btn-sm | box.x | 761 | 771 | 10 | box |
| div.zone[1] > div.zone-head > button.btn.btn-sm | box.y | 203 | 155 | -48 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.y | 237 | 189 | -48 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.w | 828 | 838 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.h | 130 | 132 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 | box.y | 253 | 213.5 | -39.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 | box.w | 536 | 50 | -486 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.y | 253.5 | 278.5 | 25.0 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.h | 15 | 17 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | radius.tl | 2.0 | 0 | -2.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | radius.tr | 2.0 | 0 | -2.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | radius.br | 2.0 | 0 | -2.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | radius.bl | 2.0 | 0 | -2.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | explicit.h | 4.0 | None |  | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | box.x | 586 | 548 | -38 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | box.y | 258.5 | 344 | 85.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | box.w | 170 | 107 | -63 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | radius.tl | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | radius.tr | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | radius.br | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | radius.bl | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | border.top | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | border.right | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | border.bottom | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | border.left | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | box.x | 586 | 548 | -38 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | box.y | 258.5 | 344 | 85.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | box.w | 105.5 | 32 | -73.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | box.h | 4 | 16 | 12 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top.color | #E5E5E5 | - |  | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | box.y | 302 | 255 | -47 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | box.w | 826 | 836 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | radius.tl | 2.0 | 6 | 4.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | radius.tr | 2.0 | 6 | 4.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | radius.br | 2.0 | 6 | 4.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | radius.bl | 2.0 | 6 | 4.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | margin.left | 0.0 | 2 | 2.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | explicit.h | 4.0 | 10 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | box.x | 586 | 551 | -35 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | box.y | 323 | 347 | 24 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | box.w | 170 | 10 | -160 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | radius.tl | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | radius.tr | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | radius.br | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | radius.bl | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | border.top | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | border.right | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | border.bottom | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | border.left | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | box.x | 586 | 665 | 79 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | box.y | 323 | 344 | 21 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | box.w | 154.5 | 32 | -122.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | box.h | 4 | 16 | 12 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.x | 51 | 53 | 2 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.y | 387.5 | 343 | -44.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.x | 370 | 409 | 39 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.w | 84 | 46 | -38 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.x | 462 | 503 | 41 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.w | 72.5 | 35 | -37.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.x | 462 | 465 | 3 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.x | 542.5 | 586 | 43.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.w | 107 | 69 | -38 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.x | 542.5 | 548 | 5.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.x | 657.5 | 703 | 45.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.w | 95.5 | 58 | -37.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.x | 657.5 | 665 | 7.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.x | 761 | 771 | 10 | box |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.y | 383 | 339 | -44 | box |
| div.zone[2] > div.zone-body > div.card.group-card | radius.tl | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | radius.tr | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | radius.br | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | radius.bl | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.top.color | #E5E5E5 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.right.color | #E5E5E5 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.bottom.color | #E5E5E5 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.left.color | #E5E5E5 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card | box.y | 417 | 420 | 3 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.w | 828 | 836 | 8 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.h | 214 | 200 | -14 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | radius.br | 0.0 | 6 | 6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | border.bottom.color | #E5E5E5 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | pad.right | 12.0 | 0 | -12.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | pad.left | 12.0 | 0 | -12.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | explicit.h | 44.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | box.y | 418 | 420 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | box.w | 826 | 836 | 10 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | box.x | 65 | 80 | 15 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | box.y | 431.5 | 389 | -42.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | box.w | 42 | 25 | -17 | box |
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
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.x | 116 | 165 | 49 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.y | 430.5 | 390 | -40.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.w | 62.5 | 45 | -17.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > button.btn.btn-sm.g-test | box.x | 779.5 | 789 | 9.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > button.btn.btn-sm.g-test | box.y | 426.5 | 384.5 | -42.0 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.x | 26 | 22 | -4 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.y | 466 | 460 | -6 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.w | 818 | 836 | 18 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | box.x | 38 | 52.5 | 14.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | box.y | 478 | 433 | -45 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.x | 100 | 94 | -6 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.y | 478 | 431.5 | -46.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.w | 598 | 673 | 75 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | box.x | 770 | 819 | 49 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | box.y | 488 | 473.5 | -14.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | box.x | 775 | 819 | 44 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | box.y | 486 | 473.5 | -12.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | box.x | 780 | 828 | 48 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | box.y | 484 | 473 | -11 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | box.x | 785 | 822 | 37 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | box.y | 482 | 467 | -15 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[5] | box.x | 790 | 819 | 29 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[5] | box.y | 480 | 513.5 | 33.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[5] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | box.x | 38 | 53 | 15 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | box.y | 518 | 473 | -45 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | box.w | 62 | 36 | -26 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.x | 110 | 107 | -3 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.y | 518 | 471.5 | -46.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.w | 547 | 570 | 23 | box |

实现有原型无（类型.类 → 数）：Button.sm×6, Border.-×34, TextBlock.-×32, TextBlock.sub×4, Border.rowdiv×2, TextBox.-×1, Border.card×6, Border.group-head×8, Border.cur-tag×1, ContentControl.pill accent×8, ListBoxItem.-×4, Border.node-row current×1, ContentControl.pill type-badge×3, ContentControl.pill type-badge fb-badge×1, TextBlock.node-name×2

- 豁免 `div.proxy-toolbar > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > span.quota`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.pill.pill-warn`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > span.quota`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.lat.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[2]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.pill.type-badge.fb-badge`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.sub.empty-note`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / page-rules

映射 75 条；超差 323；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）12 组 1248 个；豁免 36 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 854 | 6484 | 5630 | box |
|  | state | selected | - |  | state |
| div.rule-stats > span.page-title | box.y | 156 | 107.5 | -48.5 | box |
| div.rule-stats > span.chip-stat[1] | box.y | 153 | 105 | -48 | box |
| div.rule-stats > span.chip-stat[1] > span | box.y | 160.5 | 110 | -50.5 | box |
| div.rule-stats > span.chip-stat[1] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] | box.y | 153 | 105 | -48 | box |
| div.rule-stats > span.chip-stat[2] > b | box.y | 160 | 109.5 | -50.5 | box |
| div.rule-stats > span.chip-stat[2] > b | box.h | 12.5 | 17 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] > span | box.y | 160.5 | 110 | -50.5 | box |
| div.rule-stats > span.chip-stat[2] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > label.mini-ctl | box.x | 226.5 | 765 | 538.5 | box |
| div.rule-stats > label.mini-ctl | box.y | 158 | 110 | -48 | box |
| div.rule-stats > label.mini-ctl | box.w | 95.5 | 58 | -37.5 | box |
| div.action-row > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[1] | box.y | 195 | 147 | -48 | box |
| div.action-row > select.field[1] | text |  | 全部类型 |  | text |
| div.action-row > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[2] | box.y | 195 | 147 | -48 | box |
| div.action-row > select.field[2] | text |  | 全部策略 |  | text |
| div.action-row > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row > span.search-wrap > input.field | box.y | 195 | 147 | -48 | box |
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
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.top.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.right.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.bottom.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.left.color | #0067C029 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #61616129 | - |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |

实现有原型无（类型.类 → 数）：TextBlock.chip-num×1, Border.-×322, TextBlock.-×298, ContentControl.pill×1, Border.card×1, TextBlock.sub×157, ContentControl.pill ok×40, ContentControl.pill type-badge×157, TextBlock.mono×153, ContentControl.pill accent×114, ContentControl.pill danger×3, Border.card pad×1

- 豁免 `div.rule-stats > span.chip-stat[1] > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.rule-stats > label.mini-ctl > button.switch.mini`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.action-row > span.pill.pill-muted`：实现无对应元素（结构差异/未取证），收尾映射登记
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
- 豁免 `div.card.card-pad.ov-card > div.mini-row[1] > button.switch`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button.on`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button.on > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[1] > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[2]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[2] > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > textarea.code-area`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > span.sub`：TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > button.btn.btn-sm[1]`：TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > button.btn.btn-accent.btn-sm`：TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > button.btn.btn-sm[2]`：TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > button.btn.btn-sm[3]`：TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐

### light / page-conn

映射 53 条；超差 73；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 48 个；豁免 34 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 746 | 666 | -80 | box |
|  | state | selected | - |  | state |
| div.action-row[1] > span.page-title | box.y | 160 | 111.5 | -48.5 | box |
| div.action-row[1] > div.seg | box.x | 61 | 63 | 2 | box |
| div.action-row[1] > div.seg | box.y | 153 | 105 | -48 | box |
| div.action-row[1] > div.seg | box.w | 162 | 166 | 4 | box |
| div.action-row[1] > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | box.x | 65 | 67 | 2 | box |
| div.action-row[1] > div.seg > button.on | box.y | 157 | 109 | -48 | box |
| div.action-row[1] > div.seg > button.on | box.w | 76 | 78 | 2 | box |
| div.action-row[1] > div.seg > button.on | state | selected | checked |  | state |
| div.action-row[1] > div.seg > button | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | box.x | 143 | 147 | 4 | box |
| div.action-row[1] > div.seg > button | box.y | 157 | 109 | -48 | box |
| div.action-row[1] > div.seg > button | box.w | 76 | 78 | 2 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.top.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.right.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.bottom.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.left.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.x | 761 | 771 | 10 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.y | 157 | 109 | -48 | box |
| div.action-row[2] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > span.search-wrap > input.field | box.y | 203 | 155 | -48 | box |
| div.action-row[2] > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | box.y | 203 | 155 | -48 | box |
| div.action-row[2] > select.field[1] | text |  | 全部类型 |  | text |
| div.action-row[2] > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[2] | box.y | 203 | 155 | -48 | box |
| div.action-row[2] > select.field[2] | text |  | 默认排序 |  | text |
| div.action-row[2] > label.mini-ctl | box.x | 491 | 529 | 38 | box |
| div.action-row[2] > label.mini-ctl | box.y | 210 | 162 | -48 | box |
| div.action-row[2] > label.mini-ctl | box.w | 61 | 23 | -38 | box |
| div.action-row[2] > label.mini-ctl > button.switch.mini | box.y | 210 | 162 | -48 | box |
| div.card[1] | pad.top | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.bottom | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.left | 4.0 | 0 | -4.0 | attr |
| div.card[1] | box.y | 249 | 197 | -52 | box |
| div.card[1] | box.w | 828 | 838 | 10 | box |
| div.card[1] | box.h | 650 | 530 | -120 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.y | 261 | 270 | 9 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.w | 89 | 65 | -24 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | text | github.com:443 | github.com |  | text |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 135 | 116 | -19 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 260 | 271.5 | 11.5 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.y | 325 | 402 | 77 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.w | 111 | 87 | -24 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | text | api.openai.com:443 | api.openai.com |  | text |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 157.5 | 138 | -19.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 388 | 403.5 | 15.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 173 | 207 | 34 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 644 | 667.5 | 23.5 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 161.5 | 227 | 65.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 708 | 601.5 | -106.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 177 | 116 | -61 | box |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 836 | 469.5 | -366.5 | box |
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

映射 92 条；超差 263；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）8 组 948 个；豁免 30 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 563 | 3886 | 3323 | box |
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
| div.infobar | box.y | 153 | 147 | -6 | box |
| div.infobar | box.w | 828 | 838 | 10 | box |
| div.infobar | box.h | 46 | 30 | -16 | box |
| div.action-row[1] > span.page-title | box.y | 222 | 111.5 | -110.5 | box |
| div.action-row[1] > div.seg[1] | box.y | 215 | 105 | -110 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | box.y | 219 | 109 | -110 | box |
| div.action-row[1] > div.seg[1] > button.on[2] | box.y | 219 | 109 | -110 | box |
| div.action-row[1] > div.seg[2] | box.x | 237.5 | 239 | 1.5 | box |
| div.action-row[1] > div.seg[2] | box.y | 215 | 105 | -110 | box |
| div.action-row[1] > div.seg[2] | box.w | 214.5 | 223 | 8.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | box.x | 241.5 | 243 | 1.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.y | 219 | 109 | -110 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.w | 55 | 58 | 3 | box |
| div.action-row[1] > div.seg[2] > button[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | box.x | 298.5 | 303 | 4.5 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.y | 219 | 109 | -110 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.w | 83 | 86 | 3 | box |
| div.action-row[1] > div.seg[2] > button[3] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | box.x | 383.5 | 391 | 7.5 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.y | 219 | 109 | -110 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.w | 64.5 | 67 | 2.5 | box |
| div.action-row[1] > span.search-wrap > input.field | box.x | 462.5 | 472 | 9.5 | box |
| div.action-row[1] > span.search-wrap > input.field | box.y | 217 | 107 | -110 | box |
| div.action-row[2] > span.sub | box.y | 272.5 | 154 | -118.5 | box |
| div.action-row[2] > select.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field | box.y | 265 | 147 | -118 | box |
| div.action-row[2] > select.field | text |  | info |  | text |
| div.action-row[2] > button.btn.btn-sm[1] | box.x | 686 | 696 | 10 | box |
| div.action-row[2] > button.btn.btn-sm[1] | box.y | 267 | 149 | -118 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.x | 784 | 794 | 10 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.y | 267 | 149 | -118 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | explicit.w | 72.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.x | 22 | 34 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.y | 312 | 202 | -110 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | explicit.w | 96.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.x | 94 | 106 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.y | 312 | 202 | -110 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | explicit.w | 88.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.y | 312 | 202 | -110 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.x | 278 | 290 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.y | 312 | 202 | -110 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.w | 570 | 556 | -14 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.y | 343.5 | 358.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | text |  | 10:08:20 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.y | 350 | 358.5 | 8.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.y | 343.5 | 356.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.y | 350 | 451.5 | 101.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.y | 374.5 | 389.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | text |  | 10:08:20 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.y | 381 | 389.5 | 8.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.y | 374.5 | 387.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.y | 381 | 451.5 | 70.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.y | 405.5 | 420.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | text |  | 10:08:20 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.y | 412 | 420.5 | 8.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.y | 405.5 | 418.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.y | 412 | 451.5 | 39.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.y | 436.5 | 451.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | text |  | 10:08:20 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.x | 106 | 157 | 51 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.y | 443 | 114 | -329 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.w | 64 | 53 | -11 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.y | 436.5 | 449.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.w | 88 | 42 | -46 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.y | 443 | 451.5 | 8.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.y | 467.5 | 482.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | text |  | 10:08:19 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.y | 467.5 | 480.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.y | 474 | 451.5 | -22.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.y | 498.5 | 513.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | text |  | 10:08:18 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.y | 498.5 | 511.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.y | 505 | 451.5 | -53.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.y | 529.5 | 544.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | text |  | 10:08:18 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.y | 536 | 544.5 | 8.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] | box.y | 529.5 | 542.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] > span.pill.pill-muted.src-b | box.y | 536 | 451.5 | -84.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |

实现有原型无（类型.类 → 数）：Border.-×240, TextBlock.-×237, ContentControl.pill×105, Border.card×1, TextBlock.mono sub×109, ContentControl.pill accent×119, ContentControl.pill warn×17, TextBlock.mono log-msg×120

- 豁免 `div.infobar > span.grow`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.action-row[1] > span.pill.pill-muted`：实现无对应元素（结构差异/未取证），收尾映射登记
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
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] > span.pill.pill-muted.src-b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] > span.pill.pill-muted.src-b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[8] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[8] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[9] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[9] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[10] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[10] > td[1] > span.pill.pill-muted.src-b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[10] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[11] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[11] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[12] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[12] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / page-net

映射 77 条；超差 123；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）10 组 101 个；豁免 34 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.x | 21 | 23 | 2 | box |
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 830 | 2 | box |
|  | box.h | 1179 | 1135 | -44 | box |
|  | state | selected | - |  | state |
| span.page-title | box.x | 21 | 23 | 2 | box |
| span.page-title | box.y | 153 | 105 | -48 | box |
| span.page-title | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[1] | box.y | 189 | 142 | -47 | box |
| div.card.card-pad.net-card[1] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.h | 159 | 147 | -12 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | text |  | 17891 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | text |  | 17892 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | text |  | 17890 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field | text |  | 0 |  | text |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.y | 297 | 253.5 | -43.5 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.w | 744 | 88 | -656 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.y | 304 | 322 | 18 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[2] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[2] | box.y | 364 | 305 | -59 | box |
| div.card.card-pad.net-card[2] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[2] | box.h | 273 | 252 | -21 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.x | 38 | 66 | 28 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.y | 382.5 | 322 | -60.5 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.w | 744 | 52 | -692 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.h | 17 | 20 | 3 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.x | 792 | 803 | 11 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.y | 381 | 394 | 13 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.y | 440 | 433 | -7 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | box.x | 438 | 449 | 11 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | box.y | 440 | 433 | -7 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.y | 476 | 469 | -7 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | box.x | 438 | 449 | 11 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | box.y | 476 | 469 | -7 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.y | 512 | 469 | -43 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | box.x | 438 | 449 | 11 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | box.y | 512 | 469 | -43 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.y | 548 | 469 | -79 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | box.x | 438 | 449 | 11 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | box.y | 548 | 469 | -79 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[2] > div.mini-row[2] > input.field | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > input.field | box.y | 590 | 744 | 154 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > input.field | box.w | 586 | 624 | 38 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[2] | box.x | 709 | 715 | 6 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[2] | box.y | 592 | 512 | -80 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-accent.btn-sm | box.x | 787 | 791 | 4 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-accent.btn-sm | box.y | 592 | 512 | -80 | box |
| div.card.card-pad.net-card[3] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[3] | box.y | 653 | 573 | -80 | box |
| div.card.card-pad.net-card[3] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[3] | box.h | 120 | 108 | -12 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | box.y | 670 | 590 | -80 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[3] > div.guard-status > span.dot.dot-ok | box.x | 38 | 103 | 65 | box |
| div.card.card-pad.net-card[3] > div.guard-status > span.dot.dot-ok | box.y | 706 | 716 | 10 | box |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | box.x | 38 | 740 | 702 | box |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | box.y | 730 | 624 | -106 | box |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | state | - | disabled |  | state |
| div.card.card-pad.net-card[4] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[4] | box.y | 789 | 697 | -92 | box |
| div.card.card-pad.net-card[4] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[4] | box.h | 266 | 221 | -45 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | box.x | 666 | 672 | 6 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | box.y | 837 | 746 | -91 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | state | - | disabled |  | state |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[2] | box.x | 721 | 725 | 4 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[2] | box.y | 837 | 746 | -91 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.right | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.left | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | explicit.h | 48.0 | None |  | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | box.x | 30 | 40 | 10 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | box.y | 877 | 863 | -14 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | box.w | 810 | 796 | -14 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | state | selected | - |  | state |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[1] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[1] | box.y | 985 | 863 | -122 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[2] | box.y | 985 | 863 | -122 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[3] | box.x | 171 | 169 | -2 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[3] | box.y | 985 | 863 | -122 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.top.color | #D9A49F | #C42B1C29 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.right.color | #D9A49F | #C42B1C29 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.bottom.color | #D9A49F | #C42B1C29 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.left.color | #D9A49F | #C42B1C29 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | box.x | 787 | 791 | 4 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | box.y | 985 | 863 | -122 | box |
| div.card.card-pad.net-card[5] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[5] | box.y | 1071 | 934 | -137 | box |
| div.card.card-pad.net-card[5] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.dot.dot-ok | box.x | 42 | 40 | -2 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.dot.dot-ok | box.y | 1133 | 1153 | 20 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.dot.dot-ok | box.x | 42 | 51 | 9 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.dot.dot-ok | box.y | 1173 | 1158 | -15 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.dot.dot-danger | box.x | 42 | 40 | -2 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.dot.dot-danger | box.y | 1213 | 1153 | -60 | box |
| div.card.card-pad.net-card[5] > div.mini-row > button.btn.btn-sm | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[5] > div.mini-row > button.btn.btn-sm | box.y | 1289 | 1153 | -136 | box |

实现有原型无（类型.类 → 数）：TextBlock.card-title×4, TextBlock.-×25, Border.-×26, TextPresenter.-×14, TextBlock.sub×11, TextBox.-×3, Border.bypass-box×8, TextBox.mono bypass-input×8, Button.sm×1, ListBoxItem.-×1

- 豁免 `div.card.card-pad.net-card[1] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub`：TL-104 BOSS 定值：允许局域网 inline 解释删除，改 ⓘ infohint+换行 tooltip
- 豁免 `div.card.card-pad.net-card[2] > span.sub`：TL-107/TL-104 BOSS 定值：系统代理「绕过列表」inline 标签删除（解释已在 ⓘ tooltip）
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.mini-row[1] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.mini-row[2] > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.mini-row[1] > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / page-settings

映射 106 条；超差 294；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 84 个；豁免 26 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.x | 21 | 23 | 2 | box |
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 830 | 2 | box |
|  | box.h | 1750 | 1861 | 111 | box |
|  | state | selected | - |  | state |
| span.page-title | box.x | 21 | 23 | 2 | box |
| span.page-title | box.y | 153 | 105 | -48 | box |
| span.page-title | box.w | 828 | 830 | 2 | box |
| div.settings-group[1] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[1] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[1] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[1] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[1] > span.group-label | box.y | 189 | 146 | -43 | box |
| div.settings-group[1] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[1] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[1] > div.card.scard | box.y | 214 | 174 | -40 | box |
| div.settings-group[1] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[1] > div.card.scard | box.h | 386 | 326 | -60 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.y | 215 | 240 | 25 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.y | 229.5 | 189.5 | -40.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.w | 714 | 188 | -526 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.y | 236.5 | 262 | 25.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.y | 279 | 305 | 26 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.y | 293.5 | 254.5 | -39.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.w | 714 | 518 | -196 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.y | 300.5 | 327 | 26.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.y | 343 | 370 | 27 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.y | 357.5 | 319.5 | -38.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.w | 714 | 519 | -195 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.y | 364.5 | 392 | 27.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.y | 407 | 435 | 28 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.y | 421.5 | 384.5 | -37.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.w | 714 | 230 | -484 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.y | 440.5 | 403.5 | -37.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.w | 714 | 230 | -484 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.y | 471 | 549 | 78 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.y | 485.5 | 449.5 | -36.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.w | 624 | 161 | -463 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.y | 504.5 | 468.5 | -36.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.w | 624 | 161 | -463 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.w | 130.0 | 150 | 20.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.h | 30.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.x | 702 | 686 | -16 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.y | 487.5 | 452 | -35.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | text |  | 简体中文 |  | text |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.y | 550 | 1412.5 | 862.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.w | 580 | 172 | -408 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.y | 569 | 1431.5 | 862.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.w | 580 | 172 | -408 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.x | 764 | 768 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.y | 554 | 1417 | 863 | box |
| div.settings-group[2] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[2] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[2] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[2] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[2] > span.group-label | box.y | 616 | 520 | -96 | box |
| div.settings-group[2] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[2] > div.card.scard | radius.tl | 8.0 | 0 | -8.0 | attr |
| div.settings-group[2] > div.card.scard | radius.tr | 8.0 | 0 | -8.0 | attr |
| div.settings-group[2] > div.card.scard | radius.br | 8.0 | 0 | -8.0 | attr |
| div.settings-group[2] > div.card.scard | radius.bl | 8.0 | 0 | -8.0 | attr |
| div.settings-group[2] > div.card.scard | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[2] > div.card.scard | border.top.color | #E5E5E5 | - |  | attr |
| div.settings-group[2] > div.card.scard | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[2] > div.card.scard | border.right.color | #E5E5E5 | - |  | attr |
| div.settings-group[2] > div.card.scard | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[2] > div.card.scard | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[2] > div.card.scard | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[2] > div.card.scard | border.left.color | #E5E5E5 | - |  | attr |
| div.settings-group[2] > div.card.scard | pad.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[2] > div.card.scard | pad.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[2] > div.card.scard | box.x | 21 | 24 | 3 | box |
| div.settings-group[2] > div.card.scard | box.y | 641 | 663 | 22 | box |
| div.settings-group[2] > div.card.scard | box.h | 66 | 64 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.y | 657 | 563.5 | -93.5 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.w | 562 | 215 | -347 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.y | 676 | 582.5 | -93.5 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.w | 562 | 215 | -347 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.x | 640 | 638 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.y | 657 | 564 | -93 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.w | 192 | 198 | 6 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.x | 644 | 642 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.y | 661 | 568 | -93 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | state | selected | checked |  | state |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.y | 661 | 568 | -93 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.x | 752 | 754 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.y | 661 | 568 | -93 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.w | 76 | 78 | 2 | box |
| div.settings-group[3] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[3] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[3] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[3] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[3] > span.group-label | box.y | 723 | 634 | -89 | box |
| div.settings-group[3] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[3] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[3] > div.card.scard | box.y | 748 | 662 | -86 | box |
| div.settings-group[3] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[3] > div.card.scard | box.h | 194 | 261 | 67 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[3] > div.card.scard > div.srow[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.y | 749 | 728 | -21 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > span | box.y | 782.5 | 696.5 | -86.0 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > span | box.w | 714 | 196 | -518 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | box.y | 770.5 | 750 | -20.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[3] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[3] > div.card.scard > div.srow[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.y | 813 | 793 | -20 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > span | box.y | 846.5 | 826.5 | -20.0 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > span | box.w | 714 | 219 | -495 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | box.y | 834.5 | 815 | -19.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | state | checked | - |  | state |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > b | box.y | 892 | 872.5 | -19.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > b | box.w | 624 | 127 | -497 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > span | box.y | 911 | 891.5 | -19.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > span | box.w | 624 | 127 | -497 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > select.field | explicit.w | 130.0 | 110 | -20.0 | attr |
| div.settings-group[3] > div.card.scard > div.srow[3] > select.field | explicit.h | 30.0 | None |  | attr |
| div.settings-group[3] > div.card.scard > div.srow[3] > select.field | box.x | 702 | 726 | 24 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > select.field | box.y | 894 | 875 | -19 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > select.field | text |  | info |  | text |
| div.settings-group[4] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[4] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[4] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[4] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[4] > span.group-label | box.y | 958 | 943 | -15 | box |
| div.settings-group[4] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[4] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[4] > div.card.scard | box.y | 983 | 971 | -12 | box |
| div.settings-group[4] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[4] > div.card.scard > div.srow[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.y | 984 | 972 | -12 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > b | box.y | 998.5 | 986.5 | -12.0 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > b | box.w | 659 | 345 | -314 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > span.adv-ctl > button.switch | box.x | 737 | 796 | 59 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > span.adv-ctl > button.switch | box.y | 1005.5 | 994 | -11.5 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > span.adv-ctl > button.switch | state | checked | - |  | state |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > b | box.y | 1063 | 1051.5 | -11.5 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > b | box.w | 709 | 172 | -537 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > span | box.y | 1082 | 1070.5 | -11.5 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > span | box.w | 709 | 172 | -537 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > button.btn.btn-sm | box.x | 787 | 791 | 4 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > button.btn.btn-sm | box.y | 1067 | 1056 | -11 | box |
| div.settings-group[5] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[5] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[5] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[5] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[5] > span.group-label | box.y | 1129 | 1122 | -7 | box |
| div.settings-group[5] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[5] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[5] > div.card.scard | box.y | 1154 | 1150 | -4 | box |
| div.settings-group[5] > div.card.scard | box.w | 828 | 830 | 2 | box |

实现有原型无（类型.类 → 数）：Border.-×32, TextBlock.sub×10, Border.rowdiv×16, TextBlock.-×22, Border.card×1, Button.sm×3

- 豁免 `div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[4] > button.switch`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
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

映射 43 条；超差 112；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 41 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 22.5 | -4.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 22.5 | -2.0 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 15 | 4 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-node | pad.top | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.right | 12.0 | 10 | -2.0 | attr |
| div.fly-node | pad.bottom | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.left | 12.0 | 10 | -2.0 | attr |
| div.fly-node | box.h | 57 | 62 | 5 | box |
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
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | box.y | 296 | 293 | -3 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | box.w | 316 | 326 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.dot.dot-ok | box.y | 311 | 304.5 | -6.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.x | 45 | 38 | -7 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.y | 307 | 304.5 | -2.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.w | 208 | 51 | -157 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.br | 9.0 | 0 | -9.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.top.color | #0067C040 | - |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.right.color | #0067C040 | - |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.bottom.color | #0067C040 | - |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.left.color | #0067C040 | - |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | pad.right | 8.0 | 0 | -8.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | pad.left | 8.0 | 0 | -8.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | explicit.h | 18.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | box.x | 27 | 48 | 21 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | box.y | 344 | 346 | 2 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | box.w | 69.5 | 39 | -30.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.name | box.x | 106.5 | 105 | -1.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.name | box.w | 67.5 | 88 | 20.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.sg-cur | box.x | 184 | 196 | 12 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.dot.dot-ok | box.y | 387 | 384.5 | -2.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.dot.dot-warn | box.y | 463 | 464.5 | 1.5 | box |
| button.btn.btn-accent.fly-open-btn | radius.tl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.tr | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.br | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.bl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | margin.top | 0.0 | 12 | 12.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×17, TextBlock.-×11, ContentControl.pill warn×1, ListBoxItem.-×5, ContentControl.pill warn lat×5, ContentControl.pill type-badge fb-badge×1, Thumb.-×1

- 豁免 `div.fly-node > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.pill.pill-warn.lat`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / flyout-hist

映射 38 条；超差 100；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 25 个；豁免 6 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 22.5 | -4.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 22.5 | -2.0 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 15 | 4 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-node | pad.top | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.right | 12.0 | 10 | -2.0 | attr |
| div.fly-node | pad.bottom | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.left | 12.0 | 10 | -2.0 | attr |
| div.fly-node | box.h | 57 | 62 | 5 | box |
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

映射 20 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 35 个；豁免 14 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 169 | -47 | box |
| div.ctx-head > span.dot.dot-ok | state | - | disabled |  | state |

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

映射 6 条；超差 8；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 5 个；豁免 3 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 173 | -43 | box |
|  | box.h | 127 | 82 | -45 | box |
| button.ctx-item[2] > span.kbd | pad.left | 18.0 | 0 | -18.0 | attr |
| button.ctx-item[2] > span.kbd | box.x | 149.5 | 124 | -25.5 | box |
| button.ctx-item[2] > span.kbd | box.w | 49.5 | 32 | -17.5 | box |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 81 | 41 | -40 | box |
| div.ctx-sep | box.w | 190 | 163 | -27 | box |

实现有原型无（类型.类 → 数）：Border.-×1, MenuItem.-×2, AccessText.-×2

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item.disabled > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### light / menu-sub

映射 6 条；超差 5；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 9 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 175 | -41 | box |
|  | box.h | 163 | 127 | -36 | box |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 117 | 86 | -31 | box |
| div.ctx-sep | box.w | 190 | 165 | -25 | box |

实现有原型无（类型.类 → 数）：Border.-×2, MenuItem.-×2, AccessText.-×3, Separator.-×1, MenuItem.danger×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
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

映射 5 条；超差 5；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 7 个；豁免 3 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 160 | -56 | box |
|  | box.h | 127 | 91 | -36 | box |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 81 | 50 | -31 | box |
| div.ctx-sep | box.w | 190 | 150 | -40 | box |

实现有原型无（类型.类 → 数）：Border.-×2, MenuItem.-×2, AccessText.-×2, Separator.-×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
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
|  | box.w | 1320 | 438 | -882 | box |
|  | box.h | 900 | 230 | -670 | box |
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
|  | box.w | 1320 | 560 | -760 | box |
|  | box.h | 900 | 366 | -534 | box |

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

映射 8 条；超差 0；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 5 个；豁免 1 条

实现有原型无（类型.类 → 数）：Border.-×2, Button.machine-btn×1, TextBlock.-×2

- 豁免 `span.pill.pill-accent > span`：实现无对应元素（结构差异/未取证），收尾映射登记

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

映射 84 条；超差 278；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）15 组 119 个；豁免 21 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 611 | 882 | 271 | box |
|  | state | selected | - |  | state |
| div.proxy-toolbar > span.page-title | box.y | 160 | 111.5 | -48.5 | box |
| div.proxy-toolbar > div.seg | box.y | 153 | 105 | -48 | box |
| div.proxy-toolbar > div.seg | box.w | 168 | 174 | 6 | box |
| div.proxy-toolbar > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button.on | box.y | 157 | 109 | -48 | box |
| div.proxy-toolbar > div.seg > button.on | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > div.seg > button.on | state | selected | checked |  | state |
| div.proxy-toolbar > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[1] | box.x | 121 | 123 | 2 | box |
| div.proxy-toolbar > div.seg > button[1] | box.y | 157 | 109 | -48 | box |
| div.proxy-toolbar > div.seg > button[1] | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > div.seg > button[2] | border.top | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.right | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | border.left | 0 | 1 | 1 | attr |
| div.proxy-toolbar > div.seg > button[2] | box.x | 175 | 179 | 4 | box |
| div.proxy-toolbar > div.seg > button[2] | box.y | 157 | 109 | -48 | box |
| div.proxy-toolbar > div.seg > button[2] | box.w | 52 | 54 | 2 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.x | 683.5 | 708 | 24.5 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.y | 162 | 114 | -48 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | state | checked | - |  | state |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.x | 721.5 | 746 | 24.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.y | 162.5 | 114 | -48.5 | box |
| div.proxy-toolbar > select.field | explicit.w | 92.0 | None |  | attr |
| div.proxy-toolbar > select.field | explicit.h | 26.0 | None |  | attr |
| div.proxy-toolbar > select.field | box.x | 757 | 776 | 19 | box |
| div.proxy-toolbar > select.field | box.y | 157 | 109 | -48 | box |
| div.proxy-toolbar > select.field | text |  | mixed |  | text |
| div.zone[1] > div.zone-head > span.zone-title | box.y | 207.5 | 159 | -48.5 | box |
| div.zone[1] > div.zone-head > button.btn.btn-sm | box.x | 761 | 771 | 10 | box |
| div.zone[1] > div.zone-head > button.btn.btn-sm | box.y | 203 | 155 | -48 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.y | 237 | 189 | -48 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.w | 828 | 838 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.h | 130 | 132 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 | box.y | 253 | 213.5 | -39.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 | box.w | 536 | 50 | -486 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.y | 253.5 | 278.5 | 25.0 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.h | 15 | 17 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | radius.tl | 2.0 | 0 | -2.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | radius.tr | 2.0 | 0 | -2.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | radius.br | 2.0 | 0 | -2.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | radius.bl | 2.0 | 0 | -2.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | explicit.h | 4.0 | None |  | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | box.x | 586 | 548 | -38 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | box.y | 258.5 | 344 | 85.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage | box.w | 170 | 107 | -63 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | radius.tl | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | radius.tr | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | radius.br | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | radius.bl | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | border.top | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | border.right | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | border.bottom | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | border.left | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | box.x | 586 | 548 | -38 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | box.y | 258.5 | 344 | 85.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | box.w | 105.5 | 32 | -73.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i | box.h | 4 | 16 | 12 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top.color | #383838 | - |  | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | box.y | 302 | 255 | -47 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | box.w | 826 | 836 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | radius.tl | 2.0 | 6 | 4.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | radius.tr | 2.0 | 6 | 4.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | radius.br | 2.0 | 6 | 4.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | radius.bl | 2.0 | 6 | 4.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | margin.left | 0.0 | 2 | 2.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | explicit.h | 4.0 | 10 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | box.x | 586 | 551 | -35 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | box.y | 323 | 347 | 24 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger | box.w | 170 | 10 | -160 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | radius.tl | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | radius.tr | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | radius.br | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | radius.bl | 2.0 | 8 | 6.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | border.top | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | border.right | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | border.bottom | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | border.left | 0 | 1 | 1 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | box.x | 586 | 665 | 79 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | box.y | 323 | 344 | 21 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | box.w | 154.5 | 32 | -122.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i | box.h | 4 | 16 | 12 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.x | 51 | 53 | 2 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.y | 387.5 | 343 | -44.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.x | 370 | 409 | 39 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.w | 84 | 46 | -38 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.x | 462 | 503 | 41 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.w | 72.5 | 35 | -37.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.x | 462 | 465 | 3 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.x | 542.5 | 586 | 43.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.w | 107 | 69 | -38 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.x | 542.5 | 548 | 5.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.x | 657.5 | 703 | 45.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.w | 95.5 | 58 | -37.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.x | 657.5 | 665 | 7.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.y | 388 | 344 | -44 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.x | 761 | 771 | 10 | box |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.y | 383 | 339 | -44 | box |
| div.zone[2] > div.zone-body > div.card.group-card | radius.tl | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | radius.tr | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | radius.br | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | radius.bl | 8.0 | 0 | -8.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.top.color | #383838 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.right.color | #383838 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.bottom.color | #383838 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card | border.left.color | #383838 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card | box.y | 417 | 420 | 3 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.w | 828 | 836 | 8 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.h | 214 | 200 | -14 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | radius.br | 0.0 | 6 | 6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | border.bottom.color | #383838 | - |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | pad.right | 12.0 | 0 | -12.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | pad.left | 12.0 | 0 | -12.0 | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | explicit.h | 44.0 | None |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | box.y | 418 | 420 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | box.w | 826 | 836 | 10 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | box.x | 65 | 80 | 15 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | box.y | 431.5 | 389 | -42.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.g-name | box.w | 42 | 25 | -17 | box |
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
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.x | 116 | 165 | 49 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.y | 430.5 | 390 | -40.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.pill.pill-accent.g-current | box.w | 62.5 | 45 | -17.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > button.btn.btn-sm.g-test | box.x | 779.5 | 789 | 9.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head > button.btn.btn-sm.g-test | box.y | 426.5 | 384.5 | -42.0 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.x | 26 | 22 | -4 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.y | 466 | 460 | -6 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | box.w | 818 | 836 | 18 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | box.x | 38 | 52.5 | 14.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.pill.pill-muted.type-badge | box.y | 478 | 433 | -45 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.x | 100 | 94 | -6 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.y | 478 | 431.5 | -46.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.name | box.w | 598 | 673 | 75 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | box.x | 770 | 819 | 49 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | box.y | 488 | 473.5 | -14.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[1] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | box.x | 775 | 819 | 44 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | box.y | 486 | 473.5 | -12.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | box.x | 780 | 828 | 48 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | box.y | 484 | 473 | -11 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | box.x | 785 | 822 | 37 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | box.y | 482 | 467 | -15 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[5] | box.x | 790 | 819 | 29 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[5] | box.y | 480 | 513.5 | 33.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[5] | state | selected | - |  | state |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | box.x | 38 | 53 | 15 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | box.y | 518 | 473 | -45 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.type-badge.fb-badge | box.w | 62 | 36 | -26 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.x | 110 | 107 | -3 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.y | 518 | 471.5 | -46.5 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.name | box.w | 547 | 570 | 23 | box |

实现有原型无（类型.类 → 数）：Button.sm×6, Border.-×35, TextBlock.-×34, TextBlock.sub×4, Border.rowdiv×2, TextBox.-×1, Border.card×6, Border.group-head×8, Border.cur-tag×1, ContentControl.pill accent×8, ListBoxItem.-×5, Border.node-row current×1, ContentControl.pill type-badge×4, ContentControl.pill type-badge fb-badge×1, TextBlock.node-name×3

- 豁免 `div.proxy-toolbar > button.btn.btn-sm`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > span.quota`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.pill.pill-warn`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > span.quota`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.subgroup > span.pill.lat.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.lat-txt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[2]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.pill.type-badge.fb-badge`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > span.sub.g-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.zone[2] > div.zone-body > div.sub.empty-note`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / page-rules

映射 75 条；超差 323；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）12 组 1248 个；豁免 36 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 854 | 6484 | 5630 | box |
|  | state | selected | - |  | state |
| div.rule-stats > span.page-title | box.y | 156 | 107.5 | -48.5 | box |
| div.rule-stats > span.chip-stat[1] | box.y | 153 | 105 | -48 | box |
| div.rule-stats > span.chip-stat[1] > span | box.y | 160.5 | 110 | -50.5 | box |
| div.rule-stats > span.chip-stat[1] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] | box.y | 153 | 105 | -48 | box |
| div.rule-stats > span.chip-stat[2] > b | box.y | 160 | 109.5 | -50.5 | box |
| div.rule-stats > span.chip-stat[2] > b | box.h | 12.5 | 17 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] > span | box.y | 160.5 | 110 | -50.5 | box |
| div.rule-stats > span.chip-stat[2] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > label.mini-ctl | box.x | 226.5 | 765 | 538.5 | box |
| div.rule-stats > label.mini-ctl | box.y | 158 | 110 | -48 | box |
| div.rule-stats > label.mini-ctl | box.w | 95.5 | 58 | -37.5 | box |
| div.action-row > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[1] | box.y | 195 | 147 | -48 | box |
| div.action-row > select.field[1] | text |  | 全部类型 |  | text |
| div.action-row > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[2] | box.y | 195 | 147 | -48 | box |
| div.action-row > select.field[2] | text |  | 全部策略 |  | text |
| div.action-row > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row > span.search-wrap > input.field | box.y | 195 | 147 | -48 | box |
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
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[7] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[8] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.top.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.right.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.bottom.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | border.left.color | #4CC2FF29 | - |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | explicit.w | 92.0 | None |  | attr |
| div.card.list > div.row.rule-row[8] > span.pill.pill-accent.rule-policy | explicit.h | 18.0 | None |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.top.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.right.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.bottom.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | border.left.color | #C8C8C829 | - |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | explicit.w | 132.0 | None |  | attr |
| div.card.list > div.row.rule-row[9] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | None |  | attr |

实现有原型无（类型.类 → 数）：TextBlock.chip-num×1, Border.-×322, TextBlock.-×298, ContentControl.pill×1, Border.card×1, TextBlock.sub×157, ContentControl.pill ok×40, ContentControl.pill type-badge×157, TextBlock.mono×153, ContentControl.pill accent×114, ContentControl.pill danger×3, Border.card pad×1

- 豁免 `div.rule-stats > span.chip-stat[1] > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.rule-stats > label.mini-ctl > button.switch.mini`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.action-row > span.pill.pill-muted`：实现无对应元素（结构差异/未取证），收尾映射登记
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
- 豁免 `div.card.card-pad.ov-card > div.mini-row[1] > button.switch`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button.on`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button.on > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[1] > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[2]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[2] > span.cnt`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > textarea.code-area`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > span.sub`：TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > button.btn.btn-sm[1]`：TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > button.btn.btn-accent.btn-sm`：TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > button.btn.btn-sm[2]`：TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐
- 豁免 `div.card.card-pad.ov-card > div.mini-row[2] > button.btn.btn-sm[3]`：TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐

### dark / page-conn

映射 53 条；超差 73；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 48 个；豁免 34 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 746 | 666 | -80 | box |
|  | state | selected | - |  | state |
| div.action-row[1] > span.page-title | box.y | 160 | 111.5 | -48.5 | box |
| div.action-row[1] > div.seg | box.x | 61 | 63 | 2 | box |
| div.action-row[1] > div.seg | box.y | 153 | 105 | -48 | box |
| div.action-row[1] > div.seg | box.w | 162 | 166 | 4 | box |
| div.action-row[1] > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button.on | box.x | 65 | 67 | 2 | box |
| div.action-row[1] > div.seg > button.on | box.y | 157 | 109 | -48 | box |
| div.action-row[1] > div.seg > button.on | box.w | 76 | 78 | 2 | box |
| div.action-row[1] > div.seg > button.on | state | selected | checked |  | state |
| div.action-row[1] > div.seg > button | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg > button | box.x | 143 | 147 | 4 | box |
| div.action-row[1] > div.seg > button | box.y | 157 | 109 | -48 | box |
| div.action-row[1] > div.seg > button | box.w | 76 | 78 | 2 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.top.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.right.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.bottom.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.left.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.x | 761 | 771 | 10 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.y | 157 | 109 | -48 | box |
| div.action-row[2] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > span.search-wrap > input.field | box.y | 203 | 155 | -48 | box |
| div.action-row[2] > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | box.y | 203 | 155 | -48 | box |
| div.action-row[2] > select.field[1] | text |  | 全部类型 |  | text |
| div.action-row[2] > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[2] | box.y | 203 | 155 | -48 | box |
| div.action-row[2] > select.field[2] | text |  | 默认排序 |  | text |
| div.action-row[2] > label.mini-ctl | box.x | 491 | 529 | 38 | box |
| div.action-row[2] > label.mini-ctl | box.y | 210 | 162 | -48 | box |
| div.action-row[2] > label.mini-ctl | box.w | 61 | 23 | -38 | box |
| div.action-row[2] > label.mini-ctl > button.switch.mini | box.y | 210 | 162 | -48 | box |
| div.card[1] | pad.top | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.bottom | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.left | 4.0 | 0 | -4.0 | attr |
| div.card[1] | box.y | 249 | 197 | -52 | box |
| div.card[1] | box.w | 828 | 838 | 10 | box |
| div.card[1] | box.h | 650 | 530 | -120 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.y | 261 | 270 | 9 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.w | 89 | 65 | -24 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | text | github.com:443 | github.com |  | text |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 135 | 116 | -19 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 260 | 271.5 | 11.5 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.y | 325 | 402 | 77 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.w | 111 | 87 | -24 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | text | api.openai.com:443 | api.openai.com |  | text |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 157.5 | 138 | -19.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 388 | 403.5 | 15.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 173 | 207 | 34 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 644 | 667.5 | 23.5 | box |
| div.card[1] > div.list > div.conn-row2[7] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 161.5 | 227 | 65.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 708 | 601.5 | -106.5 | box |
| div.card[1] > div.list > div.conn-row2[8] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.w | 53.5 | 36 | -17.5 | box |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 177 | 116 | -61 | box |
| div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 836 | 469.5 | -366.5 | box |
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

映射 92 条；超差 263；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）8 组 948 个；豁免 30 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 838 | 10 | box |
|  | box.h | 563 | 3886 | 3323 | box |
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
| div.infobar | box.y | 153 | 147 | -6 | box |
| div.infobar | box.w | 828 | 838 | 10 | box |
| div.infobar | box.h | 46 | 30 | -16 | box |
| div.action-row[1] > span.page-title | box.y | 222 | 111.5 | -110.5 | box |
| div.action-row[1] > div.seg[1] | box.y | 215 | 105 | -110 | box |
| div.action-row[1] > div.seg[1] > button.on[1] | box.y | 219 | 109 | -110 | box |
| div.action-row[1] > div.seg[1] > button.on[2] | box.y | 219 | 109 | -110 | box |
| div.action-row[1] > div.seg[2] | box.x | 237.5 | 239 | 1.5 | box |
| div.action-row[1] > div.seg[2] | box.y | 215 | 105 | -110 | box |
| div.action-row[1] > div.seg[2] | box.w | 214.5 | 223 | 8.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | box.x | 241.5 | 243 | 1.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.y | 219 | 109 | -110 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.w | 55 | 58 | 3 | box |
| div.action-row[1] > div.seg[2] > button[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | box.x | 298.5 | 303 | 4.5 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.y | 219 | 109 | -110 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.w | 83 | 86 | 3 | box |
| div.action-row[1] > div.seg[2] > button[3] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | box.x | 383.5 | 391 | 7.5 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.y | 219 | 109 | -110 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.w | 64.5 | 67 | 2.5 | box |
| div.action-row[1] > span.search-wrap > input.field | box.x | 462.5 | 472 | 9.5 | box |
| div.action-row[1] > span.search-wrap > input.field | box.y | 217 | 107 | -110 | box |
| div.action-row[2] > span.sub | box.y | 272.5 | 154 | -118.5 | box |
| div.action-row[2] > select.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field | box.y | 265 | 147 | -118 | box |
| div.action-row[2] > select.field | text |  | info |  | text |
| div.action-row[2] > button.btn.btn-sm[1] | box.x | 686 | 696 | 10 | box |
| div.action-row[2] > button.btn.btn-sm[1] | box.y | 267 | 149 | -118 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.x | 784 | 794 | 10 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.y | 267 | 149 | -118 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | explicit.w | 72.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.x | 22 | 34 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.y | 312 | 202 | -110 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | explicit.w | 96.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.x | 94 | 106 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.y | 312 | 202 | -110 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | explicit.w | 88.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.y | 312 | 202 | -110 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.x | 278 | 290 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.y | 312 | 202 | -110 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.w | 570 | 556 | -14 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.y | 343.5 | 358.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | text |  | 10:08:20 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.y | 350 | 358.5 | 8.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.y | 343.5 | 356.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.y | 350 | 451.5 | 101.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.y | 374.5 | 389.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] | text |  | 10:08:20 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.y | 381 | 389.5 | 8.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.y | 374.5 | 387.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.y | 381 | 451.5 | 70.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[2] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.y | 405.5 | 420.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] | text |  | 10:08:20 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.y | 412 | 420.5 | 8.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.y | 405.5 | 418.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.y | 412 | 451.5 | 39.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[3] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.y | 436.5 | 451.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] | text |  | 10:08:20 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.x | 106 | 157 | 51 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.y | 443 | 114 | -329 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[1] > span.pill.pill-muted.src-b | box.w | 64 | 53 | -11 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.y | 436.5 | 449.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.w | 88 | 42 | -46 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.y | 443 | 451.5 | 8.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[4] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.y | 467.5 | 482.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] | text |  | 10:08:19 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.y | 467.5 | 480.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.y | 474 | 451.5 | -22.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.y | 498.5 | 513.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] | text |  | 10:08:18 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.y | 498.5 | 511.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.y | 505 | 451.5 | -53.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.y | 529.5 | 544.5 | 15.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.w | 96 | 72 | -24 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] | text |  | 10:08:18 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.x | 106 | 115 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.y | 536 | 544.5 | 8.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 40 | -17.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] | box.x | 190 | 202 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] | box.y | 529.5 | 542.5 | 13.0 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] | box.w | 88 | 67 | -21 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] | box.h | 31 | 18 | -13 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] > span.pill.pill-muted.src-b | box.x | 202 | 211 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] > span.pill.pill-muted.src-b | box.y | 536 | 451.5 | -84.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td[2] > span.pill.pill-muted.src-b | box.w | 41.5 | 24 | -17.5 | box |

实现有原型无（类型.类 → 数）：Border.-×240, TextBlock.-×237, ContentControl.pill×105, Border.card×1, TextBlock.mono sub×109, ContentControl.pill accent×119, ContentControl.pill warn×17, TextBlock.mono log-msg×120

- 豁免 `div.infobar > span.grow`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.action-row[1] > span.pill.pill-muted`：实现无对应元素（结构差异/未取证），收尾映射登记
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
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td[1] > span.pill.pill-muted.src-b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[5] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td[1] > span.pill.pill-muted.src-b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[6] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[7] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[8] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[8] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[9] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[9] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[10] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[10] > td[1] > span.pill.pill-muted.src-b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[10] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[11] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[11] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[12] > td.t-time`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.log-table-wrap > table.log-table > tbody > tr.log-line[12] > td.msg-td`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / page-net

映射 77 条；超差 121；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）10 组 104 个；豁免 34 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.x | 21 | 23 | 2 | box |
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 830 | 2 | box |
|  | box.h | 1179 | 1150 | -29 | box |
|  | state | selected | - |  | state |
| span.page-title | box.x | 21 | 23 | 2 | box |
| span.page-title | box.y | 153 | 105 | -48 | box |
| span.page-title | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[1] | box.y | 189 | 142 | -47 | box |
| div.card.card-pad.net-card[1] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.h | 159 | 147 | -12 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | text |  | 17891 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | text |  | 17892 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | text |  | 17890 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field | text |  | 0 |  | text |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.y | 297 | 253.5 | -43.5 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.w | 744 | 88 | -656 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.y | 304 | 322 | 18 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[2] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[2] | box.y | 364 | 305 | -59 | box |
| div.card.card-pad.net-card[2] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[2] | box.h | 273 | 252 | -21 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.x | 38 | 66 | 28 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.y | 382.5 | 322 | -60.5 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.w | 744 | 52 | -692 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.h | 17 | 20 | 3 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.x | 792 | 803 | 11 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.y | 381 | 394 | 13 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.y | 440 | 433 | -7 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | box.x | 438 | 449 | 11 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | box.y | 440 | 433 | -7 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.y | 476 | 469 | -7 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | box.x | 438 | 449 | 11 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | box.y | 476 | 469 | -7 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.y | 512 | 469 | -43 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | box.x | 438 | 449 | 11 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | box.y | 512 | 469 | -43 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.y | 548 | 469 | -79 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | box.x | 438 | 449 | 11 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | box.y | 548 | 469 | -79 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] | box.w | 394 | 354 | -40 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[2] > div.mini-row[2] > input.field | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > input.field | box.y | 590 | 744 | 154 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > input.field | box.w | 586 | 624 | 38 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[2] | box.x | 709 | 715 | 6 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[2] | box.y | 592 | 512 | -80 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-accent.btn-sm | box.x | 787 | 791 | 4 | box |
| div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-accent.btn-sm | box.y | 592 | 512 | -80 | box |
| div.card.card-pad.net-card[3] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[3] | box.y | 653 | 573 | -80 | box |
| div.card.card-pad.net-card[3] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[3] | box.h | 120 | 108 | -12 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | box.y | 670 | 590 | -80 | box |
| div.card.card-pad.net-card[3] > div.mini-row[1] > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[3] > div.guard-status > span.dot.dot-ok | box.x | 38 | 103 | 65 | box |
| div.card.card-pad.net-card[3] > div.guard-status > span.dot.dot-ok | box.y | 706 | 716 | 10 | box |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | box.x | 38 | 740 | 702 | box |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | box.y | 730 | 624 | -106 | box |
| div.card.card-pad.net-card[3] > div.mini-row[2] > button.btn.btn-sm | state | - | disabled |  | state |
| div.card.card-pad.net-card[4] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[4] | box.y | 789 | 697 | -92 | box |
| div.card.card-pad.net-card[4] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[4] | box.h | 266 | 236 | -30 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | box.x | 666 | 672 | 6 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | box.y | 837 | 746 | -91 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[1] | state | - | disabled |  | state |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[2] | box.x | 721 | 725 | 4 | box |
| div.card.card-pad.net-card[4] > div.mini-row[1] > button.btn.btn-sm[2] | box.y | 837 | 746 | -91 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.right | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | pad.left | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | explicit.h | 48.0 | None |  | attr |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | box.x | 30 | 40 | 10 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | box.w | 810 | 796 | -14 | box |
| div.card.card-pad.net-card[4] > div.list > div.subm-row.selected | state | selected | - |  | state |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[1] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[1] | box.y | 985 | 878 | -107 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[2] | box.y | 985 | 878 | -107 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[3] | box.x | 171 | 169 | -2 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-sm[3] | box.y | 985 | 878 | -107 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.top.color | #7E5A5E | #FF99A429 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.right.color | #7E5A5E | #FF99A429 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.bottom.color | #7E5A5E | #FF99A429 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | border.left.color | #7E5A5E | #FF99A429 |  | attr |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | box.x | 787 | 791 | 4 | box |
| div.card.card-pad.net-card[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm | box.y | 985 | 878 | -107 | box |
| div.card.card-pad.net-card[5] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[5] | box.y | 1071 | 949 | -122 | box |
| div.card.card-pad.net-card[5] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.dot.dot-ok | box.x | 42 | 40 | -2 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.dot.dot-ok | box.y | 1133 | 1168 | 35 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.dot.dot-ok | box.x | 42 | 51 | 9 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.dot.dot-danger | box.x | 42 | 40 | -2 | box |
| div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.dot.dot-danger | box.y | 1213 | 1168 | -45 | box |
| div.card.card-pad.net-card[5] > div.mini-row > button.btn.btn-sm | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[5] > div.mini-row > button.btn.btn-sm | box.y | 1289 | 1168 | -121 | box |

实现有原型无（类型.类 → 数）：TextBlock.card-title×4, TextBlock.-×26, Border.-×26, TextPresenter.-×14, TextBlock.sub×12, TextBox.-×3, Border.bypass-box×8, TextBox.mono bypass-input×8, Button.sm×1, ListBoxItem.-×2

- 豁免 `div.card.card-pad.net-card[1] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub`：TL-104 BOSS 定值：允许局域网 inline 解释删除，改 ⓘ infohint+换行 tooltip
- 豁免 `div.card.card-pad.net-card[2] > span.sub`：TL-107/TL-104 BOSS 定值：系统代理「绕过列表」inline 标签删除（解释已在 ⓘ tooltip）
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[5] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[6] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[7] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[8] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[2] > div.mini-row[2] > button.btn.btn-sm[1]`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.mini-row[1] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[3] > div.mini-row[2] > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.mini-row[1] > input.field`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line1`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line2`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[4] > span.sub`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.card-title`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.svc-lat`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / page-settings

映射 106 条；超差 294；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 84 个；豁免 26 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.x | 21 | 23 | 2 | box |
|  | box.y | 153 | 105 | -48 | box |
|  | box.w | 828 | 830 | 2 | box |
|  | box.h | 1750 | 1861 | 111 | box |
|  | state | selected | - |  | state |
| span.page-title | box.x | 21 | 23 | 2 | box |
| span.page-title | box.y | 153 | 105 | -48 | box |
| span.page-title | box.w | 828 | 830 | 2 | box |
| div.settings-group[1] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[1] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[1] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[1] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[1] > span.group-label | box.y | 189 | 146 | -43 | box |
| div.settings-group[1] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[1] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[1] > div.card.scard | box.y | 214 | 174 | -40 | box |
| div.settings-group[1] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[1] > div.card.scard | box.h | 386 | 326 | -60 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.y | 215 | 240 | 25 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.y | 229.5 | 189.5 | -40.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.w | 714 | 188 | -526 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.y | 236.5 | 262 | 25.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.y | 279 | 305 | 26 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.y | 293.5 | 254.5 | -39.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.w | 714 | 518 | -196 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.y | 300.5 | 327 | 26.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.y | 343 | 370 | 27 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.y | 357.5 | 319.5 | -38.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.w | 714 | 519 | -195 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.y | 364.5 | 392 | 27.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.y | 407 | 435 | 28 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.y | 421.5 | 384.5 | -37.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.w | 714 | 230 | -484 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.y | 440.5 | 403.5 | -37.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.w | 714 | 230 | -484 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.y | 471 | 549 | 78 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.y | 485.5 | 449.5 | -36.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.w | 624 | 161 | -463 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.y | 504.5 | 468.5 | -36.0 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.w | 624 | 161 | -463 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.w | 130.0 | 150 | 20.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.h | 30.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.x | 702 | 686 | -16 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.y | 487.5 | 452 | -35.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | text |  | 简体中文 |  | text |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.y | 550 | 1412.5 | 862.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.w | 580 | 172 | -408 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.y | 569 | 1431.5 | 862.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.w | 580 | 172 | -408 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.x | 764 | 768 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.y | 554 | 1417 | 863 | box |
| div.settings-group[2] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[2] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[2] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[2] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[2] > span.group-label | box.y | 616 | 520 | -96 | box |
| div.settings-group[2] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[2] > div.card.scard | radius.tl | 8.0 | 0 | -8.0 | attr |
| div.settings-group[2] > div.card.scard | radius.tr | 8.0 | 0 | -8.0 | attr |
| div.settings-group[2] > div.card.scard | radius.br | 8.0 | 0 | -8.0 | attr |
| div.settings-group[2] > div.card.scard | radius.bl | 8.0 | 0 | -8.0 | attr |
| div.settings-group[2] > div.card.scard | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[2] > div.card.scard | border.top.color | #383838 | - |  | attr |
| div.settings-group[2] > div.card.scard | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[2] > div.card.scard | border.right.color | #383838 | - |  | attr |
| div.settings-group[2] > div.card.scard | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[2] > div.card.scard | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[2] > div.card.scard | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[2] > div.card.scard | border.left.color | #383838 | - |  | attr |
| div.settings-group[2] > div.card.scard | pad.right | 0.0 | 16 | 16.0 | attr |
| div.settings-group[2] > div.card.scard | pad.left | 0.0 | 16 | 16.0 | attr |
| div.settings-group[2] > div.card.scard | box.x | 21 | 24 | 3 | box |
| div.settings-group[2] > div.card.scard | box.y | 641 | 663 | 22 | box |
| div.settings-group[2] > div.card.scard | box.h | 66 | 64 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.y | 657 | 563.5 | -93.5 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.w | 562 | 215 | -347 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.y | 676 | 582.5 | -93.5 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.w | 562 | 215 | -347 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.x | 640 | 638 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.y | 657 | 564 | -93 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.w | 192 | 198 | 6 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.x | 644 | 642 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.y | 661 | 568 | -93 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | state | selected | checked |  | state |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.y | 661 | 568 | -93 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.x | 752 | 754 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.y | 661 | 568 | -93 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.w | 76 | 78 | 2 | box |
| div.settings-group[3] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[3] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[3] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[3] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[3] > span.group-label | box.y | 723 | 634 | -89 | box |
| div.settings-group[3] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[3] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[3] > div.card.scard | box.y | 748 | 662 | -86 | box |
| div.settings-group[3] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[3] > div.card.scard | box.h | 194 | 261 | 67 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[3] > div.card.scard > div.srow[1] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.y | 749 | 728 | -21 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > span | box.y | 782.5 | 696.5 | -86.0 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > span | box.w | 714 | 196 | -518 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | box.y | 770.5 | 750 | -20.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[1] > button.switch | state | checked | - |  | state |
| div.settings-group[3] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[3] > div.card.scard > div.srow[2] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.y | 813 | 793 | -20 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > span | box.y | 846.5 | 826.5 | -20.0 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > span | box.w | 714 | 219 | -495 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | box.y | 834.5 | 815 | -19.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[2] > button.switch | state | checked | - |  | state |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > b | box.y | 892 | 872.5 | -19.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > b | box.w | 624 | 127 | -497 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > span | box.y | 911 | 891.5 | -19.5 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > div.txt > span | box.w | 624 | 127 | -497 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > select.field | explicit.w | 130.0 | 110 | -20.0 | attr |
| div.settings-group[3] > div.card.scard > div.srow[3] > select.field | explicit.h | 30.0 | None |  | attr |
| div.settings-group[3] > div.card.scard > div.srow[3] > select.field | box.x | 702 | 726 | 24 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > select.field | box.y | 894 | 875 | -19 | box |
| div.settings-group[3] > div.card.scard > div.srow[3] > select.field | text |  | info |  | text |
| div.settings-group[4] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[4] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[4] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[4] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[4] > span.group-label | box.y | 958 | 943 | -15 | box |
| div.settings-group[4] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[4] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[4] > div.card.scard | box.y | 983 | 971 | -12 | box |
| div.settings-group[4] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[4] > div.card.scard > div.srow[1] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.y | 984 | 972 | -12 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > b | box.y | 998.5 | 986.5 | -12.0 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > b | box.w | 659 | 345 | -314 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > span.adv-ctl > button.switch | box.x | 737 | 796 | 59 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > span.adv-ctl > button.switch | box.y | 1005.5 | 994 | -11.5 | box |
| div.settings-group[4] > div.card.scard > div.srow[1] > span.adv-ctl > button.switch | state | checked | - |  | state |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > b | box.y | 1063 | 1051.5 | -11.5 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > b | box.w | 709 | 172 | -537 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > span | box.y | 1082 | 1070.5 | -11.5 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > div.txt > span | box.w | 709 | 172 | -537 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > button.btn.btn-sm | box.x | 787 | 791 | 4 | box |
| div.settings-group[4] > div.card.scard > div.srow[2] > button.btn.btn-sm | box.y | 1067 | 1056 | -11 | box |
| div.settings-group[5] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[5] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[5] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[5] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[5] > span.group-label | box.y | 1129 | 1122 | -7 | box |
| div.settings-group[5] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[5] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[5] > div.card.scard | box.y | 1154 | 1150 | -4 | box |
| div.settings-group[5] > div.card.scard | box.w | 828 | 830 | 2 | box |

实现有原型无（类型.类 → 数）：Border.-×32, TextBlock.sub×10, Border.rowdiv×16, TextBlock.-×22, Border.card×1, Button.sm×3

- 豁免 `div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[4] > button.switch`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[3] > div.card.scard > div.srow[1] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[3] > div.card.scard > div.srow[2] > div.txt > b`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.settings-group[4] > div.card.scard > div.srow[1] > div.txt > span`：实现无对应元素（结构差异/未取证），收尾映射登记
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

映射 43 条；超差 112；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 41 个；豁免 9 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 22.5 | -4.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 22.5 | -2.0 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 15 | 4 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-node | pad.top | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.right | 12.0 | 10 | -2.0 | attr |
| div.fly-node | pad.bottom | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.left | 12.0 | 10 | -2.0 | attr |
| div.fly-node | box.h | 57 | 62 | 5 | box |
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
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | box.y | 296 | 293 | -3 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected | box.w | 316 | 326 | 10 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.dot.dot-ok | box.y | 311 | 304.5 | -6.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.x | 45 | 38 | -7 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.y | 307 | 304.5 | -2.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.name | box.w | 208 | 51 | -157 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.br | 9.0 | 0 | -9.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.top | 1.0 | 0 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.top.color | #4CC2FF40 | - |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.right | 1.0 | 0 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.right.color | #4CC2FF40 | - |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.bottom.color | #4CC2FF40 | - |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.left | 1.0 | 0 | -1.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | border.left.color | #4CC2FF40 | - |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | pad.right | 8.0 | 0 | -8.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | pad.left | 8.0 | 0 | -8.0 | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | explicit.h | 18.0 | None |  | attr |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | box.x | 27 | 48 | 21 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | box.y | 344 | 346 | 2 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.type-badge.fb-badge | box.w | 69.5 | 39 | -30.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.name | box.x | 106.5 | 105 | -1.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.name | box.w | 67.5 | 88 | 20.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.sg-cur | box.x | 184 | 196 | 12 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.dot.dot-ok | box.y | 387 | 384.5 | -2.5 | box |
| div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.dot.dot-warn | box.y | 463 | 464.5 | 1.5 | box |
| button.btn.btn-accent.fly-open-btn | radius.tl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.tr | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.br | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | radius.bl | 6.0 | 7 | 1.0 | attr |
| button.btn.btn-accent.fly-open-btn | margin.top | 0.0 | 12 | 12.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×17, TextBlock.-×11, ContentControl.pill warn×1, ListBoxItem.-×5, ContentControl.pill warn lat×5, ContentControl.pill type-badge fb-badge×1, Thumb.-×1

- 豁免 `div.fly-node > span.pill.pill-ok`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.selected > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row.subgroup > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[1] > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[2] > span.pill.pill-ok.lat`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.name`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `div.fly-body > div.fly-pane.active > div.fly-list.list > div.row[3] > span.pill.pill-warn.lat`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / flyout-hist

映射 38 条；超差 100；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 25 个；豁免 6 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.fly-head > span.pill.pill-ok > span.dot.dot-ok | box.y | 27 | 22.5 | -4.5 | box |
| div.fly-head > span.pill.pill-ok > span | box.y | 24.5 | 22.5 | -2.0 | box |
| div.fly-head > span.pill.pill-ok > span | box.h | 11 | 15 | 4 | box |
| div.fly-head > button.switch.big | state | checked | - |  | state |
| div.fly-node | pad.top | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.right | 12.0 | 10 | -2.0 | attr |
| div.fly-node | pad.bottom | 10.0 | 12 | 2.0 | attr |
| div.fly-node | pad.left | 12.0 | 10 | -2.0 | attr |
| div.fly-node | box.h | 57 | 62 | 5 | box |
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

映射 20 条；超差 2；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 35 个；豁免 14 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 169 | -47 | box |
| div.ctx-head > span.dot.dot-ok | state | - | disabled |  | state |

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

映射 6 条；超差 8；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）3 组 5 个；豁免 3 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 173 | -43 | box |
|  | box.h | 127 | 82 | -45 | box |
| button.ctx-item[2] > span.kbd | pad.left | 18.0 | 0 | -18.0 | attr |
| button.ctx-item[2] > span.kbd | box.x | 149.5 | 124 | -25.5 | box |
| button.ctx-item[2] > span.kbd | box.w | 49.5 | 32 | -17.5 | box |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 81 | 41 | -40 | box |
| div.ctx-sep | box.w | 190 | 163 | -27 | box |

实现有原型无（类型.类 → 数）：Border.-×1, MenuItem.-×2, AccessText.-×2

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item.disabled > span`：实现无对应元素（结构差异/未取证），收尾映射登记

### dark / menu-sub

映射 6 条；超差 5；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 9 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 175 | -41 | box |
|  | box.h | 163 | 127 | -36 | box |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 117 | 86 | -31 | box |
| div.ctx-sep | box.w | 190 | 165 | -25 | box |

实现有原型无（类型.类 → 数）：Border.-×2, MenuItem.-×2, AccessText.-×3, Separator.-×1, MenuItem.danger×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[3] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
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

映射 5 条；超差 5；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）4 组 7 个；豁免 3 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | box.w | 216 | 160 | -56 | box |
|  | box.h | 127 | 91 | -36 | box |
| div.ctx-sep | box.x | 13 | 5 | -8 | box |
| div.ctx-sep | box.y | 81 | 50 | -31 | box |
| div.ctx-sep | box.w | 190 | 150 | -40 | box |

实现有原型无（类型.类 → 数）：Border.-×2, MenuItem.-×2, AccessText.-×2, Separator.-×1

- 豁免 `button.ctx-item[1] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
- 豁免 `button.ctx-item[2] > span`：实现无对应元素（结构差异/未取证），收尾映射登记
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
|  | box.w | 1320 | 438 | -882 | box |
|  | box.h | 900 | 230 | -670 | box |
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
|  | box.w | 1320 | 560 | -760 | box |
|  | box.h | 900 | 366 | -534 | box |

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

## 总计：超差 3190；未覆盖 0；原型孤儿 0；实现孤儿 5517