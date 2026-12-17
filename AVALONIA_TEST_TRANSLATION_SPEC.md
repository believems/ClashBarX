# WPF App.Tests 247 用例逐类平移到 Avalonia 实施方案（设计稿 r3・**已定稿**）

> 状态：**评审闭环完成，已定稿，可派工**
> 闭环链：第 1 轮 **With fixes**（2 Critical＋6 Important＋7 Minor）→ 逐条处置（§14）
> → 第 2 轮复验 **With fixes**（1 Important＋6 Minor，无 Critical）→ 处置（§15）
> → **抽核 verdict Yes（放行定稿派工）**；评审席并**撤回其 Min-3**（`ReleasesIndexUrl` :387 原稿正确）
> 两处技术反驳（I4 归因、Min-3 行号）**均被评审席接受**；其可选订正（补末尾换行）已采纳
> r2 关键修正：**G4 golden 按类给口径**（A 类无「未修状态」，原口径不可执行）＋
> **G3 增断言逐字对等硬判据**（堵「改断言迁就缺陷再跑绿」）＋identical 统一实测 **9**＋
> 锚点纠正（AppHost :646/:1964、WindowsSystemProxyController 在 Services/、RuleSetCount :175、DispatcherTimer :314）＋
> **E 类第 4 例无承接须补 1 例**（G5 下限 275／可能 276）＋B-2 网络兜底链＋G8 两类键面
> 立项：Gitee **IL3HVN**（bug／v1.3.0 里程碑 234095／progressing）
> 裁定：BOSS 2026-12-17 **D1＝口径 1「逐类平移对等 247 用例」**（最全口径，接受发版推后）；
> **D11＝C 类给 `AutostartService` 加 internal 级注入点**
> 协调席：小M　勘察：explore-worker 两轮（汇总＋逐文件落位）＋协调席逐条抽验与计数纠正
> 关联：**IL3HVD**（WPF 退役，阶段 1 已合入；本件验收后触发其阶段 2）、
> **IL3HVE**（Avalonia 异步补强，已合入 `6b75954`，承接 E 类）、
> **IL3K8F**（TL-59 三处回归，已合入 `af2e624`，使原 B 类两例降为 A 类）
> 纪律：零遗留、治本不治标＋同族全量查全量修、禁压制、用例数与断言强度不得下降
>
> **施工后记（2026-12-17，本稿已施工完成并合入）**：分支 `feature/win-test-translation` @ `1f8e631`
> 经协调席抽验后 `--no-ff` 合入 integration，merge **`819faba`**。**G1~G9 全 PASS**；
> 分类账 **A234／B5／C4／E4＝247、筛除 0**；Avalonia 用例 **32→276**（243 平移＋E 类第 4 例补 1）；
> 产品仅动 3 文件（`AutostartService` 注入化／`ConnectionsPageViewModel` 提 `ChainSeparator` 常量**值未变**／
> `SafeUi` 门内 post-shutdown 抛点）。**§0 描述的「App.Tests 暂留步」过渡态已终结**——
> IL3HVD 阶段 2 同批落地（`1f8e631`），CI **50046023896** 双 job 绿 Core **539**＋Avalonia **276**、
> `ClashBarX.App.Tests` 全日志 **0 命中**、NU1701 **0**、任何 warning 零命中、注解 **0/0**。
> 本稿 §0／§8／§10 的「阶段 1 过渡态」「待执行」措辞属**施工前基准记述，保留作历史单源**，
> 现状以本后记与 `windows/FROZEN.md` 终态为准。

## 0. 背景与依据

WPF 保底轨已正式退役（IL3HVD 阶段 1 @ `9394af8`）。`windows-ci.yml` 已摘掉 WPF 全 sln 步，
但**单留一步跑 `windows/tests/ClashBarX.App.Tests`（247 用例）作「平移基线对照网」**——
这是有意保留的过渡态，防止覆盖真空。本件就是把这 247 用例的**断言意图**在 Avalonia 发货轨复刻，
验收通过后由 IL3HVD 阶段 2 摘掉该步并把该目录纳入冻结。

**发版门槛两层缺口**：第一层（共享内核 Core.Tests 539 从不进发版把关）已随 IL3HVD 阶段 1 补进
`release-both.yml` 并 dry-run 实证（run 49962433736，539 绿）；**第二层＝Avalonia 侧 VM/Services/Interop
零单测**，由本件补齐。**v1.3.1** 发版门禁含本件验收（版本号 BOSS 2026-12-17 拍板；
原稿 `v1.4.0` 系协调席越权自填，已纠，见 `WPF_RETIREMENT_SPEC.md` D12）。

**基线事实（合并态 `af2e624`，协调席亲核）**：Avalonia 测试工程现有 **32** 用例
＝环境隔离 12＋异步补强 12（IL3HVE）＋指纹 8（IL3K8F）。本件平移后应达 **下限 32＋243＝275**
（E 类 4 例中 **3 例**由 IL3HVE 现有用例承接不重复建；**第 4 例「关停期」无承接须补 1 例 → 276**，见 §5／§9 G5）。

## 1. 目标与非目标

**目标**：把 WPF `ClashBarX.App.Tests` 的 247 个 CI 展开用例的断言意图，在 Avalonia 侧对等复刻；
筛除须逐条给理由，**不得整类静默丢弃**；弱断言与长期时序 flaky 不得照搬。

**非目标**：不改 WPF 侧任何文件（已冻结）；不动共享 `ClashBarX.Core` 本体；不动 Mac 线；
不引 `Avalonia.Headless.XUnit`（§6 实证）；不做 UI 自动化点击（standing 指令）。

## 2. 应移数基线＝247（锁死）

口径一律 **CI 展开数**＝`[Fact]` 数＋`[InlineData]` 数（Theory 本身不计）。
协调席 python 正则逐文件亲核：**199 Fact＋12 Theory／48 InlineData＝247**，
与 CI 50013014768 的 `Passed: 247` 一致。

### 2.1 分类账（**含两处勘察纠正**）

| 类 | 用例数 | 性质 |
|---|---|---|
| **A 直接平移** | **234** | 改 namespace/using 即可；其中 **9 个**被测物源文件与 WPF 逐字 diff 仅差 1 行 namespace（评审 I1 实测口径，见 §2.3） |
| **B 需重写断言** | **5** | Avalonia 侧成员已删/改名/改语义，须按其实际 API 重写断言 |
| **C 需先改产品代码** | **4** | `AutostartService` 无值名/参数注入点（D11 已拍加注入点，见 §4） |
| **D 筛除** | **0** | 无「断言意图在 Avalonia 完全不适用」的纯 WPF 专属类 |
| **E 由 IL3HVE 承接** | **4** | `FireAndForgetHelperTests`；计入应移但**不重复建用例**（§5） |
| **合计** | **247** | 25 测试文件＋1 基建＝26 |

