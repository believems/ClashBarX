# 视觉比对差异表（两层：属性级对入库基线 / 盒级对 Windows 现场取数）

## 主题 light

自检（现场取数 vs 入库基线属性值）：不一致元素 0 个（一致）

### light / titlebar

映射 15 条；超差 17；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 4 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| button.app-logo | font.color | #FFFFFF | #1B1B1B |  | attr |
| span.pill.pill-accent | font.lineHeight | 11.0 | None |  | attr |
| span.pill.pill-accent | box.w | 78.5 | 87 | 8.5 | box |
| span.pill.pill-accent > span | font.lineHeight | 11.0 | None |  | attr |
| span.pill.pill-accent > span | box.y | 17 | 15 | -2 | box |
| span.pill.pill-accent > span | box.w | 44.5 | 53 | 8.5 | box |
| span.pill.pill-accent > span | box.h | 11 | 15 | 4 | box |
| span.dot.dot-ok | box.x | 558 | 219 | -339 | box |
| span.core-btns | box.x | 577 | 238 | -339 | box |
| span.core-btns > button.icon-btn[1] | box.x | 579 | 240 | -339 | box |
| span.core-btns > button.icon-btn[2] | box.x | 607 | 268 | -339 | box |
| button.machine-btn | box.x | 645 | 306 | -339 | box |
| button.machine-btn | box.w | 60 | 71 | 11 | box |
| button.icon-btn[1] | box.x | 715 | 387 | -328 | box |
| button.icon-btn[2] | box.x | 751 | 423 | -328 | box |
| div.win-controls | box.y | 6.5 | 1 | -5.5 | box |
| div.win-controls | box.h | 32 | 43 | 11 | box |

实现有原型无（类型.类 → 数）：Border.-×3, TextBlock.-×1

### light / statusbar

映射 13 条；超差 27；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | font.size | 11.5 | 12.5 | 1.0 | attr |
|  | font.color | #616161 | #1B1B1B |  | attr |
| div.sb-left | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left | font.color | #616161 | #1B1B1B |  | attr |
| div.sb-left | box.w | 350 | 775 | 425 | box |
| div.sb-left | box.h | 15 | 17 | 2 | box |
| div.sb-left > span.dot.dot-ok | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left > span.dot.dot-ok | font.color | #616161 | #1B1B1B |  | attr |
| div.sb-left > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left > span | box.x | 30 | 33 | 3 | box |
| div.sb-left > span | box.w | 130.5 | 258 | 127.5 | box |
| div.sb-left > span | box.h | 15 | 17 | 2 | box |
| div.sb-center | box.x | 377 | 301 | -76 | box |
| div.sb-center | box.w | 125.5 | 94 | -31.5 | box |
| div.sb-center | box.h | 15 | 17 | 2 | box |
| div.sb-center > span.rate-down | font.weight | 600 | 400 | -200 | attr |
| div.sb-center > span.rate-down | font.color | #0F7B0F | #616161 |  | attr |
| div.sb-center > span.rate-up | font.weight | 600 | 400 | -200 | attr |
| div.sb-center > span.rate-up | font.color | #0067C0 | #616161 |  | attr |
| div.sb-right | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-right | font.color | #616161 | #1B1B1B |  | attr |
| div.sb-right | box.x | 515 | 790 | 275 | box |
| div.sb-right | box.y | 573 | 575.5 | 2.5 | box |
| div.sb-right | box.w | 350 | 75 | -275 | box |
| div.sb-right | box.h | 21 | 16 | -5 | box |
| div.sb-right > span | box.x | 706 | 790 | 84 | box |
| div.sb-right > span | box.w | 86 | 33 | -53 | box |

- 豁免 `div.sb-center > span.rate-down > span.rate-down-v`：数值子 span 无独立实现元素（合并块）；数据值
- 豁免 `div.sb-center > span.rate-up > span.rate-up-v`：数值子 span 无独立实现元素（合并块）；数据值
- 豁免 `div.sb-right > span > span`：连接数值子 span 无独立实现元素；数据值
- 豁免 `div.sb-right > button.ver-item`：取证跳过更新检查（方案 §4.1-3），版本项按「无可用更新」纯文本呈现；原型演示为有更新按钮态

### light / infobar-guard

映射 3 条；超差 8；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | border.top.color | #0067C038 | #0067C029 |  | attr |
|  | border.right.color | #0067C038 | #0067C029 |  | attr |
|  | border.bottom.color | #0067C038 | #0067C029 |  | attr |
|  | border.left.color | #0067C038 | #0067C029 |  | attr |
|  | margin.top | 0.0 | 96 | 96.0 | attr |
|  | margin.right | 0.0 | 20 | 20.0 | attr |
| span.grow | margin.left | 0.0 | 10 | 10.0 | attr |
| span.grow | box.w | 312 | 322 | 10 | box |

### light / tabs

映射 13 条；超差 24；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| button.on | radius.tl | 6.0 | 0 | -6.0 | attr |
| button.on | radius.tr | 6.0 | 0 | -6.0 | attr |
| button.on | radius.tl | 6.0 | 0 | -6.0 | attr |
| button.on | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[1] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[1] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[1] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[1] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[2] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[2] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[2] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[2] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[3] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[3] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[3] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[3] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[4] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[4] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[4] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[4] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[5] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[5] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[5] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[5] | radius.tr | 6.0 | 0 | -6.0 | attr |

### light / page-proxy

映射 128 条；超差 447；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）10 组 97 个；豁免 27 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.proxy-toolbar > span.page-title | box.y | 160 | 153 | -7 | box |
| div.proxy-toolbar > span.page-title | box.h | 20 | 34 | 14 | box |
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
| div.proxy-toolbar > button.btn.btn-sm | box.x | 583.5 | 576 | -7.5 | box |
| div.proxy-toolbar > button.btn.btn-sm | box.w | 88 | 111 | 23 | box |
| div.proxy-toolbar > button.btn.btn-sm | text | 复制命令 | 复制代理命令 |  | text |
| div.proxy-toolbar > span.tun-ctl | box.x | 683.5 | 699 | 15.5 | box |
| div.proxy-toolbar > span.tun-ctl | box.y | 162 | 157 | -5 | box |
| div.proxy-toolbar > span.tun-ctl | box.w | 61.5 | 160 | 98.5 | box |
| div.proxy-toolbar > span.tun-ctl | box.h | 16 | 26 | 10 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.top.color | #0067C0 | - |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.right.color | #0067C0 | - |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.bottom.color | #0067C0 | - |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.left.color | #0067C0 | - |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.x | 683.5 | 699 | 15.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.x | 721.5 | 737 | 15.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.y | 162.5 | 157 | -5.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.h | 15 | 26 | 11 | box |
| div.proxy-toolbar > select.field | explicit.h | 26.0 | None |  | attr |
| div.proxy-toolbar > select.field | box.x | 757 | 767 | 10 | box |
| div.proxy-toolbar > select.field | text |  | mixed |  | text |
| div.zone[1] | box.w | 828 | 838 | 10 | box |
| div.zone[1] | box.h | 164 | 166 | 2 | box |
| div.zone[1] > div.zone-head | box.y | 203 | 153 | -50 | box |
| div.zone[1] > div.zone-head | box.w | 828 | 555 | -273 | box |
| div.zone[1] > div.zone-head | box.h | 26 | 34 | 8 | box |
| div.zone[1] > div.zone-head > button.btn.btn-sm | box.x | 761 | 106 | -655 | box |
| div.zone[1] > div.zone-body | box.x | 21 | 67 | 46 | box |
| div.zone[1] > div.zone-body | box.y | 237 | 157 | -80 | box |
| div.zone[1] > div.zone-body | box.w | 828 | 166 | -662 | box |
| div.zone[1] > div.zone-body | box.h | 130 | 26 | -104 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.w | 828 | 838 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.h | 130 | 132 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] | box.w | 826 | 836 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main | box.x | 38 | 117 | 79 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main | box.y | 253 | 208 | -45 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main | box.w | 536 | 66 | -470 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main | box.h | 34 | 16 | -18 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 | box.w | 536 | 50 | -486 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | font.weight | 600 | 400 | -200 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.y | 253.5 | 252 | -1.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.h | 15 | 17 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line2 | box.w | 536 | 752 | 216 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > button.icon-btn.prov-hc | box.x | 768 | 790 | 22 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > button.icon-btn.prov-rf | box.x | 806 | 816 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top.color | #E5E5E5 | - |  | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | box.w | 826 | 836 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main | box.x | 38 | 22 | -16 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main | box.y | 316.5 | 238 | -78.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main | box.w | 536 | 836 | 300 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main | box.h | 36 | 130 | 94 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 | box.w | 536 | 50 | -486 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.sub | font.weight | 600 | 400 | -200 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.sub | box.w | 37 | 39 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.sub | box.h | 15 | 17 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line2 | box.w | 536 | 752 | 216 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > button.icon-btn.prov-hc | box.x | 768 | 790 | 22 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > button.icon-btn.prov-rf | box.x | 806 | 816 | 10 | box |
| div.zone[2] | box.y | 383 | 385 | 2 | box |
| div.zone[2] | box.w | 828 | 878 | 50 | box |
| div.zone[2] | box.h | 381 | 602 | 221 | box |
| div.zone[2] > div.zone-head | box.x | 21 | 38 | 17 | box |
| div.zone[2] > div.zone-head | box.y | 383 | 252 | -131 | box |
| div.zone[2] > div.zone-head | box.w | 828 | 752 | -76 | box |
| div.zone[2] > div.zone-head | box.h | 26 | 36 | 10 | box |
| div.zone[2] > div.zone-head > button.zone-caret | box.y | 385 | 387 | 2 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.x | 51 | 53 | 2 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.y | 387.5 | 389 | 1.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | font.color | #616161 | #1B1B1B |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.x | 370 | 38 | -332 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.y | 388 | 252 | -136 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.w | 84 | 752 | 668 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | font.color | #616161 | #1B1B1B |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.top.color | #0067C0 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.right.color | #0067C0 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.bottom.color | #0067C0 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.left.color | #0067C0 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | box.x | 370 | 99 | -271 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | font.color | #616161 | #1B1B1B |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.x | 462 | 22 | -440 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.y | 388 | 303 | -85 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.w | 72.5 | 836 | 763.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.h | 16 | 65 | 49 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | text | 信号条 | 延迟历史 |  | text |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | font.color | #616161 | #1B1B1B |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.top.color | #0067C0 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.right.color | #0067C0 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.bottom.color | #0067C0 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.left.color | #0067C0 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.x | 462 | 193 | -269 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | font.color | #616161 | #1B1B1B |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.x | 542.5 | 38 | -504.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.y | 388 | 317 | -71 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.w | 107 | 752 | 645 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.h | 16 | 36 | 20 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | font.color | #616161 | #1B1B1B |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.top.color | #616161 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.right.color | #616161 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.bottom.color | #616161 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.left.color | #616161 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.x | 542.5 | 287 | -255.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | font.color | #616161 | #1B1B1B |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.x | 657.5 | 38 | -619.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.y | 388 | 317 | -71 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.w | 95.5 | 752 | 656.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | text | 隐藏不可用 | 隐藏不可用节点 |  | text |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | font.color | #616161 | #1B1B1B |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.top.color | #616161 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.right.color | #616161 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.bottom.color | #616161 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.left.color | #616161 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.x | 657.5 | 404 | -253.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.x | 761 | 533 | -228 | box |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.y | 383 | 385 | 2 | box |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.w | 88 | 570 | 482 | box |
| div.zone[2] > div.zone-head > button.btn.btn-sm | text | 测速全部 | ⚡ 全部测速 |  | text |
| div.zone[2] > div.zone-body | box.y | 417 | 385 | -32 | box |
| div.zone[2] > div.zone-body | box.w | 828 | 878 | 50 | box |
| div.zone[2] > div.zone-body | box.h | 347 | 26 | -321 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.y | 417 | 419 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.w | 828 | 878 | 50 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.h | 214 | 246 | 32 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | border.bottom.color | #E5E5E5 | #E5E5E58C |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | box.y | 418 | 420 | 2 | box |

实现有原型无（类型.类 → 数）：Border.-×40, TextBlock.-×28, Border.rowdiv×2, ListBoxItem.-×1, ContentControl.pill type-badge×1, Border.card×5, Border.group-head×5, ContentControl.pill accent×5, TextBlock.sub×5, Button.sm×5

- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage`：fixture 订阅无流量配额数据（file provider 无 userinfo），原型演示用量条不在取证数据态
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage`：同上：无配额数据
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i`：同上：无配额数据
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > span.quota`：同上：无配额数据
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.pill.pill-warn`：fixture 订阅无到期日数据（原型演示有到期 pill）
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage`：无配额数据（同上）
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger`：无配额数据（同上）
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i`：无配额数据（同上）
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > span.quota`：无配额数据（同上）
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2]`：信号格数随延迟数据态（占位节点超时），原型演示 120ms 满格
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[5]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[2]`：信号格数随延迟数据态
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[3]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[4]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i`：同上（未点亮格）
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2]`：page-proxy 节点行虚拟化实现时序瞬态：dark 采集偶发未实现该行（light 5 行/dark 3 行），非结构缺失；同构 nrow[1] 已覆盖比对
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.pill.pill-muted.type-badge`：page-proxy 节点行虚拟化实现时序瞬态：dark 采集偶发未实现该行（light 5 行/dark 3 行），非结构缺失；同构 nrow[1] 已覆盖比对
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.pill.pill-muted.type-badge`：page-proxy 节点行虚拟化实现时序瞬态：dark 采集偶发未实现该行（light 5 行/dark 3 行），非结构缺失；同构 nrow[1] 已覆盖比对
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[2]`：信号格数随延迟数据态
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[3]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[1]`：同上（未点亮格）
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[2]`：同上（未点亮格）
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > button.icon-btn.n-test`：page-proxy 节点行虚拟化实现时序瞬态：dark 采集偶发未实现该行（light 5 行/dark 3 行），非结构缺失；同构 nrow[1] 已覆盖比对
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.pill.type-badge.fb-badge`：实现折叠卡头无类型徽章（B2 结构差距证据）；徽章机制由子组行 fb-badge 条覆盖
- 豁免 `div.zone[2] > div.zone-body > div.sub.empty-note`：内核运行态不显示空态引导（取证内核运行中；原型提取含该提示元素）

