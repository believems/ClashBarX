# ClashBarX Windows 版功能全量基线（FR 清单，262 条）

> 来源：2026-12-12 协调席功能全量盘点（只读勘察，integration 实码锚点）；2026-12-13 随
> 《AVALONIA_UI_DESIGN_SPEC.md》定稿入库，作为 Avalonia 重写批3 及后续批次的**功能验收基线**。
>
> **铁律（BOSS 2026-12-12 三连抓后定档）**：凡任务书/规格书/迭代单/实现涉及功能枚举
> （下拉选项/菜单项/开关清单/设置项），必须逐字引用本清单条目原文，禁止凭记忆复述；
> 产出后回查本清单再发。批3 回执须附 FR 逐条核对表（实现/未采纳+理由）。
>
> 锚点口径：`MainWindow.xaml:行号` 为 WPF 保底轨（windows/）实码；FR-M 系列为 Mac 独有
> 差异项（新界面决策输入，非强制采纳项）。

# ClashBarX Windows 版功能全量盘点（设计基线）

主基线：`windows/src/ClashBarX.App/MainWindow.xaml`（2283 行，六页全部内嵌）+ `App.xaml.cs`（3636 行）+ `Core/*ViewModel.cs`。锚点统一为该 XAML 行号，除非另注明文件。分支 integration 工作区实码。

## 主窗

### 代理页（TabItem 代理，MainWindow.xaml:258-643）

- FR-P01 分流模式三选一 radio（规则/全局/直连），PATCH /configs 即时生效（:285-303）
- FR-P02 复制终端代理命令-CMD（set http_proxy…，:269）
- FR-P03 复制终端代理命令-PowerShell（$env:…，:273）
- FR-P04 复制终端代理命令-Bash（export…，:277）
- FR-P05 TUN 快捷开关（未提权时触发 UAC 重启引导对话框，:309-313）
- FR-P06 TUN stack 下拉（system/gvisor/mixed/mips，mips 不满足内核版本门槛时禁用，:314-336）
- FR-P07 Provider 区整体折叠/展开（▲▼，:362-367）
- FR-P08 更新全部 Provider 按钮（进行中禁用，:357-361）
- FR-P09 Provider 行 healthcheck 按钮 ⚡（:383-387）
- FR-P10 Provider 行单独刷新按钮 ⟳（更新中禁用，:388-393）
- FR-P11 Provider 行状态显示：名称+节点数+相对更新时间（:395-408）
- FR-P12 Provider 行到期时间（<15 天转警示色加粗，:419-433）
- FR-P13 Provider 行配额文本（已用/总量，:414-418）
- FR-P14 Provider 行用量比例条（≥90% 红 / ≥75% 黄 / 其余灰，:436-454）
- FR-P15 分组区整体折叠/展开（:472-478）
- FR-P16 分组头部开关：节点按延迟排序（:486-490）
- FR-P17 分组头部开关：显示延迟历史信号条（:491-495）
- FR-P18 分组头部开关：显示 hidden 分组（:496-499）
- FR-P19 分组头部开关：隐藏不可用节点（:500-504）
- FR-P20 测全部分组延迟按钮（并发组测速，进行中禁用，:465-471）
- FR-P21 分组卡 Expander 展开/折叠（:512-516）
- FR-P22 分组头显示：组名+分组图标（URL 直载、失败静默）+当前节点+组延迟+测本组延迟按钮（:517-549）
- FR-P23 节点行显示：类型徽章+名称+延迟文本+延迟信号条（5 槽高度随延迟）+单节点测速 ⚡（:551-600）
- FR-P24 节点行点击切换节点（选中节点加粗+accent 色，:601-622）
- FR-P25 代理页空态提示：内核未运行→引导启动；运行中无可显示分组→暂无代理分组（:633-639，ProxyPageViewModel.cs:333）
- FR-P26 节点/分组延迟显示与后台刷新（代理页前台 4s 刷新，App.xaml.cs:897-901）

### 规则页（MainWindow.xaml:646-904）

