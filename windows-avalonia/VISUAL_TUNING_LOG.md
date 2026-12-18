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

## TL-09 托盘菜单仅设置项带快捷键提示显别扭
- 时间：2026-12-14（BOSS 在场第二轮）
- 面：托盘菜单（menu-tray）设置项
- BOSS 原话：「托盘右键为啥就他自己有快捷键，太别扭了」
- 判定：BOSS 定值（基线 §8 设置…带 Ctrl+,；BOSS 嫌仅一项带提示别扭 → 托盘统一不带）
- 改动锚点：`TrayMenuController.cs` settings 去掉 InputGesture
- 修前：设置项右侧显示 Ctrl+,（TL-08 修后形态），其余项无
- 修后：托盘所有项均无快捷键提示
- BOSS 是否确认：待复看
- 备注：BOSS 定值，visual-map.json menu-tray 设置项 kbd 元素须 waive 指向 TL-09

## TL-10 快速面板「切换」钮作用 / 单实例疑问（问答）
- 时间：2026-12-14
- 面：快速面板（flyout-nodes）当前节点卡
- BOSS 原话：「这里的切换什么作用？Windows版本考虑单实例了吗？」
- 判定：问答·不改代码（解释）
- 答复：切换钮=把快速面板切到「节点」页签（OnSwitchListClick 置 IsNodesPane=true），非直接切节点；单实例已考虑（SingleInstanceGuard 互斥+唤窗，重复运行只唤已有窗；取证数据根重定向时互斥名加后缀才并存）
- 修前→修后：无代码改动
- BOSS 是否确认：待复看

## TL-11 规则页刷新无反馈、不知状态
- 时间：2026-12-14
- 面：规则页（rules）刷新钮
- BOSS 原话：「点击了，连个提醒都没有？也不知道啥状态了」
- 判定：差距·照基线/原型 toast 反馈（结合 TL-13 位置）
- 改动锚点：`AppHost.cs RefreshRulesAsync` 用户主动刷新成功/失败 ShowInfoToast（轮询不弹）；新增 RulesRefreshed/RulesRefreshFailed 中英键
- 修前：点刷新无任何反馈
- 修后：成功弹「规则已刷新」、失败弹「规则刷新失败」（Error 档），左下角 4s
- BOSS 是否确认：待复看

## TL-12 代理页总是滚到中部/选中处
- 时间：2026-12-14
- 面：代理页（proxy）
- BOSS 原话：「这里为啥总是滚到这里呢？是不是设计有缺陷？」
- 判定：差距·关联 TL-01（BOSS 当时仍跑旧包未含切页归顶）；新包已修切页归顶，待复看确认是否仍自动滚到选中行
- 改动锚点：同 TL-01 ResetPageScroll
- 修前：旧包进代理页停留旧偏移
- 修后：新包切页归顶（待 BOSS 新包复看）
- BOSS 是否确认：待复看

## TL-13 瞬态提醒改左下角、3~5s 消失
- 时间：2026-12-14
- 面：全应用瞬态 toast
- BOSS 原话：「如果要提醒，原型里面不是有那种提醒样式吗？让它出现在应用左下角的位置，默认3~5秒消失，具体多少你是专家，你看着办」
- 判定：BOSS 定值（原型 toast 顶中；BOSS 定左下；寿命小T定 4s）
- 改动锚点：`MainWindow.axaml` ToastStack VerticalAlignment=Bottom HorizontalAlignment=Left Margin=20,0,0,52；寿命沿用 ShowInfoToast 4s
- 修前：toast 顶中
- 修后：toast 左下角（状态栏上方）、4s 淡出
- BOSS 是否确认：待复看
- 备注：BOSS 定值（位置），差异表 toast 位置项 waive 指向 TL-13

## TL-14 代理页列表永远自动跳到「海外媒体」
- 时间：2026-12-14（BOSS 复看新包后）
- 面：代理页（proxy）
- BOSS 原话：「我看了最新的了，代理TAB的列表永远自动跳到海外媒体。」
- 判定：差距·修（刷新重建分组时选中节点容器内部 BringIntoView 冒泡到页 ScrollViewer，把页面滚到当前节点所在组=海外媒体）
- 改动锚点：`MainWindow.axaml.cs UpdateProxyPreservingScroll`（刷新前后保存/恢复页偏移，Background 优先级晚于内部 BringIntoView）；`AppHost.cs RefreshProxyBoardAsync` 用其包装 ApplyBoard/ApplyProviders
- 修前：每次 4s 刷新/进页刷新自动滚到海外媒体组
- 修后：刷新保持用户当前滚动偏移，不自动跳
- BOSS 是否确认：待复看

### TL-14 补充（根治，BOSS 复看仍跳后）
- 恢复偏移时机压不住内部 BringIntoView（BOSS：「还在跳，自动跳」）。改根治：Avalonia ListBox `AutoScrollToSelectedItem="False"`（代理节点 ListBox / 快速面板 QuickNodes ListBox / 订阅 ConfigFilesBox 三处），选中不再自动滚、从源头消除冒泡拽页；保留 UpdateProxyPreservingScroll 作兜底。
- 修后：刷新/选中均不自动跳；待 BOSS 复看确认。

## TL-15 左键快速面板窗口位置偏高
- 时间：2026-12-14（BOSS 在场第四批）
- 面：快速面板（flyout）
- BOSS 原话：「左键的窗口位置不对，你看高了那么多」
- 判定：BOSS 定值（贴任务栏）
- 锚点：FlyoutWindow.axaml.cs AnchorToWorkArea 底距 70→8、右距 24→8（逻辑像素）
- 修前：离任务栏 ~70 逻辑像素；修后：贴工作区底 8
- BOSS 是否确认：待复看

## TL-16 主题缺跟随系统、应下拉显示当前
- 面：标题栏主题控件
- BOSS 原话：「深色浅色缺少跟随系统，应该是下拉的，默认显示当前选中的」
- 判定：BOSS 定值（基线为月形图标钮只切浅/深）
- 锚点：MainWindow.axaml ThemeButton→ThemeCombo(ComboBox 三档)；MainWindow.axaml.cs PopulateThemeCombo/SetThemeCombo/ThemeModeRequested；AppHost 订阅落 settings VM + 回显
- 修前：图标钮循环浅/深；修后：下拉 跟随系统/浅色/深色 默认当前
- BOSS 是否确认：待复看

## TL-17 页头行「都没有对齐」
- 面：六页页头行
- BOSS 原话：「都没有对齐」
- 判定：差距·修（页标题文本顶对齐 vs 同行 seg/控件居中）
- 锚点：Controls.axaml TextBlock.page-title 加 VerticalAlignment=Center
- BOSS 是否确认：待复看

## TL-18 内容底部「还有被盖住的」
- 面：网络/设置等页底
- BOSS 原话：「还有被盖住的」
- 判定：差距·修（末元素最大滚动时仍差一截露不全，extent 少报同 E3 根）
- 锚点：Controls.axaml TabControl /template/ ScrollViewer Padding 底 20→40（guard 同）
- BOSS 是否确认：待复看

## TL-19 配置胶囊应下拉切换配置
- 面：标题栏配置胶囊
- BOSS 原话：「这里既然有这个，那么它应该点击后，下拉显示出所有已经配置好的配置文件，点击就切换配置文件」
- 判定：BOSS 定值（功能增强）
- 锚点：MainWindow.axaml ConfigPill→ConfigCombo(ComboBox config-combo 胶囊样式)；SetConfigOptions/OnConfigComboSelectionChanged→ConfigActivateRequested；AppHost RefreshConfigList 喂选项
- BOSS 是否确认：待复看

## TL-20 关于窗文字居中/图标/标题行高/菜单关于中文/更新结果改 toast
- 面：关于窗 + 应用菜单 + 更新检查反馈
- BOSS 原话：「这里的文字没有居中。图标也不对，还有弹出框的标题行也太高了吧？这个菜单里关于还是英文的。弹出框我不是说了吗，用原型中那种信息提示的，在右下角，3~5秒自动隐藏」
- 判定：混合（居中/标题行高/中文/toast 照办；图标语义待澄清）
- 锚点：AboutWindow DataDirBox VerticalContentAlignment=Center；Controls modal-head Padding 16,14→16,8；Strings AppMenuAbout zh→关于 ClashBarX；AppHost ShowMessageAsync 改 ShowInfoToast（右下 4s）
- 残余：关于头图标「不对」具体指代待 BOSS 澄清（现用与标题栏同款应用徽标）
- BOSS 是否确认：待复看

## TL-21 远程机器窗标题行高+内饰
- 面：远程机器管理窗
- BOSS 原话：「这里也一样，不但里面丑，标题栏也太高了」
- 判定：标题行高照办（modal-head 统一降高）；内饰「丑」语义 vague，列残余待澄清/下轮
- 锚点：Controls modal-head Padding 降高（共用）
- BOSS 是否确认：待复看

## TL-22 关于窗图标用旧版本图标
- BOSS 原话：「用旧版本的图标呀」→ 判定 BOSS 定值；AboutWindow 头改 Image Assets/app.png（20×20），弃 swap 线稿徽标。待复看。

## TL-23 标题栏两个下拉点击没用
- BOSS 原话：「标题栏的两个下拉都点击了没用」→ 根因 OnTitleBarPointerPressed 对任意左键 BeginMoveDrag 捕获指针致 ComboBox 打不开；修=落在 ComboBox/Button/ToggleButton/TextBox 上不拖窗。待复看。

## TL-24 主题三档用图标不用文字
- BOSS 原话：「标题栏的系统、浅色和深色，还是用图标，不要用文字」→ BOSS 定值（修正 TL-16 文字形态）；ThemeCombo 项改 Path 图标（系统=Contrast/浅=Sun/深=Moon）。待复看。

## TL-25 TUN 标签没对齐
- BOSS 原话：「TUN没有跟其他的对其」→ 代理工具栏 TUN TextBlock 加 VerticalAlignment=Center。待复看。

## TL-26 托盘 head「运行中·—」与 TUN 子菜单 mips 尾注
- BOSS 原话：「运行中后面是什么，TUN里面的最下面是个啥玩意儿」→ 无当前节点时 head 仅「运行中」（去 · —）；mips 去「· ≥ v1.19.31」尾注（门槛置灰保留）。BOSS 定值。待复看。