> **纠正 1（勘察算术错）**：勘察汇总写 **A＝234／B＝7**，但其逐行数字相加实为 **A＝232／B＝7**
> （232＋7＋4＋4＝247）。协调席脚本复算确认。**TL-59 修好后**（IL3K8F 已合入）原 B 类两例
> （`ProxyGroupViewOptionsTests:80`、`ProxyPageViewModelTests:161`）断言原样成立 → 降为 A 类，
> 故**本件基线＝A 234／B 5／C 4／E 4＝247**。
>
> **纠正 2（勘察表漏行）**：勘察「26 行逐文件表」把 `SettingsPageViewModelTests` 拆成两行
> （主类 17＋LaunchAtLogin 4），却**漏了 `WindowsSystemProxyControllerTests`（4 用例）**，
> 实际只覆盖 24 个测试文件。本稿 §2.2 补全为 **26 项＝25 个测试文件＋1 基建**。
> **计数口径澄清（协调席 2026-12-17 复核对照表时统一）**：「26」指**项数**不是物理行数——
> `SettingsPageViewModelTests.cs` 整文件 21 例分两类（主类 17＋`LaunchAtLoginServiceTests` 4）占两行，
> 故本表**物理 27 行**（26 编号项含 SettingsPage 两行 ＋ 基建行行号为 `—`）。两稿同口径。

### 2.2 逐文件映射表（**26 项＝25 测试文件＋1 基建，物理 27 行**，一个不漏）

WPF 侧路径统一为 `windows/tests/ClashBarX.App.Tests/`；Avalonia 被测物路径统一为
`windows-avalonia/src/ClashBarX.Avalonia/`。「identical」＝协调席/勘察亲 diff 仅 1 行 namespace。

| # | WPF 文件 | 展开数 | 类 | Avalonia 被测物（锚点） | 改法要点 |
|---|---|---|---|---|---|
| 1 | Core/AboutInfoTests.cs | 11 | A | `Services/AboutInfo.cs:11`（record，`Create`:17） | 仅 ns/using；护栏用例随迁（§7.5） |
| 2 | Core/AppSettingsStoreTests.cs | 11 | A | `Persistence/AppSettingsStore.cs:45`（ctor `string? filePath = null`:50） | 仅 ns/using；Avalonia 换 source-gen 序列化但 JSON 格式逐字兼容，`JsonDocument.Parse` 断言不受影响 |
| 3 | Core/ConnectionsPageViewModelTests.cs | 22 | A21＋**B1** | `ViewModels/ConnectionsPageViewModel.cs:36` | 1 例断言值须换（§3.1） |
| 4 | Core/CoreSettingsViewModelTests.cs | 9 | A | `ViewModels/CoreSettingsViewModel.cs:13` | 仅 ns/using；全部用例注入 `DebounceFactory`(Avalonia :35／WPF :245) 假体，回落 `DefaultDebounce`(**WPF :265**／Avalonia :312) 内的真实 `DispatcherTimer`(Avalonia :314) 不被构造（第 1 轮 M2＋第 2 轮 Minor 1 纠正锚点） |
| 5 | Core/CorpProxySectionViewModelTests.cs | 10 | A | `ViewModels/CorpProxySectionViewModel.cs:14` | **identical** |
| 6 | Core/FireAndForgetHelperTests.cs | 4 | **E** | 由 IL3HVE `Services/SafeUi.cs`＋`FatalLog.Note` 承接 | **不重复建用例**（§5） |
| 7 | Core/FirstRunGuidePolicyTests.cs | 11 | A | `Services/FirstRunGuidePolicy.cs:18` | **identical**；using 换新测试工程基建 ns |
| 8 | Core/LogFloodGateTests.cs | 6 | A | `Services/LogFloodGate.cs:10` | **identical** |
| 9 | Core/LogsPageViewModelTests.cs | 11 | A | `ViewModels/LogsPageViewModel.cs:24` | 仅 ns/using；Avalonia 侧纯 additive |
| 10 | Core/MihomoProcessManagerTests.cs | 14 | A | `Services/MihomoProcessManager.cs:26`＋`Interop/JobObjectGuard.cs:12` | ns/using＋**IL3HVE B8 additive 7 行**（日志流全异常 catch，评审 M3）；14 例全注入 binaryPath 不触默认数据根，断言不受影响；**Job 兜底 flaky 处置见 §7.1** |
| 11 | Core/ProxyGroupViewOptionsTests.cs | 10 | A9＋**B1** | `ViewModels/ProxyPageViewModel.cs:279` | `:80` 原 B 已降 A（TL-59 修好）；`:191 GroupIcon_CarriedToRow` 须 ScopedEnv（§3.2） |
| 12 | Core/ProxyGuardSettingsViewModelTests.cs | 14 | A | `ViewModels/ProxyGuardSettingsViewModel.cs:13` | **identical** |
| 13 | Core/ProxyPageViewModelTests.cs | 11 | A | `ViewModels/ProxyPageViewModel.cs:279` | `:161` 原 B 已降 A（TL-59 修好，哨兵改 null） |
| 14 | Core/ProxyProvidersSectionViewModelTests.cs | 8 | A | `ViewModels/ProxyProvidersSectionViewModel.cs:155` | 仅 ns/using；纯 additive |
| 15 | Core/RegistryWatcherTests.cs | 2 | A | `Interop/RegistryWatcher.cs:10` | **identical**；真实 HKCU 随机键副作用见 §7.4 |
| 16 | Core/RemoteMachineManagerViewModelTests.cs | 15 | A | `ViewModels/RemoteMachineManagerViewModel.cs:103` | **identical** |
| 17 | Core/RuleOverrideViewModelTests.cs | 7 | A | `ViewModels/RuleOverrideViewModel.cs:13` | 仅 ns/using；`RuleOverrideService` 来自共享 Core |
| 18 | Core/RulesPageViewModelTests.cs | 8 | A5＋**B3** | `ViewModels/RulesPageViewModel.cs:21` | 3 例断言须重写（§3.3） |
| 19 | Core/SettingsPageViewModelTests.cs（主类） | 17 | A | `ViewModels/SettingsPageViewModel.cs:36` | 仅 ns/using；`ApplyLaunchAtLogin` 由 async void 改 async Task＋`_ =`，外部行为同 |
| 20 | Core/SettingsPageViewModelTests.cs（`LaunchAtLoginServiceTests` 类 :325-385） | **4** | **C** | `Interop/AutostartService.cs:11` | **须先按 D11 加注入点**（§4） |
| 21 | Core/SettingsUpdateSectionTests.cs | 6 | A | 同 19（`CheckUpdateRequested`／`ReleasesIndexUrl`:387） | 仅 ns/using |
| 22 | Core/SsidStrategySectionViewModelTests.cs | 10 | A | `ViewModels/SsidStrategySectionViewModel.cs:26` | **identical** |
| 23 | Core/StartupWindowPolicyTests.cs | 4 | A | `Services/StartupWindowPolicy.cs:6` | **identical** |
| 24 | Core/SystemProxySectionViewModelTests.cs | 8 | A | `ViewModels/SystemProxySectionViewModel.cs:13` | **additive 24 行（21 增／3 删）**（IL3HVE B14 `SaveFailed` 事件 :164/:177＋Save try/catch）；8 例全走注入假体无 save 异常断言，**A 类判定不变**（§2.3） |
| 25 | Core/TunSectionViewModelTests.cs | 10 | A | `ViewModels/TunSectionViewModel.cs:77` | 仅 ns/using；纯 additive（`IsVisibleOption`:41-58） |
| 26 | Core/WindowsSystemProxyControllerTests.cs | 4 | A | **`Services/WindowsSystemProxyController.cs`**（评审 I3：不在 Interop/） | **identical**；ctor `:24` `(string? registryPath = null, bool broadcast = true)`，随机子键隔离照抄即用，using 换 `ClashBarX.Avalonia.Services`（**勘察表漏行，本稿补**） |
| — | TestInfrastructure/AppTestHelper.cs | 0 | 基建 | 平移到 Avalonia 测试工程基建目录 | 整文件平移，仅改 ns（§6） |

