# ClashBarX Windows Avalonia 视觉对照报告（批3 实现 vs 高保真原型）

- 单号：协调席加急单「视觉对照报告」（2026-12-13）
- 分支：`feature/win-avalonia-visual`（基于 `origin/integration` @ `bfb8ac3`，含批3 合入 `62e5b87`）；**零代码改动**，本分支只含本报告与截图/拼图资产
- 实现侧包：`C:\App\ClashBarX-Avalonia\ClashBarX.Avalonia.exe`（NativeAOT win-x64，自 `bfb8ac3` 树 `dotnet publish -p:PublishAot=true` 重建，0 警告）；取证期间运行 pid 19832
- 原型侧：`design-mockup/index.html`（integration 入库版），本地静态服务 `http://127.0.0.1:8765/index.html`，视口 1600×1000、dpr=1
- 真机环境：win10 19045、显示缩放 200%（物理 2880×1800）；实现侧截图为 DPI-aware `CopyFromScreen` 物理像素（主窗 1760×1200），拼图时统一缩放回逻辑尺寸（÷2）与原型 880×600 并排
- 对照基准：规格 `AVALONIA_UI_DESIGN_SPEC.md` §2 注明「与原型微差处以原型实测为准」，故**数值基准取原型 CSS 实测**（括注规格落地值供裁决）

## 0. 结论摘要

**BOSS 的「差距过大」判定成立，且比「观感差」更严重：当前真机运行态存在大面积内容漏绘与内容错显，视觉层尚未达到可打磨状态。** 功能验证（UIA 探针/单测/CI）全绿与视觉崩坏并存，原因见 G1/G5：无障碍树与逻辑布局正常，但模板化控件的**绘制内容**缺失，探针看不见像素。

分级统计（13 面 × 浅深两套，见各节）：

| 分级 | 面 |
|---|---|
| 灾难（结构崩/内容崩） | 代理页、规则页、连接页、日志页、网络页、设置页、托盘快速面板、标题栏+状态栏、订阅右键（取证缺口+行内容崩） |
| 严重（明显偏） | ——（结构类偏差已并入灾难面与全局清单 G6/G13/G14） |
| 轻微（打磨级） | 托盘右键菜单、节点右键、连接右键、日志右键（弹层几何与原型基本对齐，仅色值/分隔/字阶微差） |

**返工量级估计：6–13 人日，中位约 9 人日**（分解见 §4）。前置条件：先修 G1/G2/G4/G5 四个运行态缺陷，否则任何像素级打磨都无意义。

## 1. 方法、取证插曲与限制（如实记录）

1. 原型侧 28 张（浅深各 14）：六页 + 快速面板 + 托盘右键 + 四类页面右键 + 标题栏/状态栏裁切。页面右键经真实 `contextmenu` 事件触发；因原型 `window.blur/resize → closeMenu` 会在截屏瞬间关菜单，取证时在页内内存挂「保持菜单」守卫（仅捕获期间阻止 close，不改仓库代码、不影响菜单视觉）。
2. 实现侧取证开始时真机**处于锁屏态**（LogonUI 在会话 1、屏幕 BitBlt 被拒、应用呈现冻结）。经用户解锁后恢复；并按用户要求挂防锁屏心跳（零位移鼠标事件 + `SetThreadExecutionState`，取证结束已停）。
3. 锁屏期间启动的实例呈现冻结在启动帧；**解锁后重启实例仍复现「容器在、内容不在」的漏绘**，且 **JIT 对照包（`bin/jit-compare`，同树非 AOT）完全同现** → 漏绘非 AOT 特有、非锁屏后遗症，是应用级缺陷（G1）。
4. 实现侧数据态：REST 轮询正常（节点/订阅有数据），但 **WS 流（traffic/connections/logs）未连**（G4）→ 状态栏常驻「内核运行中 · 等待 API 响应」、速率 0、连接页空态、日志页仅 2 条应用侧日志。原型为满数据演示态；按单号「条数不求一致」，空态面的行级对照以原型行形态 + 实现侧代码值互证。
5. **UIA peer 树不随页签切换更新**（G5）：切到连接/日志/设置后 `FindAll` 仍返回代理页树。故实现侧行定位改用屏幕几何；这也解释批3 功能探针为何全绿却漏掉视觉崩坏。
6. 未能取证的面（拼图中以 NOT CAPTURED 面板明示，不粉饰）：
   - 订阅行右键（浅/深）：订阅行内容漏绘，且其弹层未出现在根级窗枚举中，右键不可达；
   - 连接行右键（浅）：取证时连接列表空（G4），右键不可达；深色套在早先有 1 条连接时取到。