## TL-27 远程机器窗丑/空
- BOSS 原话：「长得丑，你看看截图我给你标红的」→ 窗改 SizeToContent=Height 去空底；机器行改 card pad 卡片与本机行一致。待复看。

## TL-28 飞窗左键位置一大块
- BOSS 原话：「任务栏左键点击出来的位置搞了一大块啊」→ ShowFlyout 显示后按实际布局 Background 优先级再锚定一次。待复看。

## TL-29 关于数据目录文字没居中
- BOSS 原话：「文字没居中啊」→ DataDirBox Padding=12,0 + VerticalContentAlignment=Center（原 field padding 上下挤致顶对齐）。待复看。

## TL-30 mips 门槛项：内核满足即隐藏，不满足才显示
- 时间：2026-12-14（BOSS 在场第六批）
- 面：TUN stack 下拉 + 托盘 TUN 二级
- BOSS 原话：「我理解我们内核如果满足了，你就别显示了啊。除非现在的内核不满足你再展示出来啊，右键菜单也是。」
- 判定：BOSS 定值（满足门槛时 mips 项隐藏；不满足时显示置灰+「需内核 x.y.z」提示）
- 锚点：TunSectionViewModel StackOptionViewModel.IsVisibleOption + SetMipsSupport 置 !supported；MainWindow 下拉 TextBlock IsVisible 绑 IsVisibleOption；TrayMenuController SetTunMenuState _tunMips.IsVisible=!mipsAllowed
- 修前：mips 恒显示（满足时仍带提示/置灰观感混淆）；修后：满足隐藏、不满足才显示
- 备注：BOSS 拍板的功能取舍（满足时不提供 mips 入口），登记备查
- BOSS 是否确认：待复看

## TL-31 「已是最新版本」仍模态确定框（TL-20 未覆盖路径）
- 时间：2026-12-14（BOSS 在场第七批）
- 面：设置维护/检查更新反馈
- BOSS 原话：「这个提示，你怎么没按照我说的，采用原型中那种通知样式，在主界面右下角展示呢？默认3~5秒自动消失」
- 判定：差距·修（TL-20 只改了 ShowMessageAsync，更新/维护反馈走 MainWindow.SetSettingsPage 的 MaintenanceFeedback/UpdateCheckCompleted 另一条模态路径）
- 锚点：MainWindow.axaml.cs SetSettingsPage：MaintenanceFeedback→ShowInfoToast(Error/Success)；UpdateCheckCompleted 无更新分支→ShowInfoToast（右下 4s）；有更新分支保留 YesNo（需用户选择是否打开发布页）
- 修前：已是最新/维护反馈弹模态确定框；修后：右下 toast 4s 自动隐藏
- BOSS 是否确认：待复看

## TL-32 标题栏徽标补换旧版 app.png 白猫 + 关于头垫 accent 蓝底显形
- 时间：2026-12-14（BOSS 在场第八批；收尾按原号补登记，§14.8）
- 面：标题栏 app-logo + 关于窗头
- BOSS 原话：TL-22「用旧版本的图标呀」的延续——TL-22 只改了关于头，标题栏徽标漏改（原话未单独记录，依提交 9962581 补记）
- 判定：BOSS 定值（旧版产品图标 app.png 白猫，弃线稿徽标）
- 改动锚点：MainWindow.axaml app-logo 内 Path→Image 16×16（Assets/app.png）；AboutWindow.axaml 头 Image 外套 accent 20×20 圆角 5 蓝底显形
- 修前：标题栏仍线稿徽标、关于头白猫在白底上显形不清；修后：标题栏与关于头均旧版白猫图标（关于头垫 accent 蓝底）
- BOSS 是否确认：待复看（攒批出包）
- 备注：BOSS 定值，差异表 titlebar/modal-about 徽标元素须 waive 指向 TL-32

## TL-33 配置下拉收起空白/弹层丑
- 时间：2026-12-14（BOSS 在场第九批，逐条模式）
- 面：标题栏配置下拉
- BOSS 原话：「你这个下拉框就是个垃圾啊...」（截图收起态空白、弹层单 item 大白框）
- 判定：差距·修（手动塞 ComboBoxItem 容器致选中显示异常/收起空白）
- 锚点：MainWindow.axaml ConfigCombo 加 ItemTemplate(TextBlock 11.5 省略)；code-behind 改字符串 ItemsSource+SelectedItem（SetConfigOptions/SetConfigName/OnConfigComboSelectionChanged）
- 修前：收起空白不显当前配置；修后：收起显当前配置名、下拉列全部配置
- BOSS 是否确认：待复看（攒批出包）

## TL-34 标题栏主题切换控件砍掉
- 时间：2026-12-14（BOSS 在场第十批，逐条模式）
- 面：标题栏
- BOSS 原话：「这个切换浅色神色你直接砍掉吧，你弄的太烂了，我宁愿它没有了」
- 判定：BOSS 定值·删除（撤销 TL-16/24 的标题栏主题下拉；主题仅经设置页外观三选切换）
- 锚点：MainWindow.axaml 删 ThemeCombo；MainWindow.axaml.cs 删 Populate/SetThemeCombo/OnThemeComboSelectionChanged/ThemeModeRequested/ctor 填充/RefreshThemeButton；AppHost 删 ThemeModeRequested 订阅与 SetThemeCombo 调用
- 修前：标题栏主题下拉（收起/弹层显示异常）；修后：标题栏无主题控件，设置页外观保留三选
- BOSS 是否确认：待复看（攒批出包）

## TL-35 系统维护卡找不到「检查更新/检查升级」
- 时间：2026-12-14（BOSS 在场第十一批，逐条模式）
- 面：设置页系统维护卡
- BOSS 原话：「这里的检查升级呢？被盖住了还是说就是没有啊？」
- 判定：差距·修（检查更新行原在常规卡语言行下，不在系统维护卡，BOSS 在维护卡找不到；非被盖）
- 锚点：MainWindow.axaml 检查更新 srow 从常规卡移入 MaintenanceCard 首位（升级内核之前），常规卡旧行删除
- 修前：维护卡无检查更新行；修后：维护卡首行=检查更新（应用升级），与升级内核/更新GEO 同卡
- BOSS 是否确认：待复看（攒批出包）

## TL-36 规则覆写卡底仍被状态栏盖
- 时间：2026-12-14（BOSS 在场第十二批，逐条模式）
- 面：规则页规则覆写卡底 / 各页底
- BOSS 原话：「这里也被盖住了」
- 判定：差距·修（TL-18 底余量 40 仍不足，末元素最大滚动时仍差一截）
- 锚点：Controls.axaml TabControl /template/ ScrollViewer Padding 底 40→80（guard 同）
- 修前：底余量 40 仍盖；修后：80 垫高保证末元素完全露出状态栏之上
- BOSS 是否确认：待复看（攒批出包）

## TL-37 飞窗左键位置真根因：Position 物理像素误除 scale
- 时间：2026-12-14（BOSS 在场第十三批）
- 面：快速面板（左键托盘）
- BOSS 原话：「这个左键出来的窗口位置，你打死都不改是吧？」
- 判定：差距·真根因修（Window.Position 与 Screens.WorkingArea 均为物理像素；Width/Height 逻辑须 ×scale；原公式再 ÷scale 把逻辑值当物理赋位致偏左上，TL-15/28 改 gap 未触及此根因故「一直不改」）
- 锚点：FlyoutWindow.axaml.cs AnchorToWorkArea Position = work.Right-(Width+8)*scale, work.Bottom-(Height+8)*scale（去掉 ÷scale）
- 修前：飞窗偏左上/离任务栏远；修后：贴工作区右下（距任务栏/右缘 8 逻辑像素）
- BOSS 是否确认：待复看（本条单独出包 new9）

## TL-38 托盘菜单右侧一大片留白
- 时间：2026-12-14（BOSS 在场第十四批，逐条模式）
- 面：托盘菜单
- BOSS 原话：「右键菜单一大片留白干啥？」
- 判定：BOSS 定值（基线 MinWidth 216 撑宽致星号列右侧留白；收窄贴合内容）
- 锚点：Themes/TrayMenu.axaml ContextMenu MinWidth 216→160
- BOSS 是否确认：待复看（攒批出包）

## TL-39 「复制代理命令」改名「代理命令」
- 面：托盘菜单项
- BOSS 原话：「复制代理命令改名为：代理命令」
- 判定：BOSS 定值；Strings tray.menu.copy_proxy_command zh→代理命令 / en→Proxy Command
- BOSS 是否确认：待复看（攒批出包）

## TL-40 快速面板速率区看不到流量曲线
- 时间：2026-12-14（BOSS 在场第十五批，逐条模式）
- 面：快速面板速率区
- BOSS 原话：「这里的曲线呢？没看到啊」
- 判定：差距·修（曲线被 HasNoSpark 门控：无样本/全 0 时几何为空→整块隐藏；速率 0 _idle 时 Boss 看不到曲线）
- 锚点：FlyoutViewModel BuildSparkGeometry 无样本/全 0 返回平底基线（不再空）；_sparkLine/_sparkArea 初始即平底（首帧可见）
- 修前：idle/0 流量时曲线区隐藏；修后：恒显曲线区，0 流量为平底基线，有流量按 60 点窗归一
- BOSS 是否确认：待复看（攒批出包）

## TL-41 网络端口输入框文字没居中
- 时间：2026-12-14（BOSS 在场第十六批，逐条模式）
- 面：网络页代理端口卡输入框
- BOSS 原话：「这些输入框的文字都没有居中」
- 判定：差距·修（TL-29 模板 PART_ContentHost 居中已全局生效；端口框再显式 VerticalContentAlignment=Center 双保险）
- 锚点：MainWindow.axaml 五个端口 TextBox 加 VerticalContentAlignment=Center
- BOSS 是否确认：待复看（攒批出包）

## TL-42 删外部控制字段、剩余端口一行
- 面：网络页代理端口卡
- BOSS 原话：「外部控制我又改不了，你列出来干啥？给我删掉，剩下的几个端口变成一行」
- 判定：BOSS 定值（删只读外部控制列；HTTP/SOCKS/混合/透明代理/Redirect 五端口单行等宽列距 12）
- 锚点：MainWindow.axaml 端口 Grid 改 9 列单行、删外部控制 StackPanel
- BOSS 是否确认：待复看（攒批出包）

