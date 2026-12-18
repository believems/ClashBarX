# IL3HVN · WPF App.Tests 247 用例逐类平移 Avalonia 对照表（G1~G9 签核）

基线 `integration @ af2e624`，分支 `feature/win-test-translation`。
改动面：**仅 `windows-avalonia/`（产品＋tests＋tools＋本表＋证据）与 `.github/workflows/`＋`windows/FROZEN.md`（阶段2，冻结清单明列允许改）**。
`windows/` 冻结路径（src/ClashBarX.App・installer・prototypes・scripts・阶段2 起 App.Tests）零触碰；
`Sources/`・`Scripts/`・`Tests/ClashBarTests/`・共享 Core 本体（`windows/src/ClashBarX.Core/`）零触碰。

**规格书缺位呈报（不圆场）**：单源 `AVALONIA_TEST_TRANSLATION_SPEC.md` r3 在本仓/各分支/本机/Gitee 附件
均未找到（与 IL3HVE 首施工时同款缺位）。本件按 Gitee IL3HVN 评审链 7 条评论（#52941349 BOSS 拍板 D1／
#52942115 勘察＋抽验／任务书 r1／r2 处置 2C+6I+7M／r3 复验 1I+6M／抽核放行／D11 C 类裁定）重建单源，
分类账 **A234／B5／C4／E4＝247**、B 类 5 例映射、C 类定死修法、G1~G9 按类口径、五类暗雷均以评论终稿为准。
规格书若后续补推，以入库稿为准复核本表。

顺序遵守：IL3HVE（e183b58）→ IL3K8F（a779e75）已合入 integration（af2e624），本件从最新 integration 建分支。
IL3K8F 修产品后原 B 类两例（ProxyGroupViewOptions:80 GlobalGroup／ProxyPage:161）WPF 断言原样成立 → 降 A 类直移。

---

## 1. 逐文件映射（**26 项＝25 测试文件＋1 基建，物理 27 行**，一个不漏）

展开数口径＝CI 实跑 `[Fact]＋[InlineData]`（`dotnet test --list-tests` 逐类点数，证据 `test-evidence/il3hvn/per-class-counts.txt`）。