**对账**：A 234＋B 5＋C 4＋E 4＝**247**（协调席脚本复算，见 §2.1）。

### 2.3 identical 实测口径（评审 I1 采纳，**三处统一为 9**）

评审员逐对 diff 表内所有标 identical 的被测物源文件，**真 identical（仅差 1 行 namespace）＝9 个**：
`CorpProxySectionViewModel`、`FirstRunGuidePolicy`、`LogFloodGate`、`ProxyGuardSettingsViewModel`、
`RegistryWatcher`、`RemoteMachineManagerViewModel`、`SsidStrategySectionViewModel`、
`StartupWindowPolicy`、`WindowsSystemProxyController`。

**原稿两处错**：§2.1／§8 写「7 个」（沿用上轮勘察口径未核）、§2.2 表标签实标 10 个。
**`SystemProxySectionViewModel` 不是 identical**：协调席复核 diff **24 行（21 增／3 删，含 namespace）**
——namespace 2 行
＋IL3HVE **B14 的 `SaveFailed` 事件**（`SystemProxySectionViewModel.cs:164` 声明、`:177` 触发）
＋`Save` 方法 try/catch 包装。但其 8 个用例**全部走注入 `Func<Task>` 假体、无 save 异常断言**
（`SystemProxySectionViewModelTests.cs:24-127`），**B14 改动不影响这 8 例照搬，A 类判定本身正确**，
只是标签措辞错。同理 `MihomoProcessManager` 另有 IL3HVE **B8 的 7 行 additive catch**（评审 M3）。

**口径**：identical＝9（纯 ns 差）；其余 A 类文件标 **additive**（Avalonia 侧多出成员/兜底，
既有断言成员逐字未动）。**additive 不等于要改断言**，但施工方须按 G3 逐字对照确认。

## 3. B 类 5 例逐条重写口径（**断言映射列**）

| # | WPF 用例（锚点） | WPF 断言 | Avalonia 实际 API | 重写后断言 |
|---|---|---|---|---|
| B-1 | `ConnectionsPageViewModelTests.cs:58`（断言 :71） | `Assert.Equal("组1 › 节点A", row.Chain)` | 链路分隔符由 `" › "`（WPF 源 :477）改为 `" → "`（`ConnectionsPageViewModel.cs:514`，批 A 0b 原型逐字） | `Assert.Equal("组1 → 节点A", row.Chain)`；**分隔符须引常量或按实现取，不得两处硬编码漂移** |
| B-2 | `ProxyGroupViewOptionsTests.cs:191 GroupIcon_CarriedToRow` | 断言 `GroupIcon` 属性回读 | Avalonia `ProxyGroupViewModel` 构造即 `_ = LoadIconAsync(groupIcon)`（`ProxyPageViewModel.cs:44-47`）→ `ProxyGroupIconFetcher.FetchAsync`（`Services/ProxyGroupIconFetcher.cs:36`）发**真实 HTTP**＋写磁盘缓存（缓存目录 `AppDataRoot()/icons`:401） | **断言本身不变**；须用 `ScopedEnv` 设 `CLASHBARX_DATA_ROOT` 重定向数据根隔离磁盘副作用。**网络结果兜底链（评审 I6 采纳，不得把「必然 404」当硬假设）**：①常态 404 → `DownloadViaSystemHttpAsync`:142-145 返回 null → `FetchCoreAsync`:66-69 早退不写缓存 → `LoadIconAsync`:84-87 早退**不触 Dispatcher**；②企业网 captive portal／DNS 劫持返回 200 时，`IsImage` **魔数校验**(:154) 拒掉 HTML 登录页 → 仍早退；③**若意外命中真图**（罕见）会走 `Dispatcher.UIThread.InvokeAsync`(`ProxyPageViewModel.cs:89`)，测试进程无 Avalonia App、UIThread 为 NullDispatcherImpl，由 `LoadIconAsync` 全 catch(:102) 兜底。**断言只读构造传入的 `GroupIcon` 字符串、不依赖 `IconBitmap`，故任何网络结果都不影响断言**；**仅当用例整体挂起时须报协调席排查网络中间人，不得自行删断言** |
| B-3 | `RulesPageViewModelTests.cs:42`（断言 :52） | 页级 `StatsText`＝「规则 2 · 规则集 0」 | 页级 `StatsText` **已删除**（WPF 源 :151）→ `RulesCount`(:168)／`RuleSetCount`(**:175**，评审 M1 纠正) 双 int chip | `Assert.Equal(2, vm.RulesCount)`＋`Assert.Equal(0, vm.RuleSetCount)`；**断言强度不降**（两个独立数值比原拼接串更强） |
| B-4 | `RulesPageViewModelTests.cs:161`（断言 :173/:175） | 行级 `StatsText`＝"120"/"0" | 行级 `StatsText` **参数名保留但取值语义换**（`RulesPageViewModel.cs:352-364`，record :400-404）→「{名} · {N} 条」 | 按新语义断言完整串；**须同时断言来源名与条数两部分**，不得只断言 Contains 弱化 |
| B-5 | `RulesPageViewModelTests.cs:178`（断言 :190） | 行级 `StatsText`＝"42" | 同 B-4，自定义来源→「自定义 · {N} 条」 | 同 B-4 口径 |

**不受影响须记明（防施工方误改）**：`TypeText` 断言（:55 "DOMAIN-SUFFIX"）**不变**——
Avalonia 走 `DisplayName.RuleType`（`RulesPageViewModel.cs:368`→`DisplayName.cs:31`），
对大写连字符输入经 `ToUpperHyphen`(:60-76) **恒等透传**；`SearchText` 仍用原始 `rule.Type`(:347-348)。
`RulesTypeFilter` 枚举迁到 `ViewModels` ns（`RulesPageViewModel.cs:11-18`），using 改一行。

## 4. C 类：`AutostartService` 注入化（D11 已拍，**产品改动须另走最小评审**）

### 4.1 现状与风险（协调席亲读）

`Interop/AutostartService.cs`：`internal static class`(:11)、`private const ValueName = "ClashBarX.Avalonia"`(:14)、
`SelfTestValueName`(:15)、`public const MinimizedArgument = "--minimized"`(:18)、
`SetEnabled(bool,string)`(:30) 内 `$"\"{exePath}\" {MinimizedArgument}"` **恒附加参数**(:35)、
`Apply`(:44) 写后复核不符即抛 `InvalidOperationException`、`RunSelfTest`(:54) 只动自检值名。

**照抄 WPF 测试会写真实键** `HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run\ClashBarX.Avalonia`
→ 开发者本机留真实自启项残留。`RunSelfTest` **不足以替代**：只操作固定自检值名（无值名注入）、
写裸 `exePath`（**不带引号、不带 `--minimized`**）、不覆盖 `Apply` 失败复核抛错与 `IsEnabled` 对注入名的判定。

### 4.2 WPF 现成先例（可照搬形态）

`windows/src/ClashBarX.App/Core/LaunchAtLoginService.cs:12` 是 **public sealed 实例类**，
ctor `LaunchAtLoginService(string valueName = "ClashBarX", string? launchArguments = null)`(:18)
——**值名与启动参数双注入**（`launchArguments` null 时回落 `MinimizedArgument`）。
唯一调用方 `App.xaml.cs:333` 用默认参数形态，签名改动零波及。

