# VISUAL_TUNING_LOG（IL29G5 第三轮 · BOSS 在场实时调整登记）

依据 `VISUAL_ALIGN_PLAN.md` §14.6。条目按 TL-xx 顺序编号。
判定口径：BOSS 要的等于基线 → 「差距·照基线」；与基线不同 → 「BOSS 定值」（并在 `tools/visual-map.json` 加 `waive` 指向本条目）。
「BOSS 是否确认」以 BOSS 复看认可为准；未复看前记「待复看」。

---

## TL-01 代理页滚动来回跳、看不到最上面
- 时间：2026-12-14（BOSS 在场第一轮）
- 面：代理页（proxy）
- BOSS 原话：「代理里面为啥总是来回跳呢？我想看看最上面都不行。」
- 判定：差距·照基线（滚动应可控、进页在顶）
- 根因/锚点：TabControl 模板共享 ScrollViewer（`Themes/Controls.axaml:846`）切页偏移残留；轮询刷新改变内容高度时偏移被夹取产生跳动
- 修前：进代理页停留上一页偏移；刷新时跳动
- 修后：六页统一单 ScrollViewer（移除 net/settings 嵌套内层）；切页 ResetPageScroll 归顶（`MainWindow.axaml.cs` SelectionChanged + Loaded 各清一次）
- BOSS 是否确认：待复看

## TL-02 规则页进来默认在列表底部
- 时间：2026-12-14
- 面：规则页（rules）
- BOSS 原话：「规则里面也是，进来默认都在列表底部而不是上部。」
- 判定：差距·照基线
- 根因/锚点：同 TL-01 共享 ScrollViewer 偏移残留（`Themes/Controls.axaml:846`）
- 修前：进规则页停在底部
- 修后：切页归顶（同 TL-01 ResetPageScroll），进规则页在列表顶部
- BOSS 是否确认：待复看

## TL-03 服务连通性找不到添加入口
- 时间：2026-12-14
- 面：网络页（net）服务连通性卡
- BOSS 原话：「服务连通性里面，没找到从哪里添加呀？看图。」
- 判定：差距·照基线（添加钮应可见可达）
- 根因/锚点：添加钮存在（`MainWindow.axaml:1400` BeginAddCommand）但被状态栏遮挡/滚不到（同 TL-05 嵌套 ScrollViewer）
- 修前：空态只见「暂无服务」，添加钮不可见
- 修后：滚动修复后添加钮（BeginAddCommand，`MainWindow.axaml:1400`）随页滚可达可见；空态「暂无服务」下方即「添加…」
- BOSS 是否确认：待复看

## TL-04 状态栏「连接」偏高、与左侧不在一行
- 时间：2026-12-14
- 面：状态栏（statusbar）
- BOSS 原话：「底部状态栏，连接太高了，你自己看截图，跟其他的都不在一行里。」
- 判定：差距·照基线（右簇与左簇同一垂直基线）
- 根因/锚点：右簇版本项按钮（ver-item，有更新时可见）撑高右 StackPanel，`StatusStripMisc` 文本在簇内顶对齐（`MainWindow.axaml:152-167`）
- 修前：「连接 0」/版本项高于左侧状态文
- 修后：右簇 StatusStripMisc / 版本 Grid / 版本 TextBlock 均 VerticalAlignment=Center（`MainWindow.axaml:152-167`），与左簇同一垂直基线
- BOSS 是否确认：待复看

## TL-05 所有页面进来不在顶部 + 内容底部被状态栏挡住
- 时间：2026-12-14
- 面：全部六页（proxy/rules/conn/logs/net/settings）
- BOSS 原话：「我发现是不是所有页面进来都默认不在顶部？还有你看这2个截图，都被挡住了」
- 判定：差距·照基线
- 根因/锚点：共享 ScrollViewer 偏移残留（进页不在顶）；网络/设置页内层 ScrollViewer（`MainWindow.axaml:1095`、`:1435`）嵌套于外层致内容底量错、被状态栏遮
- 修前：进页不在顶；net/settings 末行被状态栏盖住
- 修后：移除 net/settings 内层 ScrollViewer（`MainWindow.axaml` 原 1095/1435）统一外层单滚动；切页归顶；内容底对齐状态栏上缘不再被遮
- BOSS 是否确认：待复看

## TL-06 托盘右键菜单弹出位置不对
- 时间：2026-12-14
- 面：托盘菜单（menu-tray）
- BOSS 原话：「托盘邮件菜单弹出位置不对」
- 判定：差距·照基线（菜单应贴托盘图标、任务栏在底时向上弹）
- 根因/锚点：`TrayMenuController.cs:274-287 ShowAt` 1×1 host + ContextMenu 默认向下弹
- 修前：弹出方向/位置错
- 修后：`TrayMenuController.cs` _menu.Placement=TopEdgeAlignedRight（向上弹、右缘对齐托盘图标）
- BOSS 是否确认：待复看

## TL-07 托盘菜单失去焦点不消失
- 时间：2026-12-14
- 面：托盘菜单（menu-tray）
- BOSS 原话：「失去焦点也不消失」
- 判定：差距·照基线（点别处/失焦应关闭）
- 根因/锚点：`TrayMenuController.cs:65-74` host ShowActivated=false，light-dismiss 失效
- 修前：点别处菜单不关
- 修后：host ShowActivated=true + _host.Deactivated→_menu.Close()（`TrayMenuController.cs`），失焦/点别处即关
- BOSS 是否确认：待复看

## TL-08 托盘「设置…」右侧快捷键提示看不懂
- 时间：2026-12-14
- 面：托盘菜单（menu-tray）设置项
- BOSS 原话：「这个菜单的设置，右边的快捷键是干啥的？」
- 判定：差距·照基线（= 补单 B2；提示应为 `Ctrl+,`，语义=打开设置的快捷键）
- 根因/锚点：`TrayMenuController.cs:146` KeyGesture 枚举名直出（`Themes/TrayMenu.axaml:70`）
- 修前：显示 `Ctrl+OemComma`
- 修后：新增 KeyGestureDisplayConverter（`Converters.cs`）Oem 键映射回字符；`Themes/TrayMenu.axaml` Kbd 改绑转换器 → 显示 `Ctrl+,`（= 补单 B2 闭环）
- BOSS 是否确认：待复看