7. 实现侧页签切换**不重置滚动**（G7），故网络/设置页另补「顶视口」双主题截图用于布局对照；拼图采用顶视口版本。
8. 所有拼图为左原型右实现、同逻辑尺寸；单面原图与实现原图同目录留存（`visual-gap-assets/`）。

## 2. 逐面差距清单

数值口径：原型 = CSS 实测（逻辑 px）；实现 = 代码值（`Themes/Controls.axaml` 等，行号见全局清单）+ 截图像素 spot-check。差值 = 实现 − 原型。

### 2.1 代理页（page-proxy）

拼图：[浅](visual-gap-assets/gap-page-proxy-light.png) · [深](visual-gap-assets/gap-page-proxy-dark.png)

- 布局结构：区块序（动作行→订阅源→分组）与原型一致；但**动作行整行不绘制**（页标题「代理」、模式 seg 三选、复制命令钮、TUN switch+stack 下拉全部不可见，仅逻辑树存在）；分组卡头名称部分绘制、头内控件（当前节点 pill/延迟/测本组钮）不绘制。
- 间距留白：页边距 20=20 ✓；页级 gap 16=16 ✓；节点 ListBox Padding 4=4 ✓；组内 8=8 ✓。**可见容器几何与原型对齐**——差距不在间距而在内容缺失。
- 字阶：可见部分（组名 13/600、状态栏）与原型一致；节点名/延迟/徽章因漏绘无法目视对照（代码值 12.5/11.5/10 与原型 12.5/11.5/10 一致）。
- 色彩：浅 bg #F3F3F3 / 卡 #FFFFFF / 描边 #E5E5E5 / accent #0067C0，深 bg #202020 / 卡 #2B2B2B / 描边 #383838 / accent #4CC2FF —— **双主题语义 token 与原型逐值一致** ✓；选中行 AccentSoft+左 3px accent 条 ✓（左条带 1.5/2 圆角 vs 原型直角 inset，微差）。
- 控件形态：seg/switch/下拉/图标钮**容器形态在、内容不在**（G1）；用量比例条绘制 ✓ 但三色语义（danger 红）在深色下为 #FF99A4 族 ✓。
- 圆角描边：卡 8/1px ✓、行 6 ✓、pill 容器 9 ✓（主窗 pill 选择器命中，内容文字漏绘）。
- 层次质量感：因行内容缺失，页面呈现「空卡+选中条」骨架，拥挤度/对齐无法评价；阴影/分隔与原型同配方。
- **分级：灾难**（主内容崩，G1/G2）。

### 2.2 规则页（page-rules）

拼图：[浅](visual-gap-assets/gap-page-rules-light.png) · [深](visual-gap-assets/gap-page-rules-dark.png)

- 布局结构：统计 chip 行+过滤行+列表卡序一致；**规则行列序错**：原型「target → 类型 pill → … → 策略 pill → 统计」，实现「类型 pill(裸) → target → 统计 → 策略 pill(裸)」，统计列未右对齐到 168 宽列（G14）。
- 间距留白：页边距 20 ✓、gap 16 ✓、过滤行 Spacing 10=10 ✓、行高 40=40 ✓。
- 字阶：页标题 15/600 ✓（本页绘制）；chip num 15/600、label 10.5 ✓；target mono 11.5 ✓。
- 色彩：token 一致 ✓；策略/类型 pill **裸容器**（无 5% 底/16% 描边/文字色）→ 语义色全失（G1 连带 pill 文字漏绘）。
- 控件形态：类型/策略下拉显示 **VM 类型名 `EnumOption…`**（G2，灾难）；搜索框 placeholder 不绘制；匹配计数 pill 不绘制；「按策略分组」switch+文字 ✓；刷新图标钮不绘制。
- 圆角描边：chip r6/1px ✓、行 r6 ✓、pill 容器 r9 ✓。
- 层次质量感：裸 pill 使列读序崩溃；统计数字悬在行 mid 而非右列，对齐感差。
- **分级：灾难**（列序+下拉文案+pill 语义崩）。