### 4.3 Avalonia 侧改法（**static class 约束下的最小注入面**）

Avalonia 是 `internal static class`，无法走实例 ctor 注入。**协调席定：方法级可选参数注入**，
不引入 internal 可变静态状态（避免测试间串扰与并行隐患）：

```csharp
// 值名与启动参数经可选参数注入；默认值＝产品现行为，逐字不变
internal static bool IsEnabled(string? valueName = null)
internal static void SetEnabled(bool enabled, string exePath, string? valueName = null, string? launchArguments = null)
internal static void Apply(bool enabled, string exePath, string? valueName = null, string? launchArguments = null)
```

- `valueName ?? ValueName`；`launchArguments ?? MinimizedArgument`；
  **`launchArguments` 传空串 `""` 时只写引号包裹路径**（复刻 WPF「空参数只写路径」语义），
  故判据须用 `is null` 而非 `string.IsNullOrEmpty`——**这是本改造最易写错的一处**。
- `RegistryLocation` 若被测试引用，同样加可选 `valueName` 参数。
- **调用方波及面已锁死＝两处**：`AppHost.cs:646`（`RunSelfTest()`）、`AppHost.cs:1964`（`Apply(enabled, Environment.ProcessPath!)`）
  （评审 I2 纠正锚点漂移；波及面结论经全仓 grep 复核成立）。
  可选参数形态**零波及**，两处不需改。`IsEnabled`/`RegistryLocation`/`MinimizedArgument` 在类外零引用（grep 实证；
  `AppHost.cs:60` 自持一份私有 `MinimizedArgument` 常量供命令行解析，与本类无关）。
- `InternalsVisibleTo("ClashBarX.Avalonia.Tests")` **已配**（src `AssemblyInfo.cs:5`）→ internal 注入点测试可直达。

### 4.4 C 类 4 用例断言映射

| WPF 用例（`SettingsPageViewModelTests.cs` 的 `LaunchAtLoginServiceTests` 类） | 断言 | Avalonia 复刻 |
|---|---|---|
| `写入与移除`(:343-355) | `Apply(true,exePath)` 后 `IsEnabled()` 翻 true；`Apply(false,…)` 后翻 false | 注入随机值名，同断言；**写后复核语义保留** |
| `路径含空格时引号包裹`(:357-365) | `SetEnabled(true,"C:\Program Files\…")`＋`IsEnabled()`（原例未读回值断引号） | **须加强**：读回注册表值断言引号包裹（原例弱，平移时补强不得照抄弱断言） |
| `开启时命令携带静默启动参数`(:367-375) | 读回值精确串 `"D:\...\ClashBarX.App.exe" --minimized` | 同口径，路径换 Avalonia  exe 名；**精确串断言不得弱化为 Contains** |
| `注入空参数时只写路径`(**:377-384**，评审 M6：`[Fact]`:377／方法 :378／ctor 调用 :380) | `new LaunchAtLoginService(_valueName, launchArguments: "")` → `Assert.Equal("\"D:\\App\\ClashBarX.App.exe\"", ReadValue())` | `SetEnabled(true, path, valueName, launchArguments: "")` → 读回**只有引号路径、无尾随空格**（§4.3 的 `is null` 判据） |

**隔离要求**：4 例一律注入随机值名（`clashbarx-test-{GUID}`）＋`finally` 清理；
**禁止写正式值名 `ClashBarX.Avalonia`**。

## 5. E 类承接（不重复建用例）

`FireAndForgetHelperTests` 4 例的断言意图＝「异步失败不逃逸＋有日志＋关停期不投递」。
**IL3HVE 已合入（`6b75954`）**，其 `AsyncHardeningTests.cs` **12 例**已覆盖该意图
（含 `SafeUi_Post_ThrowingWork_异常不逃逸且落文件` 等）。

- **本件不重复建这 4 例**，但**须在对照表逐条映射**「WPF 4 例 → Avalonia 哪几例承接」，
  证明意图无丢失；映射不上的须补例，**不得静默丢弃**。
- **WPF 专属语义须改黑盒口径**：WPF 测试 :62/:67 用的是 **Dispatcher 实例属性** `bg.HasShutdownStarted`
  （非静态形态，评审 I5 纠正措辞），Avalonia **无公开等价物**（只有 `ShutdownStarted`/`ShutdownFinished` 事件），
  且框架关停时自身拒入队并静默 Abort → 「关停期不投递」改断言「调完不抛/不崩＋无投递副作用」。
- **第 4 例无现成承接，须补 1 例**（评审 I5 实测）：`AsyncHardeningTests` 12 例＝SafeUi 6＋FatalLog 4＋WlanDiag 2，
  **grep `shutdown|关停` 零命中**，无一条覆盖 WPF `FireAndForgetHelperTests.cs:46-71` 第 4 例的「关停期」意图。
  **批 3 须补 1 例黑盒口径用例**（故 G5 下限 275、实际可能 276），**不得硬凑映射到现有例**。
- **弱断言不得照搬**：WPF 前三例是 `Assert.True(true)`(:24/:33/:42)（跑到即过）；
  Avalonia 承接例须有实质断言（IL3HVE 已满足，对照表须核）。

## 6. 基建平移（合并态实锚，协调席亲核）

- **`AppTestHelper.cs`（152 行）整文件平移**：using 仅 `System.Diagnostics`＋`System.IO`，
  **无 `System.Windows.*`/Dispatcher 依赖**。四个等待/清理手法（`WaitUntilAsync`:13-25 5s 轮询／
  `WaitProcessExitedAsync`:28-42／`WaitForPidFileAsync`＋`TryReadPid`:49-73／`CleanupDirectory`:79-102 20 次重试）
  ＋五个假内核工厂（`CreateSleepCore`:105／`CreateEchoCore`:115／`CreateExitCore`:123／
  `CreateArgsEchoCore`:131／`CreateTreeCore`:141 PowerShell 派生孙进程）。依赖 `%TEMP%`＋cmd/ping/powershell，
  CI `windows-latest` 可用。仅改 namespace。
- **`ScopedEnv` 已存在**（`EnvironmentIsolationTests.cs:10-30`），**不要重建**；
  隔离手法＝设 `ClashBarXPaths.DataRootEnvironmentVariable`（＝`CLASHBARX_DATA_ROOT`，
  `Persistence/ClashBarXPaths.cs:9`）＋`ForensicMode.DumpEnvironmentVariable`，指向 temp GUID 目录，finally 删。
- **`[assembly: CollectionBehavior(DisableTestParallelization = true)]` 不得移除**
  （`EnvironmentIsolationTests.cs:5`）——大量文案断言隐式依赖 `CoreL10n.Language` 默认中文，串行防串扰。
  **代价须如实记档**：WPF 侧测试工程无任何 assembly 属性（默认跨类并行），平移后 247 例全量串行，
  **CI 时长会变长**，非正确性问题但预算要留。
- **`[assembly: SupportedOSPlatform("windows")]`** 在测试工程 `AssemblyInfo.cs:4` → **只能 windows-latest**。
- **`InternalsVisibleTo`** src `AssemblyInfo.cs:5` 已给 `ClashBarX.Avalonia.Tests`。
  注意共享 `ClashBarX.Core.csproj:10` 只给 `ClashBarX.Core.Tests`，**Avalonia 测试看不到 Core internal**
  （247 用例未用 Core internal，无碍）。