| # | WPF 文件（windows/tests/ClashBarX.App.Tests/Core/） | 展开 | Avalonia 文件（windows-avalonia/tests/ClashBarX.Avalonia.Tests/） | 展开 | 分类 | 关键断言映射／备注 |
|---|---|---|---|---|---|---|
| 1 | AboutInfoTests.cs | 11 | Core/AboutInfoTests.cs | 11 | A | 逐字；语言护栏用例随迁（只读不改 CoreL10n.Language） |
| 2 | AppSettingsStoreTests.cs | 11 | Core/AppSettingsStoreTests.cs | 11 | A | 断言逐字；harness 加 ScopedEnv 重定向数据根＋清 CLASHBARX_VISUAL_DUMP（Avalonia Save 取证冻结分支，非断言改动） |
| 3 | ConnectionsPageViewModelTests.cs | 22 | Core/ConnectionsPageViewModelTests.cs | 22 | A21＋B1 | **B-1**：链路分隔符 `" › "`→`" → "`，引产品常量 ChainSeparator＋钉设计值（§4） |
| 4 | CoreSettingsViewModelTests.cs | 9 | Core/CoreSettingsViewModelTests.cs | 9 | A | 逐字；DebounceFactory 注入无 headless |
| 5 | CorpProxySectionViewModelTests.cs | 10 | Core/CorpProxySectionViewModelTests.cs | 10 | A | 逐字 |
| 6 | FireAndForgetHelperTests.cs | 4 | AsyncHardeningTests.cs（E 映射）＋E4 补例 | 3 承接＋1 补 | E | WPF Dispatcher 专属；断言意图由 IL3HVE 承接 3 例＋补关停期黑盒 1 例（§5） |
| 7 | FirstRunGuidePolicyTests.cs | 11 | Core/FirstRunGuidePolicyTests.cs | 11 | A | 逐字；随机临时目录＋CleanupDirectory |
| 8 | LogFloodGateTests.cs | 6 | Core/LogFloodGateTests.cs | 6 | A | 逐字 |
| 9 | LogsPageViewModelTests.cs | 11 | Core/LogsPageViewModelTests.cs | 11 | A | 逐字；internal AppendClashBarLog/SnapshotEntries 经 IVT 直达 |
| 10 | MihomoProcessManagerTests.cs | 14 | Core/MihomoProcessManagerTests.cs | 14 | A | 逐字；**Job 兜底 20s 预算原样保留**（§8 暗雷1） |
| 11 | ProxyGroupViewOptionsTests.cs | 10 | Core/ProxyGroupViewOptionsTests.cs | 10 | A9＋B1 | **B-2**：GroupIcon 断言不变，ScopedEnv 重定向数据根（§4）；GlobalGroup 因 IL3K8F 降 A |
| 12 | ProxyGuardSettingsViewModelTests.cs | 14 | Core/ProxyGuardSettingsViewModelTests.cs | 14 | A | 逐字 |
| 13 | ProxyPageViewModelTests.cs | 11 | Core/ProxyPageViewModelTests.cs | 11 | A | 逐字；:161 因 IL3K8F SetModeCore 降 A |
| 14 | ProxyProvidersSectionViewModelTests.cs | 8 | Core/ProxyProvidersSectionViewModelTests.cs | 8 | A | 逐字 |
| 15 | RegistryWatcherTests.cs | 2 | Core/RegistryWatcherTests.cs | 2 | A | 逐字；HKCU 随机子键隔离；`firedCount>=2` 合并语义记档（§8 暗雷3） |
| 16 | RemoteMachineManagerViewModelTests.cs | 15 | Core/RemoteMachineManagerViewModelTests.cs | 15 | A | 逐字 |
| 17 | RuleOverrideViewModelTests.cs | 7 | Core/RuleOverrideViewModelTests.cs | 7 | A | 逐字 |
| 18 | RulesPageViewModelTests.cs | 8 | Core/RulesPageViewModelTests.cs | 8 | A5＋B3 | **B-3/B-4/B-5**：页级 StatsText 删→双 int；行级「名 · N 条」（§4） |
| 19 | SettingsPageViewModelTests.cs（主类） | 17 | Core/SettingsPageViewModelTests.cs（主类） | 17 | A | 主类逐字；自启两例走注入委托不触注册表照移。**整文件 21＝主 17＋C 4，C 4 见 19b，本列只计主类以免重复** |
| 19b | ↳ 同文件第二类 LaunchAtLoginServiceTests | 4 | Core/AutostartServiceTests.cs | 4 | C | 注入化后平移（§6）；随机值名＋finally 清理 |
| 20 | SettingsUpdateSectionTests.cs | 6 | Core/SettingsUpdateSectionTests.cs | 6 | A | 逐字 |
| 21 | SsidStrategySectionViewModelTests.cs | 10 | Core/SsidStrategySectionViewModelTests.cs | 10 | A | 逐字 |
| 22 | StartupWindowPolicyTests.cs | 4 | Core/StartupWindowPolicyTests.cs | 4 | A | 逐字（纯策略 Theory×4，不触注册表） |
| 23 | SystemProxySectionViewModelTests.cs | 8 | Core/SystemProxySectionViewModelTests.cs | 8 | A | 断言逐字；产品 additive（IL3HVE B14 SaveFailed＋try/catch），8 例全走注入假体 |
| 24 | TunSectionViewModelTests.cs | 10 | Core/TunSectionViewModelTests.cs | 10 | A | 逐字 |
| 25 | WindowsSystemProxyControllerTests.cs | 4 | Core/WindowsSystemProxyControllerTests.cs | 4 | A | 逐字；随机子键＋broadcast:false 隔离 |
| 26 | TestInfrastructure/AppTestHelper.cs | 0 | TestInfrastructure/AppTestHelper.cs | 0 | 基建 | 152 行整文件平移，仅改 namespace（纯 BCL＋.bat 假内核工厂） |