### 2.3 连接页（page-conn）

拼图：[浅](visual-gap-assets/gap-page-conn-light.png) · [深](visual-gap-assets/gap-page-conn-dark.png)

- 布局结构：头行（标题+视图 seg+计数+关闭全部）→过滤行→列表卡序一致；空态（G4）无原型式空态文案卡。
- 间距留白：页边距 20 ✓、gap 16 ✓、头行 Spacing 12=12 ✓、过滤行 10=10 ✓。
- 字阶：页标题 15/600 ✓；计数「0/0」11.5 ✓。
- 色彩：token ✓；「关闭全部」danger 描边在但**文字不绘制**；降序 switch 选中 accent ✓+文字 ✓。
- 控件形态：视图 seg **标签不绘制**（空 seg）；传输类型/排序下拉显示 `EnumOption`/空（G2）；搜索 placeholder 不绘制；单条 ✕ 钮因无行不可见。
- 圆角描边：seg r7/p3 ✓、field r6/30h ✓、btn r6 ✓。
- 层次质量感：空态+裸 seg+类型名下拉 → 页面几乎不可读。
- **分级：灾难**（G1/G2/G4 叠加）。

### 2.4 日志页（page-logs）

拼图：[浅](visual-gap-assets/gap-page-logs-light.png) · [深](visual-gap-assets/gap-page-logs-dark.png)

- 布局结构：原型「常驻 InfoBar → 工具行（标题+来源双 toggle+等级三 toggle+搜索+计数）→ 内核等级行+复制全部/清空 → 表卡」；实现** InfoBar 不绘制、页标题不绘制、复制全部/清空钮不绘制**；表头+行序一致。
- 间距留白：页边距 20 ✓、gap 16 ✓；**行高 40 vs 原型 ≈29（+11）**；表头 Padding 12,8 vs 原型 12,8 ✓。
- 字阶：表头 11.5/600 ✓；时间/消息 mono 11.5 ✓；等级 pill 11 ✓（文字漏绘）。
- 色彩：**表头底 = SubtleFillSecondary 灰 vs 原型卡白底**（明显偏）；来源/等级 pill 裸容器 → 语义色失；WARNING 黄族 token ✓（值在、文字不在）。
- 控件形态：来源/等级 toggle **裸 seg**；内核等级下拉显示 `PolicyOpti…`（G2）；搜索 placeholder 不绘制；计数 pill 不绘制。
- 圆角描边：表卡 r8/1px ✓、行 r6 ✓。
- 层次质量感：灰表头+裸 pill+40h 行 → 与原型「白表头+彩 pill+紧凑行」观感差一档；仅 2 行（G4）。
- **分级：灾难**（内容崩+表头底色偏+行高偏）。

### 2.5 网络页（page-net）

拼图：[浅](visual-gap-assets/gap-page-net-light.png) · [深](visual-gap-assets/gap-page-net-dark.png)

- 布局结构：原型仅「代理端口卡 + 系统代理卡」；实现多出「自动代理守护卡」「订阅卡」，且**订阅管理卡被放在本页而非原型设置页常规组**（G6，结构错位）。端口四格+绕过双列与原型一致。
- 间距留白：**额外 Margin 2,0,6,16 → 左 22/右 26/底 36 vs 原型四边 20（+2/+6/+16）**；卡内 Spacing 12=12 ✓；端口格 Spacing 5 vs 原型列 gap ≈16（−11，端口格过挤）。
- 字阶：卡标题 13/600 ✓；字段 label 11.5 ✓；页标题不绘制（G1）。
- 色彩：token ✓；绕过条目 field 底 #FBFBFB ✓；「保存」accent 钮**底色在、文字不绘制**；添加/恢复默认钮不绘制。
- 控件形态：允许局域网 switch ✓+标题/描述 ✓；守护 switch ✓；订阅导入行 placeholder ✓ 但导入/本地钮裸容器。
- 圆角描边：卡 8/1px ✓、field r6 ✓。
- 层次质量感：双列绕过列表对齐 ✓；多出的两卡使页长于原型一屏节奏。
- **分级：灾难**（结构错位 G6 + 按钮内容崩 G1）。