## TL-43 所有输入框文字都没上下居中（真根因）
- 时间：2026-12-14（BOSS 在场第十七批）
- 面：全应用 TextBox
- BOSS 原话：「我发现了，只要是输入框，你就没有上下居中啊」
- 判定：差距·真根因修（TL-29 给 PART_ContentHost 设 Center 无效，因外层是 Panel——Panel 排列子级拉满不认垂直对齐；改 Grid 后 Center 生效，全局输入框文字上下居中）
- 锚点：Themes/Controls.axaml TextBox 模板内层 Panel→Grid（PART_Watermark + PART_ContentHost）
- 修前：所有输入框文字顶格；修后：全局上下居中
- BOSS 是否确认：待复看（攒批出包）

## TL-44 配置下拉样式对齐本机钮
- 时间：2026-12-14（BOSS 逐条模式，出包前攒批）
- 面：标题栏配置下拉（标记1）vs 本机下拉（标记2）
- BOSS 原话：「咱们切换配置文件1的地方样式，能跟标记2的本机弄成一样的样式吗？至少你下拉弄成那样吧，你现在的太丑了」
- 判定：BOSS 定值（config-combo 改本机钮形态：白底 CardBackground/描边 CardStroke/圆角6/26h/11.5/主色字，弃 accent 蓝胶囊）
- 锚点：Themes/Controls.axaml ComboBox.config-combo 样式重写
- BOSS 是否确认：待复看（攒批，BOSS 说出口才出包）

## TL-45 TUN 下拉隐藏 mips 后留空白行
- 时间：2026-12-14（BOSS 逐条模式，出包前攒批）
- 面：TUN stack 下拉
- BOSS 原话：「你先留的一大片空白是啥？我的内核版本不够高吗？达不到那个被隐藏的功能最低版本？还有就是你隐藏了别在这里留下痕迹啊」
- 判定：差距·修（TL-30 只 hide 内容 TextBlock，ComboBoxItem 容器仍占行高留空白；改 ComboBox.Styles 绑容器 IsVisible=IsVisibleOption 整行隐藏）。答 BOSS：内核 1.19.34 满足 ≥1.19.31，mips 按规则隐藏，空白为隐藏不彻底 bug
- 锚点：MainWindow.axaml TUN ComboBox.Styles ComboBoxItem IsVisible 绑 IsVisibleOption
- BOSS 是否确认：待复看（攒批）