- FR-R01 规则统计文本（规则数/规则集数，:660-663）
- FR-R02 按策略分组开关（组头行可点击展开/折叠，:655-659、:847-865）
- FR-R03 刷新规则按钮（含 rule providers 刷新，:649-654）
- FR-R04 类型过滤下拉（全部/域名/IP/规则集/其他，:672-677，RulesPageViewModel.cs:63-70）
- FR-R05 策略过滤下拉（全部+动态策略名列表，:666-671）
- FR-R06 规则搜索输入框（即时过滤，:678-681）
- FR-R07 匹配规则计数行（:683-687）
- FR-R08 规则行三列显示：目标+类型 / 策略 / 规则集统计（:867-899）
- FR-R09 规则页低频轮询（前台 20s + tab 激活即刷 + API 转健康即刷，App.xaml.cs:1946-1956）
- FR-R10 规则覆写卡：启用开关（:699-702）
- FR-R11 覆写关闭态提示行（:708-723）
- FR-R12 覆写三文件区（前置 ↑ / 后置 ↓ / 规则集 ≡，同一时间只展开一个，各带条目计数，:727-762）
- FR-R13 覆写编辑器（等宽字体多行文本、固定高 180、双滚动条，:764-779）
- FR-R14 覆写草稿还原按钮（仅脏时可点，:784-789）
- FR-R15 覆写草稿保存按钮（仅脏时可点，:790-794）
- FR-R16 覆写状态行（成功/错误/信息三色，:798-816）
- FR-R17 覆写「立即应用」按钮（进行中显示「处理中…」，内核运行中 PUT /configs 热重载，:818-834）
- FR-R18 覆写「打开目录」按钮（资源管理器打开覆写目录，不存在则创建，:835-839，App.xaml.cs:1990-2002）

### 连接页（MainWindow.xaml:907-1096）

- FR-C01 视图切换 radio：连接列表 / 流量统计（:914-925）
- FR-C02 统计维度下拉（节点/应用/域名，:926-932，ConnectionsPageViewModel.cs:215-222）
- FR-C03 统计口径提示文本（采样说明，:933-939）
- FR-C04 传输类型过滤下拉（全部/TCP/UDP/其他，:975-980）
- FR-C05 连接搜索框（:981-984）
- FR-C06 排序键下拉（默认/连接时间/下载速度/上传速度/下载流量/上传流量/总流量，:968-974）
- FR-C07 降序开关（:962-967）
- FR-C08 连接摘要文本（总连接数，:956-961）
- FR-C09 关闭全部连接按钮（:950-955）
- FR-C10 连接行三行显示：host+规则 / 时间+网络+↑↓速率+↑↓累计 / 链路（:990-1039）
- FR-C11 连接行单条关闭按钮 ✕（:992-999）
- FR-C12 悬停暂停重排（指针在列表上时已显示行保持位置，MainWindow.xaml.cs:514-515）
- FR-C13 统计视图行：名称+合计+上行+下行（:1055-1093）
- FR-C14 首帧自动开启 find-process-mode=always（应用维度统计前提，App.xaml.cs:2306-2320）
- FR-C15 连接页可见性感知（仅前台+非统计视图时输出列表，App.xaml.cs:2322-2336）

### 日志页（MainWindow.xaml:1100-1331）

- FR-L01 来源过滤 toggle：Mihomo / ClashBarX（空集=全部，:1113-1118）
- FR-L02 等级过滤 toggle：错误 / 警告 / 信息（空集=全部，:1120-1128）
- FR-L03 日志搜索框（:1130-1136）
- FR-L04 匹配条数显示（含渲染上限之外，:1160-1165）
- FR-L05 内核日志等级快捷下拉（debug/info/warning/error/silent，PATCH 即时生效并与设置页同步，:1152-1159）
- FR-L06 复制全部日志按钮（:1146-1150）
- FR-L07 清空全部日志按钮（:1139-1145）
- FR-L08 日志表格卡：表头吸顶四列（时间/来源/等级/消息，:1173-1190）
- FR-L09 日志行：时间+来源徽章（Mihomo=accent）+等级徽章（彩色）+消息（单行省略、悬停看全文，:1230-1324）
- FR-L10 斑马纹+行悬停+选中高亮+虚拟化（:1191-1227）
- FR-L11 mihomo 日志 150ms 批量刷（40 条缓冲，App.xaml.cs:2368-2371）
- FR-L12 面板隐藏/最小化时内存上限收紧（可见 5000/隐藏 20，App.xaml.cs:2373-2377）
- FR-L13 渲染上限 120 条（LogsPageViewModel.cs:33）