- **不引 `Avalonia.Headless.XUnit`**（实证）：247 用例被测 VM 的 UI 框架触点只有
  `RulesPageViewModel.Res`（`RulesPageViewModel.cs:374-379` 对 `Application.Current` null 安全回退）
  与 `ProxyPageViewModel.LoadIconAsync` 的 `Dispatcher.UIThread.InvokeAsync`(:89/:99，全 catch 兜底)；
  **全目录 grep 无 clipboard 断言**。引 headless 反拖进平台装配与线程模型，成本大于收益。
- **coverlet 缺位**：WPF 测试工程有 `coverlet.collector 6.0.0`（`ClashBarX.App.Tests.csproj:14`），
  Avalonia 测试工程无。**本件顺手补齐**（不影响用例数，属共享面口径对齐）。
- TFM：Avalonia 测试工程 `net8.0`（无 `UseWPF`）；`Microsoft.Win32.Registry` 在 net8.0 Windows-only 目标内，
  注册表用例可编译可运行。

## 7. 五类暗雷处置（**不得照搬**）

### 7.1 Job 兜底长期 flaky
`MihomoProcessManagerTests.cs:221-258`（`Job兜底_仅关闭Job句柄进程树被系统终结`），
测试自身注释 :240-242 承认「CI 负载下明显慢于本机」并把预算放宽到 **20000ms**。
`JobObjectGuard` 实际 API：`IsSupported`(:19)／`TryAssign(Process)`(:22)／`Dispose()`(:45)；
`KILL_ON_JOB_CLOSE` 设置点 `Interop/JobObjectGuard.cs:63`（两侧同字）。
**进程退出是唯一可观测效果**（系统异步终结，无句柄级 API 可查 kill-on-close 生效）。
**处置**：断言面不变（`TryAssign` 布尔＋`WaitProcessExitedAsync` 观察父/子进程退出），
**保住 20s 预算**；**不得把紧预算或无重试裸 20 秒搬过去**，也不得为消除 flaky 删用例。
可选补强：先断言 `TryAssign` 成功＋进程仍在，再关句柄等退出（长预算只作保险）。

### 7.2 WPF Dispatcher 语义
仅 `FireAndForgetHelperTests.cs:62/:67` 用 `HasShutdownStarted`；其余 243 用例 grep 无 Dispatcher 引用。
处置见 §5（改黑盒口径）。

### 7.3 弱断言须加强不得照抄
`Assert.True(true)` 仅 3 处，全在 `FireAndForgetHelperTests.cs:24/:33/:42`（由 IL3HVE 实质断言承接）；
`firedCount >= 2` 在 `RegistryWatcherTests.cs:63`（3 次写只要求 ≥2，RegNotify 合并通知容差）——
**可保持但须在对照表记档理由**，不得当成「已加强」。
另 §4.4 的「路径含空格」原例未读回值断引号，**平移时须补强**。

### 7.4 真实副作用四件
| 件 | 现有隔离手法 | 够不够 |
|---|---|---|
| RegistryWatcher | HKCU 随机键 `Software\ClashBarX-Tests\watcher-{GUID}`(:13/:42)＋300ms 固定 Delay(:24/:54)＋500ms(:60)＋5s 兜底(:30/:79)＋finally `DeleteSubKeyTree` | **够**（Avalonia identical，接受 path 注入）；风险＝中途崩溃留残留键（无害）＋时序对 CI 负载敏感 |
| WindowsSystemProxyController | 随机子键 `Software\ClashBarX-Tests\{GUID}`(:16)＋ctor 注入 `registryPath`/`broadcast:false`(:24-25)＋Dispose 清理 | **够**，照抄即用 |
| 自启 4 例 | WPF 靠 ctor 值名注入 | **C 类改造前禁止平移**（§4） |
| ProxyGroupIconFetcher | 磁盘走 `AppDataRoot()`(:401) 可被 `CLASHBARX_DATA_ROOT` 重定向 | **磁盘可隔离，网络不可完全隔离**：`ReadSystemHttpProxy` 会读真实 HKCU InternetSettings（只读、无 broadcast，:332-338）；`DownloadViaSystemHttpAsync` 发真实 HTTP（10s 超时，:29/:136-155）。**任务书口径＝接受一次真实 HTTP 失败尝试**，断言不依赖其结果 |

### 7.5 静态语言状态
`CoreL10n.Language` 是可写静态属性（`windows/src/ClashBarX.Core/L10n/CoreL10n.cs:572`）。
**全 247 用例无一处写它**；唯一触点是 `AboutInfoTests.cs:100/:104` 的**只读护栏**
（`装配过程不改全局语言状态`:97-105）。该护栏**须随迁且保持有效**。
新增用例**不得改 `CoreL10n.Language` 而不复原**。

## 8. 施工排序与批次

**前置（已完成）**：IL3HVE 合入 `6b75954`、IL3K8F 合入 `af2e624`。
**先平移会对着缺陷行为写断言、修产品后双重返工**——故本件在两件之后。

| 批 | 内容 | 依赖 |
|---|---|---|
| **批 1** | 基建：`AppTestHelper` 整文件平移＋coverlet 补齐＋确认 `ScopedEnv` 复用；先跑 `MihomoProcessManagerTests` 的纯逻辑用例验基建可用 | 无 |
| **批 2** | A 类按文件批量平移（234 例，**9 个 identical 文件优先**，§2.3） | 批 1 |
| **批 3** | B 类 5 例重写（§3）＋E 类承接映射（§5）；**E 类第 4 例「关停期不投递」在 IL3HVE 12 例中无对应承接（评审 I5 实测：SafeUi 6＋FatalLog 4＋WlanDiag 2，grep shutdown/关停 零命中），预计须补 1 例黑盒口径用例**——不得硬凑映射 | 批 2 |
| **批 4** | C 类：`AutostartService` 注入化（**须先过最小评审**）＋4 例平移 | 批 3 |
| **批 5** | 对照表定稿＋全套复跑＋**IL3HVD 阶段 2 收尾工单**（§10） | 批 4 |

C/E 不阻塞 A/B。**C 类改造未过评审前不得动产品代码**。

## 9. 验收闸门（缺一不可）

