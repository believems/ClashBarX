# 服务连通性检查 · Windows 对等实现规格（IL28TN）

蓝本：Mac 侧已实现并经 BOSS 试用确认（integration @ 85b53f3，提交链
e7dc951 / 18a6fce / 3a7cb2d / d357dc1 / 85b53f3；四步验证
swiftformat 0/148、swiftlint 0、build 零错误、swift test 160 全绿）。
本规格供 Windows 席（小T）对等实现；常量与判定语义逐条对齐 Mac 实测
形态，出处标注 Mac 文件。

## 数据模型（Core 层）

| 字段 | Mac（ServiceCheckEntry.swift） | Windows 对等 |
|---|---|---|
| id | UUID | Guid |
| name | String（显示名，trim 后非空） | string |
| url | URL（完整 http/https） | Uri（校验 scheme http/https 且绝对路径） |
| isEnabled | Bool（停用灰显不探测） | bool |

- 模型类 `ServiceCheckEntry`（可序列化），输入校验 `Validate(name, urlString)`
  对齐 Mac `validated(name:urlString:)`：名称 trim 非空 + URL 完整 http/https，
  非法输入拒绝（表单确认按钮 disabled 依赖它）。
- 存储：走 App 既有 settings 存储（JSON 编解码 `List<ServiceCheckEntry>`，
  key 语义 `service_checks.entries.v1`）；损坏数据容错回空列表（对齐 Mac
  loadEntries try? 回空）；读写线程安全。

## 探测引擎（Core 层，纯逻辑可测）

- 状态枚举 `ServiceCheckStatus`：`Ok(latencyMs)` / `Failed(message)` /
  `Pending` / `Disabled`——对齐 Mac ServiceCheckStatus 四态，Equatable 供测试。
- 常量类 `ServiceCheckConstants`（Mac ServiceCheckEngine.swift 对齐）：
  `ProbeTimeout = 8 秒`（**独立常量，勿引用守护的 6s**）、
  `RefreshInterval = 60 秒`。
- 探测口抽象 `IServiceCheckProber`（可注入 mock），生产实现：
  - **HEAD 请求**；HttpClient 超时 = ProbeTimeout（8s 总超时口径，对齐 Mac
    request 8s / resource 10s 的下限）；
  - **显式 `UseProxy = true`** 走系统代理（Mac 的 URLSession ephemeral 默认
    遵循系统代理；.NET HttpClientHandler 虽默认也走，规格要求**显式声明**
    防漂移）——测的就是「经代理出口访问该站」视角，勿 bypass；
  - 判定：收到**任意 HTTP 响应（含 4xx/5xx）即 Ok(整毫秒延迟)**；网络层
    异常/超时 = Failed(短消息，对齐 Mac 分类：Timeout / Connection refused /
    Host not found 等短语)；`OperationCanceledException` = Pending（对齐 Mac
    CancellationError→pending）；
  - 每服务独立并发探测（Task 并发发起，勿串行长轮询）。
- **纯观察不动作**：任何结果零联动（不改代理设置、不触碰守护、不发通知）。

## 调度（App 层挂主窗可见性）

- 「面板打开」的 Windows 对等语义 = **主窗口显示期间**（IsVisible）；
  最小化到托盘 / 关闭主窗（ClashBarX 常驻托盘）= 面板关闭。与 IL28TK
  启动静默进托盘语义衔接：静默启动时不得触发探测。
- 挂钩：主窗可见性变化 → `SetPanelPresented(bool)`：
  - 开（true）：立即全量刷一次 + 每 RefreshInterval（60s）周期刷；
  - 关（false）：取消周期任务与在途探测（CancellationToken）；
  - 重复调用同值幂等（guard 对齐 Mac setPanelPresented）。
- 周期决策走纯函数 `ServiceCheckSchedule.ShouldRefresh(panelPresented,
  lastRefreshAt, now, interval)`（时间与间隔全部参数注入供测试，对齐 Mac
  ServiceCheckSchedule 四态：开面板即刷 / 到点刷 / 未到点不刷 / 关面板不刷）。
- 防竞态（对齐 Mac generation 模式）：每次开新探测 generation+1 并
  cancel 旧任务；结果回调写入前校验（未取消 + 面板仍开 + generation 匹配 +
  条目仍存在），关面板后旧回调不得再写状态。