### 网络页（MainWindow.xaml:1334-1881）

- FR-N01 系统代理开关（网络页卡内，开=从 /configs 取 mixedPort 写入系统代理，:1367-1370）
- FR-N02 系统代理卡说明 info 图标 tooltip（:1377-1379）
- FR-N03 绕过列表双列显示（默认 8 条、超 16 条卡内滚动，:1384-1412）
- FR-N04 绕过条目行内编辑（:1405-1407）
- FR-N05 绕过条目删除按钮 ✕（:1398-1404）
- FR-N06 绕过新增输入框+添加按钮（:1413-1423）
- FR-N07 绕过恢复默认按钮（:1425-1429）
- FR-N08 绕过保存按钮（仅待保存时可点；代理开着时立即重写，:1430-1434）
- FR-N09 代理端口卡：混合端口/HTTP/SOCKS/透明(TProxy)/Redirect 五字段（80 宽限 5 位、750ms 防抖自动保存 PATCH，:1533-1575）
- FR-N10 代理端口卡说明 tooltip（修改后自动保存，:1548-1549）
- FR-N11 自动代理守护卡：开关（关闭态整体置灰不折叠，:1446-1528）
- FR-N12 守护周期输入（秒，:1518-1524）
- FR-N13 守护「立即检查」按钮（探测中显示「检测中…」，:1503-1517）
- FR-N14 守护结果反馈行（标题右侧、无结果不占位、成功绿/警告黄，:1457-1473）
- FR-N15 订阅管理卡：远程只读提示（远程目标时整卡禁用+提示条，:1601-1607，MainWindow.xaml.cs:642-652）
- FR-N16 订阅链接输入框+占位提示（空输入导入按钮禁用，:1637-1648）
- FR-N17 订阅「导入」按钮（下载中变「导入中…」并禁用，:1629-1635）
- FR-N18 订阅「导入本地文件」按钮（YAML 文件选择对话框→拷贝进 configs 并启用，:1621-1628）
- FR-N19 订阅列表（选中 ✓ 标记，卡内滚动，:1652-1672）
- FR-N20 订阅列表空态引导（无条目时覆盖提示，:1654-1671）
- FR-N21 订阅列表项右键菜单：「个性化…」打开订阅合并覆写编辑窗（◈ 徽标，MainWindow.xaml.cs:224-262）
- FR-N22 订阅「更新」按钮（更新选中订阅；选中配置则热重载，:1678-1683）
- FR-N23 订阅「更新全部」按钮（:1684-1689）
- FR-N24 订阅「启用」按钮（切换选中配置，:1690-1695）
- FR-N25 订阅「删除」按钮（删当前配置则回默认配置热重载，:1696-1700）
- FR-N26 服务连通性卡：添加按钮（:1720-1725）
- FR-N27 服务连通性条目行：状态点（绿/红/灰）+名称+状态文本（延迟 ms/失败短消息/检测中/已停用，完整错误 tooltip）+行内删除（:1748-1822）
- FR-N28 服务连通性停用条目整行灰显（:1750-1758）
- FR-N29 服务连通性条目右键菜单：编辑/停用（启用）/删除（:1760-1766）
- FR-N30 服务连通性添加/编辑两字段表单（占位提示、非法输入确认禁用、编辑保留原启用态、取消仅编辑态，:1828-1875）
- FR-N31 服务连通性名称/URL 回车即确认（MainWindow.xaml.cs:350-361）
- FR-N32 服务连通性空态短句（:1736-1740）
- FR-N33 服务连通性自动探测（主窗显示期间 60s 周期+全量刷、关窗即停，App.xaml.cs:1344-1356）
- FR-N34 订阅下载走内网前置代理（启用时，App.xaml.cs:213-224）
- FR-N35 首次导入成功/失败模态反馈（仅首次给引导性弹窗，App.xaml.cs:2804-2809）