### 2.6 设置页（page-settings）

拼图：[浅](visual-gap-assets/gap-page-settings-light.png) · [深](visual-gap-assets/gap-page-settings-dark.png)

- 布局结构：组序 常规/外观/内核/高级/SSID/系统维护 与原型一致；**常规组缺订阅管理卡**（被移到网络页，G6）；srow「图标+标题/描述+右控件」三段式 ✓。
- 间距留白：**根 Spacing 20 vs 原型 16（+4）**；额外 Margin 2,0,6,16（同 G10）；srow 64h=64 ✓、内距 16=16 ✓；组标题左距 4 vs 原型 2（+2）。
- 字阶：srow 标题 12.5/600 ✓；**描述 24 处内联 11 vs 原型 11.5（−0.5）**；组标题 13/600 ✓；页标题不绘制。
- 色彩：token ✓；switch 选中 accent ✓；失败行 CriticalFill 配方在（本态未触发）。
- 控件形态：**所有 btn-sm 文字不绘制**（检查更新/升级/更新/打开/清空/管理/配置/绑定…只剩裸圆角框）；主题 seg **三标签不绘制**（空 seg）；语言 ComboBox 选中文字**上半被裁**（「简体中文」切顶）；SSID/流量概览等 switch ✓。
- 圆角描边：srow 卡 r8/1px ✓、行分隔 1px 但 **α55% vs 原型实色**（G12）；btn r6 ✓。
- 层次质量感：srow 文字绘制正常故本页是六页中最接近原型的一页；但裸按钮+空 seg+裁切下拉拉低质量感；滚动不重置（G7）使首屏停在组 mid。
- **分级：灾难**（按钮/seg 内容崩 + 订阅卡缺块）；若仅看 srow 形态则为轻微打磨级。

### 2.7 托盘快速面板（flyout）

拼图：[浅](visual-gap-assets/gap-flyout-light.png) · [深](visual-gap-assets/gap-flyout-dark.png)

- 布局结构：头行→当前节点卡→速率→spark→页签行→列表→底钮 序一致；**底部「打开主窗」通栏 accent 钮整颗不绘制**、**pin 钮不绘制**；列表仅选中条可见（行内容漏绘）。
- 间距留白：窗 360×520 ✓、壳 p16 ✓、根 gap 12 ✓；**速率块→spark 实测间距 ≈66 vs 原型 12（+54，垂直节奏崩，G13）**；fly-node p10,12 ✓。
- 字阶：应用名 13/600 ✓、节点名 12.5/600 ✓、速率值 20/600 ✓、单位 11.5 ✓、hist 12/11/11 ✓。
- 色彩：壳 bg/描边 ✓；**状态 pill/延迟 pill/lat pill 全裸**（`Border Classes="pill"` 命中不了 `ContentControl.pill` 选择器，G3）→ 状态「已停止」红点+纯文本（且文案与内核运行态不符，G4 连带）；fly-node 左 3px accent 条 ✓（r8 圆角 vs 原型直角）。
- 控件形态：系统代理 big switch 48×24 ✓；fly-tabs seg 容器 ✓ **标签不绘制**；测速钮 accent-soft 底 ✓ **图标+文字不绘制**；列表行高 **40 vs 原型 38（+2）**。
- 圆角描边：壳 r8/1px ✓、fly-node r8 ✓、行 r6 ✓。
- 层次质量感：spark 仅一条平线（无数据 G4）、大面积空腔+缺底钮 → 与原型「紧凑满信息」差距最大的一面。
- **分级：灾难**（G1/G3/G13 叠加）。

### 2.8 托盘右键菜单（traymenu）

拼图：[浅](visual-gap-assets/gap-traymenu-light.png) · [深](visual-gap-assets/gap-traymenu-dark.png)