| # | 闸门 | 判据 | 执行方 |
|---|---|---|---|
| G1 | **应移数对账** | 对照表逐文件展开数合计＝**247**；A234／B5／C4／E4 分类与 §2.2 一致；**筛除 0**，任何筛除须逐条给理由并呈协调席 | Windows 席产出，协调席核 |
| G2 | **断言映射列** | 对照表含「WPF 关键 Assert → Avalonia 实际 API → 重写后断言」逐条映射；B 类 5 例、C 类 4 例、E 类 4 例**一条不漏** | 同上 |
| G3 | **A 类判定实证＋断言对等硬判据**（评审 C2 采纳） | ①A 类 234 例平移后跑绿；②**断言行须与 WPF 源逐字一致（ns/using 除外）**；③**任何断言改动必须列入对照表并注明理由，理由仅限 §3／§4 已定的 B/C 重写项**；超出该范围的断言改动**一律视为迁就缺陷**，先报协调席走产品缺陷流程（先例 TL-59）；④任何跑挂的 A 类用例须回报，不得静默改断言。**「跑绿」只证断言与当前实现一致，不证与 WPF 语义对等——故须②③兜住**。**作业指引（复验席建议采纳）：②的逐字对照须用脚本提取双方 Assert 行比对，234 例人工目检不现实**；脚本与比对结果随 G7 对照表入库 | Windows 席产出对照，协调席逐条核 |
| G4 | **golden-failure（按类给口径，评审 C1 采纳）** | **A 类：golden 豁免**（产品零改动、无「未修状态」，照字面执行必然卡死或逼人造假）→ 替代＝①断言行与 WPF 逐字 diff 一致 ②**抽样反转探针**：任选 1~2 例把期望值临时改错、跑挂证明断言真在干活、再还原（**选例优先覆盖基建面：ScopedEnv／随机键／Harness 构造**；**探针用例名与跑挂输出路径须记入 G7 对照表**）③G3 跑挂回报机制。**B 类：天然 golden**（**B-1/B-3/B-4/B-5**：WPF 旧断言值照抄→跑挂→换 §3 新值→跑绿）；**B-2 例外（第 2 轮复验 Important 1 采纳）**：其断言逐字不变、任何网络结果下都跑绿，**不存在 golden 失败形态**，其真实风险是磁盘副作用而非断言正确性 → 验证＝**跑毕核缓存文件只落 ScopedEnv 重定向的数据根＋G8 零残留签核**，**不虚构跑挂步骤**。**C 类：保留 golden**（注入前照抄会写真实键/断言挂；注入化本身另走最小评审）。**E 类：以 IL3HVE 已合入用例的实跑记录背书**，不重复建故无独立 golden；**须补的那 1 例（§5 关停期）golden＝用 IL3HVE 已建 `AsyncFaultInjector`（ForensicMode＋显式环境变量门内）制造失败形态证明断言真在干活，再还原**（第 2 轮 Minor 6：新补例无「旧断言值」，照 B 类字面执行同样无处落地） | Windows 席 |
| G5 | **CI 展开数** | Avalonia 测试工程 CI 展开数**下限 275**＝32＋243（E 类 4 不重复建）；**§5 映射若须补例则相应增加**（E 类第 4 例「关停期」大概率补 1 → 276），**以对照表逐条映射结果锁数，不得少于 275**。Core／WPF App 数字**以平移开始前 CI 实跑 `Passed:` 输出锁数，不静态锁死**（当前 HEAD `af2e624` 实跑：Core **539**、WPF App **247**，run 50013014768 headSha 与 HEAD 同点）。`dotnet build` **0 warn 0 error 仅指 Avalonia 工程**；WPF 过渡步的 NU1701/编译告警按 `windows/FROZEN.md` 豁免口径（评审 M4） | CI，协调席核 job 级 |
| G6 | **零压制** | 无新增 NoWarn／editorconfig／ruleset／SuppressMessage／丢弃式 `_=`；**无用例删除、无断言放宽**；弱断言只许加强 | 协调席扫 diff |
| G7 | **对照表入库** | `windows-avalonia/TEST_TRANSLATION_LEDGER.md` 入库，含 G1~G6 逐项签核＋原始输出路径 | Windows 席 |
| G8 | **真实副作用零残留（两类键面都要查，评审 M5）** | 跑毕①Run 键下无 `clashbarx-test-{GUID}` **值名**残留（C 类）②`Software\ClashBarX-Tests` 下无 `{GUID}`／`watcher-{GUID}` **子键**残留（RegistryWatcher／SystemProxyController，注意大小写与连字符形态不同）③无正式 `ClashBarX.Avalonia` 自启项被写 ④temp 目录清理。**只查 `clashbarx-test-*` 会漏检子键面** | Windows 席自检＋协调席抽 |
| G9 | **串行化代价如实记档** | CI 时长变化须记录（247 例进 `DisableTestParallelization` 程序集全量串行），**不得为提速移除该属性** | Windows 席 |

**本机无 dotnet SDK**（`which dotnet` → not found）：**不得把「协调席本机跑 dotnet test」写进任何闸门**；
G3/G4/G5 的测试执行一律 Windows 席或 CI。

## 10. IL3HVD 阶段 2 收尾工单（本件验收通过后执行）

1. `windows-ci.yml` 摘掉 `Run WPF App tests (translation baseline, temporary)` 步；
2. `frozen-guard.yml` 的 paths 追加 `windows/tests/ClashBarX.App.Tests/**`；
3. `windows/FROZEN.md` 冻结清单与豁免记录表转终态（**NU1701 与 WPF 告警自此不再进 CI**）；
4. `WPF_RETIREMENT_SPEC.md` §3.1 转阶段 2 版、V3b/V10 取证；
5. 注释与文档里「阶段 1／过渡期」措辞同步转终态。

**在此之前 App.Tests 247 仍是活资产**（平移基线对照网），不得提前冻结。

## 11. 硬约束

- 只动 `windows-avalonia/`（＋其测试工程）与 `.github/workflows/`（阶段 2 收尾）；
  **`windows/` 已冻结零触碰**、`Sources/`／`Scripts/`／`Tests/ClashBarTests`／共享 Core 本体零触碰。
- 禁压制手段；用例数与断言强度不得下降；**修产品而非改测试迁就缺陷**（先例 IL3K8F）。
- 平移**不是复制文件**：Avalonia VM/Services 是平移重建的独立实现，须按其**实际 API** 重写。
- 不引 headless；不做 UI 自动化点击（standing 指令：不 computer-use 点真机 UI）。
- 抛点/取证钩子一律限定 `ForensicMode`／显式环境变量门内，**不得在产品 hot path 夹带测试口**。
- **本稿须过 requesting-code-review → receiving-code-review 闭环才可派工**（不因体量小豁免）。

## 12. 决策点与裁定状态

| # | 决策点 | 状态 |
|---|---|---|
| D1 | 平移范围口径 | **BOSS 已拍：口径 1 全量平移 247**（接受发版推后） |
| D11 | C 类是否加注入点 | **BOSS 已拍：加** |
| T1 | C 类注入形态（方法可选参 vs internal 静态状态） | **协调席定：方法级可选参数**（§4.3，避免测试间串扰）；**须另走最小评审** |
| T2 | `launchArguments` 空串语义判据 | **协调席定：`is null` 回落，空串只写路径**（§4.3，最易写错处） |
| T3 | coverlet 是否补齐 | **协调席定：补**（共享面口径对齐，不影响用例数） |
| T4 | Job flaky 是否改确定性验证 | **协调席定：断言面不变＋保住 20s 预算**，可选补强前置断言；**禁删用例、禁紧预算** |
| T5 | E 类是否重复建用例 | **协调席定：不重复建，但须逐条映射证明意图无丢失**（§5） |
| T6 | 串行化是否可调整 | **不得移除 `DisableTestParallelization`**；时长代价如实记档 |

## 13. 评审闭环记录

- [x] BOSS 拍 D1／D11
- [x] 两轮勘察（汇总＋逐文件落位）＋协调席抽验：**纠正勘察 A 类算术错（234→232）与表漏行
      （WindowsSystemProxyControllerTests）**；TL-59 两例经 IL3K8F 修产品后降 A 类
- [x] 初版设计稿（本文件）
- [x] **requesting-code-review 派评审**（第 1 轮，八维度：覆盖闭环／内部一致性／可实施性／基线真实性／
      验收口径可执行性／隐性消费面／架构风险／纪律符合性）→ verdict **With fixes**（2C＋6I＋7M）