### 设置页（MainWindow.xaml:1885-2277）

- FR-ST01 外观下拉（跟随系统/浅色/深色，:1914-1923）
- FR-ST02 语言下拉（简体中文/English，即时切换全 UI+托盘，:1924-1934）
- FR-ST03 开机自启开关（HKCU Run 键、自启带 --minimized；失败显示错误行，:1937-1952，LaunchAtLoginService.cs:37-56）
- FR-ST04 静默启动开关（默认开：启动只进托盘不弹主窗，:1954-1964）
- FR-ST05 启动时自动开启系统代理开关（默认关；内核就绪后恢复链消费；远程目标下行标题追加「(本地)」，:1969-1980）
- FR-ST06 流量概览显隐开关（:1981-1989）
- FR-ST07 维护卡：检查更新按钮（检查中显示「检查中…」，应用菜单跳转后唯一即时反馈，:2012-2027）
- FR-ST08 维护卡：升级内核按钮（执行中显示「处理中…」，带内核版本对比 GitHub releases，:2029-2044）
- FR-ST09 维护卡：更新 GEO 数据库按钮（:2045-2060）
- FR-ST10 维护卡：清空 Fake-IP 缓存按钮（:2061-2066）
- FR-ST11 维护卡：清空 DNS 缓存按钮（:2067-2072）
- FR-ST12 维护卡：打开内核目录按钮（:2073-2077）
- FR-ST13 维护动作结果模态对话框（含「打开发布页」选择，MainWindow.xaml.cs:479-505）
- FR-ST14 核心设置卡：允许局域网开关（PATCH，:2105-2108）
- FR-ST15 核心设置卡：IPv6 开关（:2109-2112）
- FR-ST16 核心设置卡：TCP 并发开关（:2113-2116）
- FR-ST17 核心设置卡：切换代理时关闭旧连接开关（:2117-2120）
- FR-ST18 核心设置卡：日志等级下拉（debug…silent，与日志页联动，:2121-2131）
- FR-ST19 SSID 策略卡：开关（开即监听 WLAN 并应用策略，:2147-2150）
- FR-ST20 SSID 策略当前 SSID 显示（:2159-2163）
- FR-ST21 SSID 绑定列表行（SSID → 配置名 + 解绑按钮，:2166-2186）
- FR-ST22 SSID「绑定当前 WiFi」按钮（同绑定重复点击=解绑 toggle 语义，:2187-2194）
- FR-ST23 SSID 命中即热切换配置（+托盘闪现横幅，App.xaml.cs:1443-1452）
- FR-ST24 内网前置代理卡：启用开关（未启用整体置灰不收起，:2211-2215）
- FR-ST25 内网前置代理字段：服务器/端口/用户名/密码（占位提示、回车或失焦提交并热重载，App.xaml.cs:368-449）
- FR-ST26 设置持久化（settings.json，AppSettingsStore.cs:36-78）

## 窗壳

