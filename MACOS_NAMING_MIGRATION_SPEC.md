# macOS 命名统一 clashbarx 迁移方案（v1.4.0 附加件）

- 版本：r4（定稿——快速复核四项全 PASS 放行实施；M7 双实例守卫采纳顺带实施）
- 日期：2026-12-27
- 决策链：BOSS 问「mac 下配置路径、helper 还是 clashbar 没有 x 对吧」→ 盘点呈报 → BOSS 拍 A 案（小方案过评审环后进 v1.4.0，趁发版前一并带走）→ 2026-12-27 BOSS 拍 D1=A／D2=A／D3 确认范围外不动 → 深度评审（review-worker，r2）verdict With fixes → 本 r3 全量处置（台账见 §7）→ BOSS 验证指令：**实施后用本机真实链路测（真实 app 启动自然触发迁移），禁止脚本模拟**

## 0. 背景与目标

命名盘点结论（2026-12-27 实核；Bundle ID 经评审 I3 修正）：

| 项 | 现名 | 带 X? |
|---|---|---|
| Helper 服务名/plist/二进制/version | `com.clashbar.proxyhelper` | ✅（件G 已迁） |
| App 包名 | `ClashBarX.app` | ✅ |
| Bundle ID | `com.clashbar`（package_app.sh:6、ProxyHelperProtocol.swift:14、README:79 实证；此前误记 `com.clashbar.ClashBarX`） | ❌ |
| 运行时数据目录 | `~/.config/clashbar` | ❌ |
| 更早历史根（previousRoot） | `~/config/clashbar`（无点） | ❌ |
| legacy 迁移来源 | `~/Library/Application Support/clashbar` | ❌ |
| Helper 备份目录 | `/Library/Application Support/com.clashbar.helper` | ❌（件G 有意保留） |
| tmp 安装文件 | `/tmp/clashbar-helper-install.{sh,out,err,done}` | ❌ |
| 可执行名 | `ClashBar` | ❌ |
| UserDefaults suite／key 前缀 | `com.clashbar`／`clashbar.*` | ❌ |

目标：用户可见的数据路径统一为 `clashbarx`，老用户升级自动迁移无感；内部临时文件名同步统一。

## 1. 范围（三处）

### 1.1 数据目录 `~/.config/clashbar` → `~/.config/clashbarx`

机制平移现成 legacy 迁移链，并按评审处置补四项强化：

1. **根与列表**：`rootDirectoryURL`（ConfigService.swift:12）改为 `.config/clashbarx`；`legacyRootDirectoryURLs`（:23）改为**三源且新→旧排序**：`[~/.config/clashbar（当前根）, ~/config/clashbar, ~/Library/Application Support/clashbar]`。
   - **顺序语义（评审 C1 治本）**：`mergeDirectory` 是「目标不存在才 copy」＝先到先得；当前活跃根放**首位**先 merge 落盘，旧快照的同名文件被跳过——杜绝「v1.2 Library 快照先落盘、用户当前编辑的配置被遮蔽」的数据丢失。注释须明示「新→旧优先级」不可重排。
2. **copy 原子化（评审 I1 治本）**：`copyItem` 非原子，中途崩溃留下半截文件且重跑被 `!fileExists` 跳过。改为 copy 到 `目标.partial` 临时名，成功后同卷 rename 到目标（原子）；重跑遇 `.partial` 视为未完成，删除后重拷。
3. **rename 收尾（D1）**：merge 循环**全部成功后**（循环外）对每个已迁移源目录原子 rename 为 `<源>.migrated.bak`（启动检测自然跳过、零空跑；rename 单操作中途崩溃不丢数据）；rename 前 `try? removeItem` 已存在的旧 `.migrated.bak`（评审 M1：防上次迁移后用户手动恢复源目录导致 moveItem 抛错卡 bootstrap）。
4. **迁移单飞（评审 I5）**：`bootstrapDirectories` 有 5 个调用点（MainActor 启动链＋`MihomoProcessManager`（@unchecked Sendable，非 MainActor）的 `resolveMihomoBinary`），超大目录迁移期间理论并发窗口（用户同时触发核心操作/远程导入）。迁移全流程（merge＋rename）以 `NSLock`（static）串行化，锁内重查 `existingSources`（双检）。
5. `currentURL(forPersistedURL:)`（:65）对旧绝对路径的实时重映射自动覆盖三源链（纯组件运算不依赖文件存在性，评审专项 A 实核成立）。