- 布局结构：状态头→模式三选→分隔→系统代理→TUN/复制命令二级→分隔→内核互斥→分隔→主窗/设置/检查更新→分隔→退出，与原型 FR-T02-12 逐字同序 ✓。
- 间距留白：MinWidth 216=216 ✓、p4=4 ✓、项 36=36 ✓、项内 p12=12 ✓、头 32 vs 原型 head ≈32 ✓。
- 字阶：项 12.5 ✓、头 11.5 ✓、kbd 11 ✓。
- 色彩：**描边 MenuStroke #C3C9D1/#424242 vs 原型 --border #E5E5E5/#383838**（浅偏冷灰、深偏亮，G9）；hover 走 SubtleFill（≈原型 4.5%/6%）✓；`MenuHoverBrush` 定义后零引用（死 token）。
- 控件形态：勾选 ✓ _lead ✓、二级箭头 ✓、disabled 0.5 vs 原型灰度 ✓；分隔 1px **Margin 8,4 vs 原型 4,8**（方向反，微差）。
- 圆角描边：壳 r8 ✓、项 r6 ✓。
- 层次质量感：阴影配方在（截屏裁窗外不可见，代码 BoxShadow 0 8 24 #44000000 vs 原型 shadow-pop 0 8 24 .18/.42 → 深色偏重）。
- **分级：轻微**（几何/字阶/序全对齐，仅描边色与分隔 margin 打磨）。

### 2.9 节点行右键（ctx-node）

拼图：[浅](visual-gap-assets/gap-ctx-node-light.png) · [深](visual-gap-assets/gap-ctx-node-dark.png)

- 结构：测速此节点/复制节点名(Ctrl+C)/分隔/排除此节点(disabled) 与原型 §0.1-4 一致 ✓。
- 间距/字阶/圆角：216/4/36/12/12.5/r8/r6 全对齐 ✓。
- 色彩：描边色偏（G9）；disabled 项灰度 ✓；图标线稿 16/stroke1.4 ✓。
- **分级：轻微**。

### 2.10 连接行右键（ctx-conn）

拼图：[浅（NOT CAPTURED）](visual-gap-assets/gap-ctx-conn-light.png) · [深](visual-gap-assets/gap-ctx-conn-dark.png)

- 结构：关闭连接/复制 host/复制连接 ID 三项与原型 §0.1-2 一致 ✓（深色套取证）。
- 几何/字阶/圆角对齐 ✓；描边色偏 G9。
- 浅色套因空态不可达未取证（§1.6），不臆造。
- **分级：轻微**（就已取证套而言）。

### 2.11 日志行右键（ctx-log）

拼图：[浅](visual-gap-assets/gap-ctx-log-light.png) · [深](visual-gap-assets/gap-ctx-log-dark.png)

- 结构：复制消息/复制整行 与原型 §0.1-3 一致 ✓。
- 几何/字阶/圆角对齐 ✓；描边色偏 G9。
- **分级：轻微**。

### 2.12 订阅行右键（ctx-sub）

拼图：[浅（NOT CAPTURED）](visual-gap-assets/gap-ctx-sub-light.png) · [深（NOT CAPTURED）](visual-gap-assets/gap-ctx-sub-dark.png)

- 原型：立即更新/编辑订阅…/个性化合并规则…/分隔/删除(danger)。注意 E-2 裁决已删「编辑订阅…」项（规格 §0.1-5 修订），**原型 index.html 仍含该项 → 原型自身滞后于裁决**，返工时以裁决版为准（核对表 c8127fe）。
- 实现侧：订阅行内容漏绘（G1）+ 弹层根级枚举不可达 → 双主题均未取证；菜单样式与托盘菜单共享（TrayMenu.axaml），几何预期同 2.8。
- **分级：严重**（取证缺口+行内容崩；菜单本体预期轻微）。

### 2.13 标题栏 + 状态栏（chrome）

拼图：[浅](visual-gap-assets/gap-chrome-light.png) · [深](visual-gap-assets/gap-chrome-dark.png)