- FR-S01 自绘标题栏（WindowChrome CaptionHeight=0，固定 760×486、CanMinimize 禁最大化/缩放，:10-31）
- FR-S02 标题栏拖动移窗（:193-194）
- FR-S03 标题栏最小化按钮（:196）
- FR-S04 标题栏关闭按钮（关窗=隐藏到托盘常驻，OnClosing 取消并 Hide，:198、:721-727）
- FR-S05 左上角应用图标按钮（弹出应用菜单，:129-149）
- FR-S06 应用菜单项：关于 ClashBarX（弹关于对话框，:143）
- FR-S07 应用菜单项：检查更新（跳设置页滚到维护卡再执行，:144）
- FR-S08 应用菜单项：隐藏窗口（:146）
- FR-S09 标题栏应用名文本（:150-155）
- FR-S10 头部内核状态点（绿=运行+API 正常/黄=API 未就绪/灰=未运行，tooltip 详情，:222-227，App.xaml.cs:3572-3574）
- FR-S11 头部互斥内核按钮组（未运行=启动；运行中=停止+重启；远程目标禁用，:229-252，App.xaml.cs:3571）
- FR-S12 头部远程机器状态点（绿/红/蓝检测中/灰，tooltip，:194-199）
- FR-S13 头部机器目标下拉（本机+机器列表，切换前连通验证失败不切换，:200-204，App.xaml.cs:1060-1125）
- FR-S14 头部「管理机器」按钮（打开远程机器管理窗，:205-211）
- FR-S15 头部「打开 WebUI」按钮（已配置 external-ui 打开 {controller}/ui，否则 metacubexd 引导页，:213-218，App.xaml.cs:1188-1198）
- FR-S16 底部状态栏状态段（内核状态含 PID/版本，停止也显示版本号，:162-165）
- FR-S17 底部状态栏速率段（↑↓ 实时速率，traffic WS，:167-169）
- FR-S18 底部状态栏连接+内存段（connections/memory WS，:173-175）
- FR-S19 底部状态栏版本段（当前版本纯文本，:176-177）
- FR-S20 底部状态栏更新入口（有新版本=accent 色可点「v{新}」+下载箭头，点击打开发布页，tooltip 版本说明，:178-185）
- FR-S21 底部状态栏四段布局（左状态|速率，右连接+内存+版本，Dock 声明序防拉伸变形，:159-188）
- FR-S22 未处理异常兜底崩溃日志（crash-ui.log/crash.log/crash-task.log，App.xaml.cs:136-155）
- FR-S23 状态图标联动（托盘四态：logo/run/sleep/tun，TUN 开启换 TUN 品牌图，App.xaml.cs:3556-3561）

## 托盘/系统集成

> 本节除注明外锚点均为 `TrayIconService.cs` 行号（FR-T01 已单独注明）。

- FR-T01 托盘左键单击唤出主窗（TrayIconService.cs:186）
- FR-T02 托盘右键菜单项：显示主窗（:82-83）
- FR-T03 托盘右键菜单项：系统代理（可勾选开关，勾选态程序化同步，:85-94、:260-271）
- FR-T04 托盘二级菜单 TUN：关闭 TUN（可勾选，:99）
- FR-T05 托盘二级菜单 TUN：system/gvisor/mixed/mips 四 stack 单选（选=开启并切换；mips 不满足版本门槛置灰+提示，:100-105、:348-364）
- FR-T06 托盘二级菜单分流模式：规则/全局/直连（单选勾选、与主窗 radio 同步，:115-120；基线初版转抄为「直绕」系失真，2026-12-13 评审修正——WPF 实码 CoreL10n tray.menu.mode_direct=直连）
- FR-T07 托盘二级菜单复制代理命令：CMD/PowerShell/Bash（:126-134）
- FR-T08 托盘右键菜单项：启动内核（未运行时显示，互斥组，:137-144、:323-334）
- FR-T09 托盘右键菜单项：停止内核（运行中显示，:145-152）
- FR-T10 托盘右键菜单项：重启内核（运行中显示，:153-160）
- FR-T11 托盘内核操作组远程目标整组置灰（:337-342）
- FR-T12 托盘右键菜单项：退出（触发完整退出链：停内核+关系统代理，:162-163，App.xaml.cs:3632-3635）
- FR-T13 托盘 tooltip 状态化（内核状态+实时速率双信息，App.xaml.cs:3533-3537）
- FR-T14 托盘轻量通知（tooltip 闪现 3 秒后回状态 tooltip；用于模式切换/命令复制/SSID 切换/守护恢复通知，TrayIconService.cs:220-229，App.xaml.cs:2478-2486）
- FR-T15 单实例防双开（Global 互斥体；二实例通知激活后自退，App.xaml.cs:2537-2551、:180-187）
- FR-T16 二次启动激活事件（唤出已有实例主窗并记日志，App.xaml.cs:2570-2600）
- FR-T17 CLI 参数 --minimized（开机自启静默进托盘，App.xaml.cs:189-191）
- FR-T18 CLI 参数 --proxy-guard（通知运行实例立即探测，无实例随启动触发，App.xaml.cs:157-165）
- FR-T19 CLI 参数 --exit（卸载器温和关闭通知，App.xaml.cs:167-173）
- FR-T20 系统代理注册表监视（外部改动观测同步勾选态，App.xaml.cs:674-680）
- FR-T21 通知形态说明（无气泡 API，tooltip 闪现通道为唯一通知形态，TrayIconService.cs:216-219）
- FR-T22 JumpList/文件关联/URL 协议：无（csproj 与 App.xaml.cs 均无实现，ClashBarX.App.csproj 全文核对）
- FR-T23 注册表自启（HKCU\...\Run 键值 + 写入后复核，LaunchAtLoginService.cs:30-66）