- [x] receiving-code-review 逐条处置（§14）：C1/C2 闸门重写、I1~I6 全修、M1~M6 全修；
      **I4 归因技术反驳附证据**（CI headSha 与 HEAD 同点、零新提交；静态 MemberData 计数三种口径互不一致），
      其健壮性建议仍采纳
- [x] **复验（第 2 轮）** → verdict **With fixes**（1 Important＋6 Minor，无 Critical）；
      评审员**明确接受 I4 反驳并认了自己 540 的计数误差**（精确展开 539 与 CI 一致）
- [x] 第 2 轮逐条处置（§15）：Imp-1（B-2 无 golden 失败形态）＋Min-1/2/4/5/6 全修；
      **Min-3 技术反驳附证据**（`ReleasesIndexUrl` 实在 :387，:386 是注释行）
- [x] **回贴评审席抽核 diff → verdict Yes（放行定稿派工）**：1I＋6M 全部真修、无新引入矛盾、
      GFM 0 断裂、无结构性变更；**评审席明确撤回 Min-3**（awk 带行号复读确认 :385 空行／:386 注释／:387 声明；
      其错因＝`sed` 输出首行视觉丢失致差 1 行），并对 §15「归因错在评审席」措辞表示无异议
- [x] 评审席可选订正采纳：**补末尾换行符**（原 415 内容行而 `wc -l` 报 414）
- [ ] **呈 BOSS 提交令 → 任务书随派工提交一并入库 → 派工**

**评审闭环已完成，本稿可作实施单源。批 4 另挂前置闸：C 类注入化最小评审通过前禁动 `AutostartService` 产品代码。**

## 14. 第 1 轮评审意见逐条处置表（2026-12-17，review-worker）

verdict **With fixes**（2 Critical＋6 Important＋7 Minor）。评审员独立重算确认本稿核心骨架真实：
映射表覆盖 **26 项**（25 文件＋1 基建，物理 27 行）无遗漏、逐文件展开数 26/26 全对、A234/B5/C4/E4＝247 成立、
B/C 类 13 例断言映射全部实测命中、纠正 1 算术成立、275＝32＋(247−4) 自洽。

| # | 级别 | 意见 | 处置 | 落点 |
|---|---|---|---|---|
| **C1** | Critical | **G4 golden 对 A 类不可执行**：A 类定义是「改 ns/using 即可」、产品零改动，**不存在「未修/未适配状态」**，照字面执行永远无法满足，只能逼施工方人为破坏断言再还原（形式主义）或造假签核 | **采纳，认账**：小M 写 G4 时把 B/C 的 golden 口径无差别套到 A 类，是闸门逻辑漏洞。改为**按类给口径**：A 类 golden 豁免＋断言逐字 diff＋**抽样反转探针**（临时改错期望值跑挂再还原）＋G3 回报；B 类天然 golden；C 类保留 golden；E 类以 IL3HVE 实跑背书 | §9 G4 |
| **C2** | Critical | **G3「跑绿即证」堵不住「改断言迁就缺陷再跑绿」**：跑绿只证断言与当前实现一致，不证与 WPF 语义对等；G6 只查「无删除/无放宽」，而**断言值变更不等于放宽**，扫 diff 无逐条对照依据判不出 | **采纳，认账**：这正是 TL-59 的缺陷形态（迁就后跑绿＝给缺陷盖章）。G3 增硬判据：**A 类断言行须与 WPF 逐字一致（ns/using 除外）；任何断言改动必须入对照表注明理由，理由仅限 §3／§4 已定 B/C 重写项；超出范围一律视为迁就缺陷，先报协调席走产品缺陷流程** | §9 G3 |
| **I1** | Important | identical 计数三处矛盾：§2.1/§8 写 7、§2.2 表标 10、**实测 9**；`SystemProxySectionViewModel` 标 identical 是错的（IL3HVE B14 `SaveFailed` 事件＋Save try/catch） | **采纳**：协调席复核 diff 确认非 identical（**24 行＝21 增／3 删**，第 2 轮 Minor 2 纠正：原写 29 是 `diff` 输出含头/标记的行数，非增删行数）；三处统一为 **9**，新增 §2.3 列明 9 个名单；#24 改标 additive。**A 类判定本身正确**（8 例全走注入假体、无 save 异常断言，:24-127），只是标签措辞错 | §2.1／§2.2 #24／§2.3／§8 批 2 |
| **I2** | Important | AppHost 两处调用方锚点漂移：`:585/:1793` 实为 **`:646/:1964`** | **采纳**：协调席 grep 复核确为 :646/:1964。**波及面结论本身成立**（类外引用仅此两处、`IsEnabled`/`RegistryLocation`/`MinimizedArgument` 类外零引用、可选参数零波及） | §4.3 |
| **I3** | Important | #26 路径错：`WindowsSystemProxyController` 在 **`Services/`** 不在 `Interop/` | **采纳**：协调席 find 确认；ctor `:24` 注入形态属实，using 换 `ClashBarX.Avalonia.Services` | §2.2 #26 |
| **I4** | Important | G5 锁死 Core 539 不妥，评审静态重算得 **540**，归因「CI 实证时点与当前 HEAD 之间有 1 例增减」 | **建议采纳、归因技术反驳**：①**反驳归因**——`gh run view 50013014768 --json headSha` ＝ **af2e62495fd4c11b81d90943d915f08d22ff0b20**，与当前 HEAD **同点**，`git log af2e624..HEAD` **0 笔**，**不存在时点差**；②静态数 MemberData 不可靠：协调席自算严格正则得 529、宽松正则得 544，评审得 540，**三者互不一致且都不等于 CI 实跑 539**——`EndpointSpecs` 含多行数据行（**:27/:32/:37/:40/:46/:54/:61/:69/:74/:81/:91**，共 30 行数据；第 2 轮 Minor 4 纠正：原列的 :110/:116/:119/:139 是测试方法与 foreach 的花括号行、非数据行），按行首正则必漏/必重；③**采纳其健壮性建议**：G5 改为「以平移开始前 CI 实跑 `Passed:` 输出锁数，不静态锁死」，并记当前 HEAD 实跑值 539/247 | §9 G5 |
| **I5** | Important | E 类第 4 例「关停期」在 IL3HVE 12 例中**无承接**，批 3 未明示须补例；§5 措辞把实例属性写成静态形态 | **采纳**：协调席 grep 复核 12 例名（SafeUi 6＋FatalLog 4＋WlanDiag 2）、`shutdown|关停` **零命中**。批 3 明示「预计补 1 例黑盒口径用例」，G5 下限 275／实际可能 276；§5 措辞改「Dispatcher **实例属性** `bg.HasShutdownStarted`」 | §5／§8 批 3／§9 G5 |
| **I6** | Important | B-2 把「example.com/icon.png 必然 404」当硬假设，未写兜底链；企业网 captive portal/DNS 劫持返回 200 时行为未交代 | **采纳**：补三级兜底链（404 早退／`IsImage` 魔数校验(:154) 拒 HTML／意外命中真图走 Dispatcher 由全 catch(:102) 兜底），并明写**断言只读构造传入的 `GroupIcon` 字符串、不依赖 `IconBitmap`，任何网络结果不影响断言**；仅整体挂起须报协调席排查中间人，**不得自行删断言** | §3 B-2 |
| M1 | Minor | `RuleSetCount` 锚点 :176 实为 **:175**（:176 是 `{`） | 采纳 | §3 B-3 |
| M2 | Minor | `DispatcherTimer` 锚点 :298 错（那是 `_ = PatchPortAsync` 调用行） | 采纳：改 `DebounceFactory`:35／回落 :292→`DefaultDebounce`:312／`DispatcherTimer`:314 | §2.2 #4 |
| M3 | Minor | #10「两源文件仅 ns/using 差」不精确（另有 B8 additive 7 行） | 采纳：标签改「ns/using＋B8 additive」，并注明 14 例全注入 binaryPath 不受影响 | §2.2 #10／§2.3 |
| M4 | Minor | G5「0 warn 0 error」未限定范围（WPF 过渡步告警按豁免） | 采纳：明写「仅指 Avalonia 工程；WPF 过渡步按 FROZEN.md 豁免口径」 | §9 G5 |
| M5 | Minor | G8 残留检查只写 `clashbarx-test-*`，漏 `Software\ClashBarX-Tests` **子键**面 | 采纳：G8 列两类键面（Run 键**值名**＋ClashBarX-Tests **子键**，大小写/连字符形态不同） | §9 G8 |
| M6 | Minor | C 类第 4 例锚点 :380-384，`[Fact]` 实在 :377 | 采纳：改 :377-384 并标三行各自内容 | §4.4 |
| M7 | Minor | 评审员明说无法验证项：CI run 编号真实性、TL-59 两例实现等价性 | **协调席补证**：CI run 50013014768／49962433736 由协调席 GitHub 侧 `gh run view` 核过（headSha/conclusion/Passed 数均实证，见 IL3HVD #52957357、IL3K8F/IL3HVE #52985600/#52985602）；TL-59 等价性由 **G3 逐字对照＋跑挂回报**兜住，施工中若两例跑挂按产品缺陷流程处理 | §9 G3／本表 |