- 布局结构：44h 标题栏元素序（logo→名→配置胶囊→内核点→互斥钮组→机器钮→WebUI→主题→窗控）与原型 §3.1 一致 ✓；32h 状态栏三段 ✓。
- 间距留白：标题栏 p14,0,8,0 ✓、左 Spacing 10=10 ✓；状态栏 p14=14 ✓。
- 字阶：应用名 12.5/600 ✓；**状态栏状态字 12.5/600 vs 原型整栏 11.5（+1）**；速率/杂项/版本 11.5 ✓。
- 色彩：**状态栏速率单条 SecondaryText 纯文本 vs 原型 ↓绿/↑蓝 + 600**（G8）；标题栏/状态栏底 TitleBarBackground α55% ✓。
- 控件形态：**配置胶囊文字+图标不绘制（裸 pill 容器）**、内核互斥钮组容器在图标不绘制、机器钮标签不绘制、WebUI/主题/最小化/最大化/关闭**内容全不绘制**（G1）→ 标题栏右半呈「空框带」。
- 圆角描边：窗 r8/1px ✓（但 Window 背景不透明、无 TransparencyLevelHint → **窗外缘直角、r8 只圆内容**，与原型圆角窗观感差，G15）；win-btn 42×32 ✓、close hover CriticalFill ✓。
- 层次质量感：右半空框+状态栏无彩色速率 → 「系统感/完成度」明显低于原型。
- **分级：灾难**（G1 主崩 + G8/G15 叠加）。

## 3. 全局面共性问题清单（系统性偏差优先返工、一次改全局）

| # | 问题 | 证据（文件:行 / 截图） | 分级 | 返工动作 |
|---|---|---|---|---|
| G1 | **模板化控件内容漏绘**：Button/seg RadioButton/ComboBox 选中项/ListBoxItem 行内文字与图标、部分页标题 TextBlock 不绘制；容器/描边/背景/直列 TextBlock 正常。JIT 与 AOT 同现、双主题同现 | 全部 impl 页面截图；`impl-sanity-jit.png` 对照 | 灾难 | 根因定位（渲染/模板内容呈现链）后一次修全局；修前禁止像素打磨 |
| G2 | **ComboBox 显示 VM 类型名**（`EnumOption…`/`PolicyOpti…`）：Label 适配链断 | impl 规则/连接/日志页截图 | 灾难 | 恢复 Label 列表+选中 Label 适配（批3a 既有方案） |
| G3 | **flyout pill 选择器类型不匹配**：`Border Classes="pill"` vs 选择器 `ContentControl.pill` → 状态/延迟/lat 胶囊裸渲染 | Controls.axaml:1047-1103,1336；FlyoutWindow.axaml:25,31,63,66,142,146 | 严重 | 选择器补 Border 族或 flyout 改 ContentControl 载体 |
| G4 | **WS 流未连**：状态栏常驻「等待 API 响应」、速率 0、连接/日志空态；flyout 状态文案「已停止」与运行态不符 | impl 状态栏/flyout 截图；REST curl 正常对照 | 严重 | 修 StreamCoordinator/WS 鉴权或重连链 |
| G5 | **UIA peer 树不随页切换更新**：功能探针假绿根源之一 | 切页后 FindAll 仍返回代理页树（取证记录） | 严重 | 修 TabControl peer 失效/重建链；探针补像素判据 |
| G6 | **订阅管理卡错位**：实现在网络页，原型在设置页常规组；网络页另多「自动代理守护」卡 | MainWindow.axaml:1104 vs index.html:1192-1229 | 严重 | 卡归位设置页常规组；守护卡位置按规格裁决 |
| G7 | 页签切换不重置滚动（原型 `#content.scrollTop=0`） | impl 设置/网络首屏停组 mid | 轻微 | 切页 hook 重置 ScrollViewer offset |
| G8 | 状态栏速率无 ↓绿/↑蓝+600；状态字 12.5 vs 11.5 | MainWindow.axaml:155-175 vs index.html:232-238 | 轻微 | 速率分色+字重+字阶对齐 |
| G9 | 菜单描边 MenuStroke #C3C9D1/#424242 vs 原型 #E5E5E5/#383838；MenuHoverBrush 死 token | Theme.axaml:48,103；TrayMenu.axaml:106-108 | 轻微 | 描边改骑 CardStroke；清理死 token |
| G10 | 网络/设置页额外 Margin 2,0,6,16（左 22/右 26/底 36 vs 20）；设置根 Spacing 20 vs 16 | MainWindow.axaml:949-950,1258-1259 | 轻微 | 去嵌套 ScrollViewer 额外边距、Spacing 归 16 |
| G11 | 行高/字阶微差：设置 srow 描述 24 处内联 11 vs 11.5；日志行 40 vs ≈29；flyout 行 40 vs 38 | MainWindow.axaml:1279 等；Controls.axaml:827,916,1332 | 轻微 | 统一字阶常量与行高（MinHeight 压不过 Height 的覆盖链一并修） |
| G12 | 分隔/描边透明度与杂项：rowdiv/group-head α55% vs 实色；infobar 描边 16% vs 22%；滚动条 thumb r2/#C9C9C9 vs r4/border；字体栈缺 Segoe UI Variable Text | Theme.axaml:16,54,65,125；Controls.axaml:890,955,1227 | 轻微 | token 级一次校准 |
| G13 | flyout 垂直节奏崩：速率→spark ≈66 vs 12；底部通栏钮/pin 缺失（G1 连带） | impl flyout 截图 vs index.html:505-560 | 严重 | 根 gap/区块 flex 归位；底钮随 G1 修复回归 |
| G14 | 规则行列序错（type 先于 target）+ 统计列未右对齐 168 宽 | MainWindow.axaml:567-583 vs index.html 规则行 | 严重 | 列序/列宽按原型重排 |
| G15 | 主窗圆角只圆内容不圆窗外缘（Window 背景不透明、无 TransparencyLevelHint） | MainWindow.axaml:9,17-21 | 轻微 | 透明 hint+圆角裁剪或接受直角窗裁决 |