### light / page-rules

映射 125 条；超差 845；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 1214 个；豁免 15 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.rule-stats | box.w | 828 | 838 | 10 | box |
| div.rule-stats > span.page-title | box.y | 156 | 153 | -3 | box |
| div.rule-stats > span.page-title | box.h | 20 | 26 | 6 | box |
| div.rule-stats > span.chip-stat[1] | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > b | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > b | box.y | 160 | 157.5 | -2.5 | box |
| div.rule-stats > span.chip-stat[1] > b | box.h | 12.5 | 17 | 4.5 | box |
| div.rule-stats > span.chip-stat[1] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > span | box.y | 160.5 | 158 | -2.5 | box |
| div.rule-stats > span.chip-stat[1] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > b | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > b | box.y | 160 | 157.5 | -2.5 | box |
| div.rule-stats > span.chip-stat[2] > b | box.h | 12.5 | 17 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > span | box.y | 160.5 | 158 | -2.5 | box |
| div.rule-stats > span.chip-stat[2] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > label.mini-ctl | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.rule-stats > label.mini-ctl | font.color | #616161 | #1B1B1B |  | attr |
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
| div.rule-stats > label.mini-ctl > button.switch.mini | state | checked | - |  | state |
| div.action-row | box.w | 828 | 838 | 10 | box |
| div.action-row > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[1] | text |  | 全部 |  | text |
| div.action-row > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row > span.search-wrap | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | border.top | 0 | 1 | 1 | attr |
| div.action-row > span.search-wrap | border.right | 0 | 1 | 1 | attr |
| div.action-row > span.search-wrap | border.bottom | 0 | 1 | 1 | attr |
| div.action-row > span.search-wrap | border.left | 0 | 1 | 1 | attr |
| div.action-row > span.search-wrap | pad.right | 0.0 | 10 | 10.0 | attr |
| div.action-row > span.search-wrap | pad.left | 0.0 | 30 | 30.0 | attr |
| div.action-row > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row > span.pill.pill-muted | font.lineHeight | 11.0 | None |  | attr |
| div.action-row > span.pill.pill-muted | box.x | 791 | 511 | -280 | box |
| div.card.list | pad.top | 4.0 | 0 | -4.0 | attr |
| div.card.list | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card.list | pad.bottom | 4.0 | 0 | -4.0 | attr |
| div.card.list | pad.left | 4.0 | 0 | -4.0 | attr |
| div.card.list | box.w | 828 | 838 | 10 | box |
| div.card.list | box.h | 450 | 6282 | 5832 | box |
| div.card.list > div.row.rule-row[1] | box.x | 26 | 22 | -4 | box |
| div.card.list > div.row.rule-row[1] | box.y | 246 | 242 | -4 | box |
| div.card.list > div.row.rule-row[1] | box.w | 818 | 836 | 18 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.rule-match | box.x | 38 | 34 | -4 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.rule-match | box.y | 259 | 255 | -4 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.rule-match | box.w | 70.5 | 390 | 319.5 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | font.lineHeight | 10.5 | None |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | 16 | -2.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | box.x | 116.5 | 434 | 317.5 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | box.y | 257 | 254 | -3 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | font.lineHeight | 10.5 | None |  | attr |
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
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | font.color | #0F7B0F | #616161 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | font.lineHeight | 11.0 | None |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.top.color | #0F7B0F29 | #61616129 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.right.color | #0F7B0F29 | #61616129 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.bottom.color | #0F7B0F29 | #61616129 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.left.color | #0F7B0F29 | #61616129 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | box.x | 562 | 576 | 14 | box |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | box.y | 257 | 253 | -4 | box |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | font.color | #0F7B0F | #616161 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | font.lineHeight | 11.0 | None |  | attr |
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
| div.card.list > div.row.rule-row[1] > span.rule-setcol | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-setcol | box.x | 664 | 678 | 14 | box |
| div.card.list > div.row.rule-row[1] > span.rule-setcol | box.y | 258.5 | 254.5 | -4.0 | box |
| div.card.list > div.row.rule-row[2] | box.x | 26 | 22 | -4 | box |
| div.card.list > div.row.rule-row[2] | box.y | 286 | 282 | -4 | box |
| div.card.list > div.row.rule-row[2] | box.w | 818 | 836 | 18 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.rule-match | box.x | 38 | 34 | -4 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.rule-match | box.y | 299 | 295 | -4 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.rule-match | box.w | 77.5 | 390 | 312.5 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | font.lineHeight | 10.5 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | 16 | -2.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | box.x | 123.5 | 434 | 310.5 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | box.y | 297 | 294 | -3 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | font.lineHeight | 10.5 | None |  | attr |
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
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | font.color | #0F7B0F | #616161 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | font.lineHeight | 11.0 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.top.color | #0F7B0F29 | #61616129 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.right.color | #0F7B0F29 | #61616129 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.bottom.color | #0F7B0F29 | #61616129 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.left.color | #0F7B0F29 | #61616129 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | box.x | 562 | 576 | 14 | box |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | box.y | 297 | 293 | -4 | box |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | font.color | #0F7B0F | #616161 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | font.lineHeight | 11.0 | None |  | attr |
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
| div.card.list > div.row.rule-row[2] > span.rule-setcol | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-setcol | box.x | 664 | 678 | 14 | box |
| div.card.list > div.row.rule-row[2] > span.rule-setcol | box.y | 298.5 | 294.5 | -4.0 | box |
| div.card.list > div.row.rule-row[3] | box.x | 26 | 22 | -4 | box |
| div.card.list > div.row.rule-row[3] | box.y | 326 | 322 | -4 | box |
| div.card.list > div.row.rule-row[3] | box.w | 818 | 836 | 18 | box |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.rule-match | box.x | 38 | 34 | -4 | box |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.rule-match | box.y | 339 | 335 | -4 | box |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.rule-match | box.w | 42 | 390 | 348 | box |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | font.lineHeight | 10.5 | None |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | 16 | -2.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×329, TextBlock.-×301, TextBlock.sub×146, ContentControl.pill×146, ContentControl.pill type-badge×146, TextBlock.mono×146

- 豁免 `div.card.list > div.row.rule-row[1] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[2] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[3] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[4] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[5] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[6] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[7] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[8] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[9] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[10] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[11] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button.on > span.cnt`：实现计数并入签文案，无独立 cnt 元素
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[1] > span.cnt`：同上
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[2] > span.cnt`：同上
- 豁免 `div.card.card-pad.ov-card > textarea.code-area`：实现覆写为目录文件式（FR-R01-18），无内嵌 textarea；形态差异登记 B7

### light / page-conn

映射 105 条；超差 433；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 22 个；豁免 16 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.action-row[1] | box.w | 828 | 838 | 10 | box |
| div.action-row[1] > span.page-title | box.y | 160 | 153 | -7 | box |
| div.action-row[1] > span.page-title | box.h | 20 | 34 | 14 | box |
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
| div.action-row[1] > span.sub | box.x | 233 | 241 | 8 | box |
| div.action-row[1] > span.sub | box.w | 38.5 | 17 | -21.5 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.top.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.right.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.bottom.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.left.color | #D9A49F | #C42B1C29 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.x | 761 | 282 | -479 | box |
| div.action-row[2] | box.w | 828 | 838 | 10 | box |
| div.action-row[2] > span.search-wrap | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | border.top | 0 | 1 | 1 | attr |
| div.action-row[2] > span.search-wrap | border.right | 0 | 1 | 1 | attr |
| div.action-row[2] > span.search-wrap | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[2] > span.search-wrap | border.left | 0 | 1 | 1 | attr |
| div.action-row[2] > span.search-wrap | pad.right | 0.0 | 10 | 10.0 | attr |
| div.action-row[2] > span.search-wrap | pad.left | 0.0 | 30 | 30.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | text |  | 全部 |  | text |
| div.action-row[2] > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[2] | text |  | 默认顺序 |  | text |
| div.action-row[2] > label.mini-ctl | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.action-row[2] > label.mini-ctl | font.color | #616161 | #1B1B1B |  | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | font.color | #616161 | #1B1B1B |  | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.top.color | #616161 | - |  | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.right.color | #616161 | - |  | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.bottom.color | #616161 | - |  | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.left.color | #616161 | - |  | attr |
| div.card[1] | pad.top | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.bottom | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.left | 4.0 | 0 | -4.0 | attr |
| div.card[1] | box.y | 249 | 245 | -4 | box |
| div.card[1] | box.w | 828 | 838 | 10 | box |
| div.card[1] | box.h | 650 | 530 | -120 | box |
| div.card[1] > div.list | box.x | 26 | 22 | -4 | box |
| div.card[1] > div.list | box.y | 254 | 246 | -8 | box |
| div.card[1] > div.list | box.w | 818 | 836 | 18 | box |
| div.card[1] > div.list | box.h | 640 | 528 | -112 | box |
| div.card[1] > div.list > div.conn-row2[1] | box.x | 26 | 22 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] | box.y | 254 | 246 | -8 | box |
| div.card[1] > div.list > div.conn-row2[1] | box.w | 818 | 836 | 18 | box |
| div.card[1] > div.list > div.conn-row2[1] | box.h | 64 | 66 | 2 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main | box.y | 260 | 252 | -8 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main | box.h | 52 | 54 | 2 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 | box.y | 260 | 252 | -8 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.y | 261 | 252 | -9 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.w | 89 | 176 | 87 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | font.lineHeight | 11.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 135 | 218 | 83 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 260 | 252 | -8 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | font.lineHeight | 11.0 | None |  | attr |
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
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l2 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l2 | box.y | 280 | 272 | -8 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l2 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l3 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l3 | box.y | 297 | 290 | -7 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l3 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[1] > button.icon-btn.c-close | margin.left | 0.0 | 8 | 8.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > button.icon-btn.c-close | box.x | 806 | 820 | 14 | box |
| div.card[1] > div.list > div.conn-row2[1] > button.icon-btn.c-close | box.y | 273 | 266 | -7 | box |
| div.card[1] > div.list > div.conn-row2[2] | box.x | 26 | 22 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] | box.y | 318 | 312 | -6 | box |
| div.card[1] > div.list > div.conn-row2[2] | box.w | 818 | 836 | 18 | box |
| div.card[1] > div.list > div.conn-row2[2] | box.h | 64 | 66 | 2 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main | box.y | 324 | 318 | -6 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main | box.h | 52 | 54 | 2 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 | box.y | 324 | 318 | -6 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.y | 325 | 318 | -7 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.w | 111 | 65 | -46 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | font.color | #0067C0 | #0F7B0F |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | font.lineHeight | 11.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.top.color | #0067C029 | #0F7B0F29 |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.right.color | #0067C029 | #0F7B0F29 |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.bottom.color | #0067C029 | #0F7B0F29 |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.left.color | #0067C029 | #0F7B0F29 |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | box.x | 157 | 107 | -50 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | box.y | 324 | 318 | -6 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | box.w | 62 | 54 | -8 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | font.color | #0067C0 | #0F7B0F |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | font.lineHeight | 11.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.top.color | #0067C029 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.right.color | #0067C029 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.bottom.color | #0067C029 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.left.color | #0067C029 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | text | 节点选择 | DIRECT |  | text |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l2 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l2 | box.y | 344 | 338 | -6 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l2 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l3 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l3 | box.y | 361 | 356 | -5 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l3 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[2] > button.icon-btn.c-close | margin.left | 0.0 | 8 | 8.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > button.icon-btn.c-close | box.x | 806 | 820 | 14 | box |
| div.card[1] > div.list > div.conn-row2[2] > button.icon-btn.c-close | box.y | 337 | 332 | -5 | box |
| div.card[1] > div.list > div.conn-row2[3] | box.x | 26 | 22 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] | box.y | 382 | 378 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] | box.w | 818 | 836 | 18 | box |
| div.card[1] > div.list > div.conn-row2[3] | box.h | 64 | 66 | 2 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main | box.y | 388 | 384 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main | box.h | 52 | 54 | 2 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 | box.y | 388 | 384 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > b | box.y | 389 | 384 | -5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > b | box.w | 111.5 | 65 | -46.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | font.lineHeight | 11.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 157.5 | 107 | -50.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 388 | 384 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | font.lineHeight | 11.0 | None |  | attr |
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
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l2 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l2 | box.y | 408 | 404 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l2 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l3 | box.x | 38 | 34 | -4 | box |

实现有原型无（类型.类 → 数）：Border.-×16, TextBlock.-×6

- 豁免 `div.card[1] > div.list > div.conn-row2[9]`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > b`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > span.pill.pill-danger`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l2`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l3`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > button.icon-btn.c-close`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10]`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > b`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l2`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l3`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > button.icon-btn.c-close`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据

### light / page-logs