### 1.2 Helper 备份目录

- `Sources/ProxyHelper/Daemon/Daemon.swift:35`：`/Library/Application Support/com.clashbar.helper` → `/Library/Application Support/com.clashbarx.helper`（D2=A）；
- **读回溯**：读备份时新目录无且旧目录有 → 回读旧目录（`backupDirectoryURLs` 列表模式）；
- **写只写新目录**；
- **删除路径指向实际读取处（评审 I2）**：`clearSystemProxy` 的 `afterCommit removeItem`（Daemon.swift:112）现固定删 `self.backupURL`（新目录）——回读旧目录恢复成功后会因新目录无文件抛 `fileNoSuchFile` 使 clear 报错且旧备份残留。修法：`readBackup` 返回实际读取路径（或记录 lastReadPath），删除操作指向它；新目录路径不存在时 `try?` 容错不阻塞 clear 成功语义。
- App 侧无直接读备份目录代码（消费面全在 Daemon 侧，评审专项 B 实核）。

### 1.3 tmp 安装文件名

- `Sources/ClashBar/Services/ProxyHelperInstaller.swift:193-196`：`clashbar-helper-install.*` → `clashbarx-helper-install.*`；
- 同族根治：四个路径从单一常量派生（与 jobLabel 从 `machServiceName` 派生同风格），不留散落字面量；
- 新旧文件名不同无冲突（tmp 本身会被系统清理）；安装脚本成功路径会清理临时文件，故验收口径为「命令字符串含新 tmp 名」（评审 M2）。

## 2. 范围外（不动项，BOSS D3 已确认）

| 项 | 不动理由 |
|---|---|
| Helper 服务名 `com.clashbar.proxyhelper` | 件G 刚完成真机迁移，再改要再来一轮 launchd 迁移＋授权；服务名用户不可见，收益仅字面 |
| Bundle ID `com.clashbar`（实为无 X） | 改则 XPC allowedClientBundleIdentifiers／签名链／defaults suite 全链连锁，另立项 |
| UserDefaults key 前缀 `clashbar.*`（评审 M5 补） | 改动丢用户全部设置，需逐 key 迁移，另立项 |
| 可执行名 `ClashBar` | 影响打包/签名链，历史名，用户不可见 |
| Windows 侧 | 无 legacy 目录问题（数据根已有 `CLASHBARX_DATA_ROOT` 机制） |

## 3. 实施锚点（已核＋评审补全）