## 弹窗/辅助窗

- FR-W01 关于对话框：应用版本+内核版本（仅运行时）+生效配置+数据目录（只读可复制）+打开发布页+关闭（AboutWindow.xaml:13-86）
- FR-W02 无内核安装引导窗（首次启动自动弹一次/手动触发每次弹；说明+目录只读框+打开发布页/打开内核目录+关闭，CoreSetupGuideWindow.xaml:13-69，App.xaml.cs:3105-3133）
- FR-W03 远程机器管理窗：本机行（切换按钮+控制器地址）+机器行（状态点/名称/✓ 当前/地址/状态/编辑/删除/切换）+添加（RemoteMachineManagerWindow.xaml:16-123）
- FR-W04 机器编辑表单：名称/主机/端口/密钥（保留提示）/HTTPS 开关/连接预览/保存（非法禁用）/返回（:126-181）
- FR-W05 订阅个性化覆写编辑窗（独立无模态窗：等宽编辑区+未保存标记+合并状态行+还原/关闭/保存并重载，SubscriptionMergeEditorWindow.xaml）
- FR-W06 无配置弹窗引导（「去导入」一键切网络页并聚焦订阅输入框，App.xaml.cs:3177-3190）
- FR-W07 TUN UAC 提权引导对话框（先落盘意图→拆锁→runas 重启新实例→退出旧实例；拒绝/失败回滚，App.xaml.cs:1590-1635）
- FR-W08 维护/更新检查结果模态框（含是否打开发布页选择，MainWindow.xaml.cs:479-505）
- FR-W09 订阅导入成功/失败模态框（首次导入才弹，App.xaml.cs:2804-2818）
- FR-W10 本地导入文件选择对话框（YAML 过滤器，MainWindow.xaml.cs:692-700）

## 隐含功能（无 UI 入口）

- FR-H01 配置目录监控热重载（configs 目录+根 config.yaml，350ms 防抖+签名判定，App.xaml.cs:3017-3055）
- FR-H02 配置组装链（订阅合并→规则覆写→内网前置代理注入→TUN 策略禁用对齐，任一生效路径共用，App.xaml.cs:2062-2134）
- FR-H03 TUN 启动恢复链（API 就绪后校验/对齐/回滚，App.xaml.cs:1707-1763）
- FR-H04 订阅合并失败归因（热重载阻断保旧配置/冷启动降级+告警，App.xaml.cs:2088-2097）
- FR-H05 热重载产物按目录归因文案（tun/merged/runtime/corp 各归其 key，App.xaml.cs:3450-3470）
- FR-H06 API 健康轮询（前台 4s/后台 12s 自适应，App.xaml.cs:619-659）
- FR-H07 本机控制器 secret 预读（配置带 secret 时避免 401，App.xaml.cs:980-993）
- FR-H08 内核 sidecar 进程管理与非预期退出归因（App.xaml.cs:193-207）
- FR-H09 连接页 UI 可见性快照机制（UI 线程维护供 WS 后台线程读取，App.xaml.cs:2236-2249）
- FR-H10 崩溃残留互斥体当首实例处理（AbandonedMutexException 分支，App.xaml.cs:2546-2550）

## 设置项（AppSettings 全 23 字段，AppSettingsStore.cs:7-30）