映射 137 条；超差 1376；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 921 个；豁免 5 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.action-row[1] | box.y | 215 | 153 | -62 | box |
| div.action-row[1] | box.w | 828 | 838 | 10 | box |
| div.action-row[1] | box.h | 34 | 72 | 38 | box |
| div.action-row[1] > span.page-title | box.y | 222 | 153 | -69 | box |
| div.action-row[1] > span.page-title | box.h | 20 | 34 | 14 | box |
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
| div.action-row[1] > div.seg[2] | box.w | 214.5 | 174 | -40.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | box.x | 241.5 | 243 | 1.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[1] | text | INFO | 错误 |  | text |
| div.action-row[1] > div.seg[2] > button[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.w | 83 | 54 | -29 | box |
| div.action-row[1] > div.seg[2] > button[2] | text | WARNING | 警告 |  | text |
| div.action-row[1] > div.seg[2] > button[3] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | box.x | 383.5 | 355 | -28.5 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.w | 64.5 | 54 | -10.5 | box |
| div.action-row[1] > div.seg[2] > button[3] | text | ERROR | 信息 |  | text |
| div.action-row[1] > span.search-wrap | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.search-wrap | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.search-wrap | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.search-wrap | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.search-wrap | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | pad.right | 0.0 | 10 | 10.0 | attr |
| div.action-row[1] > span.search-wrap | pad.left | 0.0 | 30 | 30.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[1] > span.search-wrap > input.field | box.x | 462.5 | 423 | -39.5 | box |
| div.action-row[1] > span.search-wrap > input.field | box.y | 217 | 153 | -64 | box |
| div.action-row[1] > span.pill.pill-muted | font.lineHeight | 11.0 | None |  | attr |
| div.action-row[1] > span.pill.pill-muted | box.x | 785 | 663 | -122 | box |
| div.action-row[1] > span.pill.pill-muted | box.y | 223 | 161 | -62 | box |
| div.action-row[1] > span.pill.pill-muted | box.w | 64 | 36 | -28 | box |
| div.action-row[2] > select.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field | box.y | 265 | 195 | -70 | box |
| div.action-row[2] > select.field | text |  | info |  | text |
| div.action-row[2] > button.btn.btn-sm[1] | box.x | 686 | 197 | -489 | box |
| div.action-row[2] > button.btn.btn-sm[1] | box.y | 267 | 197 | -70 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.x | 784 | 295 | -489 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.y | 267 | 197 | -70 | box |
| div.card.log-table-wrap | box.y | 311 | 241 | -70 | box |
| div.card.log-table-wrap | box.w | 828 | 875 | 47 | box |
| div.card.log-table-wrap | box.h | 405 | 4834 | 4429 | box |
| div.card.log-table-wrap > table.log-table | box.y | 312 | 242 | -70 | box |
| div.card.log-table-wrap > table.log-table | box.w | 826 | 873 | 47 | box |
| div.card.log-table-wrap > table.log-table | box.h | 403 | 4832 | 4429 | box |
| div.card.log-table-wrap > table.log-table > thead | border.bottom | 0 | 1 | 1 | attr |
| div.card.log-table-wrap > table.log-table > thead | pad.top | 0.0 | 8 | 8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead | pad.right | 0.0 | 12 | 12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead | pad.bottom | 0.0 | 8 | 8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead | pad.left | 0.0 | 12 | 12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead | box.y | 312 | 242 | -70 | box |
| div.card.log-table-wrap > table.log-table > thead | box.w | 826 | 873 | 47 | box |
| div.card.log-table-wrap > table.log-table > thead > tr | box.x | 22 | 34 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr | box.w | 826 | 849 | 23 | box |
| div.card.log-table-wrap > table.log-table > thead > tr | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | font.size | 11.0 | 11.5 | 0.5 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | font.weight | 600 | 400 | -200 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | explicit.w | 72.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.y | 312 | 202 | -110 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.h | 31.5 | 16 | -15.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | text | 时间 | 内核等级 |  | text |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | explicit.w | 96.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | text | 来源 | 时间 |  | text |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | explicit.w | 88.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.x | 190 | 106 | -84 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | text | 等级 | 来源 |  | text |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.x | 278 | 202 | -76 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.w | 570 | 88 | -482 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | text | 消息 | 等级 |  | text |
| div.card.log-table-wrap > table.log-table > tbody | box.y | 343.5 | 274 | -69.5 | box |
| div.card.log-table-wrap > table.log-table > tbody | box.w | 826 | 873 | 47 | box |
| div.card.log-table-wrap > table.log-table > tbody | box.h | 371.5 | 4800 | 4428.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | font.color | #616161 | #1B1B1B |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | pad.top | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | pad.right | 0.0 | 12 | 12.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | pad.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | pad.left | 0.0 | 12 | 12.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | box.y | 343.5 | 274 | -69.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | box.w | 826 | 873 | 47 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | box.h | 31 | 40 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | border.bottom.color | #E5E5E58C | - |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | pad.top | 6.0 | 0 | -6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | pad.bottom | 6.0 | 0 | -6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | box.x | 22 | 34 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | box.y | 343.5 | 287 | -56.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | font.size | 11.5 | 10.5 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | radius.tl | 0.0 | 9 | 9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | radius.tr | 0.0 | 9 | 9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | radius.br | 0.0 | 9 | 9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | radius.bl | 0.0 | 9 | 9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | border.top | 0 | 1 | 1 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | border.right | 0 | 1 | 1 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | border.bottom.color | #E5E5E58C | #61616129 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | border.left | 0 | 1 | 1 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | pad.top | 6.0 | 0 | -6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | pad.right | 12.0 | 8 | -4.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | pad.bottom | 6.0 | 0 | -6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | pad.left | 12.0 | 8 | -4.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | font.color | #0067C0 | #616161 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | font.lineHeight | 10.5 | None |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.top.color | #0067C029 | #61616129 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.right.color | #0067C029 | #61616129 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.bottom.color | #0067C029 | #61616129 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.left.color | #0067C029 | #61616129 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.y | 350 | 285 | -65 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 96 | 38.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | font.size | 10.5 | 11.5 | 1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | font.color | #0067C0 | #1B1B1B |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | font.lineHeight | 10.5 | None |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.top.color | #0067C029 | - |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.right.color | #0067C029 | - |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.bottom.color | #0067C029 | - |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.left.color | #0067C029 | - |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | explicit.h | 18.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | text | Mihomo | 复制全部 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | font.size | 11.5 | 10.5 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | radius.tl | 0.0 | 9 | 9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | radius.tr | 0.0 | 9 | 9.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×250, TextBlock.-×238, TextBlock.sub×1, TextBlock.mono sub×108, ContentControl.pill accent×108, ContentControl.pill×108, TextBlock.mono×108

- 豁免 `div.infobar`：实现日志页无「实时滚动」提示条（结构差距，B7/A11 取证记录）
- 豁免 `div.infobar > span.grow`：同上
- 豁免 `div.infobar > button.icon-btn`：同上
- 豁免 `div.action-row[2]`：实现无第二行（A11：全挤一行），内核等级下拉/复制/清空在首行——结构差距取证记录
- 豁免 `div.action-row[2] > span.sub`：实现无「内核等级」标签（A11）

### light / page-net

映射 111 条；超差 455；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 74 个；豁免 29 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| span.page-title | box.x | 21 | 23 | 2 | box |
| span.page-title | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[1] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.h | 159 | 226 | 67 | box |
| div.card.card-pad.net-card[1] > div.card-title | box.x | 38 | 64 | 26 | box |
| div.card.card-pad.net-card[1] > div.card-title | box.w | 794 | 52 | -742 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.y | 235 | 259 | 24 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.w | 794 | 165 | -629 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.h | 50 | 28 | -22 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | margin.right | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | margin.bottom | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | text | HTTP 端口 | HTTP 代理端口 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | box.y | 255 | 258 | 3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | text |  | 17891 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | margin.right | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | margin.bottom | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | box.y | 255 | 258 | 3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | text |  | 17892 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | margin.right | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | margin.bottom | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.x | 441 | 438 | -3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.x | 441 | 438 | -3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | box.x | 441 | 438 | -3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | box.y | 255 | 258 | 3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | text |  | 17890 |  | text |
| div.card.card-pad.net-card[1] > div.mini-row | margin.right | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | box.x | 38 | 239 | 201 | box |
| div.card.card-pad.net-card[1] > div.mini-row | box.y | 297 | 300 | 3 | box |
| div.card.card-pad.net-card[1] > div.mini-row | box.w | 794 | 187 | -607 | box |
| div.card.card-pad.net-card[1] > div.mini-row | box.h | 34 | 51 | 17 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt | box.y | 297 | 363 | 66 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt | box.w | 744 | 756 | 12 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt | box.h | 34 | 36 | 2 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | font.weight | 700 | 400 | -300 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | font.color | #1B1B1B | #6161619E |  | attr |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.y | 297 | 671.5 | 374.5 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.w | 744 | 198 | -546 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | text | 允许局域网连接 | 新增绕过条目，如 *.example.com |  | text |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.x | 38 | 239 | 201 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.y | 316 | 300 | -16 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.w | 744 | 187 | -557 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | text | 允许同一局域网内的其他设备通过本机代理上网 | Redirect 端口 |  | text |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.top.color | #616161 | - |  | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.right.color | #616161 | - |  | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.bottom.color | #616161 | - |  | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.left.color | #616161 | - |  | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.y | 304 | 371 | 67 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[2] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[2] | box.y | 364 | 432 | 68 | box |
| div.card.card-pad.net-card[2] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[2] | box.h | 273 | 280 | 7 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] | box.y | 381 | 449 | 68 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] | box.w | 794 | 796 | 2 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.x | 38 | 66 | 28 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.y | 382.5 | 449 | 66.5 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.w | 744 | 52 | -692 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.h | 17 | 20 | 3 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.top.color | #0067C0 | - |  | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.right.color | #0067C0 | - |  | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.bottom.color | #0067C0 | - |  | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.left.color | #0067C0 | - |  | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.x | 792 | 138 | -654 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.y | 381 | 449 | 68 | box |
| div.card.card-pad.net-card[2] > span.sub | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > span.sub | box.y | 413 | 383 | -30 | box |
| div.card.card-pad.net-card[2] > span.sub | box.w | 794 | 756 | -38 | box |
| div.card.card-pad.net-card[2] > span.sub | text | 绕过列表 · 以下地址不经过代理直连 | 允许同一局域网内的其他设备通过本机代理上网 |  | text |
| div.card.card-pad.net-card[2] > div.bypass-grid | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid | box.y | 440 | 509 | 69 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid | box.w | 794 | 796 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid | box.h | 138 | 144 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.top.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.right.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.left.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | box.x | 49 | 51 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | box.y | 448 | 516 | 68 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | box.w | 350 | 354 | 4 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > button.icon-btn | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > button.icon-btn | box.y | 444 | 513 | 69 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.top.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.right.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.left.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | box.y | 448 | 516 | 68 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | box.w | 350 | 354 | 4 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > button.icon-btn | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > button.icon-btn | box.x | 805 | 803 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > button.icon-btn | box.y | 444 | 513 | 69 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.top.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.right.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.left.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | box.x | 49 | 51 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | box.y | 484 | 552 | 68 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | box.w | 350 | 354 | 4 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > button.icon-btn | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > button.icon-btn | box.y | 480 | 549 | 69 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | border.top.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | border.right.color | #E5E5E5 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | border.bottom | 1.0 | 0 | -1.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×28, TextPresenter.-×15, TextBlock.sub×4, TextBox.-×4, TextBlock.-×15, Border.bypass-box×8

- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4]`：实现缺「外部控制」字段（A5 取证证据，T2 补第六字段）
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label`：同上
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field`：同上
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span > span`：实现无上次检查时间子元素（守护关态）
- 豁免 `div.card.card-pad.net-card[3] > div.mini-row[2] > span.pill.pill-ok`：实现无「上次自愈」pill（守护关态无自愈历史）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > span.subm-check`：实现选中标记为行内 ✓ 字符+左缘 SelBar，无独立 check 元素
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line1 > span.diamond-badge`：fixture 无个性化合并覆写（◈ 徽标不呈现）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line2`：实现无 URL 副行（结构差距同上）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row`：实现列表仅 realization 选中项（虚拟化），第二订阅行无对应容器（结构差距 B7）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta`：实现列表仅 realization 选中项（虚拟化），第二订阅行无对应容器（结构差距 B7）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line1`：第二行未 realization/无对应文本元素（虚拟化列表）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line2`：同上
- 豁免 `div.card.card-pad.net-card[4] > span.sub`：实现无「只读示意」提示（机器目标为本机，卡可用）
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1]`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.dot.dot-ok`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.name`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.svc-lat`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2]`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.dot.dot-ok`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.name`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.svc-lat`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3]`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.dot.dot-danger`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.name`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.svc-lat`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.name`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.svc-lat`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行

### light / page-settings

映射 105 条；超差 567；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 82 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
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
| div.settings-group[1] > div.card.scard | box.h | 386 | 391 | 5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.y | 215 | 223 | 8 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.y | 229.5 | 238 | 8.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.w | 714 | 180 | -534 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | font.color | #616161 | #1B1B1B |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.x | 66 | 40 | -26 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.y | 248.5 | 303 | 54.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.w | 714 | 756 | 42 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.h | 15 | 34 | 19 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | text | 登录 Windows 后自动启动 ClashBarX |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.top.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.right.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.bottom.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.left.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.y | 236.5 | 245 | 8.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.y | 279 | 288 | 9 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.y | 293.5 | 303 | 9.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.w | 714 | 495 | -219 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | font.color | #616161 | #1B1B1B |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.x | 66 | 40 | -26 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.y | 312.5 | 368 | 55.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.w | 714 | 756 | 42 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.h | 15 | 34 | 19 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | text | 启动时仅驻留托盘，不显示主窗 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.top.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.right.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.bottom.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.left.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.y | 300.5 | 310 | 9.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.y | 343 | 353 | 10 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.y | 357.5 | 368 | 10.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.w | 714 | 497 | -217 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | font.color | #616161 | #1B1B1B |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | box.x | 66 | 40 | -26 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | box.y | 376.5 | 433 | 56.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | box.w | 714 | 756 | 42 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | box.h | 15 | 34 | 19 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | text | 内核就绪后自动接管系统代理 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.top.color | #616161 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.right.color | #616161 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.bottom.color | #616161 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.left.color | #616161 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.y | 364.5 | 375 | 10.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.y | 407 | 418 | 11 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.y | 421.5 | 433 | 11.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.w | 714 | 220 | -494 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | font.size | 11.5 | 11 | -0.5 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.y | 440.5 | 452 | 11.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.w | 714 | 220 | -494 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.top.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.right.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.bottom.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.left.color | #0067C0 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | box.y | 428.5 | 440 | 11.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom.color | #E5E5E5 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.y | 471 | 483 | 12 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.y | 485.5 | 498 | 12.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.w | 624 | 154 | -470 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | font.size | 11.5 | 11 | -0.5 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.y | 504.5 | 517 | 12.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.w | 624 | 154 | -470 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.w | 130.0 | 150 | 20.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.h | 30.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.x | 702 | 686 | -16 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.y | 487.5 | 500 | 12.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | text |  | 简体中文 |  | text |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.y | 550 | 563 | 13 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.w | 580 | 165 | -415 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | font.size | 11.5 | 11 | -0.5 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.y | 569 | 582 | 13 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.w | 580 | 165 | -415 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | font.color | #616161 | #1B1B1B |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | radius.br | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | margin.right | 10.0 | 0 | -10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | box.x | 658 | 686 | 28 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | box.y | 559.5 | 500 | -59.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | box.w | 84 | 150 | 66 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | box.h | 15 | 30 | 15 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | text | v1.3.0 · 已是最新 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.x | 764 | 740 | -24 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.y | 554 | 567 | 13 | box |
| div.settings-group[2] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[2] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[2] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[2] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[2] > span.group-label | box.y | 616 | 633 | 17 | box |
| div.settings-group[2] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[2] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[2] > div.card.scard | box.y | 641 | 661 | 20 | box |
| div.settings-group[2] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.y | 657 | 677 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.w | 562 | 205 | -357 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | font.size | 11.5 | 11 | -0.5 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.y | 676 | 696 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.w | 562 | 205 | -357 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.x | 640 | 638 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.y | 657 | 677 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.w | 192 | 198 | 6 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.x | 644 | 642 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.y | 661 | 681 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | state | selected | checked |  | state |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.y | 661 | 681 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.x | 752 | 754 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.y | 661 | 681 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.w | 76 | 78 | 2 | box |
| div.settings-group[3] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[3] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[3] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×31, TextBlock.sub×10, Border.rowdiv×16, TextBlock.-×24, Button.sm×1


## 主题 dark

自检（现场取数 vs 入库基线属性值）：不一致元素 0 个（一致）

### dark / titlebar

映射 15 条；超差 17；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 4 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| button.app-logo | font.color | #0B2536 | #FFFFFF |  | attr |
| span.pill.pill-accent | font.lineHeight | 11.0 | None |  | attr |
| span.pill.pill-accent | box.w | 78.5 | 87 | 8.5 | box |
| span.pill.pill-accent > span | font.lineHeight | 11.0 | None |  | attr |
| span.pill.pill-accent > span | box.y | 17 | 15 | -2 | box |
| span.pill.pill-accent > span | box.w | 44.5 | 53 | 8.5 | box |
| span.pill.pill-accent > span | box.h | 11 | 15 | 4 | box |
| span.dot.dot-ok | box.x | 558 | 219 | -339 | box |
| span.core-btns | box.x | 577 | 238 | -339 | box |
| span.core-btns > button.icon-btn[1] | box.x | 579 | 240 | -339 | box |
| span.core-btns > button.icon-btn[2] | box.x | 607 | 268 | -339 | box |
| button.machine-btn | box.x | 645 | 306 | -339 | box |
| button.machine-btn | box.w | 60 | 71 | 11 | box |
| button.icon-btn[1] | box.x | 715 | 387 | -328 | box |
| button.icon-btn[2] | box.x | 751 | 423 | -328 | box |
| div.win-controls | box.y | 6.5 | 1 | -5.5 | box |
| div.win-controls | box.h | 32 | 43 | 11 | box |

实现有原型无（类型.类 → 数）：Border.-×3, TextBlock.-×1

### dark / statusbar

映射 13 条；超差 27；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 4 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | font.size | 11.5 | 12.5 | 1.0 | attr |
|  | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.sb-left | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.sb-left | box.w | 350 | 775 | 425 | box |
| div.sb-left | box.h | 15 | 17 | 2 | box |
| div.sb-left > span.dot.dot-ok | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left > span.dot.dot-ok | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.sb-left > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-left > span | box.x | 30 | 33 | 3 | box |
| div.sb-left > span | box.w | 130.5 | 258 | 127.5 | box |
| div.sb-left > span | box.h | 15 | 17 | 2 | box |
| div.sb-center | box.x | 377 | 301 | -76 | box |
| div.sb-center | box.w | 125.5 | 94 | -31.5 | box |
| div.sb-center | box.h | 15 | 17 | 2 | box |
| div.sb-center > span.rate-down | font.weight | 600 | 400 | -200 | attr |
| div.sb-center > span.rate-down | font.color | #6CCB5F | #C8C8C8 |  | attr |
| div.sb-center > span.rate-up | font.weight | 600 | 400 | -200 | attr |
| div.sb-center > span.rate-up | font.color | #4CC2FF | #C8C8C8 |  | attr |
| div.sb-right | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.sb-right | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.sb-right | box.x | 515 | 790 | 275 | box |
| div.sb-right | box.y | 573 | 575.5 | 2.5 | box |
| div.sb-right | box.w | 350 | 75 | -275 | box |
| div.sb-right | box.h | 21 | 16 | -5 | box |
| div.sb-right > span | box.x | 706 | 790 | 84 | box |
| div.sb-right > span | box.w | 86 | 33 | -53 | box |

- 豁免 `div.sb-center > span.rate-down > span.rate-down-v`：数值子 span 无独立实现元素（合并块）；数据值
- 豁免 `div.sb-center > span.rate-up > span.rate-up-v`：数值子 span 无独立实现元素（合并块）；数据值
- 豁免 `div.sb-right > span > span`：连接数值子 span 无独立实现元素；数据值
- 豁免 `div.sb-right > button.ver-item`：取证跳过更新检查（方案 §4.1-3），版本项按「无可用更新」纯文本呈现；原型演示为有更新按钮态

### dark / infobar-guard

映射 3 条；超差 8；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
|  | border.top.color | #4CC2FF38 | #4CC2FF29 |  | attr |
|  | border.right.color | #4CC2FF38 | #4CC2FF29 |  | attr |
|  | border.bottom.color | #4CC2FF38 | #4CC2FF29 |  | attr |
|  | border.left.color | #4CC2FF38 | #4CC2FF29 |  | attr |
|  | margin.top | 0.0 | 96 | 96.0 | attr |
|  | margin.right | 0.0 | 20 | 20.0 | attr |
| span.grow | margin.left | 0.0 | 10 | 10.0 | attr |
| span.grow | box.w | 312 | 322 | 10 | box |

### dark / tabs

映射 13 条；超差 24；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）0 组 0 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| button.on | radius.tl | 6.0 | 0 | -6.0 | attr |
| button.on | radius.tr | 6.0 | 0 | -6.0 | attr |
| button.on | radius.tl | 6.0 | 0 | -6.0 | attr |
| button.on | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[1] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[1] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[1] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[1] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[2] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[2] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[2] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[2] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[3] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[3] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[3] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[3] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[4] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[4] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[4] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[4] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[5] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[5] | radius.tr | 6.0 | 0 | -6.0 | attr |
| button[5] | radius.tl | 6.0 | 0 | -6.0 | attr |
| button[5] | radius.tr | 6.0 | 0 | -6.0 | attr |

### dark / page-proxy

映射 128 条；超差 452；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）8 组 87 个；豁免 27 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.proxy-toolbar > span.page-title | box.y | 160 | 153 | -7 | box |
| div.proxy-toolbar > span.page-title | box.h | 20 | 34 | 14 | box |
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
| div.proxy-toolbar > button.btn.btn-sm | box.x | 583.5 | 576 | -7.5 | box |
| div.proxy-toolbar > button.btn.btn-sm | box.w | 88 | 111 | 23 | box |
| div.proxy-toolbar > button.btn.btn-sm | text | 复制命令 | 复制代理命令 |  | text |
| div.proxy-toolbar > span.tun-ctl | box.x | 683.5 | 699 | 15.5 | box |
| div.proxy-toolbar > span.tun-ctl | box.y | 162 | 157 | -5 | box |
| div.proxy-toolbar > span.tun-ctl | box.w | 61.5 | 160 | 98.5 | box |
| div.proxy-toolbar > span.tun-ctl | box.h | 16 | 26 | 10 | box |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.top.color | #4CC2FF | - |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.right.color | #4CC2FF | - |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.bottom.color | #4CC2FF | - |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | border.left.color | #4CC2FF | - |  | attr |
| div.proxy-toolbar > span.tun-ctl > button.switch.mini | box.x | 683.5 | 699 | 15.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.x | 721.5 | 737 | 15.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.y | 162.5 | 157 | -5.5 | box |
| div.proxy-toolbar > span.tun-ctl > span.tun-lbl | box.h | 15 | 26 | 11 | box |
| div.proxy-toolbar > select.field | explicit.h | 26.0 | None |  | attr |
| div.proxy-toolbar > select.field | box.x | 757 | 767 | 10 | box |
| div.proxy-toolbar > select.field | text |  | mixed |  | text |
| div.zone[1] | box.w | 828 | 838 | 10 | box |
| div.zone[1] | box.h | 164 | 166 | 2 | box |
| div.zone[1] > div.zone-head | box.y | 203 | 153 | -50 | box |
| div.zone[1] > div.zone-head | box.w | 828 | 555 | -273 | box |
| div.zone[1] > div.zone-head | box.h | 26 | 34 | 8 | box |
| div.zone[1] > div.zone-head > button.btn.btn-sm | box.x | 761 | 106 | -655 | box |
| div.zone[1] > div.zone-body | box.x | 21 | 67 | 46 | box |
| div.zone[1] > div.zone-body | box.y | 237 | 157 | -80 | box |
| div.zone[1] > div.zone-body | box.w | 828 | 166 | -662 | box |
| div.zone[1] > div.zone-body | box.h | 130 | 26 | -104 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.w | 828 | 838 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card | box.h | 130 | 132 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] | box.w | 826 | 836 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main | font.size | 12.5 | 11.5 | -1.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main | box.x | 38 | 117 | 79 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main | box.y | 253 | 208 | -45 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main | box.w | 536 | 66 | -470 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main | box.h | 34 | 16 | -18 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 | box.w | 536 | 50 | -486 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | font.weight | 600 | 400 | -200 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.y | 253.5 | 252 | -1.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line1 > span.sub | box.h | 15 | 17 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-main > span.line2 | box.w | 536 | 752 | 216 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > button.icon-btn.prov-hc | box.x | 768 | 790 | 22 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > button.icon-btn.prov-rf | box.x | 806 | 816 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | border.top.color | #383838 | - |  | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] | box.w | 826 | 836 | 10 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main | box.x | 38 | 22 | -16 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main | box.y | 316.5 | 238 | -78.5 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main | box.w | 536 | 836 | 300 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main | box.h | 36 | 130 | 94 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 | box.w | 536 | 50 | -486 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.sub | font.weight | 600 | 400 | -200 | attr |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.sub | box.w | 37 | 39 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.sub | box.h | 15 | 17 | 2 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line2 | box.w | 536 | 752 | 216 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > button.icon-btn.prov-hc | box.x | 768 | 790 | 22 | box |
| div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > button.icon-btn.prov-rf | box.x | 806 | 816 | 10 | box |
| div.zone[2] | box.y | 383 | 385 | 2 | box |
| div.zone[2] | box.w | 828 | 878 | 50 | box |
| div.zone[2] | box.h | 381 | 602 | 221 | box |
| div.zone[2] > div.zone-head | box.x | 21 | 38 | 17 | box |
| div.zone[2] > div.zone-head | box.y | 383 | 252 | -131 | box |
| div.zone[2] > div.zone-head | box.w | 828 | 752 | -76 | box |
| div.zone[2] > div.zone-head | box.h | 26 | 36 | 10 | box |
| div.zone[2] > div.zone-head > button.zone-caret | box.y | 385 | 387 | 2 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.x | 51 | 53 | 2 | box |
| div.zone[2] > div.zone-head > span.zone-title | box.y | 387.5 | 389 | 1.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.x | 370 | 38 | -332 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.y | 388 | 252 | -136 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] | box.w | 84 | 752 | 668 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.top.color | #4CC2FF | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.right.color | #4CC2FF | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.bottom.color | #4CC2FF | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | border.left.color | #4CC2FF | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | box.x | 370 | 99 | -271 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.x | 462 | 22 | -440 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.y | 388 | 303 | -85 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.w | 72.5 | 836 | 763.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | box.h | 16 | 65 | 49 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] | text | 信号条 | 延迟历史 |  | text |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.top.color | #4CC2FF | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.right.color | #4CC2FF | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.bottom.color | #4CC2FF | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | border.left.color | #4CC2FF | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.x | 462 | 193 | -269 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.x | 542.5 | 38 | -504.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.y | 388 | 317 | -71 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.w | 107 | 752 | 645 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] | box.h | 16 | 36 | 20 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.top.color | #C8C8C8 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.right.color | #C8C8C8 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.bottom.color | #C8C8C8 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | border.left.color | #C8C8C8 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.x | 542.5 | 287 | -255.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.x | 657.5 | 38 | -619.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.y | 388 | 317 | -71 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | box.w | 95.5 | 752 | 656.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] | text | 隐藏不可用 | 隐藏不可用节点 |  | text |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.top.color | #C8C8C8 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.right.color | #C8C8C8 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.bottom.color | #C8C8C8 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | border.left.color | #C8C8C8 | - |  | attr |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.x | 657.5 | 404 | -253.5 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | box.y | 388 | 390 | 2 | box |
| div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini | state | checked | - |  | state |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.x | 761 | 533 | -228 | box |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.y | 383 | 385 | 2 | box |
| div.zone[2] > div.zone-head > button.btn.btn-sm | box.w | 88 | 570 | 482 | box |
| div.zone[2] > div.zone-head > button.btn.btn-sm | text | 测速全部 | ⚡ 全部测速 |  | text |
| div.zone[2] > div.zone-body | box.y | 417 | 385 | -32 | box |
| div.zone[2] > div.zone-body | box.w | 828 | 878 | 50 | box |
| div.zone[2] > div.zone-body | box.h | 347 | 26 | -321 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.y | 417 | 419 | 2 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.w | 828 | 878 | 50 | box |
| div.zone[2] > div.zone-body > div.card.group-card | box.h | 214 | 246 | 32 | box |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | border.bottom.color | #383838 | #3838388C |  | attr |
| div.zone[2] > div.zone-body > div.card.group-card > div.group-head | box.y | 418 | 420 | 2 | box |

实现有原型无（类型.类 → 数）：Border.-×38, TextBlock.-×22, Border.rowdiv×2, Border.card×5, Border.group-head×5, ContentControl.pill accent×5, TextBlock.sub×5, Button.sm×5

- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage`：fixture 订阅无流量配额数据（file provider 无 userinfo），原型演示用量条不在取证数据态
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage`：同上：无配额数据
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > div.usage > i`：同上：无配额数据
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[1] > div.prov-usage > span.quota`：同上：无配额数据
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-main > span.line1 > span.pill.pill-warn`：fixture 订阅无到期日数据（原型演示有到期 pill）
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage`：无配额数据（同上）
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger`：无配额数据（同上）
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > div.usage.danger > i`：无配额数据（同上）
- 豁免 `div.zone[1] > div.zone-body > div.card.prov-card > div.prov-row[2] > div.prov-usage > span.quota`：无配额数据（同上）
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[2]`：信号格数随延迟数据态（占位节点超时），原型演示 120ms 满格
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[3]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[4]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow.selected > span.sig > i.on[5]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[2]`：信号格数随延迟数据态
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[3]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i.on[4]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[1] > span.sig > i`：同上（未点亮格）
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2]`：page-proxy 节点行虚拟化实现时序瞬态：dark 采集偶发未实现该行（light 5 行/dark 3 行），非结构缺失；同构 nrow[1] 已覆盖比对
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.pill.pill-muted.type-badge`：page-proxy 节点行虚拟化实现时序瞬态：dark 采集偶发未实现该行（light 5 行/dark 3 行），非结构缺失；同构 nrow[1] 已覆盖比对
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.pill.pill-muted.type-badge`：page-proxy 节点行虚拟化实现时序瞬态：dark 采集偶发未实现该行（light 5 行/dark 3 行），非结构缺失；同构 nrow[1] 已覆盖比对
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[2]`：信号格数随延迟数据态
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i.on[3]`：同上
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[1]`：同上（未点亮格）
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > span.sig.warn > i[2]`：同上（未点亮格）
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card > div.group-body > div.row.nrow[2] > button.icon-btn.n-test`：page-proxy 节点行虚拟化实现时序瞬态：dark 采集偶发未实现该行（light 5 行/dark 3 行），非结构缺失；同构 nrow[1] 已覆盖比对
- 豁免 `div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > span.pill.type-badge.fb-badge`：实现折叠卡头无类型徽章（B2 结构差距证据）；徽章机制由子组行 fb-badge 条覆盖
- 豁免 `div.zone[2] > div.zone-body > div.sub.empty-note`：内核运行态不显示空态引导（取证内核运行中；原型提取含该提示元素）