> **行语义（协调席 2026-12-17 复核后澄清）**：`SettingsPageViewModelTests.cs` 整文件 **21** 个 `[Fact]`
> ＝主类 `SettingsPageViewModelTests` **17**（源文件 :46–:301）＋第二类 `LaunchAtLoginServiceTests` **4**（:343–:377），
> 分列 **19（主类 17）／19b（C 类 4）**，对应 Avalonia 两文件 17＋4。
> **原表 19 行「展开」列写整文件 21、19b 另写 4，直接加总该列会重复计 4 得 251≠247**——已改 19 为 17（主类），
> 现**该列可直接加总＝247**（分类账 A234＋B5＋C4＋E4）。数据未变，只修行语义。
> **计数口径**：覆盖 **26 项＝25 测试文件＋1 基建**，因 SettingsPage 占两行故**物理 27 行**（原表述「26 行」指项数非行数，已澄清）。

---

## 2. 分类汇总对账（G1）

| 类 | 用例数 | 落位 |
|---|---|---|
| A 直接平移 | **234** | 22 文件断言逐字（含 B-2 所在文件断言不变）＋SystemProxySection additive |
| B 需重写 | **5** | B-1（Connections）＋B-2（ProxyGroupViewOptions）＋B-3/B-4/B-5（Rules） |
| C 需先改产品 | **4** | AutostartServiceTests（注入化过最小评审闸后平移） |
| E 无对应物 | **4** | IL3HVE AsyncHardeningTests 承接 3＋补关停期黑盒 1 |
| D 筛除 | **0** | 无「断言意图完全不适用」项 |
| **合计** | **247** | 199 Fact＋48 InlineData（12 Theory），CI 展开口径 |

**平移后 Avalonia 展开数**：既有 32（环境隔离 12＋IL3HVE AsyncHardening 12＋TL-59 指纹 8）
＋新增 244（A234＋B5＋C4＋E4 补 1）＝**276**（下限 275，E 第 4 例补 1 → 276，达标）。

**identical 口径（两层，均脚本实测）**：
- **断言级**（G3 硬判据，`tools/compare-test-asserts.py`）：25 文件＝**22 断言逐字一致**＋2 B 类白名单差异＋1 E 映射，**0 违规**。
- **整文件级**（ns/using 行除外后逐行 diff）：**19 文件零差异**。其余 6 文件差异均为：
  AppSettingsStore（harness 加 ScopedEnv）、SettingsPage（C 类第二类移出＋尾注更新）、
  ProxyGroupViewOptions（B-2 ScopedEnv 包裹，断言不变）、Connections/Rules（B 类重写）、
  MihomoProcessManager（using 映射 Interop/Persistence/Services 三行）。
- **「9 identical」是第三个对象，且是实测不是预估**（协调席 2026-12-17 复核纠正原表述）：规格书 §2.3 的 **9**
  指**被测物产品源文件**（WPF↔Avalonia 的 ViewModel/Service 源码）中纯差 1 行 namespace 的个数，
  由评审员**逐对 diff 实测**核定（并纠正原稿「7 个」与表标签实标「10 个」两处错），用途是判定测试能否照搬；
  与本表两层的**测试文件**口径**不是同一对象**，故三个数并不矛盾——
  **9＝产品源文件纯 ns 差／19＝测试文件整文件零差异／22＝测试文件断言行逐字一致**。
  平移后验收以本表两层脚本数为准，差异全部落在 ns/using 映射与 B/C 闭集内，无超范围断言改动。

---

## 3. G1~G9 逐闸签核