- 面板打开期间新增/编辑/重新启用条目 → 立即单条探测；关面板期间增改
  不探测（下次开面板全量刷兜底）。

## UI（App 层，NetworkPage 对等区块）

- 位置：网络页（TabNetwork）既有区块之后新增「服务连通性」区块，对齐
  Mac SystemTabView network scope 末尾落点。
- 区块头：标题 + 「添加…」按钮；**标题挂 ToolTip**（说明语义：添加常用
  服务，窗口显示期间自动探测连通性与延迟；停用服务灰显不探测）——
  对齐 Mac `.help()` 形态。
- 每服务**单行紧凑**：状态点（6px 圆，绿=Ok / 红=Failed / 灰=Pending 或
  Disabled）· 服务名 · 状态文本（延迟 ms / 失败短消息+完整错误 ToolTip /
  「检测中…」/「已停用」）· 行内删除按钮。
- 行操作：ContextMenu（编辑 / 启用停用 / 删除）。
- 停用条目整行灰显保留行（Opacity ~0.55，位置稳定防高度抖动）。
- 空态：极短状态句「暂无服务」+ 区块头常驻「添加…」即引导（**不放解释
  长句**——说明在区块标题 ToolTip 里，对齐 Mac d357dc1 返工拍板）。
- 添加/编辑共用两字段表单（名称 + URL），确认按钮非法输入时 disabled；
  编辑保留原 isEnabled。
- 条目多时区块内滚动上限约 8 行高度，防撑爆窗口。
- 行内占位文本（检测中/已停用）保持行高稳定。

## 本地化（CoreL10n zh/en 成对）

- 区块标题、空态短句、区块头 tooltip、名称/URL 占位、pending/disabled
  状态句、失败 tooltip 模板、添加/确认/保存/取消/编辑/删除/启用/停用
  ——对齐 Mac 16 键语义（Mac 键群 `ui.section.service_checks` /
  `ui.service_checks.*` / `ui.action.service_check.*`，zh/en 逐键成对）。
- 延迟显示复用 Windows 既有延迟格式化先例（若有），无则新键。

## 单元测试（对齐 Mac 16 条）

- 条目编解码往返与损坏 JSON 容错；名称/URL 校验正反用例；
- 调度纯函数四态（时间注入）；mock 三态（ok/failed/timeout）全链状态归位；
- disabled 零探测断言；toggle 重置再探测；关面板停探测与关面板期间新增
  不探测；持久化跨实例。
- 纯逻辑单元进 **Core.Tests**（保 Linux 分层红线：零 WPF 引用）；UI 挂接
  如有测试进 App 测试。

## 交付流程与纪律

- 分支：`feature/win-service-checks` 推 Gitee → 协调席评审（对照本规格与
  Mac 源码抽查）→ `merge --no-ff` 合入（勿 squash）→ windows-ci 双 job
  复验 → 随 v1.3.0 发版（tag 双平台同版）。
- Core 零新增依赖、零 WPF；只动 `windows/` 范围，Mac Sources 零触碰；
  CHANGELOG 由协调席统一维护。
- 提交风格 `<emoji> <type>: <中文摘要>`，逻辑/UI/测试可分批。
- 验收口径：swiftformat/swiftlint 无 Windows 侧对应项（Mac 债已清零），
  以 dotnet build 零错误 + 全套测试绿（Core + App，对齐既有规模）+
  真机冒烟（加 2-3 服务实探测三态）为准。

## 边界与坑速记

- 勿把探测超时挂到守护常量上（守护 6s / 本功能 8s，刻意独立）。
- HttpClient 每次探测新建或复用均可，但**勿全局共享 Timeout 语义**
  （8s 是探测口径，不是 App 其他 HTTP 的口径）。
- 任意 HTTP 状态码即 Ok 是**判定语义**（测连通不测业务），勿加
  `EnsureSuccessStatusCode`（那会把 4xx/5xx 误判为不通——与 Mac 相反）。
- Windows 候选先例：守护 v2 的探测基建可参考进程/Http 形态，但本功能
  是**独立引擎**，勿直接复用守护的 probe 类（职责边界）。