### dark / page-rules

映射 125 条；超差 845；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 1214 个；豁免 15 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.rule-stats | box.w | 828 | 838 | 10 | box |
| div.rule-stats > span.page-title | box.y | 156 | 153 | -3 | box |
| div.rule-stats > span.page-title | box.h | 20 | 26 | 6 | box |
| div.rule-stats > span.chip-stat[1] | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > b | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > b | box.y | 160 | 157.5 | -2.5 | box |
| div.rule-stats > span.chip-stat[1] > b | box.h | 12.5 | 17 | 4.5 | box |
| div.rule-stats > span.chip-stat[1] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[1] > span | box.y | 160.5 | 158 | -2.5 | box |
| div.rule-stats > span.chip-stat[1] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > b | font.lineHeight | 12.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > b | box.y | 160 | 157.5 | -2.5 | box |
| div.rule-stats > span.chip-stat[2] > b | box.h | 12.5 | 17 | 4.5 | box |
| div.rule-stats > span.chip-stat[2] > span | font.lineHeight | 11.5 | None |  | attr |
| div.rule-stats > span.chip-stat[2] > span | box.y | 160.5 | 158 | -2.5 | box |
| div.rule-stats > span.chip-stat[2] > span | box.h | 11.5 | 16 | 4.5 | box |
| div.rule-stats > label.mini-ctl | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.rule-stats > label.mini-ctl | font.color | #C8C8C8 | #FFFFFF |  | attr |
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
| div.rule-stats > label.mini-ctl > button.switch.mini | state | checked | - |  | state |
| div.action-row | box.w | 828 | 838 | 10 | box |
| div.action-row > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row > select.field[1] | text |  | 全部 |  | text |
| div.action-row > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row > span.search-wrap | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row > span.search-wrap | border.top | 0 | 1 | 1 | attr |
| div.action-row > span.search-wrap | border.right | 0 | 1 | 1 | attr |
| div.action-row > span.search-wrap | border.bottom | 0 | 1 | 1 | attr |
| div.action-row > span.search-wrap | border.left | 0 | 1 | 1 | attr |
| div.action-row > span.search-wrap | pad.right | 0.0 | 10 | 10.0 | attr |
| div.action-row > span.search-wrap | pad.left | 0.0 | 30 | 30.0 | attr |
| div.action-row > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row > span.pill.pill-muted | font.lineHeight | 11.0 | None |  | attr |
| div.action-row > span.pill.pill-muted | box.x | 791 | 511 | -280 | box |
| div.card.list | pad.top | 4.0 | 0 | -4.0 | attr |
| div.card.list | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card.list | pad.bottom | 4.0 | 0 | -4.0 | attr |
| div.card.list | pad.left | 4.0 | 0 | -4.0 | attr |
| div.card.list | box.w | 828 | 838 | 10 | box |
| div.card.list | box.h | 450 | 6282 | 5832 | box |
| div.card.list > div.row.rule-row[1] | box.x | 26 | 22 | -4 | box |
| div.card.list > div.row.rule-row[1] | box.y | 246 | 242 | -4 | box |
| div.card.list > div.row.rule-row[1] | box.w | 818 | 836 | 18 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.rule-match | box.x | 38 | 34 | -4 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.rule-match | box.y | 259 | 255 | -4 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.rule-match | box.w | 70.5 | 390 | 319.5 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | font.lineHeight | 10.5 | None |  | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | 16 | -2.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | box.x | 116.5 | 434 | 317.5 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | box.y | 257 | 254 | -3 | box |
| div.card.list > div.row.rule-row[1] > span.rule-target > span.pill.pill-muted.rule-type | font.lineHeight | 10.5 | None |  | attr |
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
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | font.color | #6CCB5F | #C8C8C8 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | font.lineHeight | 11.0 | None |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.top.color | #6CCB5F29 | #C8C8C829 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.right.color | #6CCB5F29 | #C8C8C829 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.bottom.color | #6CCB5F29 | #C8C8C829 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | border.left.color | #6CCB5F29 | #C8C8C829 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | box.x | 562 | 576 | 14 | box |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | box.y | 257 | 253 | -4 | box |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | font.color | #6CCB5F | #C8C8C8 |  | attr |
| div.card.list > div.row.rule-row[1] > span.pill.pill-ok.rule-policy | font.lineHeight | 11.0 | None |  | attr |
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
| div.card.list > div.row.rule-row[1] > span.rule-setcol | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[1] > span.rule-setcol | box.x | 664 | 678 | 14 | box |
| div.card.list > div.row.rule-row[1] > span.rule-setcol | box.y | 258.5 | 254.5 | -4.0 | box |
| div.card.list > div.row.rule-row[2] | box.x | 26 | 22 | -4 | box |
| div.card.list > div.row.rule-row[2] | box.y | 286 | 282 | -4 | box |
| div.card.list > div.row.rule-row[2] | box.w | 818 | 836 | 18 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.rule-match | box.x | 38 | 34 | -4 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.rule-match | box.y | 299 | 295 | -4 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.rule-match | box.w | 77.5 | 390 | 312.5 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | font.lineHeight | 10.5 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | 16 | -2.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | box.x | 123.5 | 434 | 310.5 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | box.y | 297 | 294 | -3 | box |
| div.card.list > div.row.rule-row[2] > span.rule-target > span.pill.pill-muted.rule-type | font.lineHeight | 10.5 | None |  | attr |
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
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | font.color | #6CCB5F | #C8C8C8 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | font.lineHeight | 11.0 | None |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.top.color | #6CCB5F29 | #C8C8C829 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.right.color | #6CCB5F29 | #C8C8C829 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.bottom.color | #6CCB5F29 | #C8C8C829 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | border.left.color | #6CCB5F29 | #C8C8C829 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | box.x | 562 | 576 | 14 | box |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | box.y | 297 | 293 | -4 | box |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | font.color | #6CCB5F | #C8C8C8 |  | attr |
| div.card.list > div.row.rule-row[2] > span.pill.pill-ok.rule-policy | font.lineHeight | 11.0 | None |  | attr |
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
| div.card.list > div.row.rule-row[2] > span.rule-setcol | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[2] > span.rule-setcol | box.x | 664 | 678 | 14 | box |
| div.card.list > div.row.rule-row[2] > span.rule-setcol | box.y | 298.5 | 294.5 | -4.0 | box |
| div.card.list > div.row.rule-row[3] | box.x | 26 | 22 | -4 | box |
| div.card.list > div.row.rule-row[3] | box.y | 326 | 322 | -4 | box |
| div.card.list > div.row.rule-row[3] | box.w | 818 | 836 | 18 | box |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.rule-match | box.x | 38 | 34 | -4 | box |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.rule-match | box.y | 339 | 335 | -4 | box |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.rule-match | box.w | 42 | 390 | 348 | box |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | font.lineHeight | 10.5 | None |  | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.tl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.tr | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.br | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | radius.bl | 9.0 | 8 | -1.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | pad.right | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | pad.left | 8.0 | 6 | -2.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | margin.left | 0.0 | 10 | 10.0 | attr |
| div.card.list > div.row.rule-row[3] > span.rule-target > span.pill.pill-muted.rule-type | explicit.h | 18.0 | 16 | -2.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×329, TextBlock.-×301, TextBlock.sub×146, ContentControl.pill×146, ContentControl.pill type-badge×146, TextBlock.mono×146

- 豁免 `div.card.list > div.row.rule-row[1] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[2] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[3] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[4] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[5] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[6] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[7] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[8] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[9] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[10] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.list > div.row.rule-row[11] > span.rule-target`：A9 行重构：target 容器拆为 DockPanel 内独立 mono 文本+类型徽章，无 1:1 容器；子元素 rule-match/rule-type 已分别映射比对
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button.on > span.cnt`：实现计数并入签文案，无独立 cnt 元素
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[1] > span.cnt`：同上
- 豁免 `div.card.card-pad.ov-card > div.ov-tabs > button[2] > span.cnt`：同上
- 豁免 `div.card.card-pad.ov-card > textarea.code-area`：实现覆写为目录文件式（FR-R01-18），无内嵌 textarea；形态差异登记 B7

### dark / page-conn

映射 105 条；超差 433；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）2 组 22 个；豁免 16 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.action-row[1] | box.w | 828 | 838 | 10 | box |
| div.action-row[1] > span.page-title | box.y | 160 | 153 | -7 | box |
| div.action-row[1] > span.page-title | box.h | 20 | 34 | 14 | box |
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
| div.action-row[1] > span.sub | box.x | 233 | 241 | 8 | box |
| div.action-row[1] > span.sub | box.w | 38.5 | 17 | -21.5 | box |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.top.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.right.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.bottom.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | border.left.color | #7E5A5E | #FF99A429 |  | attr |
| div.action-row[1] > button.btn.btn-danger.btn-sm | box.x | 761 | 282 | -479 | box |
| div.action-row[2] | box.w | 828 | 838 | 10 | box |
| div.action-row[2] > span.search-wrap | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row[2] > span.search-wrap | border.top | 0 | 1 | 1 | attr |
| div.action-row[2] > span.search-wrap | border.right | 0 | 1 | 1 | attr |
| div.action-row[2] > span.search-wrap | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[2] > span.search-wrap | border.left | 0 | 1 | 1 | attr |
| div.action-row[2] > span.search-wrap | pad.right | 0.0 | 10 | 10.0 | attr |
| div.action-row[2] > span.search-wrap | pad.left | 0.0 | 30 | 30.0 | attr |
| div.action-row[2] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[1] | text |  | 全部 |  | text |
| div.action-row[2] > select.field[2] | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field[2] | text |  | 默认顺序 |  | text |
| div.action-row[2] > label.mini-ctl | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.action-row[2] > label.mini-ctl | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | radius.tl | 8.0 | 6 | -2.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | radius.tr | 8.0 | 6 | -2.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | radius.br | 8.0 | 6 | -2.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | radius.bl | 8.0 | 6 | -2.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.top | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.top.color | #C8C8C8 | - |  | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.right | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.right.color | #C8C8C8 | - |  | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.bottom.color | #C8C8C8 | - |  | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.left | 1.0 | 0 | -1.0 | attr |
| div.action-row[2] > label.mini-ctl > button.switch.mini | border.left.color | #C8C8C8 | - |  | attr |
| div.card[1] | pad.top | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.bottom | 4.0 | 0 | -4.0 | attr |
| div.card[1] | pad.left | 4.0 | 0 | -4.0 | attr |
| div.card[1] | box.y | 249 | 245 | -4 | box |
| div.card[1] | box.w | 828 | 838 | 10 | box |
| div.card[1] | box.h | 650 | 530 | -120 | box |
| div.card[1] > div.list | box.x | 26 | 22 | -4 | box |
| div.card[1] > div.list | box.y | 254 | 246 | -8 | box |
| div.card[1] > div.list | box.w | 818 | 836 | 18 | box |
| div.card[1] > div.list | box.h | 640 | 528 | -112 | box |
| div.card[1] > div.list > div.conn-row2[1] | box.x | 26 | 22 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] | box.y | 254 | 246 | -8 | box |
| div.card[1] > div.list > div.conn-row2[1] | box.w | 818 | 836 | 18 | box |
| div.card[1] > div.list > div.conn-row2[1] | box.h | 64 | 66 | 2 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main | box.y | 260 | 252 | -8 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main | box.h | 52 | 54 | 2 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 | box.y | 260 | 252 | -8 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.y | 261 | 252 | -9 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.w | 89 | 176 | 87 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | font.lineHeight | 11.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 135 | 218 | 83 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 260 | 252 | -8 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l1 > span.pill.pill-ok | font.lineHeight | 11.0 | None |  | attr |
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
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l2 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l2 | box.y | 280 | 272 | -8 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l2 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l3 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l3 | box.y | 297 | 290 | -7 | box |
| div.card[1] > div.list > div.conn-row2[1] > div.c2-main > span.c2-l3 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[1] > button.icon-btn.c-close | margin.left | 0.0 | 8 | 8.0 | attr |
| div.card[1] > div.list > div.conn-row2[1] > button.icon-btn.c-close | box.x | 806 | 820 | 14 | box |
| div.card[1] > div.list > div.conn-row2[1] > button.icon-btn.c-close | box.y | 273 | 266 | -7 | box |
| div.card[1] > div.list > div.conn-row2[2] | box.x | 26 | 22 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] | box.y | 318 | 312 | -6 | box |
| div.card[1] > div.list > div.conn-row2[2] | box.w | 818 | 836 | 18 | box |
| div.card[1] > div.list > div.conn-row2[2] | box.h | 64 | 66 | 2 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main | box.y | 324 | 318 | -6 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main | box.h | 52 | 54 | 2 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 | box.y | 324 | 318 | -6 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.y | 325 | 318 | -7 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.w | 111 | 65 | -46 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | font.color | #4CC2FF | #6CCB5F |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | font.lineHeight | 11.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.top.color | #4CC2FF29 | #6CCB5F29 |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.right.color | #4CC2FF29 | #6CCB5F29 |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.bottom.color | #4CC2FF29 | #6CCB5F29 |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.left.color | #4CC2FF29 | #6CCB5F29 |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | box.x | 157 | 107 | -50 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | box.y | 324 | 318 | -6 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | box.w | 62 | 54 | -8 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | font.color | #4CC2FF | #6CCB5F |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | font.lineHeight | 11.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.top | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.top.color | #4CC2FF29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.right | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.right.color | #4CC2FF29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.bottom.color | #4CC2FF29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.left | 1.0 | 0 | -1.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | border.left.color | #4CC2FF29 | - |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | explicit.h | 18.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l1 > span.pill.pill-accent | text | 节点选择 | DIRECT |  | text |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l2 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l2 | box.y | 344 | 338 | -6 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l2 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l3 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l3 | box.y | 361 | 356 | -5 | box |
| div.card[1] > div.list > div.conn-row2[2] > div.c2-main > span.c2-l3 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[2] > button.icon-btn.c-close | margin.left | 0.0 | 8 | 8.0 | attr |
| div.card[1] > div.list > div.conn-row2[2] > button.icon-btn.c-close | box.x | 806 | 820 | 14 | box |
| div.card[1] > div.list > div.conn-row2[2] > button.icon-btn.c-close | box.y | 337 | 332 | -5 | box |
| div.card[1] > div.list > div.conn-row2[3] | box.x | 26 | 22 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] | box.y | 382 | 378 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] | box.w | 818 | 836 | 18 | box |
| div.card[1] > div.list > div.conn-row2[3] | box.h | 64 | 66 | 2 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main | box.y | 388 | 384 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main | box.h | 52 | 54 | 2 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 | box.y | 388 | 384 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > b | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > b | box.y | 389 | 384 | -5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > b | box.w | 111.5 | 65 | -46.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > b | box.h | 16 | 18 | 2 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | font.lineHeight | 11.0 | None |  | attr |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.x | 157.5 | 107 | -50.5 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | box.y | 388 | 384 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l1 > span.pill.pill-ok | font.lineHeight | 11.0 | None |  | attr |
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
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l2 | box.x | 38 | 34 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l2 | box.y | 408 | 404 | -4 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l2 | box.w | 760 | 778 | 18 | box |
| div.card[1] > div.list > div.conn-row2[3] > div.c2-main > span.c2-l3 | box.x | 38 | 34 | -4 | box |