**本轮技术反驳仅 I4 的归因部分**（附 headSha 与零新提交证据），其健壮性建议仍采纳；
其余 C1/C2/I1/I2/I3/I5/I6/M1~M6 **全部核实成立并采纳**。
评审员「协调席须优先处置三条」＝C1+C2、I1+I2+I3、I4+I5，均已处置。

## 15. 第 2 轮复验意见逐条处置表（2026-12-17，review-worker）

verdict **With fixes**（1 Important＋6 Minor，**无 Critical**）。复验确认：
**C2 真修**（推演「谎称 B 类」路径被 §3/§4 闭集＋§2.2 每文件 A/B 拆分计数锁＋G1 对账三者封死）；
**I1~I6／M1~M6 经独立 diff/grep 复核基本全部真修**；identical 9 个逐对 diff 全验；
247 逐文件展开数重算 26/26 全对；GFM 无断裂。

**评审员明确接受 I4 技术反驳，并认了自己第 1 轮的计数误差**：其本轮精确手工展开得
373 Fact＋129 InlineData＋EndpointSpecs **30**＋DynamicDelayTimeouts **7**＝**539**，与 CI 实跑一致；
第 1 轮 540 的根因是把 EndpointSpecs 的 30 行数成 29（多行数据行），**不是用例增减，归因错在评审席**。

| # | 级别 | 意见 | 处置 | 落点 |
|---|---|---|---|---|
| **Imp-1** | Important | **G4「B 类天然 golden」对 B-2 不可执行**——B-2 自述「断言本身不变」，逐字照抄后任何网络结果都跑绿（断言只读构造传入的 `GroupIcon` 字符串，`ProxyGroupViewOptionsTests.cs:197`），**「跑挂」形态不存在**；照字面执行要么虚构失败记录（正是 C1 批判的造假路径）要么卡死 | **采纳，认账**：小M 修 C1 时把 B 类当成同质集合，漏了 B-2 是「隔离型」而非「断言重写型」。G4 改为 **B-1/B-3/B-4/B-5 天然 golden；B-2 例外**——其真实风险是磁盘副作用而非断言正确性，验证＝**跑毕核缓存文件只落 ScopedEnv 重定向数据根＋G8 零残留签核，不虚构跑挂步骤** | §9 G4 |
| Min-1 | Minor | §2.2 #4 的 WPF 侧 `DefaultDebounce(:292)` 错，实为 **:265**（:292 是 `SetProperty` 的 Equals 行） | **采纳**：grep 复核 WPF `CoreSettingsViewModel.cs:265`＝`DefaultDebounce` 声明、`:245`＝factory 回落行；改为「WPF :245/:265／Avalonia :35/:312/:314」 | §2.2 #4 |
| Min-2 | Minor | 「diff 29 行」实测 **24 行（21 增／3 删）** | **采纳**：协调席原用 `diff \| wc -l` 数的是**含头与 `<`/`>` 标记的输出行数**，非增删行数；两处改 24 并注明口径。**结论（非 identical、A 类判定成立）不受影响** | §2.3／§2.2 #24／§14 I1 |
| **Min-3** | Minor | §2.2 #21「`ReleasesIndexUrl:387`」差 1 行，应为 :386 | **技术反驳（附证据）**：协调席 `sed -n '385,388p'` 实读——**:385 空行／:386 是 `/// <summary>` 注释行／:387 才是 `public const string ReleasesIndexUrl = …` 声明**；`grep -n` 亦返回 387。**原稿 :387 正确，不改** | §2.2 #21（维持） |
| Min-4 | Minor | §14 I4 括注的 :110/:116/:119/:139 并非数据行 | **采纳**：实读 :110＝`[Fact] 端点种类恰好为26个()` 的方法花括号、:139＝另一方法体花括号。删去这 4 个，保留 :27~:91 共 11 个真多行数据行，并注明 EndpointSpecs 共 **30** 行数据 | §14 I4 |
| Min-5 | Minor | §0 写「32＋243＝275／E 类 4 例由 IL3HVE 承接」与 §5「仅 3 例有承接、第 4 例须补」微矛盾 | **采纳**：§0 改「**下限** 275；E 类 **3 例**承接不重复建、**第 4 例须补 1 → 276**」 | §0 |
| Min-6 | Minor | G4「E 类补例按 B 类口径做 golden」未写失败形态制造机制（新补例无「旧断言值」，照字面同样无处落地） | **采纳**：写明**用 IL3HVE 已建 `AsyncFaultInjector`（ForensicMode＋显式环境变量门内）制造失败形态**证明断言真在干活再还原，避免再造形式主义空转点 | §9 G4 |

**本轮技术反驳仅 Min-3**（附 :385-388 实读证据），其余 Imp-1／Min-1／Min-2／Min-4／Min-5／Min-6 全采纳。

### 15.1 派工前最小事项（复验席给出，协调席采纳）

1. 本轮仅文字订正无结构变更，**改后无需再全量复验**，回贴评审席抽核 diff 即可放行；
2. **C 类注入化的最小评审必须先于批 4 派发**——派工单须显式把「最小评审通过」列为批 4 前置闸；
3. **任务书入库时机＝定稿后随派工提交一并入库**（当前未跟踪）；入库前确认 §14／§15 与正文一致；
4. 派工作业指引须写明：**G3② 逐字对照用脚本提取双方 Assert 行比对**（234 例人工目检不现实）；
   **G4 A 类反转探针选例优先覆盖基建面**（ScopedEnv／随机键／Harness 构造），
   并在 G7 对照表记录**探针用例名与跑挂输出路径**。