- 数据根硬编码全仓仅 `ConfigService.swift:12` 一处，子目录全部派生；
- tmp 名全部引用点：`ProxyHelperInstaller.swift:193-196`（单文件）；
- 备份目录单点：`Daemon.swift:35`；删除路径锚点：`Daemon.swift:112`（I2）；
- **绝对路径持久化消费点（评审 I4 补）**：`lastSuccessfulConfigPathKey`（"clashbar.last.success.config.path"）持久化**绝对路径**（`ConfigRecovery.swift:152`、`Lifecycle.swift:510`）——已有回写兜底（`AppViewModel+Persistence.swift:48-51`：`currentURL` 重映射后路径变化即回写 defaults）；**时序依赖**：`restoreLastSuccessfulConfigIfAvailable` 在 `performDeferredInitialization` 中先于 `recoverableConfig`（`ConfigRecovery.swift:172` 按 `legacyPath` 匹配）执行，回写链闭环。实施时不得破坏该时序；
- `selectedConfig` 持久化存**名字**非绝对路径（`AppViewModel+Persistence.swift:10`）；
- `bootstrapDirectories` 调用点 5 处（`AppViewModel+Initialization.swift:47`、`AppViewModel+RemoteConfig.swift:225/388`、`CoreService.swift:587`、`ConfigService.swift:180`），迁移幂等＋单飞后可重入；
- 内置内核复制路径 `core/mihomo` 从根派生，迁移合并自动覆盖；
- **需同步更新的现有测试（评审 I6 补）**：
  - `Tests/ClashBarTests/WorkingDirectoryManagerTests.swift:10-11`（root/config 路径断言 → clashbarx）、`:13-14`（legacy 两项断言 → 三项新→旧顺序）；
  - `Tests/ClashBarTests/ProxyHelperInstallerTests.swift:113-114`（tmp 命令串断言 → clashbarx）；
- **文档面**：`README.md` 约 7 处（:79-80/:84/:138/:143-144/:196-197 一带）＋`AGENTS.md` 1 处 `~/.config/clashbar` 提及同步改；历史任务规格稿一律不改；
- 当前 Mac 测试基线 **287**（评审实测修正，方案此前误写 280）。

## 4. 决策点（BOSS 2026-12-27 已拍定）

- **D1 迁移后源目录处置＝A**：合并成功后将源目录原子 rename 为 `<源>.migrated.bak`——启动检测自然跳过、零空跑；rename 单操作，中途崩溃不丢数据；用户可手动清理。适用全部 legacy 源（含 `~/.config/clashbar` 自身、`~/config/clashbar`、`~/Library/Application Support/clashbar`，行为一致化）。
- **D2 备份目录新名＝A**：`/Library/Application Support/com.clashbarx.helper`（域风格带 X）。
- **D3 范围外确认不动**：Helper 服务名、Bundle ID、UserDefaults 前缀、可执行名——彻底统一另立项。

## 5. 验收口径

场景矩阵（单测＋本机真机双覆盖；**真机＝真实 app 链路，禁脚本模拟**——BOSS 指令）：

| # | 场景 | 期望 |
|---|---|---|
| 1 | 全新装（无任何 legacy） | 直接建 `~/.config/clashbarx`，零迁移动作 |
| 2 | 一跳 legacy（仅 `~/.config/clashbar` 存在） | 合并到新根 → 源 rename `.migrated.bak` → 后续启动跳过 |
| 3 | 多源并存（Library 旧快照＋`~/.config/clashbar` 当前数据，同名文件版本不同） | **同名文件保留当前根（最新源）版本**（新→旧优先级，C1 断言）；两源均 rename |
| 4 | 迁移中断重跑（含 copy 中截断遗留 `.partial`） | `.partial` 删除重拷、已完整文件跳过，最终一致 |
| 5 | Helper 备份回溯 | 新目录无备份＋旧目录有 → 回读旧值；写只写新目录；回读后 clear 删除指向实际读取路径且不报错 |
| 6 | tmp 脚本 | 安装命令字符串含新 tmp 名（成功路径清理临时文件，不要求最终落盘） |
| 7 | 持久化兼容 | 升级后订阅/机器仓/选中配置全部可用；`lastSuccessfulConfigPathKey` 经回写兜底指向新根 |