实现有原型无（类型.类 → 数）：Border.-×16, TextBlock.-×6

- 豁免 `div.card[1] > div.list > div.conn-row2[9]`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > b`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l1 > span.pill.pill-danger`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l2`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > div.c2-main > span.c2-l3`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[9] > button.icon-btn.c-close`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10]`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > b`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l1 > span.pill.pill-ok`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l2`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > div.c2-main > span.c2-l3`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据
- 豁免 `div.card[1] > div.list > div.conn-row2[10] > button.icon-btn.c-close`：fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据

### dark / page-logs

映射 137 条；超差 1376；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）7 组 921 个；豁免 5 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| div.action-row[1] | box.y | 215 | 153 | -62 | box |
| div.action-row[1] | box.w | 828 | 838 | 10 | box |
| div.action-row[1] | box.h | 34 | 72 | 38 | box |
| div.action-row[1] > span.page-title | box.y | 222 | 153 | -69 | box |
| div.action-row[1] > span.page-title | box.h | 20 | 34 | 14 | box |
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
| div.action-row[1] > div.seg[2] | box.w | 214.5 | 174 | -40.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[1] | box.x | 241.5 | 243 | 1.5 | box |
| div.action-row[1] > div.seg[2] > button[1] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[1] | text | INFO | 错误 |  | text |
| div.action-row[1] > div.seg[2] > button[2] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[2] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[2] | box.w | 83 | 54 | -29 | box |
| div.action-row[1] > div.seg[2] > button[2] | text | WARNING | 警告 |  | text |
| div.action-row[1] > div.seg[2] > button[3] | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > div.seg[2] > button[3] | box.x | 383.5 | 355 | -28.5 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.y | 219 | 157 | -62 | box |
| div.action-row[1] > div.seg[2] > button[3] | box.w | 64.5 | 54 | -10.5 | box |
| div.action-row[1] > div.seg[2] > button[3] | text | ERROR | 信息 |  | text |
| div.action-row[1] > span.search-wrap | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.search-wrap | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.search-wrap | radius.br | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.search-wrap | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.action-row[1] > span.search-wrap | border.top | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.right | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.bottom | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | border.left | 0 | 1 | 1 | attr |
| div.action-row[1] > span.search-wrap | pad.right | 0.0 | 10 | 10.0 | attr |
| div.action-row[1] > span.search-wrap | pad.left | 0.0 | 30 | 30.0 | attr |
| div.action-row[1] > span.search-wrap > input.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[1] > span.search-wrap > input.field | box.x | 462.5 | 423 | -39.5 | box |
| div.action-row[1] > span.search-wrap > input.field | box.y | 217 | 153 | -64 | box |
| div.action-row[1] > span.pill.pill-muted | font.lineHeight | 11.0 | None |  | attr |
| div.action-row[1] > span.pill.pill-muted | box.x | 785 | 663 | -122 | box |
| div.action-row[1] > span.pill.pill-muted | box.y | 223 | 161 | -62 | box |
| div.action-row[1] > span.pill.pill-muted | box.w | 64 | 36 | -28 | box |
| div.action-row[2] > select.field | explicit.h | 30.0 | None |  | attr |
| div.action-row[2] > select.field | box.y | 265 | 195 | -70 | box |
| div.action-row[2] > select.field | text |  | info |  | text |
| div.action-row[2] > button.btn.btn-sm[1] | box.x | 686 | 197 | -489 | box |
| div.action-row[2] > button.btn.btn-sm[1] | box.y | 267 | 197 | -70 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.x | 784 | 295 | -489 | box |
| div.action-row[2] > button.btn.btn-sm[2] | box.y | 267 | 197 | -70 | box |
| div.card.log-table-wrap | box.y | 311 | 241 | -70 | box |
| div.card.log-table-wrap | box.w | 828 | 875 | 47 | box |
| div.card.log-table-wrap | box.h | 405 | 4834 | 4429 | box |
| div.card.log-table-wrap > table.log-table | box.y | 312 | 242 | -70 | box |
| div.card.log-table-wrap > table.log-table | box.w | 826 | 873 | 47 | box |
| div.card.log-table-wrap > table.log-table | box.h | 403 | 4832 | 4429 | box |
| div.card.log-table-wrap > table.log-table > thead | border.bottom | 0 | 1 | 1 | attr |
| div.card.log-table-wrap > table.log-table > thead | pad.top | 0.0 | 8 | 8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead | pad.right | 0.0 | 12 | 12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead | pad.bottom | 0.0 | 8 | 8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead | pad.left | 0.0 | 12 | 12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead | box.y | 312 | 242 | -70 | box |
| div.card.log-table-wrap > table.log-table > thead | box.w | 826 | 873 | 47 | box |
| div.card.log-table-wrap > table.log-table > thead > tr | box.x | 22 | 34 | 12 | box |
| div.card.log-table-wrap > table.log-table > thead > tr | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr | box.w | 826 | 849 | 23 | box |
| div.card.log-table-wrap > table.log-table > thead > tr | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | font.size | 11.0 | 11.5 | 0.5 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | font.weight | 600 | 400 | -200 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | explicit.w | 72.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.y | 312 | 202 | -110 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | box.h | 31.5 | 16 | -15.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[1] | text | 时间 | 内核等级 |  | text |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | explicit.w | 96.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.x | 94 | 34 | -60 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[2] | text | 来源 | 时间 |  | text |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | explicit.w | 88.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.x | 190 | 106 | -84 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[3] | text | 等级 | 来源 |  | text |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | border.bottom.color | #383838 | - |  | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.top | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.bottom | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.x | 278 | 202 | -76 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.y | 312 | 250 | -62 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.w | 570 | 88 | -482 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | box.h | 31.5 | 15 | -16.5 | box |
| div.card.log-table-wrap > table.log-table > thead > tr > th[4] | text | 消息 | 等级 |  | text |
| div.card.log-table-wrap > table.log-table > tbody | box.y | 343.5 | 274 | -69.5 | box |
| div.card.log-table-wrap > table.log-table > tbody | box.w | 826 | 873 | 47 | box |
| div.card.log-table-wrap > table.log-table > tbody | box.h | 371.5 | 4800 | 4428.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | pad.top | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | pad.right | 0.0 | 12 | 12.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | pad.bottom | 0.0 | 6 | 6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | pad.left | 0.0 | 12 | 12.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | box.y | 343.5 | 274 | -69.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | box.w | 826 | 873 | 47 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] | box.h | 31 | 40 | 9 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | border.bottom.color | #3838388C | - |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | pad.top | 6.0 | 0 | -6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | pad.right | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | pad.bottom | 6.0 | 0 | -6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | pad.left | 12.0 | 0 | -12.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | box.x | 22 | 34 | 12 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | box.y | 343.5 | 287 | -56.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td.t-time | box.h | 31 | 14 | -17 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | font.size | 11.5 | 10.5 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | radius.tl | 0.0 | 9 | 9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | radius.tr | 0.0 | 9 | 9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | radius.br | 0.0 | 9 | 9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | radius.bl | 0.0 | 9 | 9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | border.top | 0 | 1 | 1 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | border.right | 0 | 1 | 1 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | border.bottom.color | #3838388C | #C8C8C829 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | border.left | 0 | 1 | 1 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | pad.top | 6.0 | 0 | -6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | pad.right | 12.0 | 8 | -4.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | pad.bottom | 6.0 | 0 | -6.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] | pad.left | 12.0 | 8 | -4.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | font.color | #4CC2FF | #C8C8C8 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | font.lineHeight | 10.5 | None |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.top.color | #4CC2FF29 | #C8C8C829 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.right.color | #4CC2FF29 | #C8C8C829 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.bottom.color | #4CC2FF29 | #C8C8C829 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.left.color | #4CC2FF29 | #C8C8C829 |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.y | 350 | 285 | -65 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | box.w | 57.5 | 96 | 38.5 | box |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | font.size | 10.5 | 11.5 | 1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | font.color | #4CC2FF | #FFFFFF |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | font.lineHeight | 10.5 | None |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | radius.tl | 9.0 | 0 | -9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | radius.tr | 9.0 | 0 | -9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | radius.br | 9.0 | 0 | -9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | radius.bl | 9.0 | 0 | -9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.top.color | #4CC2FF29 | - |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.right.color | #4CC2FF29 | - |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.bottom.color | #4CC2FF29 | - |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | border.left.color | #4CC2FF29 | - |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | pad.right | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | pad.left | 8.0 | 0 | -8.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | explicit.h | 18.0 | None |  | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[1] > span.pill.pill-accent.src-b | text | Mihomo | 复制全部 |  | text |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | font.size | 11.5 | 10.5 | -1.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | radius.tl | 0.0 | 9 | 9.0 | attr |
| div.card.log-table-wrap > table.log-table > tbody > tr.log-line[1] > td[2] | radius.tr | 0.0 | 9 | 9.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×250, TextBlock.-×238, TextBlock.sub×1, TextBlock.mono sub×108, ContentControl.pill accent×108, ContentControl.pill×108, TextBlock.mono×108

- 豁免 `div.infobar`：实现日志页无「实时滚动」提示条（结构差距，B7/A11 取证记录）
- 豁免 `div.infobar > span.grow`：同上
- 豁免 `div.infobar > button.icon-btn`：同上
- 豁免 `div.action-row[2]`：实现无第二行（A11：全挤一行），内核等级下拉/复制/清空在首行——结构差距取证记录
- 豁免 `div.action-row[2] > span.sub`：实现无「内核等级」标签（A11）

### dark / page-net