- FR-SE01 SystemProxyEnabled（系统代理退出记忆）
- FR-SE02 ProxyGuardEnabled（守护开关，默认 false）
- FR-SE03 ProxyGuardIntervalSeconds（守护周期，默认 300）
- FR-SE04 RuleOverrideEnabled（规则覆写开关）
- FR-SE05 SystemProxyBypassList（系统代理绕过列表）
- FR-SE06 AppearanceMode（外观，system/light/dark）
- FR-SE07 Language（语言，zh-Hans/en）
- FR-SE08 LaunchAtLogin（开机自启）
- FR-SE09 ShowTrafficOverview（流量概览显隐，默认 true）
- FR-SE10 CloseConnectionsOnSwitch（切换代理关闭旧连接）
- FR-SE11 TunEnabled（TUN 状态记忆）
- FR-SE12 TunStack（TUN stack 偏好，默认 mixed）
- FR-SE13 SsidStrategyEnabled（SSID 策略开关）
- FR-SE14 SsidStrategyRulesJson（SSID 绑定规则存储）
- FR-SE15 CoreSetupGuideShown（无内核引导已弹标记）
- FR-SE16 CorpProxyEnabled（内网前置代理开关）
- FR-SE17 CorpProxyHost（前置代理主机）
- FR-SE18 CorpProxyPort（前置代理端口，默认 8080）
- FR-SE19 CorpProxyUsername（前置代理用户名）
- FR-SE20 CorpProxyPassword（前置代理密码）
- FR-SE21 ServiceChecksEntriesJson（服务连通性条目存储）
- FR-SE22 SilentStartupEnabled（静默启动，默认 true）
- FR-SE23 AutoEnableSystemProxyOnLaunch（启动自动开启系统代理，默认 false）

## Mac 独有差异项（Windows 版无对应，新界面决策输入）