- 新增单测：三源优先级（当前根 vs 旧快照同名文件）、copy 中断 `.partial` 重跑、迁移单飞双检、`.bak` 已存在时 rename 重试、备份回溯删除路径、tmp 名常量派生；
- Mac 四步验证（format 0 / lint 0 / build 0 warning / test 全绿，基线 **287** 不减）；
- **真机（本机，BOSS 指令）**：本机现跑 v1.4.0 且 `~/.config/clashbar` 现存＝活的一跳场景——打包部署新构建，**真实 app 启动自然触发迁移**，核对：新根数据完整（配置/state/logs）、旧根 rename `.migrated.bak`、app 功能正常（选中配置无损、系统代理/核心可用）、`currentURL` 重映射生效。
- **失败还原规程（BOSS 2026-12-27 指令）**：迁移失败立即还原现场——`mv <源>.migrated.bak <源>`（rename 只改名内容不动，天然可逆）＋新根改名隔离为 `.bak`（不删除，留证），本机回到迁移前可用态；修复后重新打包部署再测，直至通过；全程使用本机真实数据（lsr anchor 配置/真实订阅/真实 state）完整模拟用户现场，禁合成数据、禁脚本模拟迁移过程。

## 6. 风险面

- 迁移 copy 中途崩溃：`.partial` 临时文件方案覆盖（I1）；
- 迁移并发窗口：`NSLock` 单飞＋双检覆盖（I5）；
- `currentURL(forPersistedURL:)` 重映射是纯字符串运算，rename 后源路径不存在不影响（评审专项 A 实核）；
- 特权域备份目录读写身份（daemon root）与 App 侧消费面已全量 grep 复核（评审专项 B：App 侧零直接消费）；
- 迁移完成后旧路径若有第三方脚本/文档依赖（用户自建），属用户域，方案不处理、CHANGELOG 说明。

## 7. 评审处置台账

**深度评审 @ r2（review-worker，2026-12-27）**：verdict **With fixes**——1 Critical＋6 Important＋6 Minor；协调席逐条实核（C1/I3/I6 三条关键发现代码实证复核）后**全采纳、零反驳**：

| # | 级别 | 发现 | 处置 |
|---|---|---|---|
| C1 | Critical | 三源 merge 先到先得＋当前根追加末尾 → 用户当前数据被 Library 旧快照遮蔽 | 采纳：列表新→旧排序，§1.1-1 明示顺序语义不可重排；§5 场景 3 补同名文件优先级断言 |
| I1 | Important | copyItem 非原子，中断截断文件被幂等跳过永久残缺 | 采纳：§1.1-2 `.partial` 临时名＋同卷 rename |
| I2 | Important | 回读旧备份后 clear 固定删新目录路径 → 抛错＋旧备份残留 | 采纳：§1.2 readBackup 返回实际路径、删除指向实际读取处 |
| I3 | Important | Bundle ID 盘点失实（实为 `com.clashbar` 无 X） | 采纳：§0 表格、§2 修正；协调席此前凭印象误记，实证纠偏 |
| I4 | Important | `lastSuccessfulConfigPathKey` 绝对路径消费点未列 | 采纳：§3 补锚点＋回写时序依赖 |
| I5 | Important | bootstrap 跨线程并发窗口（MainActor vs MihomoProcessManager） | 采纳：§1.1-4 迁移单飞（NSLock＋双检） |
| I6 | Important | 现有测试断言需同步改未列；基线实为 287 | 采纳：§3 补测试清单；§5 基线改 287 |
| M1 | Minor | rename 目标已存在时 moveItem 抛错卡 bootstrap | 采纳：§1.1-3 rename 前 try? remove 旧 .bak |
| M2 | Minor | 场景 6「落盘」措辞不准（成功路径清理临时文件） | 采纳：§5 场景 6 改「命令字符串含新 tmp 名」 |
| M3 | Minor | 场景 3 优先级语义不完整 | 采纳：并入 C1 断言 |
| M4 | Minor | 盘点表缺 previousRoot 项 | 采纳：§0 补行 |
| M5 | Minor | UserDefaults key 前缀未提 | 采纳：§0 补行＋§2 范围外补条目 |
| M6 | Minor | README/AGENTS 路径面未清单化 | 采纳：§3 补文件与行号段 |

快速复核：r3 交回评审员复核 C1/I1/I5 修复语义后放行实施。