映射 111 条；超差 455；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）6 组 75 个；豁免 29 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
| span.page-title | box.x | 21 | 23 | 2 | box |
| span.page-title | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[1] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[1] | box.h | 159 | 226 | 67 | box |
| div.card.card-pad.net-card[1] > div.card-title | box.x | 38 | 64 | 26 | box |
| div.card.card-pad.net-card[1] > div.card-title | box.w | 794 | 52 | -742 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.y | 235 | 259 | 24 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.w | 794 | 165 | -629 | box |
| div.card.card-pad.net-card[1] > div.port-grid | box.h | 50 | 28 | -22 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | margin.right | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | margin.bottom | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > label | text | HTTP 端口 | HTTP 代理端口 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | box.y | 255 | 258 | 3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[1] > input.field | text |  | 17891 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | margin.right | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | margin.bottom | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > label | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | box.y | 255 | 258 | 3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[2] > input.field | text |  | 17892 |  | text |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | margin.right | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | margin.bottom | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.x | 441 | 438 | -3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.x | 441 | 438 | -3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.y | 235 | 237 | 2 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > label | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | box.x | 441 | 438 | -3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | box.y | 255 | 258 | 3 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | box.w | 189.5 | 187 | -2.5 | box |
| div.card.card-pad.net-card[1] > div.port-grid > div.port-field[3] > input.field | text |  | 17890 |  | text |
| div.card.card-pad.net-card[1] > div.mini-row | margin.right | 0.0 | 12 | 12.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row | box.x | 38 | 239 | 201 | box |
| div.card.card-pad.net-card[1] > div.mini-row | box.y | 297 | 300 | 3 | box |
| div.card.card-pad.net-card[1] > div.mini-row | box.w | 794 | 187 | -607 | box |
| div.card.card-pad.net-card[1] > div.mini-row | box.h | 34 | 51 | 17 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt | box.y | 297 | 363 | 66 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt | box.w | 744 | 756 | 12 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt | box.h | 34 | 36 | 2 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | font.weight | 700 | 400 | -300 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | font.color | #FFFFFF | #C8C8C89E |  | attr |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.x | 38 | 51 | 13 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.y | 297 | 671.5 | 374.5 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | box.w | 744 | 198 | -546 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > b | text | 允许局域网连接 | 新增绕过条目，如 *.example.com |  | text |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.x | 38 | 239 | 201 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.y | 316 | 300 | -16 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | box.w | 744 | 187 | -557 | box |
| div.card.card-pad.net-card[1] > div.mini-row > div.txt > span.sub | text | 允许同一局域网内的其他设备通过本机代理上网 | Redirect 端口 |  | text |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.top.color | #C8C8C8 | - |  | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.right.color | #C8C8C8 | - |  | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.bottom.color | #C8C8C8 | - |  | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | border.left.color | #C8C8C8 | - |  | attr |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.x | 792 | 796 | 4 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | box.y | 304 | 371 | 67 | box |
| div.card.card-pad.net-card[1] > div.mini-row > button.switch | state | checked | - |  | state |
| div.card.card-pad.net-card[2] | box.x | 21 | 23 | 2 | box |
| div.card.card-pad.net-card[2] | box.y | 364 | 432 | 68 | box |
| div.card.card-pad.net-card[2] | box.w | 828 | 830 | 2 | box |
| div.card.card-pad.net-card[2] | box.h | 273 | 280 | 7 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] | box.y | 381 | 449 | 68 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] | box.w | 794 | 796 | 2 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.x | 38 | 66 | 28 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.y | 382.5 | 449 | 66.5 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.w | 744 | 52 | -692 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > span.card-title | box.h | 17 | 20 | 3 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.top.color | #4CC2FF | - |  | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.right.color | #4CC2FF | - |  | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.bottom.color | #4CC2FF | - |  | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | border.left.color | #4CC2FF | - |  | attr |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.x | 792 | 138 | -654 | box |
| div.card.card-pad.net-card[2] > div.mini-row[1] > button.switch | box.y | 381 | 449 | 68 | box |
| div.card.card-pad.net-card[2] > span.sub | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > span.sub | box.y | 413 | 383 | -30 | box |
| div.card.card-pad.net-card[2] > span.sub | box.w | 794 | 756 | -38 | box |
| div.card.card-pad.net-card[2] > span.sub | text | 绕过列表 · 以下地址不经过代理直连 | 允许同一局域网内的其他设备通过本机代理上网 |  | text |
| div.card.card-pad.net-card[2] > div.bypass-grid | box.x | 38 | 40 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid | box.y | 440 | 509 | 69 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid | box.w | 794 | 796 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid | box.h | 138 | 144 | 6 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.top.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.right.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.bottom.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | border.left.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | box.x | 49 | 51 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | box.y | 448 | 516 | 68 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > span | box.w | 350 | 354 | 4 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > button.icon-btn | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[1] > button.icon-btn | box.y | 444 | 513 | 69 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.top.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.right.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.bottom.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | border.left.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | box.y | 448 | 516 | 68 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > span | box.w | 350 | 354 | 4 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > button.icon-btn | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > button.icon-btn | box.x | 805 | 803 | -2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[2] > button.icon-btn | box.y | 444 | 513 | 69 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.top.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.right.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.bottom.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.left | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | border.left.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | pad.right | 4.0 | 0 | -4.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | pad.left | 10.0 | 0 | -10.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] | explicit.h | 30.0 | None |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | radius.br | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | box.x | 49 | 51 | 2 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | box.y | 484 | 552 | 68 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > span | box.w | 350 | 354 | 4 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > button.icon-btn | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[3] > button.icon-btn | box.y | 480 | 549 | 69 | box |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | radius.tl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | radius.tr | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | radius.br | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | radius.bl | 6.0 | 0 | -6.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | border.top | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | border.top.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | border.right | 1.0 | 0 | -1.0 | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | border.right.color | #383838 | - |  | attr |
| div.card.card-pad.net-card[2] > div.bypass-grid > div.bypass-item[4] | border.bottom | 1.0 | 0 | -1.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×28, TextPresenter.-×15, TextBlock.sub×4, TextBox.-×4, TextBlock.-×16, Border.bypass-box×8

- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4]`：实现缺「外部控制」字段（A5 取证证据，T2 补第六字段）
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > label`：同上
- 豁免 `div.card.card-pad.net-card[1] > div.port-grid > div.port-field[4] > input.field`：同上
- 豁免 `div.card.card-pad.net-card[3] > div.guard-status > span > span`：实现无上次检查时间子元素（守护关态）
- 豁免 `div.card.card-pad.net-card[3] > div.mini-row[2] > span.pill.pill-ok`：实现无「上次自愈」pill（守护关态无自愈历史）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > span.subm-check`：实现选中标记为行内 ✓ 字符+左缘 SelBar，无独立 check 元素
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line1 > span.diamond-badge`：fixture 无个性化合并覆写（◈ 徽标不呈现）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row.selected > div.sub-meta > span.line2`：实现无 URL 副行（结构差距同上）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row`：实现列表仅 realization 选中项（虚拟化），第二订阅行无对应容器（结构差距 B7）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta`：实现列表仅 realization 选中项（虚拟化），第二订阅行无对应容器（结构差距 B7）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line1`：第二行未 realization/无对应文本元素（虚拟化列表）
- 豁免 `div.card.card-pad.net-card[4] > div.list > div.subm-row > div.sub-meta > span.line2`：同上
- 豁免 `div.card.card-pad.net-card[4] > span.sub`：实现无「只读示意」提示（机器目标为本机，卡可用）
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1]`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.dot.dot-ok`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.name`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[1] > span.svc-lat`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2]`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.dot.dot-ok`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.name`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[2] > span.svc-lat`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3]`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.dot.dot-danger`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.name`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row[3] > span.svc-lat`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.dot.dot-muted`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.name`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行
- 豁免 `div.card.card-pad.net-card[5] > div.list > div.svc-row.off > span.svc-lat`：fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行

### dark / page-settings

映射 105 条；超差 567；未覆盖基线元素 0；孤儿（原型有实现无）0；孤儿（实现有原型无，按类型组）5 组 82 个；豁免 0 条

| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |
|---|---|---|---|---|---|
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
| div.settings-group[1] > div.card.scard | box.h | 386 | 391 | 5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.y | 215 | 223 | 8 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.y | 229.5 | 238 | 8.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > b | box.w | 714 | 180 | -534 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.x | 66 | 40 | -26 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.y | 248.5 | 303 | 54.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.w | 714 | 756 | 42 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | box.h | 15 | 34 | 19 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > div.txt > span | text | 登录 Windows 后自动启动 ClashBarX |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.top.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.right.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.bottom.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | border.left.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[1] > button.switch | box.y | 236.5 | 245 | 8.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.y | 279 | 288 | 9 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.y | 293.5 | 303 | 9.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > b | box.w | 714 | 495 | -219 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.x | 66 | 40 | -26 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.y | 312.5 | 368 | 55.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.w | 714 | 756 | 42 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | box.h | 15 | 34 | 19 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > div.txt > span | text | 启动时仅驻留托盘，不显示主窗 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.top.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.right.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.bottom.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | border.left.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[2] > button.switch | box.y | 300.5 | 310 | 9.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.y | 343 | 353 | 10 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.y | 357.5 | 368 | 10.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > b | box.w | 714 | 497 | -217 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | box.x | 66 | 40 | -26 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | box.y | 376.5 | 433 | 56.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | box.w | 714 | 756 | 42 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | box.h | 15 | 34 | 19 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > div.txt > span | text | 内核就绪后自动接管系统代理 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.top.color | #C8C8C8 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.right.color | #C8C8C8 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.bottom.color | #C8C8C8 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | border.left.color | #C8C8C8 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | box.y | 364.5 | 375 | 10.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[3] > button.switch | state | checked | - |  | state |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.y | 407 | 418 | 11 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.y | 421.5 | 433 | 11.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > b | box.w | 714 | 220 | -494 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | font.size | 11.5 | 11 | -0.5 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.y | 440.5 | 452 | 11.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > div.txt > span | box.w | 714 | 220 | -494 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | radius.tl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | radius.tr | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | radius.br | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | radius.bl | 10.0 | 6 | -4.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.top | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.top.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.right | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.right.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.bottom.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.left | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | border.left.color | #4CC2FF | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | box.x | 792 | 796 | 4 | box |
| div.settings-group[1] > div.card.scard > div.srow[4] > button.switch | box.y | 428.5 | 440 | 11.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom | 1.0 | 0 | -1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | border.bottom.color | #383838 | - |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.x | 22 | 24 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.y | 471 | 483 | 12 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] | box.w | 826 | 828 | 2 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.y | 485.5 | 498 | 12.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > b | box.w | 624 | 154 | -470 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | font.size | 11.5 | 11 | -0.5 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.y | 504.5 | 517 | 12.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > div.txt > span | box.w | 624 | 154 | -470 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.w | 130.0 | 150 | 20.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | explicit.h | 30.0 | None |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.x | 702 | 686 | -16 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | box.y | 487.5 | 500 | 12.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[5] > select.field | text |  | 简体中文 |  | text |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.y | 550 | 563 | 13 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > b | box.w | 580 | 165 | -415 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | font.size | 11.5 | 11 | -0.5 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.y | 569 | 582 | 13 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > div.txt > span | box.w | 580 | 165 | -415 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | font.size | 11.5 | 12.5 | 1.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | font.color | #C8C8C8 | #FFFFFF |  | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | radius.tl | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | radius.tr | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | radius.br | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | radius.bl | 0.0 | 6 | 6.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | border.top | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | border.right | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | border.left | 0 | 1 | 1 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | margin.right | 10.0 | 0 | -10.0 | attr |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | box.x | 658 | 686 | 28 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | box.y | 559.5 | 500 | -59.5 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | box.w | 84 | 150 | 66 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | box.h | 15 | 30 | 15 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > span.ver-note | text | v1.3.0 · 已是最新 |  |  | text |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.x | 764 | 740 | -24 | box |
| div.settings-group[1] > div.card.scard > div.srow[6] > button.btn.btn-sm | box.y | 554 | 567 | 13 | box |
| div.settings-group[2] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[2] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[2] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |
| div.settings-group[2] > span.group-label | box.x | 21 | 27 | 6 | box |
| div.settings-group[2] > span.group-label | box.y | 616 | 633 | 17 | box |
| div.settings-group[2] > span.group-label | box.w | 828 | 826 | -2 | box |
| div.settings-group[2] > div.card.scard | box.x | 21 | 23 | 2 | box |
| div.settings-group[2] > div.card.scard | box.y | 641 | 661 | 20 | box |
| div.settings-group[2] > div.card.scard | box.w | 828 | 830 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.y | 657 | 677 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > b | box.w | 562 | 205 | -357 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | font.size | 11.5 | 11 | -0.5 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.y | 676 | 696 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.txt > span | box.w | 562 | 205 | -357 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.x | 640 | 638 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.y | 657 | 677 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg | box.w | 192 | 198 | 6 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.x | 644 | 642 | -2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.y | 661 | 681 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button.on | state | selected | checked |  | state |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.y | 661 | 681 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[1] | box.w | 52 | 54 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.top | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.right | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.bottom | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | border.left | 0 | 1 | 1 | attr |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.x | 752 | 754 | 2 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.y | 661 | 681 | 20 | box |
| div.settings-group[2] > div.card.scard > div.srow > div.seg > button[2] | box.w | 76 | 78 | 2 | box |
| div.settings-group[3] > span.group-label | margin.bottom | 0.0 | 2 | 2.0 | attr |
| div.settings-group[3] > span.group-label | pad.left | 2.0 | 0 | -2.0 | attr |
| div.settings-group[3] > span.group-label | margin.left | 0.0 | 4 | 4.0 | attr |

实现有原型无（类型.类 → 数）：Border.-×31, TextBlock.sub×10, Border.rowdiv×16, TextBlock.-×24, Button.sm×1


## 系统性偏差组（面×类型×类集合，≥3 实例且 ≥80% 同向偏离 ≥1）