## TL-46 规则行列序：类型第一列、内容第二列
- 时间：2026-12-14（BOSS 逐条模式，出包前攒批）
- 面：规则页规则行
- BOSS 原话：「这个规则，你把IP-CIDR这种放到第一列，第二列就是描述，现在我虽然知道它标记类型，但是太乱了」
- 判定：BOSS 定值（撤销基线「内容→类型」序；改类型徽章定宽132第一列、匹配内容第二列，Grid 列对齐）
- 锚点：MainWindow.axaml 规则行左半 StackPanel→Grid(132/8/*)，type-badge col0、Target col2
- BOSS 是否确认：待复看（攒批）

## TL-47 纠正 TL-30/45：mips 满足门槛才可用，恒显示
- 时间：2026-12-14（BOSS 质疑 TL-30 逻辑）
- 面：TUN stack 下拉 + 托盘 TUN 二级
- BOSS 原话：「内核 1.19.34 满足 ≥1.19.31，按 TL-30 规则 mips 隐藏；你确定是这样吗？我怎么记得你说的是满足版本的才有这个功能呢？」
- 判定：BOSS 正确、小T TL-30 做反。纠正：mips 恒显示；内核满足(≥1.19.31)=可选、无提示；不满足=置灰+「需内核 x.y.z」提示（要隐藏的是提示不是 mips 项）。并修门槛刷新：RefreshPresentationState 每次调用 RefreshTunMipsSupport、版本取 poller 现值否则 _lastKnownCoreVersion 兜底（修 1.19.34 误判不支持）
- 锚点：TunSectionViewModel.SetMipsSupport IsVisibleOption=true；TrayMenuController _tunMips.IsVisible=true；AppHost RefreshPresentationState+RefreshTunMipsSupport 兜底版本
- BOSS 是否确认：待复看（攒批）

## TL-48 规则刷新按钮点了没提醒
- 时间：2026-12-14（BOSS 逐条模式，出包前攒批）
- 面：规则页刷新钮
- BOSS 原话：「我点击刷新按钮了，连个提醒都没有啊？」
- 判定：差距·修（TL-11 只覆盖了成功/失败；点击时若轮询在途防重入静默 return、或条件不满足静默 return → 无反馈。补：在途跳过→「规则刷新中…」toast；条件不满足→警告 toast；成功/失败原有 toast）
- 锚点：AppHost RefreshRulesAsync 两处 return 补 ShowInfoToast；Strings 增 RulesRefreshing/RulesRefreshUnavailable 中英
- BOSS 是否确认：待复看（攒批）

## TL-49 远程机器窗右侧一大片空白（真根因）
- 时间：2026-12-14（BOSS 逐条模式，出包前攒批）
- 面：远程机器管理窗
- BOSS 原话：「右侧为啥还有这么一大片空白？」
- 判定：差距·真根因修（DockPanel 仅最后子级 Fill；列表 Grid 非最后且无 Dock→按 desired 宽排左，右留空。TL-27 改卡片/自适应高未触及此根因。给列表 Grid DockPanel.Dock=Top 撑满宽）
- 锚点：RemoteMachineManagerWindow.axaml 列表 Grid 加 DockPanel.Dock=Top
- BOSS 是否确认：待复看（攒批）

## TL-50 订阅导入行占满卡宽
- 时间：2026-12-14（BOSS 逐条模式，出包前攒批）
- 面：网络页订阅卡导入行
- BOSS 原话：「这个占满一样吧，空着不好看」
- 判定：BOSS 定值（导入行原 Horizontal StackPanel 左簇留右空；改 Grid */8/auto/8/auto，URL 框弹性撑满、导入/导入本地文件随其后）
- 锚点：MainWindow.axaml 订阅导入行 StackPanel→Grid
- BOSS 是否确认：待复看（攒批）

## TL-51 网络页底服务连通性卡被盖（extent 少报真根因）
- 时间：2026-12-14（BOSS 逐条模式，出包前攒批）
- 面：网络页底
- BOSS 原话：「被盖住的是什么啊？」（被盖=服务连通性卡）
- 判定：差距·真根因修（ScrollViewer Padding 在视口外不补滚动 extent，末卡高度少报致滚到底仍露不全；改在页内容末尾加垫块 Border Height=80 计入 extent，末卡滚到底完全露出）
- 锚点：MainWindow.axaml NetworkPageRoot 末加 <Border Height="80"/>
- BOSS 是否确认：待复看（攒批）

## TL-52 流量概览开关切换没效果
- 时间：2026-12-14（BOSS 逐条模式，出包前攒批）
- 面：设置页流量概览开关 → 状态栏速率段 + 飞窗速率/曲线
- BOSS 原话：「这个开关有啥用？我切换了没效果啊」
- 判定：差距·修（开关原只持久化未接 UI 可见性。接线：MainWindow.ShowTrafficOverview StyledProperty 绑状态栏↓/↑ IsVisible；FlyoutViewModel.ShowTrafficOverview 绑飞窗速率双行+spark IsVisible；AppHost TrafficOverviewChanged/初始化 ApplyTrafficOverviewVisibility 联动）
- 锚点：MainWindow.axaml.cs StyledProperty；MainWindow.axaml 状态栏↓/↑ IsVisible；FlyoutViewModel 属性；FlyoutWindow.axaml 速率/曲线 IsVisible；AppHost ApplyTrafficOverviewVisibility
- BOSS 是否确认：待复看（攒批）

## TL-53 维护卡按钮右对齐
- 时间：2026-12-14（BOSS 逐条模式，出包前攒批）
- 面：设置页系统维护卡右钮
- BOSS 原话：「这一堆按钮你右对齐吧」
- 判定：BOSS 定值（右钮在定宽 Grid 内默认居中、文本超宽溢出致右缘参差；加样式 Border#MaintenanceCard Button HorizontalAlignment=Right 统一右对齐）
- 锚点：Themes/Controls.axaml 新增 MaintenanceCard Button 右对齐样式
- BOSS 是否确认：待复看（攒批）

## TL-54 端口全显 0 质疑（核实类，UI 无错）
- 时间：2026-12-14（BOSS 逐条模式）
- 面：网络页代理端口卡
- BOSS 原话：「你确定我配置文件里都是0？我没设置？」
- 判定：核实·UI 忠实（只读查证：当前选中 ClashBar.yaml 第49-52行 port/socks/redir/mixed 均 0；另一份 127.0.0.1.yaml 有 mixed-port 7890 但非选中）。UI 读 GET /configs 映射正确（ConfigSnapshot JsonPropertyName 核对无误）
- 处置：向 BOSS 说明+给两选项（切配置 / 授权回填端口）；待 BOSS 指示；另查保存链路防 0 写入（待办）
- BOSS 是否确认：待指示

## TL-55 TUN 下拉弹层右侧大空白
- 时间：2026-12-14（BOSS 逐条模式）
- 面：TUN stack 下拉弹层
- BOSS 原话：「右边咋这么大空白呀？等我开工你再弄」
- 判定：BOSS 定值（ComboBox 定宽 92 撑宽弹层致右空白；改 MinWidth=72 自适应贴合内容）。按 BOSS 指示先改代码不出包，等 BOSS 开工再部署
- 锚点：MainWindow.axaml TUN ComboBox Width92→MinWidth72
- BOSS 是否确认：待复看（等开工出包）

## TL-56 服务连通性添加态没有取消钮
- 时间：2026-12-14（BOSS 逐条模式）
- 面：网络页服务连通性添加表单
- BOSS 原话：「我点了添加以后，没有取消呀」
- 判定：差距·修（取消钮 IsVisible 只绑 IsEditing，添加态不显；改绑 IsFormVisible 与表单同显隐）
- 锚点：MainWindow.axaml 取消钮 IsVisible IsEditing→IsFormVisible
- BOSS 是否确认：待复看（攒批）

## TL-57 设置页底仍被盖（同 TL-51 根因，扩到全六页）
- 时间：2026-12-14（BOSS 逐条模式）
- 面：设置页底（打开内核目录行）及其余页
- BOSS 原话：「这里还被盖着」
- 判定：差距·修（extent 少报同 TL-51；TL-51 只加网络页，本次给代理/规则/连接/日志/设置五页根统一加末垫块 Border80 计入 extent）
- 锚点：MainWindow.axaml 五页根末插 <Border Height="80"/>
- BOSS 是否确认：待复看（攒批）

## TL-58 前置代理配置钮随开关显隐
- 时间：2026-12-14（BOSS 逐条模式）
- 面：设置页高级·内网前置代理行
- BOSS 原话：「这里不要有配置按钮了，要么未激活隐藏，要么激活了显示」
- 判定：BOSS 定值（配置钮 IsVisible 绑 IsEnabled：开关关=隐藏、开=显示）
- 锚点：MainWindow.axaml 前置代理配置钮加 IsVisible={Binding IsEnabled}
- BOSS 是否确认：待复看（攒批）

## TL-59 代理列表滚动中总变
- 时间：2026-12-14（BOSS 逐条模式）
- 面：代理页分组/节点列表
- BOSS 原话：「代理的列表为啥总在变呢？我滚动过程中它就变了，太奇怪了」
- 判定：差距·修（4s 轮询每次 ApplyBoard 重建集合致重排/重渲染；加数据指纹守卫，组/节点/延迟未变则跳过重建，滚动中列表稳定；测速等真变化才重建）
- 锚点：ProxyPageViewModel.ApplyBoard 指纹守卫 + BuildBoardFingerprint
- BOSS 是否确认：待复看（攒批）

## TL-60 配置切换生效慢+切回下面不更新
- 时间：2026-12-14（BOSS 逐条模式）
- 面：标题栏配置下拉切换
- BOSS 原话：「这里我点击切换后，得等一会儿才有效果。再点回来，下面就没变了」
- 判定：差距·修（热重载异步在途时后续切换被吞致切回不生效；改排队最后一次请求循环执行；重载完成后刷新代理/规则面板使「下面」立即反映；切换中/已切换/失败 toast 即时反馈）
- 锚点：AppHost OnConfigActivateRequested 排队+完成刷面板+toast；Strings ConfigSwitching/Switched/SwitchFailed 中英
- BOSS 是否确认：待复看（攒批）

## TL-61 「配置已切换」提示早于实际生效+再切换变上一步
- 时间：2026-12-14（BOSS 复看新包）
- 面：标题栏配置切换
- BOSS 原话：「切换配置还不对，已经提醒我配置已切换了，发现还没有切换。然后我再切换就变成上一步的配置文件了...」
- 判定：差距·修（PUT /configs 被接受≠内核重载完成；原重载后立即刷面板+提示致读旧态/提示 premature。改重载后 await 1200ms settle 再刷代理/规则面板+成功提示；排队逻辑保留保证切回顺序正确）
- 锚点：AppHost OnConfigActivateRequested 重载后 Task.Delay(1200) 再刷面板+toast
- BOSS 是否确认：待复看（攒批等出包口令）

## TL-62 飞窗离托盘图标远
- 时间：2026-12-14（BOSS 逐条模式）
- 面：快速面板左键弹出位置
- BOSS 原话：「现在就这一个地方了，它出来的位置离图标有点远啊」
- 判定：BOSS 定值（原贴屏幕右缘，托盘图标不在屏幕最右致离图标远；改以左键时光标=图标位置锚定：右缘贴图标+8、底在图标上方 8，夹在工作区内；无光标回退工作区右下）
- 锚点：FlyoutWindow.axaml.cs AnchorToWorkArea 光标锚定+Clamp
- BOSS 是否确认：待复看（攒批）

## TL-63 飞窗仍偏（二次锚定光标已移开）
- 时间：2026-12-14（BOSS 逐条模式）
- 面：快速面板左键弹出位置
- BOSS 原话：「你自己看...」（截图飞窗在图标右侧一大截）
- 判定：差距·修（TL-28 Background 二次锚定执行时光标已移开图标→锚到移开位置；撤销二次锚定，首锚在点击瞬间光标=图标、Height 固定已知）
- 锚点：FlyoutWindow.axaml.cs ShowFlyout 删 Dispatcher.Post(AnchorToWorkArea, Background)
- BOSS 是否确认：待复看（攒批）

## TL-64 静默启动开着双击仍出主窗
- 时间：2026-12-14（BOSS 逐条模式）
- 面：启动/单实例唤窗
- BOSS 原话：「静默启动开关开着，但是实际上打开还是默认出现了主窗口」
- 判定：差距·修（首启策略正确 silent=true 不 Show；但二次启动经 SingleInstanceGuard.ShowWindowMessage→ShowRequested→ShowAndActivate 无条件唤窗致「双击仍出主窗」。改 ShowRequested 处理读 SilentStartupEnabled，开时不弹主窗；托盘双击/菜单打开主窗不受影响）
- 锚点：AppHost _tray.ShowRequested 处理加静默门控
- BOSS 是否确认：待复看（攒批）

## TL-65 WebUI 钮移到原主题钮位（收尾，BOSS 四项拍板之二）
- 时间：2026-12-14 晚（收尾执行席小Y，§14.8 拍板 2）
- 面：标题栏右簇
- BOSS 原话：「WebUI 钮移到原主题钮位（面内 x=750、右缘 776、距窗控 10 缝），右簇不空一截」（§14.8 问答拍板）
- 判定：BOSS 定值（TL-34 砍主题钮后右簇贴窗控缝 0；WebUI 钮占原主题钮位，右簇与窗控间留 10 缝）
- 改动锚点：MainWindow.axaml 右簇 StackPanel 加 Margin="0,0,10,0"（右簇整体左移 10，元素 contiguous 不空截）
- 修前：WebUI 钮右缘贴窗控（缝 0，面内 x≈761）；修后：WebUI 钮面内 x=750、右缘 776、距窗控 10 缝（有效值以 after dump 自证）
- 关联：TL-34（砍主题钮）、B1 失效口径更正（「主题钮回 750」改「WebUI 钮占 750」，§14.8）
- BOSS 是否确认：待复看（收尾终包）
- 备注：BOSS 定值，差异表 titlebar WebUI 钮位置项须 waive 指向 TL-65

## TL-66 导入钮 accent 实心→照基线 plain（BOSS「全修完」）
- 时间：2026-12-14 晚（收尾执行席小Y；先登记豁免，BOSS 令「修啊，全修完覆盖现在的版本我看看」转照基线修）
- 面：网络页订阅卡导入行（net-card[4] mini-row[1] 导入钮）
- 判定：差距·修（照基线）。实现 ImportButton 原 Classes="accent sm" 强调主操作（字重 600/白字）；基线原型 btn-sm 为 plain（400/主色字）。照基线改 plain，去 accent 强调。
- 锚点：MainWindow.axaml ImportButton Classes="accent sm"→"sm"；gen-map-extra 去 TL-66 attr 豁免（修后自然归零）
- BOSS 是否确认：BOSS 令全修完照基线，重出 AOT 覆盖真机复看

## TL-67 上下文菜单弹层字体族 Inter→Segoe（BOSS「全修完」）
- 时间：2026-12-14 晚（收尾执行席小Y；先登记豁免，BOSS 令「修啊，全修完覆盖现在的版本我看看」转照基线修）
- 面：托盘右键/页内右键/应用菜单四处共用 ContextMenu（menu-node kbd 尾注为代表）
- 判定：差距·修（照基线）。ContextMenu 弹层独立视觉根不继承窗口字体，落 Avalonia 默认 Inter；基线要求 Segoe UI Variable Text。ContextMenu 与 MenuItem 样式显式设 FontFamily=DefaultFontFamily，菜单整体字体族归一致。
- 锚点：Themes/TrayMenu.axaml ContextMenu/MenuItem 样式加 FontFamily={DynamicResource DefaultFontFamily}；gen-map-extra 去 TL-67 attr 豁免（修后自然归零）
- 关联：ctx-sep 分隔线 font 继承噪声仍按 §13 去噪豁免（无文本呈现）
- BOSS 是否确认：BOSS 令全修完照基线，重出 AOT 覆盖真机复看

## TL-68 子组行「→ 当前节点」列跨行不齐（BOSS 真机截图抓）
- 时间：2026-12-14 晚（BOSS 真机复看截图红框指「这个位置没对齐」）
- 面：代理页分组卡子组行（nrow.subgroup）sg-cur 当前节点列
- BOSS 原话：「发现问题了，为啥截图这个位置没对齐呀？」（红框=子组行 →当前节点 列）
- 判定：差距·修。根因=节点行 DockPanel LastChildFill 默认 true，sg-cur 为末子填充「名称右→延迟左」的可变剩余区且 MaxWidth112 居中；子组名称宽随文本伸缩→剩余区变→sg-cur 居中位逐行不同＝左缘不齐。基线子组 name 为固定宽 544 列、sg-cur 左对齐紧跟（x668.5 跨行一致）。
- 锚点：MainWindow.axaml 节点行 DockPanel LastChildFill="False"；node-name 加 Classes.subgroup 绑定；sg-cur 改 DockPanel.Dock="Left"+Margin="10,0,0,0"；Controls.axaml TextBlock.node-name.subgroup Width=544（照基线固定宽列）
- 修前：sg-cur 在可变剩余区居中，各行左缘随名称宽漂移；修后：子组名称固定宽列、sg-cur 左对齐紧跟，跨行对齐
- BOSS 是否确认：待真机复看（随 TL-66/67 重出 AOT 覆盖）

## TL-69 页面末行被状态栏盖住（BOSS 真机截图红框）
- 时间：2026-12-14 晚（BOSS 真机复看「这里我发现被盖住了」）
- 面：代理页（及其余页）滚动内容底缘 vs 底部状态栏
- 判定：差距·修。TL-18/36 已垫底部余量 80 仍见盖；叠加 TL-70 默认全展开致页面过长加剧。修=底部滚动余量 80→112（TabControl 模板 ScrollViewer Padding 底），确保最大滚动时末元素完全露出状态栏之上；配合 TL-70 收起缩短页面。
- 锚点：Themes/Controls.axaml TabControl /template/ ScrollViewer Padding 20,20,20,112（guard 20,68,20,112）
- BOSS 是否确认：待真机复看（随重出 AOT 覆盖）

## TL-70 分组默认全展开→默认收起＋手风琴单展开（BOSS 定值）
- 时间：2026-12-14 晚（BOSS「分组默认全是展开的，应该收起来才对呀。同时允许一个组展开…否则页面上内容太多了」）
- 面：代理页分组卡展开态
- 判定：BOSS 定值（覆盖原型 group-card 默认展开）。默认收起；展开某组时自动收起其余组（手风琴），页面内容不过载。4s 刷新仍保留用户折叠态（expandedByGroup）。
- 锚点：ProxyPageViewModel.cs 重建默认 IsExpanded=expandedByGroup.GetValueOrDefault(name,false)；MainWindow.axaml.cs OnGroupCaretClick 展开前 foreach 收起其余组
- 修前：默认全展开、可多组同展、页面过长；修后：默认全收起、单组展开（手风琴）
- BOSS 是否确认：BOSS 明确定值，待真机复看

## TL-71 分组胶囊改显实际选中叶子节点（BOSS 问答定值）
- 时间：2026-12-14 晚（BOSS「当前被选中的子节点，分组也应该标识出来呀」；问答三选选定「胶囊改显实际选中叶子节点」）
- 面：代理页分组头胶囊（g-current）＋子组行副文本（sg-cur）
- 判定：BOSS 定值。组套组链路下分组 Now 可能是子组名（代理连接→最低延迟），胶囊原显子组名看不到实际选中叶子。修=重建时解析组套组链路到叶子（ResolveLeaf 循环 groupNowByName＋防环），CurrentNode 与 SubGroupCurrent 均显叶子。
- 锚点：ProxyPageViewModel.cs 重建加 ResolveLeaf 局部函数；CurrentNode=ResolveLeaf(group.Now)；SubGroupCurrent="→ {ResolveLeaf(now)}"
- 修前：代理连接胶囊「最低延迟」（子组名）；修后：显实际选中叶子（如「日本aw4」），TELEGRAM 等引用组亦解析到叶
- BOSS 是否确认：问答选定，待真机复看（随重出 AOT 覆盖）

## TL-72 托盘提示显字面 \n（BOSS 真机截图抓）
- 时间：2026-12-14 晚（BOSS「这个托盘提示里面怎么有个\N？」截图 tooltip「运行中\n↑ 0 B/s…」）
- 面：托盘图标 tooltip（FR-T13 状态行+速率行）
- 判定：差距·修。AppHost.UpdateTrayToolTip 拼接用 "\n"（字面反斜杠 n 两字符）而非真实换行，致 tooltip 显 \n。改 "\n" 真实换行（状态行+速率行两行）。
- 锚点：AppHost.cs UpdateTrayToolTip text 拼接 "\n"→"\n"
- BOSS 是否确认：待真机复看（随重出 AOT 覆盖）

## TL-73 当前选中分组头加选中效果（BOSS 问「当前选中的组有选中效果吗」）
- 时间：2026-12-14 晚（BOSS 问分组级选中效果；现状无→补）
- 面：代理页分组头（group-head）
- 判定：差距·修。原选中高亮仅节点行（accent 软面+左条），分组头无选中标识。修=group-head 加 Classes.selected 绑 IsExpanded（手风琴当前展开/选中组），样式 Border.group-head.selected Background=AccentSoftBrush（镜像节点行 selected 软面）。
- 锚点：MainWindow.axaml group-head Classes.selected="{Binding IsExpanded}"；Controls.axaml Border.group-head.selected
- BOSS 是否确认：待真机复看

## TL-74 点分组头整行即展开（不必点小 caret）（BOSS「还非得点那个小图标吗」）
- 时间：2026-12-14 晚
- 面：代理页分组头交互
- 判定：BOSS 定值·修。原仅 caret 小钮可 toggle。修=group-head Border 挂 PointerPressed→OnGroupHeadPointerPressed 整行左键 toggle（共享 ToggleGroupExpanded 手风琴）；点在按钮（caret/测本组）上沿视觉树检出 Button 即返回交按钮自身，避免双触发。
- 锚点：MainWindow.axaml group-head PointerPressed；MainWindow.axaml.cs OnGroupHeadPointerPressed+ToggleGroupExpanded 重构
- BOSS 是否确认：待真机复看

## TL-75 含当前生效子节点的分组高亮（收起态亦亮；展开态保留）（BOSS 三轮钉口径）
- 时间：2026-12-14 晚（BOSS「当前生效的子节点所在分组没有选中/高亮」→「展开态的保留」→「生效口径不是第一个，是当前生效的子节点的那个分组…如代理连接内故障转移则代理连接高亮」）
- 面：代理页分组头高亮
- 判定：BOSS 定值。口径=全局当前生效节点（首个可见 Selector 的 Now，对齐托盘/快切当前节点）所在分组：生效节点为子组时高亮其父组（成员包含生效节点者）。收起态亦亮；展开态高亮（TL-73 .selected）保留叠加。
- 锚点：ProxyPageViewModel 重建算 selGroup/effectiveNode/activeName＋ProxyGroupViewModel.IsActive；MainWindow.axaml group-head Classes.active；Controls.axaml Border.group-head.active=AccentSoftBrush；另修 SwitchNodeCoreAsync 切换回写胶囊显解析叶子（TL-71 补）
- BOSS 是否确认：待真机复看

## TL-76 节点切换防误触：单击/展开不切换，双击/右键「切换到此节点」才切换（BOSS 真机抓）
- 时间：2026-12-14 晚（BOSS「没切换生效节点但展开其他分组首节点默认被选中」「让节点生效要么双击要么右键启动选项，否则不知道咋切换或误触」）
- 面：代理页节点行交互
- 判定：差距·修。原 ListBoxItem IsSelected TwoWay＋SelectionChanged→SwitchNodeCommand，致展开/单击即切换（误触）且选中视觉随单击漂移。修=去 SelectionChanged 切换与 TwoWay 绑定、禁 ListBoxItem:selected 视觉；行高亮改 Border.node-row.current 随 VM IsSelected（=group.Now 解析链）；切换 affordance=双击行（OnNodeRowDoubleTapped）＋右键菜单首项「切换到此节点」（OnSwitchNodeFromMenuClick，L10n NodeSwitchTo 双语）。
- 锚点：MainWindow.axaml ListBox/行根 Border.node-row/ContextMenu；MainWindow.axaml.cs 两 handler；Controls.axaml node-row/node-row.current；Strings 双语 NodeSwitchTo
- BOSS 是否确认：待真机复看

## TL-77 分组高亮换效果：左 accent 竖条＋组名 accent（BOSS 问答选定，替整面软底）
- 时间：2026-12-14 晚（BOSS「分组选中效果能换一个效果吗」→问答选「左侧 accent 竖条＋组名 accent」）
- 面：代理页分组头高亮（展开态/生效组，TL-73/75 口径保留）
- 判定：BOSS 定值。去整面 AccentSoft 软底；改分组头左缘 3px accent 竖条（Rectangle IsVisible=IsHighlighted）＋组名 TextBlock.hl accent 色；背景素色。VM 加 IsHighlighted=IsExpanded||IsActive（setter 联动通知）。
- 锚点：MainWindow.axaml group-head Rectangle+TextBlock.hl；Controls.axaml TextBlock.hl（去 group-head.selected/active 软底）；ProxyPageViewModel IsHighlighted
- BOSS 是否确认：待真机复看

## TL-78 托盘左键飞窗以图标水平居中（贴边不越界）（BOSS「太靠左…以托盘图标位置居中…最多贴边别越界」）
- 时间：2026-12-14 晚
- 面：托盘左键快速面板弹出位置
- 判定：BOSS 定值。原 TL-62 右缘贴图标+8 致面板整体偏左；改水平以光标（=图标）居中 x=c.X−Width×scale/2；
  垂直仍底在图标上方 8；Math.Clamp 夹工作区（左≥work.X、右≤work.Right−宽）保证最多贴边不越界。
- 锚点：FlyoutWindow.axaml.cs AnchorToWorkArea x 计算改居中
- BOSS 是否确认：待真机复看

## TL-77 定稿改方案 C＋单标记（BOSS 看三原型后「C 更合适」；嫌双亮）
- 时间：2026-12-14 晚（三方案原型同页对照呈 BOSS 后定稿）
- 判定：BOSS 定稿 C＝组名前 accent 圆点＋「当前」实底白字徽标（背景素色）；**单标记**＝仅当前生效组（IsActive），
  收起态亦标；展开态不另标（撤销 A 的左竖条/组名 accent 与 IsHighlighted=展开||生效 双亮口径）。
- 锚点：MainWindow.axaml group-head Ellipse 圆点＋Border.cur-tag（IsVisible=IsActive）；Controls.axaml Border.cur-tag；
  Strings GroupCurrentTag 双语（当前/Current）；ProxyPageViewModel 去 IsHighlighted、IsActive 单标记
- 原型：visual-align-assets/group-highlight-preview.html（三方案对照含子节点行，定稿 C）
- BOSS 是否确认：定稿 C，待真机复看

## TL-79 当前节点行全幅软底＋左 accent 条（去白边）＋组头文字垂直居中（BOSS「素色针对文字不是整行」「下面还有个边没覆盖到」）
- 时间：2026-12-14 晚
- 面：代理页节点行当前态/分组头
- 判定：差距·修。行软底原只包内容致白边；ListBox Padding=0＋行根承载软底/左条（Rectangle Margin=-10,4,0,4）；组头 pill/延迟/徽标 VerticalAlignment=Center。
- 锚点：MainWindow.axaml node ListBox/行根；Controls.axaml node-row.current
- BOSS 是否确认：待真机复看

## TL-80 节点搜索框（BOSS「少了一个节点搜索功能」）
- 时间：2026-12-14 晚
- 判定：BOSS 必补。分组工具栏加搜索 TextBox（NodeSearchText→ReapplyBoard 按名 OrdinalIgnoreCase 过滤；搜索态隐藏无匹配组、自动展开有匹配组）。
- 锚点：MainWindow.axaml 分组工具栏 Panel+TextBox+Search ico；ProxyPageViewModel NodeSearchText/ReapplyBoard；Strings GroupsSearchNodes 双语
- BOSS 是否确认：待真机复看

## TL-81 分组图标接口（订阅 icon URL；BOSS「订阅文件分组都有图标你漏下了」）
- 时间：2026-12-14 晚
- 判定：补接口。ProxyGroupViewModel IconBitmap/HasIcon＋内存 IconCache＋LoadIconAsync；组头 Image 16×16 IsVisible=HasIcon。**真机不显示根因另见 TL-87（平台 TLS）**。
- 锚点：ProxyPageViewModel IconBitmap/LoadIconAsync；MainWindow.axaml group-head Image
- BOSS 是否确认：待 TL-87 链路落地后复看

## TL-82 非当前行右键开菜单 hover 保持（首轮尝试：行级 :pointerover）
- 时间：2026-12-14 晚（BOSS「非当前生效节点行上点右键下面效果没有了」）
- 判定：差距·修（首轮未愈）。行根 Border 盖住容器 hover 底→补 Border.node-row:pointerover；但 popup 捕获指针后 :pointerover 仍失效→续 TL-83。
- 锚点：Controls.axaml node-row:pointerover
- BOSS 是否确认：未愈，转 TL-83

## TL-83 右键开菜单行 hover 保持（VM 态＋窗级 handledEventsToo）（BOSS 二轮「右键下面效果没有了」）
- 时间：2026-12-14 晚～15 日凌晨
- 判定：差距·修。根因二重：①popup 捕获指针致行 :pointerover 失效；②容器挂 ContextMenu 后 ContextRequested 被标 Handled，ListBox 级普通订阅收不到。修=MenuOpenNodeName 挂页模型（按名回写行 VM IsMenuOpen，4s 刷新重建续挂）＋窗级 AddHandler(Control.ContextRequestedEvent, Bubble, handledEventsToo:true) 记录行＋ContextMenu Closing（CancelEventHandler）清态；行 Classes.menuopen→SubtleFill（置 .current 前）。
- 锚点：ProxyPageViewModel MenuOpenNodeName/IsMenuOpen；MainWindow.axaml.cs 构造 AddHandler＋OnNodeListContextRequested/OnNodeMenuClosing；MainWindow.axaml Classes.menuopen/ContextMenu Closing；Controls.axaml node-row.menuopen
- BOSS 是否确认：待真机复看

## TL-84 节点列表禁容器灰底＋行面钉 40h（BOSS「当前选中外还有一层灰」「行间距无比大」）
- 时间：2026-12-15 凌晨
- 判定：差距·修。灰外圈=ListBoxItem 模板 Bd 的 :pointerover/:selected 底（圆角面垫在行高亮外）→节点列表 ListBoxItem:pointerover Background=Transparent（:selected 原已禁）。白缝=模板 ContentPresenter 居中为模板本地值、行级 /template/ 样式压不过→行背景只有内容高；修=行 Border 自钉 Height=40 铺满（弃无效的 ContentPresenter Stretch 样式）。
- 锚点：MainWindow.axaml node ListBox.Styles/行根 Height=40
- BOSS 是否确认：待真机复看

## TL-85 当前生效行右键不示「切换到此节点」（BOSS「当前生效节点点击右键就不要有切换到此节点了吧」）
- 时间：2026-12-15 凌晨
- 判定：BOSS 定值。MenuItem NodeSwitchTo IsVisible={Binding !IsSelected}（菜单 DataContext=行 VM）；当前行右键仅测速/复制。
- 锚点：MainWindow.axaml node ContextMenu 首项
- BOSS 是否确认：待真机复看

## TL-86 订阅到期文本常显（BOSS「订阅源原来有个过期时间咋没有了」）
- 时间：2026-12-15 凌晨
- 判定：回归·修。Avalonia 误写 ExpiresSoon 才显的 pill warn；WPF 基线=到期文本常显（二行左、次级色、11px；<15 天警示色加粗 DataTrigger），配额行右挂用量文本＋全宽条。照基线重构 prov-row：一行=名+节点数+更新时间；二行(HasQuota)=到期左/用量右+全宽ProgressBar；TextBlock.expsoon=CautionBrush+SemiBold。
- 锚点：MainWindow.axaml prov-row；Controls.axaml TextBlock.expsoon；基线 windows/src/ClashBarX.App/MainWindow.xaml 419-430
- BOSS 是否确认：待真机复看

## TL-87 分组图标下载链路：BouncyCastle managed TLS1.3（Win10 schannel 无 1.3；BOSS 拍板开源库不自研 crypto）
- 时间：2026-12-15 凌晨
- 判定：机制性差距·修。icon 域仅 TLS1.3（OpenSSL 实测 1.2 被拒）；Win10 schannel 直连/走代理 CONNECT 均握手失败（代理只转发不解密绕不开）；Mac SecureTransport 有 1.3 故能显。BOSS 问答倾向自研但问业内库→BouncyCastle.Cryptography 2.7.0 managed TLS1.3 协议栈（AOT 剥未用 IL 体积增量有限）；先系统 HttpClient（1.2 域/系统代理），TLS 类异常回退 BC（直连→系统代理 CONNECT）；证书真校验（BC DER→X509Certificate2+X509Chain）；照 Mac ProxyGroupIconCache 做 sha256 磁盘缓存+在飞去重+2MB 上限。后台子代理实施中。
- 锚点：Services/ProxyGroupIconFetcher.cs（新）；csproj PackageReference；ProxyPageViewModel LoadIconAsync 改走 fetcher
- BOSS 是否确认：待落地后真机复看

## TL-88 子组徽标文本丢失/空胶囊定宽/名称裁字（BOSS 红框三连问；盾＋文本口径问答定稿）
- 时间：2026-12-15 凌晨（后台子代理排查，根因三层实证）
- 面：代理页子组行徽标/名称列；飞out 同源受益
- 判定：回归·修。①Core ProxyBoardService.cs:274 旧过滤 `All.Count==0 &&` 只把叶子 type 入 NodeTypes→子组 type 空串→徽标只剩盾（缺陷自 d22b298 四件套落地起就在，b24136f 包 dump text=None 实证；WPF 基线无子组行故未暴露）；②fb-badge 继承 type-badge 定宽 52→空胶囊仍宽（原型 design-mockup .fb-badge width:auto 抱内容）；③名称零缝＋TL-68 定宽 544 名列→首字贴胶囊右缘观感裁字。
- 修：Core 去叶子过滤（全 proxy type 入 NodeTypes）；fb-badge Width=NaN 抱内容＋type-badge Margin 右 10（原型 gap）；节点行 LastChildFill=True、名称末子 fill、sg-cur 改右簇 Dock=Right Margin 10,0,10,0、删 node-name.subgroup 定宽 544。
- 取舍：抱内容徽标与 TL-68 跨行左对齐在 BOSS 窗宽（≈856）几何不可兼得（LoadBalance 需 +29px > 余量 23px）；问答未答按推荐=原型 flex（名称/sg-cur 右缘对齐、左缘不跨行左对齐）；BOSS 若要左对齐回定宽槽 84＋名列 530 方案另切。
- 验证：Core 单测 538/539（唯一失败计时 flaky 重跑过；ProxyBoardService 15/15）、Avalonia 12/12、build 0warn；AOT publish 0 IL 警告 exe 37.87MB（BC +2.6MB）；部署 SHA d870147d…
- 锚点：windows/src/ClashBarX.Core/Proxies/ProxyBoardService.cs:274；Controls.axaml fb-badge/type-badge/node-name.subgroup；MainWindow.axaml 节点行 560-593
- BOSS 是否确认：待真机复看

## TL-89 飞out 快切列表徽标字号照原型 11（映射重建后暴露的真差）
- 时间：2026-12-15 凌晨（收尾重取证：gen-map-extra 重建消 orphanProto 2→0 后 attrZero 冒 2＝飞out fb-badge font.size 10 vs 原型 11，双主题）
- 面：托盘飞out 快切列表子组徽标
- 判定：差距·修。type-badge 全局 10（主窗节点行照原型 10 不变）；飞out 原型 11→scoped `ListBox.fly-list ContentControl.pill.type-badge` FontSize=11。
- 验证：重采 after 门禁全绿 attrZero0/orphanProto0/uncovered0/systematic0/static PASS/fidelity PASS；verify-shell 4/4（首跑 item3 FAIL＝上轮 verify 残留常驻进程同 DataRoot 被单实例唤醒致 dark 再点无变化，清残留重跑 ALL PASS）、traymenu A/B PASS
- 锚点：Controls.axaml fly-list scoped 字号
- BOSS 是否确认：随终包 4b33ae55 待复看（字号微差不影响已 OK 口径）

## TL-90 每个分组/provider 行都挂过期时间徽标
- 时间：2026-12-15（BOSS 本机复看最新代码）
- 面：代理页订阅源 provider 行
- BOSS 原话：「你看看，怎么每个里面都有过期了？昨天我在小Y那边没这问题啊」
- 判定：差距·修（TL-86「到期常显」致远期过期(2027)也每行挂 pill；撤销常显，改仅临期 ExpiresSoon 才显过期警示）
- 锚点：MainWindow.axaml provider 行 ExpireText TextBlock 加 IsVisible={Binding ExpiresSoon}
- BOSS 是否确认：待复看（需退出在跑实例再拉起新代码）

## TL-91 配置下拉改本机菜单同款样式
- 时间：2026-12-15（BOSS 逐条模式，出包前只改不打包）
- 面：标题栏配置切换
- BOSS 原话：「这个下拉能用管理机器的样式吗？我说打包之前，你就按我说的改，别打包」
- 判定：BOSS 定值（弃 ComboBox 蓝高亮弹层；改 Button(machine-btn)+ContextMenu：✓选中(Radio)+文件图标，点击即切换，与本机菜单同款）
- 锚点：MainWindow.axaml ConfigCombo→ConfigBtn+ConfigName+caret；MainWindow.axaml.cs OnConfigBtnClick 建 ContextMenu、SetConfigOptions/SetConfigName 缓存+回显
- BOSS 是否确认：待复看（攒批，BOSS 说出口才出包）

## TL-92 规则覆写底仍被盖（垫块 80 不足）
- 时间：2026-12-15（BOSS 逐条模式）
- 面：规则页规则覆写卡底（覆写输入行）
- BOSS 原话：「这个还被覆盖了」
- 判定：差距·修（TL-57 垫块 80 仍不足露出末行；全六页垫块 80→160 计入 extent 保证滚到底末行完全在状态栏之上）
- 锚点：MainWindow.axaml 六处末垫块 Border Height 80→160
- BOSS 是否确认：待复看（攒批）

## TL-93 日志拖拽反向滚动/拉不到顶
- 时间：2026-12-15（BOSS 逐条模式）
- 面：日志页滚动
- BOSS 原话：「这个滚动条，怎么我拖拽滚动的时候它反向滚动呢？打死拉不到最上面」
- 判定：差距·修（活刷新「前插+整表重建」把内容往下顶，与用户拖拽打架致反向/拉不到顶。改：用户交互日志滚动(PointerEntered/Pressed/Wheel)期间 LivePaused 暂停重建，空闲 2.5s 恢复并补重建）
- 锚点：LogsPageViewModel LivePaused+ForceRebuildVisible+活刷新守卫；MainWindow LogTableScroll 交互钩子+_logsResumeTimer
- BOSS 是否确认：待复看（攒批）

## TL-96 纠正 TL-90：订阅行过期应常显（误隐修复）
- 时间：2026-12-15（BOSS 复看）
- 面：代理页订阅源行
- BOSS 原话：「过期时间不但没有修复好，反而连上面应该显示的订阅组上面的都没有了」
- 判定：差距·纠正（TL-90 把订阅行过期也隐了属误伤；订阅行过期本该常显→恢复常显(HasQuota 内)；分组头过期为旧包残留、新代码本无→不需再改）
- 锚点：MainWindow.axaml provider 行 ExpireText 去 IsVisible=ExpiresSoon 门控（恢复常显），保留 expsoon 警示色
- BOSS 是否确认：待复看（已本机拉起 PID 3664）

## TL-97 规则覆写未开启应隐藏下面+解释改 tooltip
- 时间：2026-12-15（BOSS 逐条模式）
- 面：规则页规则覆写卡
- BOSS 原话：「未开启状态不是说隐藏下面的吗？只有打开开关才有。还有下面的解释性文字，咱们不是说用TOOLTIP的形式展示吗？」
- 判定：BOSS 定值（body StackPanel 加 IsVisible=IsEnabled 未开启隐藏；解释文字 DisabledHint 从 inline 行改挂标题 ToolTip）
- 锚点：MainWindow.axaml RuleOverrideRoot body IsVisible+标题 ToolTip.Tip=DisabledHint、删 inline DisabledHint 行
- BOSS 是否确认：待复看（已本机拉起）

## TL-98 日志滚动条仍反向（TL-93 未治根）
- 时间：2026-12-15（BOSS 逐条模式）
- 面：日志页滚动
- BOSS 原话：「日志的滚动条没有任何改进，还是老样子；我滚动的时候会反向滚动」
- 判定：差距·治根（TL-93 暂停重建只治标；位移源是「新日志前插头部」位移已有行。改 chronological 追加尾部：_entries.AddRange 尾部、裁头部最旧、Rebuild 取末 RenderLimit（最新在下）；追加不位移已有行→拖拽稳定不反向；保留 TL-93 交互暂停）
- 锚点：LogsPageViewModel 活刷新 AddRange/Trim 头/Rebuild 取末
- BOSS 是否确认：待复看（需授权拉起新代码）

## TL-99 日志保持新在最上但治反向（回退 TL-98 序+偏移补偿）
- 时间：2026-12-15（BOSS 逐条模式）
- 面：日志页
- BOSS 原话：「日志那个，就得新日志在最上面，但是你要解决这个问题」
- 判定：BOSS 定值+治根（回退 TL-98 chronological 序，恢复 newest-first 前插/裁尾/取首 RenderLimit；反向治法=前插重建后 LivePrepended 事件→MainWindow 偏移补偿：offset.Y>0 时 +=前插条数×31 行高，视口锚住原行；offset=0 保持看最新；保留 TL-93 交互暂停）
- 锚点：LogsPageViewModel 恢复前插+LivePrepended 事件(重建后)；MainWindow SetLogsPage 订阅补偿
- BOSS 是否确认：待复看（需授权拉起）

## TL-100 配置菜单项图标换文件线稿
- 时间：2026-12-15（BOSS 逐条模式）
- 面：配置切换 ContextMenu 项图标
- BOSS 原话：「图标换一下」（圈文件夹图标）
- 判定：BOSS 定值（配置文件项图标 Geo.Folder→Geo.Log 文件线稿）
- 锚点：MainWindow.axaml.cs OnConfigBtnClick MenuIcon.Create(Geo.Log)
- BOSS 是否确认：待复看（需授权拉起）

## TL-101 分组头过期核实为旧包残留+授权拉起最终新实例
- 时间：2026-12-15（BOSS 授权「处理了这个给我重启一个修复后的最终新实例」）
- 面：代理页分组头
- BOSS 原话：「分组上还有过期时间呀，你这样，你处理了这个给我重启一个你修复后的最终新实例，别总说我看的版本不对」
- 判定：核实·当前源码无分组头过期（全仓搜「过期时间」字符串零命中，过期仅订阅行 ExpireText；BOSS 所见为旧包残留）。按授权结束旧实例+重建+拉起含 TL-90~100 的最终新实例（PID 3188）
- 锚点：无代码改动（核实）；动作=授权结束/重建/拉起
- BOSS 是否确认：待复看新实例

## TL-102 分组头「过期时间」真根因=机场信息假节点（BOSS 提示查配置/订阅文件后定位）
- 时间：2026-12-15（BOSS：「你看看它读取的配置文件啊、订阅文件啊之类的，好好排查一下自己的问题」）
- 面：代理页分组头/节点列表/快切/托盘/飞窗
- 根因：机场订阅把「过期时间: 2027-12-21」「剩余流量」等做成假节点混入 proxies；url-test/故障转移组选中它→group.Now/ResolveLeaf 走到它→分组头 CurrentNode 胶囊显示成「过期时间」。非 UI 绑定错、非旧包
- 判定：差距·治根（IsInfoNode 识别信息假节点：过期时间/剩余流量/下次重置/重置时间/到期时间/官网/域名/剩余/Traffic/Expire 前缀；节点列表+计数过滤、ResolveLeaf 返空→胶囊隐藏、快切 rows 跳过、飞窗 NodeName/托盘 head 过滤）
- 锚点：ProxyPageViewModel.IsInfoNode+节点 Where+ResolveLeaf；MainWindow 分组胶囊 IsVisible=CurrentNode 非空；AppHost 快切 rows 跳过+flyout.NodeName 过滤
- 动作：按 BOSS 授权结束旧实例+重建+拉起含 TL-102 最终新实例（PID 15848）
- BOSS 是否确认：待复看

## TL-103 覆写标题 tooltip 截断
- 时间：2026-12-15（BOSS 逐条模式）
- 面：规则覆写标题 tooltip
- BOSS 原话：「这里的tooltip没有显示全呢」
- 判定：差距·修（ToolTip 字符串内容默认单行截断；改 TextBlock 内容 TextWrapping=Wrap + MaxWidth=360 完整显示）
- 锚点：MainWindow.axaml 覆写标题 ToolTip.Tip 改属性元素+换行 TextBlock
- BOSS 是否确认：待复看（需授权拉起）

## TL-104 信息提示统一（ⓘ+换行 tooltip、去 tooltip 与_inline 并存）
- 时间：2026-12-15（BOSS 逐条模式）
- 面：网络页系统代理/允许局域网 + 全局 tooltip
- BOSS 原话：「有的有感叹号，有的没有；有的没换行，还有的存在tooltip和下面的文字并存的情况」
- 判定：BOSS 定值·统一（系统代理标题去 ToolTip 改 ⓘ infohint+换行 tooltip，_inline「绕过列表·以下…」改短标签 NetworkBypassLabel；允许局域网去_inline 解释改 ⓘ+换行 tooltip；全局 ToolTip TextBlock 样式 Wrap+MaxWidth360 治所有截断）
- 锚点：MainWindow.axaml 系统代理/允许局域网行；Controls.axaml ToolTip TextBlock 全局样式；Strings NetworkBypassLabel 中英
- BOSS 是否确认：待复看（需授权拉起）

## TL-105 代理端口/订阅标题缺叹号
- 时间：2026-12-15（BOSS 逐条模式）
- 面：网络页代理端口卡/订阅卡标题
- BOSS 原话：「缺叹号」
- 判定：BOSS 定值·统一（两标题补 ⓘ infohint+换行 tooltip；端口 tooltip=SettingsProxyPortsHint；订阅新增 NetworkSubscriptionHint 中英）
- 锚点：MainWindow.axaml 两标题加 infohint；Strings NetworkSubscriptionHint 中英
- BOSS 是否确认：待复看（需授权拉起）

## TL-106 覆写开关右对齐+标题补叹号
- 时间：2026-12-15（BOSS 逐条模式）
- 面：规则覆写卡头
- BOSS 原话：「这个开关右对齐，然后左边文字那缺乏tooltip的叹号」
- 判定：BOSS 定值（switch 改 DockPanel.Dock=Right 右对齐；标题旁补 ⓘ infohint+换行 tooltip=DisabledHint）
- 锚点：MainWindow.axaml 覆写头 DockPanel 重排
- BOSS 是否确认：待复看（需授权拉起）

## TL-107 删系统代理「绕过列表」inline 标签
- 时间：2026-12-15（BOSS 逐条模式）
- 面：网络页系统代理卡
- BOSS 原话：「圈起来的不要了」（圈「绕过列表」标签）
- 判定：BOSS 定值·删除（解释已在 ⓘ tooltip，inline 标签冗余删除）
- 锚点：MainWindow.axaml 删 NetworkBypassLabel TextBlock
- BOSS 是否确认：待复看（需授权拉起）

## BOSS 终确认（2026-12-15）
- BOSS 原话：「这次没问题了，你提交代码，出给协调席的回执提示词吧」
- 范围：TL-90~107（含本机 JIT 实例 PID 37472 复看认可）；TL-01~89 此前各批已随批确认/部署
- 状态：应用代码终提交 cfb5543 已推 gitee feature/win-visual-align；正式目录 AOT 仍为 65A53ACD（TL-61~63 批），
  收尾待办=最终 AOT 出包+after 取证对齐 cfb5543+映射重建+门禁+回执更新（需 BOSS 出包授权后执行）

## TL-108 退役右上常驻浮条·应用内提醒全量统一 toast
- 时间：2026-12-15（BOSS 问答拍板）
- 面：全局应用内提醒（守护自愈/订阅导入失败/订阅更新失败）
- BOSS 原话：「为什么还有这个样式的？我们的提示不是都统一了吗？」「也关不掉，也不自动隐藏，点叉号也没用」→ 问答选「全并入统一 toast」＋「彻底退役（含取证面）」
- 判定：BOSS 定值·退役——三处 ShowPersistentInfo 改 ShowInfoToast（左下 4s 自动隐藏，与检查更新 TL-20/246 完全统一）；
  删 PersistentInfoBar UI＋Show/HidePersistentInfo＋OnPersistentInfoBarCloseClick＋guard 让位类＋Border.infobar 样式＋InfoBarClose key；
  VisualDumpRunner 删 infobar-guard 面＋EnsureInfobarAsync＋全部调用；取证三处面清单去该面（extract-styles.js/proto-cdp.py/make-compare.ps1）；
  BASE light/dark json＋visual-map＋render-tables ORDER/TITLES 去面并重生成 MD；删 infobar-guard png 产物（before 历史快照保留）
- 根因：常驻浮条是规格 §7 D4「双载体」遗留载体，TL-13/20/246 统一提醒时未迁移；守护轮询反复触发 ShowPersistentInfo 致叉号关闭即被重弹（似关不掉）
- 锚点：AppHost.cs 1698/2101/2273；MainWindow.axaml/.cs；Controls.axaml；VisualDumpRunner.cs
- 取证影响：面数 66→64（infobar-guard 独立面退役，32 面×2 主题）；原型 #guardInfobar 仍在 HTML（设计基准未改），
  win-* shotOnly 截图仍含浮条但无数据比对、不触门禁；page-* 数据面不含浮条（原型 absolute 不入页根），impl guard 类删后内容顶距恒 20 与原型更贴近
- BOSS 是否确认：问答已拍板退役；UI 待复看（换包新实例 67072，SHA 56A1A3110CE2C3E9…）

## TL-109 瞬态 toast 位置左下→右下
- 时间：2026-12-16（BOSS 顺便指令）
- 面：全局瞬态 toast（ToastStack）
- BOSS 原话：「toast你这次顺便放在右下而不是左下」
- 判定：BOSS 定值·位置——ToastStack HorizontalAlignment Left→Right、Margin 20,0,0,52→0,0,20,52（状态栏上方右距 20）；覆盖 TL-13 左下定值
- 锚点：MainWindow.axaml ToastStack；MainWindow.axaml.cs ShowInfoToast 注释＋Controls.axaml toast 节注释同步
- 取证影响：无 toast 取证面（瞬态提醒不采集），空 ToastStack 容器对齐变更不入 dump，基线零影响
- BOSS 是否确认：指令即定值；UI 待复看（换包）

## TL-110 merge 编辑区离屏渲染文字纯黑（E1）settling 修复
- 时间：2026-12-16（TL-109 收尾门禁暴露）
- 面：modal-merge（个性化合并编辑器）
- 现象：E1 light/modal-merge 纯黑 0.9046%（编辑区文字回落纯黑）；TL-108 同逻辑曾 PASS（当时负载下资源恰好解析）
- 根因：新 merge 窗离屏渲染时 DynamicResource（PrimaryTextBrush）尚未解析→TextBox 文字回落纯黑；基线 code-area 文字=rgb(27,27,27) 灰
- 判定：取证路径修复（不动真实 UI）——PrepareMergeAsync WaitFrames 3→8＋Delay 250→600，资源充分 settling 后渲染
- 锚点：VisualDumpRunner.cs PrepareMergeAsync
- 验证：重跑 collect fidelity PASS（E1 消解，E3①②/E4 同过）
- BOSS 是否确认：门禁自证；真实 UI 无变化（仅取证 dump 路径）

## TL-111 E1 治本返工：条件等待 helper 替代固定延时＋同族全量（协调席小M 返工单 #52901822）
- 时间：2026-12-16（TL-110 被判治标＋同族残留；BOSS 铁律「修复治本不治标、同族全量查全量修」）
- 根因：离屏 VisualBrush 可在新窗首次 layout/style pass 之前采样，TextBox/TextBlock 的 Foreground
  DynamicResource（PrimaryTextBrush，Controls.axaml:641 全局 TextBox 样式）尚未解析→回落纯黑触 E1；
  平台合成器只呈现 layout 完成后的帧→该 transient 为取证离屏独有，真实 UI 不呈现
- 判定：治本——新增 SettleAsync 条件等待（轮询可观测终值判据，超时上限 3s，超时显式记错
  _errors→ExitCode1→门禁 FAIL，不静默继续）；判据 TextBrushesResolved（可见文本控件 Foreground 已解析非纯黑）
  /OpenAndResolved（Bounds 非空＋文本解析）；替代 TL-110 的固定加大延时（禁止固定延时为唯一手段）
- 同族逐点改造：PrepareMergeAsync(原729-730)、PrepareAboutAsync(原709-710)、PrepareFlyoutAsync(原587-588)、
  PrepareTrayMenuAsync(原600-601 主菜单/616-617 子菜单)、WaitMenuBoundsAsync(原682-687)、
  CaptureThemeAsync(原218-219 主题过渡) 全转 SettleAsync；自查其余 WaitFrames+Delay 组合仅余
  helper SettleAsync 自身轮询与 Run app-ready 条件轮询/warmup（非新窗/菜单/flyout 族；符号为准不记裸行号）
- 真实 UI 风险结论：**不存在**。机制＝DynamicResource 于窗首次 layout/style pass 解析、平台首帧呈现于其后；
  冷启动主题资源先于任何用户开窗加载、主题切换在 UI 线程原子换字典无「缺失」中间窗；实测＝settle 遥测
  initial=false→首个轮询拍即 resolved（ms≈单轮询间隔），证明首 layout pass 已解析、真实呈现帧必为基线灰；
  BOSS 多轮真机从未报 merge/About 黑字。故仅取证路径治本，无需产品侧改动
- 锚点：VisualDumpRunner.cs SettleAsync/TextBrushesResolved/OpenAndResolved/RepresentativeTextColor＋各 Prepare*；
  Controls.axaml:9 与 :1314 注释同步（infobar→toast 统一提醒）
- 教训记档：误停 BOSS close-to-tray 实例31876（按空窗口标题误判取证残留）→正确判别=按 exe 路径；
  已衔接 VISUAL_ALIGN_PLAN.md:484 收尾节
- 验证：dotnet build 0warn 0error＋test 12/12；collect 连续≥3 次全绿（抗 flaky，见 collect-log settle 遥测）＋
  门禁全套（64面 missing0/gen-map 26面/diff 全0/static/fidelity 含E1/shell 4/4/traymenu A/B）
- BOSS 是否确认：返工单即指令；出包部署待 BOSS 授权（本次仅 publish exe 取证，未动 BOSS 实例）

## TL-112 收尾清尾五项（含 IL3H6P）（协调席小M 清尾单，BOSS「把已知问题处理掉别留尾巴」）
- 时间：2026-12-16
- 项1 遥测入库：SettleAsync/RecordSettle 记 _settleEvents（含超时事件）→WriteSettleSummary 写 settle-summary.json
  （byWhat 七等待点 count/initialFalse/maxMs/timeouts＋events 原始）；collect 复制入 runs/after＋逐事件 Write-Host→collect-log；
  SelfTestPredicates 边界自测 console＋FatalLog→collect-log（git grep "settle " 命中入库资产）
- 项2 超差同源：根因＝collect 后手动重跑 diff 刷新 diff.md 但 diff.json.gz 未重压→跨运行产物失同步（md 3172 vs gz 3162）；
  单运行内 md/json 本同用 total_over（非算法双源）。修＝md 总计直读 report["stats"]＋diff-styles 原子写 gz 并删明文＋
  check_diff_consistency 断言（md 总计==json stats，--check-only 可独立复核入库产物）；collect gzip 环去除 diff.json。
  断言生效证据＝对失同步入库产物跑 --check-only → DIFF-CONSISTENCY FAIL exit1
- 项3 锚点治理：tools/check-anchors.py 26 锚点（文件+符号）校验表 PASS 并纳入 collect 门禁；VISUAL_ALIGN_PLAN 收尾节
  规范「文件+符号名为主、行号为辅」；manifest.commitSemantics＝代码末提交（产物提交前）；TL-111 裸行号引用改符号
- 项4 判据加固：IsEffectivelyVisible 沿祖先链判有效可见（折叠子树不计入）；TextBrushesResolved 去除 n>0 硬要求
  （无文本面由 OpenAndResolved 的 Bounds 非空＋视觉树子节点就绪 等价终值兜底，不因 n==0 超时）；BrushResolved 判「已解析」
  而非「必须 Solid」（渐变/图刷合法放行）；纯黑改 UnresolvedFallbackColor 语义判定＋LegitimatePureBlack 可配置例外；
  SelfTestPredicates 构造折叠容器内文本/无文本面/非 Solid 画刷三边界＋未解析对照，实测 PASS（不误超时）
- 项5 IL3H6P：windows/tests 阻塞 3 处→async Task＋await（ApiStatusPollerTests.非成功状态码也会进入降级 2 处、
  SubscriptionServiceTests.移除订阅删除文件与记录并清选择 1 处）；顺清既有 CS8620（RulesBoardServiceTests.Rules helper
  Payload 改 string?）与 xUnit2012（RuleOverrideServiceTests 改 Assert.DoesNotContain）达 build 0warn；用例数 539 不减；
  xUnit1031 注解归零；未动 windows/src 与 Avalonia 产品代码
- 锚点（符号为主）：VisualDumpRunner SettleAsync/RecordSettle/WriteSettleSummary/IsEffectivelyVisible/BrushResolved/
  TextBrushesResolved/OpenAndResolved/SelfTestPredicates/WriteManifest；diff-styles check_diff_consistency；
  collect-visual（settle-summary/CLASHBARX_SETTLE_SELFTEST/check-anchors）；check-anchors.py；windows/tests 四文件方法
- 验证：Core build 0warn 0error＋test 539 全绿；Avalonia build 0warn 0error＋test 12；collect≥3 连绿＋门禁全套
  （64面 missing0/gen-map 26面/diff 全0/static/fidelity 含E1/shell 4/4/traymenu A/B）＋anchor-check PASS＋diff-consistency PASS
- BOSS 是否确认：清尾单即指令；出包部署待 BOSS 授权（本次仅 publish exe 取证，未动 BOSS 实例）