- FR-M01 自动启动内核开关（Mac 设置页 auto-start-core；Windows 无此设置、行为固定，SystemTabView.swift:426-431）
- FR-M02 菜单栏样式三选（图标+速率/仅图标/仅速率，SystemTabView.swift:484-491）
- FR-M03 头部面板钉住 pin 开关（popover 常驻不自动收起，MenuBarHeaderView.swift:69-76）
- FR-M04 头部退出按钮（电源键，MenuBarHeaderView.swift:101-103；Windows 退出在托盘）
- FR-M05 头部重启按钮（primary core action 单键，MenuBarHeaderView.swift:78-85；Windows 用互斥组+托盘）
- FR-M06 Logo 点击打开项目主页（MenuBarHeaderView.swift:24-49）
- FR-M07 头部 external-controller 0.0.0.0 绑定警示图标（MenuBarHeaderView.swift:224-230）
- FR-M08 机器切换为 popover 胶囊（含分区标题、行内状态色、切换中 spinner；Windows 为下拉+点，MenuBarHeaderView.swift:121-222）
- FR-M09 代理页流量概览卡（速率+总量+连接数+内存四段大摘要，ProxyTabView.swift:396-448；Windows 下沉状态栏单行）
- FR-M10 配置切换胶囊（attached popover：本地/远程分区、SSID 绑定徽标、合并徽标、远程自动更新子行、单行刷新按钮，ProxyTabView.swift:201-356）
- FR-M11 配置项右键菜单：绑定/解绑当前 SSID、请求定位权限、逐 SSID 解绑、复制订阅 URL、打开合并编辑器、删除（ProxyTabView.swift:227-273）
- FR-M12 配置菜单尾部动作：重载配置列表/导入本地/导入远程/更新全部远程配置/在 Finder 中显示（ProxyTabView.swift:298-338）
- FR-M13 配置菜单内 SSID 策略快捷开关行（含状态文本+使用提示，ProxyTabView.swift:340-355）
- FR-M14 远程配置自动更新（autoUpdateEnabled/nextUpdateAt 状态行，ProxyTabView.swift:102-110）
- FR-M15 复制终端命令双目标（本机 + 受管端点 managedEndpoint）与 1.6s 复制成功勾选反馈（ProxyTabView.swift:519-546、64-87）
- FR-M16 代理页系统代理快捷开关行（含 Helper 安装/连接双态复合图标+tooltip、开关失败内联提示、远程警示三角，ProxyTabView.swift:640-835）
- FR-M17 分组行节点弹窗带搜索框（多 token 过滤节点名+类型、计数徽章 N/M、Esc 清空/关闭，ProxyProvidersAndGroupsView.swift:500-703）
- FR-M18 节点名超长跑马灯滚动（MarqueeText，ProxyProvidersAndGroupsView.swift:736-739）
- FR-M19 分组行悬停交换 chevron→测速按钮（ProxyProvidersAndGroupsView.swift:313-324）
- FR-M20 规则页统计 chip（规则数/规则集数大数字统计对，RulesTabView.swift:22-27）
- FR-M21 规则类型过滤 chips 带每类实时计数（RulesTabView.swift:123-131）
- FR-M22 过滤结果分数徽章「当前/总数」（fractionSummaryBadge，RulesTabView.swift:111-113、MenuBarCommonViews.swift:414-429）
- FR-M23 规则行类型图标（IP/域名/规则集/兜底四态 SF Symbol，RulesTabView.swift:340-352）
- FR-M24 规则策略 fishy 警示徽章（三角图标+警示色，RulesTabView.swift:354-364）
- FR-M25 覆写卡 ⌘S 快捷键保存（仅展开编辑器挂载，OverrideTabView.swift:159-161）
- FR-M26 覆写失败框内「查看日志」按钮（一键跳日志 tab，OverrideTabView.swift:216-223）
- FR-M27 覆写状态行带时间戳、三文件各自未保存标记（OverrideTabView.swift:83-87、174-184）
- FR-M28 连接行右键菜单：关闭连接/复制 host/复制连接 ID（ConnectionsTabView.swift:341-362）
- FR-M29 连接行类型图标（按 host 域名分类：google/icloud/github/twitter/amazon/UDP/TCP，ConnectionsTabView.swift:556-582）
- FR-M30 连接流量列随排序键切换（按速度排序时显示速率、否则显示累计，ConnectionsTabView.swift:226-234）
- FR-M31 日志行右键菜单：复制单条消息/复制整条（LogsTabView.swift:220-232）
- FR-M32 日志消息解析展示（msg= 字段提取、[TCP/UDP/DNS/HTTP] 协议标签、尾部 bracket 细节行，LogsTabView.swift:298-328）
- FR-M33 日志/来源过滤「全部」显式 chip（LogsTabView.swift:144-164；Windows 空集隐式）
- FR-M34 footer 内核升级按钮状态化（运行中 spinner/成功/已最新/失败四态 icon+tooltip，内嵌于底栏，MenuBarCommonViews.swift:121-201）
- FR-M35 footer mihomo 版本常显并链到 mihomo 仓库（MenuBarCommonViews.swift:64-71）
- FR-M36 GEO 更新行内状态反馈（spinner/成功/失败图标，SystemTabView.swift:797-821）
- FR-M37 统一设置页反馈横幅（页面顶部 overlay 三色 banner，SystemTabView.swift:837-844）
- FR-M38 Mac 无关窗概念/单实例天然（LaunchServices）——Windows 的关窗隐藏/单实例互斥/静默启动均为 Windows 特有形态
- FR-M39 菜单栏状态项特有（点击弹 popover、状态图标四态、速率文本常显于菜单栏——Windows 托盘 tooltip 为对应物）
- FR-M40 Mac 无独立订阅管理卡（订阅管理全部收在配置胶囊菜单，Windows 为网络页订阅卡）

Windows 版相对 Mac 多出的项（供参考，不计 FR-M）：网络页订阅卡（含个性化右键、导入本地按钮化）、设置页 SSID 策略卡、静默启动开关、隐藏不可用节点显式开关、关于对话框、无内核引导窗、独立机器管理窗/订阅合并编辑窗、日志表格化四列、连接六列累计列、托盘完整菜单体系、单实例/CLI 三参数。

## 统计

| 分组 | 条数 |
|---|---|
| 代理页 FR-P | 26 |
| 规则页 FR-R | 18 |
| 连接页 FR-C | 15 |
| 日志页 FR-L | 13 |
| 网络页 FR-N | 35 |
| 设置页 FR-ST | 26 |
| 窗壳 FR-S | 23 |
| 托盘/系统集成 FR-T | 23 |
| 辅助窗 FR-W | 10 |
| 隐含功能 FR-H | 10 |
| 设置项 FR-SE | 23 |
| Mac 独有 FR-M | 40 |
| 总计 | 262 |