| 主题 | 面 | 类型 | 类 | 维度 | 实例数 | 方向 | 平均差 |
|---|---|---|---|---|---|---|---|
| light | titlebar | Button | icon-btn | x | 4 | - | -333.5 |
| light | statusbar | TextBlock |  | h | 7 | + | 0.71 |
| light | page-proxy | RadioButton | seg-item | w | 3 | + | 2.0 |
| light | page-proxy | Button | sm | x | 6 | - | -416.5 |
| light | page-proxy | StackPanel |  | y | 14 | - | -61.04 |
| light | page-proxy | ToggleButton | switch mini | x | 5 | - | -206.7 |
| light | page-proxy | ToggleButton | switch mini | y | 5 | + | 1.6 |
| light | page-proxy | TextBlock |  | h | 15 | + | 6.33 |
| light | page-proxy | Border | card | w | 4 | + | 40.0 |
| light | page-proxy | TextBlock | sub | h | 7 | + | 12.86 |
| light | page-proxy | Button | icon-btn | x | 8 | + | 33.0 |
| light | page-proxy | Border | group-head | y | 3 | + | 15.33 |
| light | page-proxy | Border | group-head | w | 3 | + | 50.0 |
| light | page-proxy | ContentControl | pill accent | x | 3 | - | -36.0 |
| light | page-proxy | ContentControl | pill accent | y | 3 | + | 15.0 |
| light | page-proxy | ListBoxItem |  | y | 4 | + | 2.0 |
| light | page-proxy | ListBoxItem |  | w | 4 | + | 50.0 |
| light | page-proxy | ContentControl | pill type-badge | y | 3 | + | 2.0 |
| light | page-proxy | ItemsControl |  | y | 3 | - | -167.17 |
| light | page-proxy | ItemsControl |  | h | 3 | + | 225.0 |
| light | page-proxy | Rectangle |  | x | 3 | + | 83.0 |
| light | page-proxy | Rectangle |  | y | 3 | - | -33.17 |
| light | page-proxy | Rectangle |  | h | 3 | + | 9.0 |
| light | page-rules | StackPanel |  | w | 9 | + | 132.5 |
| light | page-rules | ContentControl | pill | x | 12 | + | -10.5 |
| light | page-rules | ContentControl | pill | y | 12 | - | -3.67 |
| light | page-rules | Border | svc-row | x | 11 | - | -4.0 |
| light | page-rules | Border | svc-row | y | 11 | - | -4.0 |
| light | page-rules | Border | svc-row | w | 11 | + | 18.0 |
| light | page-rules | TextBlock | mono | x | 11 | - | -4.0 |
| light | page-rules | TextBlock | mono | y | 11 | - | -4.0 |
| light | page-rules | TextBlock | mono | w | 11 | + | 314.64 |
| light | page-rules | ContentControl | pill type-badge | x | 11 | + | 312.64 |
| light | page-rules | ContentControl | pill type-badge | y | 11 | - | -3.0 |
| light | page-rules | ContentControl | pill type-badge | h | 11 | - | -2.0 |
| light | page-rules | TextBlock | sub | x | 11 | + | 14.0 |
| light | page-rules | TextBlock | sub | y | 11 | - | -4.0 |
| light | page-rules | RadioButton | seg-item | y | 3 | + | 5860.0 |
| light | page-rules | RadioButton | seg-item | w | 3 | + | 134.33 |
| light | page-rules | Button | sm | x | 3 | - | -538.67 |
| light | page-rules | Button | sm | y | 3 | + | 5698.0 |
| light | page-conn | StackPanel |  | x | 20 | - | -3.4 |
| light | page-conn | StackPanel |  | w | 20 | + | 16.3 |
| light | page-conn | TextBlock | sub | x | 17 | - | -3.29 |
| light | page-conn | TextBlock | sub | w | 17 | + | 15.68 |
| light | page-conn | TextBlock | sub | h | 17 | + | 1.0 |
| light | page-conn | Border | conn-row2 | x | 8 | - | -4.0 |
| light | page-conn | Border | conn-row2 | w | 8 | + | 18.0 |
| light | page-conn | Border | conn-row2 | h | 8 | + | 2.0 |
| light | page-conn | TextBlock |  | x | 8 | - | -4.0 |
| light | page-conn | TextBlock |  | h | 8 | + | 2.0 |
| light | page-conn | Button | icon-btn | x | 8 | + | 14.0 |
| light | page-logs | ToggleButton | seg-item | y | 5 | - | -62.0 |
| light | page-logs | ContentControl | pill | w | 14 | + | 38.25 |
| light | page-logs | TextBlock | sub | x | 4 | - | -55.25 |
| light | page-logs | TextBlock | sub | y | 4 | - | -74.0 |
| light | page-logs | TextBlock | sub | h | 4 | - | -16.25 |
| light | page-logs | Border | svc-row | w | 12 | + | 47.0 |
| light | page-logs | Border | svc-row | h | 12 | + | 9.04 |
| light | page-logs | TextBlock | mono sub | x | 12 | + | 12.0 |
| light | page-logs | TextBlock | mono sub | h | 12 | - | -16.96 |
| light | page-logs | TextBlock | mono | x | 12 | + | 12.0 |
| light | page-logs | TextBlock | mono | w | 12 | + | 23.0 |
| light | page-logs | TextBlock | mono | h | 12 | - | -16.88 |
| light | page-logs | ContentControl | pill accent | w | 11 | + | 35.55 |
| light | page-net | Border | card pad | x | 5 | + | 2.0 |
| light | page-net | Border | card pad | y | 5 | + | 48.0 |
| light | page-net | Border | card pad | w | 5 | + | 2.0 |
| light | page-net | TextBlock | card-title | x | 5 | + | 26.8 |
| light | page-net | TextBlock | card-title | y | 5 | + | 47.4 |
| light | page-net | TextBlock | card-title | w | 5 | - | -719.4 |
| light | page-net | TextBlock | card-title | h | 5 | + | 1.8 |
| light | page-net | StackPanel |  | x | 11 | + | 19.41 |
| light | page-net | StackPanel |  | y | 11 | + | 26.82 |
| light | page-net | TextBlock | sub | w | 5 | - | -120.5 |
| light | page-net | TextBlock | sub | h | 5 | + | 1.0 |
| light | page-net | TextBox |  | y | 5 | + | -39.2 |
| light | page-net | TextBox |  | w | 5 | - | -152.9 |
| light | page-net | TextBlock |  | y | 3 | + | 244.0 |
| light | page-net | ToggleButton | switch | y | 3 | + | 70.0 |
| light | page-net | TextBox | mono bypass-input | y | 8 | + | 68.0 |
| light | page-net | TextBox | mono bypass-input | w | 8 | + | 4.0 |
| light | page-net | TextBox | mono bypass-input | h | 8 | + | 1.5 |
| light | page-net | Button | icon-btn | y | 8 | + | 69.0 |
| light | page-net | Button | sm | y | 8 | + | 37.12 |
| light | page-settings | TextBlock |  | y | 22 | + | 50.64 |
| light | page-settings | TextBlock |  | w | 22 | - | -310.43 |
| light | page-settings | TextBlock |  | h | 22 | + | 1.05 |
| light | page-settings | Border | card | x | 6 | + | 2.0 |
| light | page-settings | Border | card | y | 6 | + | 53.67 |
| light | page-settings | Border | card | w | 6 | + | 2.0 |
| light | page-settings | Border | srow | x | 17 | + | 2.0 |
| light | page-settings | Border | srow | y | 17 | + | 31.47 |
| light | page-settings | Border | srow | w | 17 | + | 2.0 |
| light | page-settings | StackPanel |  | x | 18 | - | -29.17 |
| light | page-settings | StackPanel |  | y | 18 | + | 49.56 |
| light | page-settings | StackPanel |  | w | 18 | + | 25.08 |
| light | page-settings | StackPanel |  | h | 18 | + | 16.72 |
| light | page-settings | ToggleButton | switch | x | 8 | + | 4.62 |
| light | page-settings | ToggleButton | switch | y | 8 | + | 23.75 |
| light | page-settings | TextBlock | sub | y | 13 | + | 52.38 |
| light | page-settings | TextBlock | sub | w | 13 | - | -509.77 |
| light | page-settings | Button | sm | y | 11 | + | 60.0 |
| light | page-settings | RadioButton | seg-item | y | 3 | + | 20.0 |
| light | page-settings | RadioButton | seg-item | w | 3 | + | 2.0 |
| dark | titlebar | Button | icon-btn | x | 4 | - | -333.5 |
| dark | statusbar | TextBlock |  | h | 7 | + | 0.71 |
| dark | page-proxy | RadioButton | seg-item | w | 3 | + | 2.0 |
| dark | page-proxy | Button | sm | x | 6 | - | -416.5 |
| dark | page-proxy | StackPanel |  | y | 14 | - | -61.04 |
| dark | page-proxy | ToggleButton | switch mini | x | 5 | - | -206.7 |
| dark | page-proxy | ToggleButton | switch mini | y | 5 | + | 1.6 |
| dark | page-proxy | Border | card | w | 4 | + | 40.0 |
| dark | page-proxy | TextBlock | sub | h | 7 | + | 12.86 |
| dark | page-proxy | Button | icon-btn | x | 7 | + | 30.57 |
| dark | page-proxy | Border | group-head | y | 3 | + | 15.33 |
| dark | page-proxy | Border | group-head | w | 3 | + | 50.0 |
| dark | page-proxy | ContentControl | pill accent | x | 3 | - | -36.0 |
| dark | page-proxy | ContentControl | pill accent | y | 3 | + | 15.0 |
| dark | page-proxy | ListBoxItem |  | y | 3 | + | 2.0 |
| dark | page-proxy | ListBoxItem |  | w | 3 | + | 50.0 |
| dark | page-proxy | ItemsControl |  | y | 3 | - | -167.17 |
| dark | page-proxy | ItemsControl |  | h | 3 | + | 225.0 |
| dark | page-proxy | Rectangle |  | x | 3 | + | 83.0 |
| dark | page-proxy | Rectangle |  | y | 3 | - | -33.17 |
| dark | page-proxy | Rectangle |  | h | 3 | + | 9.0 |
| dark | page-rules | StackPanel |  | w | 9 | + | 132.5 |
| dark | page-rules | ContentControl | pill | x | 12 | + | -10.5 |
| dark | page-rules | ContentControl | pill | y | 12 | - | -3.67 |
| dark | page-rules | Border | svc-row | x | 11 | - | -4.0 |
| dark | page-rules | Border | svc-row | y | 11 | - | -4.0 |
| dark | page-rules | Border | svc-row | w | 11 | + | 18.0 |
| dark | page-rules | TextBlock | mono | x | 11 | - | -4.0 |
| dark | page-rules | TextBlock | mono | y | 11 | - | -4.0 |
| dark | page-rules | TextBlock | mono | w | 11 | + | 314.64 |
| dark | page-rules | ContentControl | pill type-badge | x | 11 | + | 312.64 |
| dark | page-rules | ContentControl | pill type-badge | y | 11 | - | -3.0 |
| dark | page-rules | ContentControl | pill type-badge | h | 11 | - | -2.0 |
| dark | page-rules | TextBlock | sub | x | 11 | + | 14.0 |
| dark | page-rules | TextBlock | sub | y | 11 | - | -4.0 |
| dark | page-rules | RadioButton | seg-item | y | 3 | + | 5860.0 |
| dark | page-rules | RadioButton | seg-item | w | 3 | + | 134.33 |
| dark | page-rules | Button | sm | x | 3 | - | -538.67 |
| dark | page-rules | Button | sm | y | 3 | + | 5698.0 |
| dark | page-conn | StackPanel |  | x | 20 | - | -3.4 |
| dark | page-conn | StackPanel |  | w | 20 | + | 16.3 |
| dark | page-conn | TextBlock | sub | x | 17 | - | -3.29 |
| dark | page-conn | TextBlock | sub | w | 17 | + | 15.68 |
| dark | page-conn | TextBlock | sub | h | 17 | + | 1.0 |
| dark | page-conn | Border | conn-row2 | x | 8 | - | -4.0 |
| dark | page-conn | Border | conn-row2 | w | 8 | + | 18.0 |
| dark | page-conn | Border | conn-row2 | h | 8 | + | 2.0 |
| dark | page-conn | TextBlock |  | x | 8 | - | -4.0 |
| dark | page-conn | TextBlock |  | h | 8 | + | 2.0 |
| dark | page-conn | Button | icon-btn | x | 8 | + | 14.0 |
| dark | page-logs | ToggleButton | seg-item | y | 5 | - | -62.0 |
| dark | page-logs | ContentControl | pill | w | 14 | + | 38.25 |
| dark | page-logs | TextBlock | sub | x | 4 | - | -55.25 |
| dark | page-logs | TextBlock | sub | y | 4 | - | -74.0 |
| dark | page-logs | TextBlock | sub | h | 4 | - | -16.25 |
| dark | page-logs | Border | svc-row | w | 12 | + | 47.0 |
| dark | page-logs | Border | svc-row | h | 12 | + | 9.04 |
| dark | page-logs | TextBlock | mono sub | x | 12 | + | 12.0 |
| dark | page-logs | TextBlock | mono sub | h | 12 | - | -16.96 |
| dark | page-logs | TextBlock | mono | x | 12 | + | 12.0 |
| dark | page-logs | TextBlock | mono | w | 12 | + | 23.0 |
| dark | page-logs | TextBlock | mono | h | 12 | - | -16.88 |
| dark | page-logs | ContentControl | pill accent | w | 11 | + | 35.55 |
| dark | page-net | Border | card pad | x | 5 | + | 2.0 |
| dark | page-net | Border | card pad | y | 5 | + | 48.0 |
| dark | page-net | Border | card pad | w | 5 | + | 2.0 |
| dark | page-net | TextBlock | card-title | x | 5 | + | 26.8 |
| dark | page-net | TextBlock | card-title | y | 5 | + | 47.4 |
| dark | page-net | TextBlock | card-title | w | 5 | - | -719.4 |
| dark | page-net | TextBlock | card-title | h | 5 | + | 1.8 |
| dark | page-net | StackPanel |  | x | 11 | + | 19.41 |
| dark | page-net | StackPanel |  | y | 11 | + | 26.82 |
| dark | page-net | TextBlock | sub | w | 5 | - | -120.5 |
| dark | page-net | TextBlock | sub | h | 5 | + | 1.0 |
| dark | page-net | TextBox |  | y | 5 | + | -39.2 |
| dark | page-net | TextBox |  | w | 5 | - | -152.9 |
| dark | page-net | TextBlock |  | y | 3 | + | 244.0 |
| dark | page-net | ToggleButton | switch | y | 3 | + | 70.0 |
| dark | page-net | TextBox | mono bypass-input | y | 8 | + | 68.0 |
| dark | page-net | TextBox | mono bypass-input | w | 8 | + | 4.0 |
| dark | page-net | TextBox | mono bypass-input | h | 8 | + | 1.5 |
| dark | page-net | Button | icon-btn | y | 8 | + | 69.0 |
| dark | page-net | Button | sm | y | 8 | + | 37.12 |
| dark | page-settings | TextBlock |  | y | 22 | + | 50.64 |
| dark | page-settings | TextBlock |  | w | 22 | - | -310.43 |
| dark | page-settings | TextBlock |  | h | 22 | + | 1.05 |
| dark | page-settings | Border | card | x | 6 | + | 2.0 |
| dark | page-settings | Border | card | y | 6 | + | 53.67 |
| dark | page-settings | Border | card | w | 6 | + | 2.0 |
| dark | page-settings | Border | srow | x | 17 | + | 2.0 |
| dark | page-settings | Border | srow | y | 17 | + | 31.47 |
| dark | page-settings | Border | srow | w | 17 | + | 2.0 |
| dark | page-settings | StackPanel |  | x | 18 | - | -29.17 |
| dark | page-settings | StackPanel |  | y | 18 | + | 49.56 |
| dark | page-settings | StackPanel |  | w | 18 | + | 25.08 |
| dark | page-settings | StackPanel |  | h | 18 | + | 16.72 |
| dark | page-settings | ToggleButton | switch | x | 8 | + | 4.62 |
| dark | page-settings | ToggleButton | switch | y | 8 | + | 23.75 |
| dark | page-settings | TextBlock | sub | y | 13 | + | 52.38 |
| dark | page-settings | TextBlock | sub | w | 13 | - | -509.77 |
| dark | page-settings | Button | sm | y | 11 | + | 60.0 |
| dark | page-settings | RadioButton | seg-item | y | 3 | + | 20.0 |
| dark | page-settings | RadioButton | seg-item | w | 3 | + | 2.0 |

## 总计：超差 8403；未覆盖 0；原型孤儿 0；实现孤儿 4819