**系统性结论**：色彩 token 层（浅深双套）与原型逐值一致、卡/行/弹层几何骨架与原型对齐——批3 的「token 化+组件族」地基是对的；崩坏集中在**内容呈现链（G1/G2/G4/G5）**与**少数结构归位（G6/G13/G14）**。因此返工不是推倒重来，而是「先修呈现链、再全局校准、最后逐面打磨」。

## 4. 返工量级估计（人日）

| 阶段 | 内容 | 估计 |
|---|---|---|
| 0 呈现链修复 | G1 根因+修复、G2、G4、G5（含探针补像素判据） | 3–5（若 G1 为单点开关/样式根因可压 1–2） |
| 1 全局校准 | G3、G8–G12、G15（token/字阶/行高/分隔/滚动重置） | 1.5–2 |
| 2 结构归位 | G6、G13、G14（订阅卡归位、flyout 节奏、规则列序） | 2–3 |
| 3 逐面打磨+回归 | 双主题 13 面复取证、与原型并排复核、浅色/深色各一轮 | 2–3 |
| 合计 | | **6–13，中位 ≈9** |

建议排期：阶段0 单独成批（视觉返工批 A），与批4（CLI/CI/安装器）并行不冲突；阶段1–3 为视觉返工批 B，待 A 验收后发单。

## 5. 资产索引

- 原型单图：`visual-gap-assets/proto-{light,dark}-{page-*,flyout,traymenu,ctx-*,titlebar,statusbar}.png`（28）
- 实现单图：`visual-gap-assets/impl-{light,dark}-{page-*,flyout,traymenu,ctx-*}.png`（含缺失面说明见 §1.6）
- 拼图：`visual-gap-assets/gap-<surface>-<theme>.png`（26，左原型右实现）
- 对照佐证照：`impl-sanity-jit.png`（JIT 同现漏绘）、`impl-light-settings-{top,mid,end}.png`（设置页组序/滚动取证）
- 取证脚本（会话暂存，不入库）：`vg-capture.ps1` / `vg-impl-full.ps1` / `vg-final.ps1` / `vg-last.ps1` / `vg-collage.py` / `vg-keepawake.ps1`

## 6. 环境还原记录

- 取证前真机跑 WPF 保底轨（`C:\App\ClashBarX`，pid 12452）；按单号要求停 WPF 换 Avalonia AOT 取证；取证结束后停 Avalonia、恢复 WPF 实例运行（见回执）。
- 防锁屏心跳已停（`vg-stop.txt`）；未改任何仓库代码、未改用户 settings.json；数据目录沿用真实 `%APPDATA%\ClashBarX`。