| 闸 | 口径 | 结论 | 证据 |
|---|---|---|---|
| **G1** | 应移数对账 247＝A234+B5+C4+E4，筛除 0 | **PASS** | §1/§2；per-class-counts.txt（276 逐类点数闭合） |
| **G2** | 对照表含关键 Assert 逐条映射列 | **PASS** | §1 备注列＋§4 B 类逐条＋§5 E 逐条＋§6 C 逐条 |
| **G3** | A 类断言逐字一致（ns/using 除外）；改动仅限 B/C 闭集并注明理由；脚本比对 | **PASS** | `tools/compare-test-asserts.py`＋`g3-assert-compare.txt/.json`：22 identical/2 B diff/1 E mapped/**0 violations**；B 差异明细 §4 |
| **G4** | golden 按类：A 豁免＋反转探针；B-1/3/4/5 天然 golden；B-2 例外隔离取证；C 保留 golden；E 以 IL3HVE 背书＋补例 AsyncFaultInjector | **PASS** | §4（B golden）＋§6（C golden＋★探针）＋§9（A 反转探针 8/8）＋§5（E4 门内注入） |
| **G5** | CI 实跑锁数：Avalonia≥275（实 276）＋Core 539＋WPF App 247；0 warn 仅指 Avalonia 工程 | **PASS** | `g5-core-run.txt`(539)／`g5-wpf-run.txt`(247)／`g5-avalonia-sln-run.txt`(272→终 276)／`batch4-full-run.txt`(276)；build 0 warn 0 error |
| **G6** | 零压制（无 NoWarn/editorconfig/ruleset/SuppressMessage/丢弃式 _=/删用例/放宽断言） | **PASS** | 审计 grep 新测试与产品改动零命中；用例只增（32→276）；断言只加强（B-3 双 int／B-4B-5 全钉／C②补强读回） |
| **G7** | 对照表入库＋脚本与结果＋探针用例名与输出路径 | **PASS** | 本表＋`tools/compare-test-asserts.py`＋`tools/golden-b-class.py`＋`tools/inversion-probe.py`＋test-evidence/il3hvn/ 全部原始输出 |
| **G8** | 真实副作用零残留（**两类键面**：Run 键 clashbarx-test-{GUID} 值名＋Software\ClashBarX-Tests 子键） | **PASS** | `g8-runkey-baseline.txt`：Run 值名 clashbarx-test-* **0**、正式 ClashBarX/ClashBarX.Avalonia 未写；ClashBarX-Tests 子键 **0**；B-2 真实 icons 10→10 零写入（§4） |
| **G9** | 串行化代价如实记档，不得移除 DisableTestParallelization | **PASS** | `EnvironmentIsolationTests.cs:5` `[assembly: CollectionBehavior(DisableTestParallelization = true)]` 保留未动；代价记档 §8 |

---

## 4. B 类 5 例重写明细＋golden（G4）

### B-1 ConnectionsPage 链路分隔符（断言重写型）
- WPF `快照生成行文本` 断言 `Assert.Equal("组1 › 节点A", row.Chain)`；Avalonia `ChainText` 用 `" → "`（批 A 0b 原型 c2-l3 分隔符逐字）。
- 重写：产品提取 `internal const string ChainSeparator = " → "`（ConnectionsPageViewModel，ChainText 引此常量），
  测试 `Assert.Equal(" → ", ConnectionsPageViewModel.ChainSeparator)`（钉设计值）＋
  `Assert.Equal("组1" + ConnectionsPageViewModel.ChainSeparator + "节点A", row.Chain)`（引常量防产品/测试两处硬编码漂移）。
- **断言强度不降反升**：原 1 条→2 条（设计值钉死＋行文本）。
- golden：旧值 `"组1 › 节点A"` 照抄→运行 FAIL（Strings differ）→换新→PASS。

### B-2 ProxyGroupViewOptions GroupIcon（隔离型，断言不变——G4 例外，不虚构跑挂）
- 构造即 `_ = LoadIconAsync(groupIcon)` → 真实 HTTP＋磁盘缓存 `icons/sha256(url)`（ProxyGroupIconFetcher.CacheDirectory＝AppDataRoot()/icons）。
- 重写：`ScopedEnv` 重定向 `CLASHBARX_DATA_ROOT` 到唯一临时根，try/finally `AppTestHelper.CleanupDirectory`。
  **断言逐字不变**：`Assert.Equal("https://example.com/icon.png", ...GroupIcon)`——只读构造传入字符串、不依赖 IconBitmap，任何网络结果不影响断言。
- 三级兜底链（I6）：404 早退不写盘／IsImage 魔数校验拒 HTML／意外命中真图走 Dispatcher 由全 catch 兜底。接受一次真实 HTTP 失败尝试，不得误判挂起。
- **隔离取证（代替 golden）**：跑毕真实 `%APPDATA%\ClashBarX\icons` 文件数 **10→10**（今日新增 0），临时根 cbx-test-root 残留 **0**——缓存只落重定向根，真实数据根零写入。

### B-3 RulesPage 页级统计（断言重写型，更强）
- WPF `Assert.Equal("规则 2 · 规则集 0", harness.ViewModel.StatsText)`；Avalonia 页级 StatsText **已删**→ RulesCount/RuleSetCount 双 chip。
- 重写：`Assert.Equal(2, harness.ViewModel.RulesCount)`＋`Assert.Equal(0, harness.ViewModel.RuleSetCount)`（两独立数值断言，强于原拼接串）。
- golden：旧断言照抄→**编译挂 CS1061**（StatsText 不存在，证据 `golden-b3-compile-before.txt`）→换新→PASS。

### B-4/B-5 RulesPage 行级统计列（断言重写型，不弱化为 Contains）
- Avalonia 行级 StatsText 语义换「来源名 · N 条」（CreateRow：provider 命中→`{name} · {count} 条`；未命中→`自定义 · {RulesCount-RuleSetCount} 条`）。
- B-4 `统计列按provider匹配显示规则条数`：`Assert.Equal("rules-a · 120 条", matched.StatsText)`＋`Assert.Equal("自定义 · 1 条", unmatched.StatsText)`（来源名与条数同时钉死）。
- B-5 `provider键与名称双写匹配`：`Assert.Equal("显示名 · 42 条", row.StatsText)`（按 provider.name 匹配，名＋数全钉）。
- golden：旧值 `"120"/"0"/"42"` 照抄→运行 3 例 FAIL（Strings differ）→换新→PASS。

**B 类 golden 原始输出**：`golden-b3-compile-before.txt`（CS1061）／`golden-b-runtime-before.txt`（失败 3/通过 27）／`golden-b-green-after.txt`（30/30）。
工具 `tools/golden-b-class.py`（a/b/restore 三子命令，备份 %TEMP%/il3hvn-golden-backup）。

**不受影响记明**：`TypeText`（"DOMAIN-SUFFIX"）经 `DisplayName.RuleType` 的 `ToUpperHyphen` 对大写连字符输入恒等透传，断言不变；`SearchText` 仍用原始 `rule.Type`。

---

## 5. E 类映射（4 例逐条，意图无丢失）＋E4 补例

WPF `FireAndForgetHelperTests` 4 例系 WPF Dispatcher 封装专属（Avalonia 全仓无 PostUi/FireAndForget/SafeLog 同名助手），
**不整类静默丢弃**——断言意图「异步失败不逃逸＋有日志」由 IL3HVE `SafeUi`＋`AsyncHardeningTests` 承接：

| WPF 例 | WPF 断言形态 | Avalonia 承接 | 强度 |
|---|---|---|---|
| ①async void 失败不逃逸 | `Assert.True(true)` 弱 | `SafeUi_Run_ThrowingWork_异常不逃逸且日志有记录`（Record.Exception 实测＋日志内容实测） | **加强** |
| ②日志通道自身抛不二次逃逸 | `Assert.True(true)` 弱 | `SafeUi_Run_ThrowingWork加ThrowingLogger_异常不逃逸`＋`SafeUi_Log_ThrowingLogger_异常不逃逸` | **加强** |
| ③失败语义反馈 | `Assert.True(true)` 弱 | `SafeUi_Fail_失败语义走Error档且日志有记录`＋`SafeUi_Fail_ThrowingToast_异常不逃逸且日志仍记` | **加强** |
| ④关停期不投递（HasShutdownStarted） | WPF Dispatcher 实例属性 | **E4 补例**（下） | 黑盒口径 |

**E4 补例（本件新增 1 例，276 的最后一例）**：`SafeUi_Post_关停期拒入队_不抛不崩且无投递副作用`。
- WPF `HasShutdownStarted` 在 Avalonia 无公开等价物，且框架关停时拒入队并静默 Aborted → 改黑盒口径「调完不抛/不崩＋无投递副作用」。
- 失败形态制造（Min-6）：用 IL3HVE 已建 `AsyncFaultInjector`（ForensicMode＋显式环境变量**双重门内**）新增 `post-shutdown` 抛点
  （SafeUi.Post 入口，门闭逐字不变、产品 hot path 零测试口），模拟框架拒入队。
- 断言：`Record.Exception` 为 null（不抛不崩）＋`delivered==0`（work 从未执行＝无投递副作用）＋文件留痕 `[ui-post-dispatch:shutdown]`。
- 反转探针：门闭（env 置空）→work 经 CheckAccess 同步执行 delivered=1→`Assert.Equal(0,…)` FAIL→还原绿（§9）。
- IL3HVE 实跑背书：AsyncHardening 12 例全绿（H2a/H3/H4），本件 E4 复用同设施，不重复施工。

---

## 6. C 类注入化（前置闸＋改动＋4 例＋golden＋G8）

### 6.1 最小评审闸（先于批4 实施，未过闸不动产品代码）
派只读评审代理（提案全文＋WPF 基准＋抽验权，五维：覆盖闭环/内部一致性/可实施性/基线真实性/验收口径可执行性）。
**verdict PASS／放行**，无 Critical/Important，4 Minor：
- Minor-1 golden 口径写 CS1501/CS1739（④命名实参报 CS1739）——采纳，§6.3 口径已含。
- Minor-2 SettingsPage 尾注「尚未注入化」实施后过时——采纳，同批改为指向 AutostartServiceTests.cs。
- Minor-3 Cleanup 用 `key?.DeleteValue`——采纳。
- Minor-4 SetEnabled 无 CreateSubKey null 检查（存量差异非本次引入）——维持定死修法不动，不扩范围。

### 6.2 产品改动（定死修法，未自行发挥）
`Interop/AutostartService.cs` 三方法加**方法级可选参数**（不引 internal 可变静态状态，避免测试串扰）：
- `IsEnabled(string? valueName = null)`、`SetEnabled(bool, string, string? valueName = null, string? launchArguments = null)`、`Apply(…同…)`。
- `valueName ?? ValueName`、`launchArguments ?? MinimizedArgument`。
- **★空串判据用 `is null`（即 `??`）而非 `IsNullOrEmpty`**：`""` 显式「无参数」→`arguments.Length > 0` 分支只写引号路径、无尾随空格、不回落 --minimized。
- 调用方零波及：全仓 grep 仅 `AppHost.cs:646`（RunSelfTest）/:1964（Apply(enabled, ProcessPath!)）两处，可选默认→行为逐位一致；RegistryLocation/RunSelfTest/常量逐字不动。

### 6.3 4 例（Core/AutostartServiceTests.cs，随机值名＋finally 清理）
`_valueName = $"clashbarx-test-{Guid.NewGuid():N}"`，每例 try/finally `Cleanup()`（`key?.DeleteValue(_valueName, throwOnMissingValue:false)`），**禁写正式 ClashBarX.Avalonia**。

| 例 | 断言 | 对 WPF |
|---|---|---|
| 写入与移除 | IsEnabled false→Apply(true)→true→Apply(false)→false | 逐字意图 |
| 路径含空格时引号包裹 | IsEnabled true＋**补强读回** `"\"C:\Program Files\ClashBarX\ClashBarX.exe\" --minimized"` | **加强**（稿 §4：原例未读回断引号属弱，平移补强） |
| 开启时命令携带静默启动参数 | ReadValue()==`"\"D:\Software\ClashBarX\ClashBarX.App.exe\" --minimized"` | 逐字 |
| 注入空参数时只写路径 | launchArguments:""→ReadValue()==`"\"D:\App\ClashBarX.App.exe"`（无尾随空格） | 逐字 |

- **golden（C 保留）**：4 例挂未改产品→**编译挂 CS1501**（IsEnabled/Apply/SetEnabled 无对应重载；④命名实参另报 CS1739），
  证据 `golden-c-compile-before.txt`→注入化后 4/4 绿 `golden-c-green-after.txt`。
- **★判据反转探针**：临时把 `??` 换 `string.IsNullOrEmpty(…) ? … : …`→仅④挂
  （Expected `"D:\App\ClashBarX.App.exe"` vs Actual `…" --minimized`；①②③传 null 两判据同结果不干扰）→还原 4/4 绿。
  证据 `probe-c-isnullorempty-before.txt`／`probe-c-green-after.txt`。探针精确隔离★判据。

### 6.4 G8 零残留（两类键面）
- Run 键值名：`clashbarx-test-*` **0**（基线与终核均 0）；正式值名清单终核＝Listary,lbtp,Weixin,MindFS,**ClashBarX**,AirLane,Edge——
  **无 ClashBarX.Avalonia**（测试未写正式值名）、WPF 正式 ClashBarX 未触。
- `HKCU\Software\ClashBarX-Tests` 子键：**0**（RegistryWatcher/SystemProxyController 随机子键 finally DeleteSubKeyTree 无残留）。

---

## 7. 全套用例数（只增不减）＋零压制

| 套件 | 数 | 结果 | 证据 |
|---|---|---|---|
| Core.Tests | **539** | 全绿 | g5-core-run.txt |
| WPF App.Tests（直跑工程，sln 已摘面） | **247** | 全绿 | g5-wpf-run.txt |
| Avalonia.Tests（sln 级 CI 口径） | **276** | 全绿 | batch4-full-run.txt／g5-avalonia-sln-run.txt |
| Avalonia build | **0 warn 0 error** | Debug | 各 build 输出 |

- 用例 32→**276**（+244），无删除、无跳过、无断言放宽。
- 零压制：新测试与产品改动 grep `NoWarn|SuppressMessage|pragma warning|editorconfig|ruleset|_ =` 零命中。
- WPF 过渡步告警/NU1701 按 FROZEN.md 豁免（G5 0 warn 仅指 Avalonia 工程）；阶段2 摘步后 WPF 不再进 CI。

---

## 8. 五类暗雷处置记档

1. **Job 兜底长期 flaky**：`MihomoProcessManagerTests.Job兜底_仅关闭Job句柄进程树被系统终结` 断言面不变、
   **20s 预算原样保留**（`const int systemTerminationBudgetMilliseconds = 20000`＋源注释），禁删用例禁紧预算；
   pid 文件带重试读（WaitForPidFileAsync）、进程退出带重试等（WaitProcessExitedAsync）——非「无重试裸 20 秒」。
   本机实跑 14/14 绿（1s）；CI 慢机由 20s 预算＋重试兜底。
2. **WPF HasShutdownStarted 照抄会假失败**：Avalonia 无公开等价物→E4 改黑盒口径（§5），不虚构 Dispatcher 关停。
3. **弱断言只加强不照抄**：FireAndForget 前三例 `Assert.True(true)`→IL3HVE Record.Exception＋内容实测（§5）；
   `RegistryWatcherTests.firedCount>=2` 系 RegNotify 合并语义（arm 间隙多次 SetValue 合并一次通知）所致下限断言，**保持并记档**（非放宽，3 次写入不保证 3 次回调）；
   C②路径含空格补强读回（§6.3）。
4. **真实副作用隔离**：RegistryWatcher/SystemProxyController 随机子键＋broadcast:false（现有隔离够用）；
   自启 C 类改造前禁平移（已守，批4 过闸后才动）；图标网络副作用不可完全隔离→B-2 明写口径（断言只读 GroupIcon 字符串、接受一次 HTTP 失败尝试、缓存只落重定向根）。
5. **静态语言状态**：247 例无一写 `CoreL10n.Language`；AboutInfoTests 只读护栏随迁；
   **G9 串行化代价**：`DisableTestParallelization=true` 保留——大量文案断言隐式依赖默认中文，串行防跨类语言态串扰；
   代价＝全套串行（本机 276 例约 4~5s，可接受），不得移除。

---

## 9. A 类反转探针（G4，8 例，优先覆盖基建面）

临时改错期望值/关门→跑挂证明断言真在干活→还原绿。工具 `tools/inversion-probe.py`（apply/restore，备份 %TEMP%/il3hvn-probe-backup）。
原始输出 `inversion-probe-before.txt`（失败 8/通过 73）／`inversion-probe-green-after.txt`（还原全量 276 绿）。

| 探针用例 | 突变 | 基建面 |
|---|---|---|
| AboutInfoTests.版本号统一带v前缀且数据目录原样透出 | v1.0.1→v9.9.9 | 文案 |
| RemoteMachineManagerViewModelTests.BeginAdd_ResetsFormToDefaults | 9090→9999 | Harness 构造 |
| ProxyPageViewModelTests.三态布尔与模式联动 | global→rule | Harness 构造 |
| WindowsSystemProxyControllerTests.启用后读回目标与绕过列表 | 7890→9999 | **随机键** |
| MihomoProcessManagerTests.工作目录按配置路径推导(首 InlineData) | C:\app→C:\wrong | **假内核基建** |
| AsyncHardeningTests.SafeUi_Post_关停期拒入队…（E4） | 门内 env 置空 | **ScopedEnv** |
| RegistryWatcherTests.值变更触发回调 | True→False | **随机键** |
| AppSettingsStoreTests.新版字段完整往返 | 45→46 | **ScopedEnv 往返** |

8 处突变各自精确令对应用例 FAIL（非构造/环境错），还原后全量 276 绿——断言真在干活，覆盖四代理产出＋自移＋E4＋基建面。

---

## 10. IL3HVD 阶段2（本件验收通过后触发）

验收闸门已满足（Avalonia 276≥应移 276／断言强度不降／本地全绿／本对照表入库），同批落地：
- `windows-ci.yml`：摘 `Run WPF App tests (translation baseline, temporary)` 步＋过渡注释，full-tests job 头注转终态。
- `frozen-guard.yml`：paths 追加 `windows/tests/ClashBarX.App.Tests/**`（阶段2 终态冻结）。
- `windows/FROZEN.md`：§2 阶段2 终态冻结项转「已落地」、§4 过渡期豁免口径转「阶段2 后 WPF 全无构建，豁免期结束」。
- **NU1701 与 WPF 编译告警自此不再进 CI**；App.Tests 247 转入冻结清单（只读参考源）。
- 本件提交不触碰 App.Tests 目录本身→不触发 frozen-guard；Core.Tests 539 仍 active（ubuntu 步＋发版门槛）。

---

## 11. 改动面清单

**产品（windows-avalonia/src/，3 文件，均最小改动）**
- `ViewModels/ConnectionsPageViewModel.cs`：＋ChainSeparator 常量，ChainText 引常量（B-1，+5/-1）。
- `Services/SafeUi.cs`：Post 入口＋门内 post-shutdown 抛点（E4，+3）。
- `Interop/AutostartService.cs`：三方法方法级可选参数注入（C，过评审闸）。

**测试（windows-avalonia/tests/）**
- 新增 Core/ 25 文件（24 平移＋AutostartServiceTests）＋TestInfrastructure/AppTestHelper.cs。
- AsyncHardeningTests.cs＋E4 一例；SettingsPageViewModelTests.cs 尾注更新（Minor-2）。
- csproj＋coverlet.collector 6.0.0。

**工具/证据/对照表**：tools/compare-test-asserts.py・golden-b-class.py・inversion-probe.py；test-evidence/il3hvn/；本表。

**阶段2**：.github/workflows/windows-ci.yml・frozen-guard.yml；windows/FROZEN.md（冻结清单明列允许改）。

**零触碰**：windows/ 冻结路径・Sources/・Scripts/・Tests/ClashBarTests/・共享 Core 本体。