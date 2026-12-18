# WPF 保底轨已退役冻结（FROZEN）

> **裁定**：BOSS 2026-12-17「WPF 保底轨正式退役」（Gitee **IL3HVD**）。
> **实施方案**：`WPF_RETIREMENT_SPEC.md`（r5 已定稿，三轮评审闭环：1 Critical＋13 Important＋17 Minor 全处置）。
> **本目录不是被删除，是被冻结**——WPF 实码仍是 Avalonia 发货轨的行为参考源与文档锚点载体。

## 1. 为什么退役

v1.3.0 起 Windows 正式发布形态是 **Avalonia + NativeAOT**（`release-both.yml` 的 build-windows job
只构建 `windows-avalonia/`）。WPF 已不随主发版出货，但工程面此前没退役：`windows-ci.yml` 仍跑
WPF 全 sln、`release-win.yml` 仍是 WPF 补发/回退通道。于是 **WPF 告警持续进 CI 注解面 →
撞零遗留纪律「当批清完」→ 把清债精力机制性吸进不发货的轨**（IL3HFP 纯改 WPF 私有 App 层
150 处＋一轮返工，收益只是注解归零）。退役就是断这条链。

## 2. 冻结清单（**注意阶段态**）

**阶段 1 起冻结（只读，不得修改）**
- `windows/src/ClashBarX.App/`（WPF UI 层）
- `windows/installer/`（4 文件，WPF 产物链；Avalonia 有完全独立的一套）
- `windows/prototypes/ui-draft.html`（全仓零引用的历史交互稿；Avalonia 视觉基线在根 `design-mockup/`）
- `windows/scripts/`（含 `generate-app-icon.ps1`，**双重身份见第 3 节**）

**阶段 2 终态冻结项（IL3HVN 平移验收通过，2026-12-17 已落地）**
- `windows/tests/ClashBarX.App.Tests/`——247 用例已逐类平移 Avalonia（276 用例，对照表
  `windows-avalonia/TEST_TRANSLATION_LEDGER.md` G1~G9 签核）。收尾工单已摘掉 `windows-ci.yml`
  的 App.Tests 暂留步、并把该目录加入 `frozen-guard.yml` paths。**自此只读冻结**，
  作为 Avalonia 测试的行为参考源；解冻走第 5 节流程。

**不在冻结清单（允许改）**：`windows/ClashBarX.sln`（已改造为共享内核专用）、
`windows/MIGRATION-GUIDE.md`、`windows/.gitignore`、本文件。

## 3. 必须保留清单与理由

| 对象 | 理由 |
|---|---|
| `windows/src/ClashBarX.Core/` | **Avalonia 直接引用**：`windows-avalonia/ClashBarX.Avalonia.sln:7` ＋ `ClashBarX.Avalonia.csproj:30`。这是发货轨的业务内核，一行都不属冻结范围 |
| `windows/tests/ClashBarX.Core.Tests/` | `windows-ci.yml` 的 ubuntu 步（分层红线 LayeringGuard）＋**发版门槛**（`release-both.yml` 的 `Run shared Core tests`）；`tools/check-anchors.py:39-42` 四条门禁锚点；`Core.csproj:10` InternalsVisibleTo 配对 |
| `windows/.gitignore` | Avalonia 构建 Core 必写 `windows/src/ClashBarX.Core/bin|obj`（ProjectReference 机制），靠它挡 untracked |
| `windows/MIGRATION-GUIDE.md` | `LayeringGuardTests.cs:5` 引其 §1/§8 为分层红线源头；§9/§9.1 是 BOSS 拍板的 NU1701 知情接受记录 |
| `windows/scripts/generate-app-icon.ps1` | **双重身份**：①作为 WPF 私有物**冻结只读**（不改其内容）②作为**工具仍可用**——脚本已参数化 `-AppRoot`（:9），Avalonia 四个 tray ico 与 WPF 同名同源，**调用它再生 Avalonia 资产不算解冻**（调用不修改脚本本身）。用法见 `windows-avalonia/tools/ICONS.md` |

## 4. 过渡期豁免口径（阶段 1 → 阶段 2）

> **阶段 2 终态（2026-12-17，IL3HVN 验收通过）**：App.Tests 暂留步已摘、目录已入 frozen-guard paths，
> **WPF 自此全无 CI 构建——NU1701 与 WPF 编译告警不再进注解面，过渡期豁免到此结束**。
> 以下阶段 1 豁免口径与记录表转为**历史记档**（豁免有期限，至阶段 2 摘步为止，已到期）。
> 共享 Core 仍 active（Core.Tests 539 在 ubuntu 步＋发版门槛），其告警不属豁免、照常清债。

阶段 1 摘掉的是 WPF **产品 sln 整步**，但保留了 App.Tests 单跑步。App.Tests 仍会
ProjectReference 构建 WPF App（`App.Tests.csproj:25` → `App.csproj`，后者引 `H.NotifyIcon.Wpf 2.4.1`），
因此**过渡期内 WPF App 仍在 CI 上被编译**，其 CS 告警与 NU1701 仍进注解面，
`MihomoProcessManagerTests.Job兜底_仅关闭Job句柄进程树被系统终结` 的时序 flaky 仍可能拦门禁。

> **豁免裁定**：阶段 1 期间，App.Tests 依赖构建产生的 **WPF 编译告警与 NU1701**，
> 以及 **App.Tests 自身的时序 flaky**，按 IL3HVD 退役裁定**豁免**——
> **不进零遗留清债范围、不触发 IL3HFP 式清债派工**。
>
> **flaky 处置**：由**协调席**执行 `gh run rerun --failed` 确认偶发，并把
> 「run id ／ 第几次重跑 ／ 结论」记入下方豁免记录表。**同一 run 最多重跑 2 次，
> 第 3 次仍红即停**，呈报 BOSS 裁定，不得无限重跑刷绿。
>
> **豁免 ≠ 压制**：压制是消掉信号（NoWarn／editorconfig／ruleset／SuppressMessage／删测试／放宽断言，
> **一律禁止**）；豁免是**信号保留**但不再触发清债义务，且**明文记档、有期限**（至阶段 2 摘步为止）。

### 豁免记录表

| 日期 | run id | 第几次 rerun | 结论 | 裁定/备注 |
|---|---|---|---|---|
| 2026-12-17 | 49923732043 | 1 | 双 job success | 首轮 full-tests 挂在 Job 兜底时序 flaky（上一轮同代码 247 全绿仅 3s，本轮该用例单独 24s）；非改动引起，rerun 即绿 |

## 5. 解冻流程

1. **须 BOSS 明示授权**（不接受开发者自行解冻）。
2. 授权后在 commit message 写 `[unfreeze]` 标记——`frozen-guard.yml` 取 push 载荷
   `commits[*].message` 全体 ＋ `head_commit.message` 兜底，任一含标记即放行。
   **GitHub push 载荷 commits 上限 20 条**，超过 20 提交的推送**须把标记写在 head commit**。
3. 在 Gitee 议题记明授权来源与解冻范围（guard 只做机械拦截，**无法验证授权真伪**，靠议题记录约束）。
4. 解冻改动仍须走项目常规纪律（Mac 四步 / Windows `dotnet test` 全绿、禁压制、评审闭环）。

### 5.1 门禁双向自检（探针）的合规路径 —— 2026-12-17 复核后补，堵授权链留白

验证 `frozen-guard` 真能「拦／放」需要 A/B 两笔触碰冻结路径的提交（A 无标记预期 FAIL、
B 还原且带标记预期 PASS）。**B 笔还原同样命中 paths，故必须带 `[unfreeze]`**——
这就产生一个陷阱：**若没有真实授权，B 笔等于用标记自行放行了一笔冻结路径提交**，
guard 机械放行、议题却写着「BOSS 未授权」，第三方回溯会读成**门禁绕过先例**。

**合规路径（今后一律照此，不得再以「技术标记」自行放行）**：

1. **事前**呈 BOSS 明示授权一句话（授权对象＝「门禁双向自检探针」，不是 WPF 功能演进）；
2. 在 Gitee 议题记明：**授权来源（BOSS 原话/裁定条目）＋授权范围（只限还原探针那一行）
   ＋净 diff 为零承诺＋不构成解冻先例**；声明须**先于 A 笔提交**；
3. A/B 各自 diff 只含探针那一行，收尾核 `git diff <A前一笔> <B>` 为空；
4. B 笔 message 引授权来源，不得只写「技术标记非真实授权」这类**把授权链写断**的表述。

**本次执行瑕疵记档（2026-12-17，IL3HVD V5，不圆场）**：
A=`53aeca2`／B=`59cd671`，run 49963882507 FAIL／49964146419 PASS，净 diff 为零、无功能演进——
**执行面全部合规**；但授权链有留白：BOSS 拍板的是「正式退役」这件事与退役形态，
**V5 的 A/B 探针手法属评审建议＋协调席采纳的验收执行细节，BOSS 未逐条明示授权**，
而协调席在 #52957073 与 B 笔 message 里写「BOSS 未授权任何 WPF 功能演进」，
等于书面自认一笔无授权的冻结路径提交被放行。**已呈 BOSS 追认并获追认**（见下表）。

| 日期 | 探针 A/B | 授权来源 | 净 diff | 追认状态 |
|---|---|---|---|---|
| 2026-12-17 | 53aeca2／59cd671 | 事前**留白**（退役拍板未逐条含 V5 手法）→ **BOSS 事后追认**（2026-12-17，选项「追认本次探针验证」） | 0（已实证） | **已追认闭环** |

**追认范围（BOSS 明示，不得扩大解释）**：仅限**还原探针 A 那一行**；净 diff 为零；
**不构成解冻先例**、不授权任何 WPF 功能演进。今后同类门禁自检**一律按上述合规路径事前取得授权**，
不得再援引本次追认当作「探针可免授权」的依据。

## 6. 恢复 WPF 出包能力（四步，缺一即降级）

1. 先走第 5 节解冻流程；
2. 把 `.github/workflows-archive/release-win.yml` 移回 `.github/workflows/`；
3. **必须同时 revert `windows/ClashBarX.sln` 的改造提交**——该 sln 已改造为 Core+Core.Tests 专用，
   不含 App/App.Tests；不 revert 则归档件里 `dotnet test windows/ClashBarX.sln` 那一步只跑共享内核，
   （**不写行号**：头部注释增删会使行号漂移，原引 `:148` 已漂到 `:169`，按命令文本定位）
   **WPF App 与 App.Tests 把关静默消失**，恢复出来的是「能出包但无测试门槛」的降级形态；
4. 跑全套并真机回归托盘/安装器。

## 7. 参考源价值与衰减警示

**为什么冻结而不删除**（可复现口径，统一引这组数字，**不得再用旧稿的「44 处」**）：

```sh
grep -rn "源：WPF" windows-avalonia/src --include='*.cs' --include='*.axaml' | wc -l   # 23
grep -rn "WPF"     windows-avalonia/src --include='*.cs' --include='*.axaml' | wc -l   # 72
grep -rnE "源：(Swift|Mac)" windows-avalonia/src --include='*.cs' --include='*.axaml' | wc -l  # 2
```

即 Avalonia 源码有 **23 处「源：WPF」注释**（含 WPF 字样 72 行；「源：Swift/Mac」仅 2 处）——
**WPF App 层是 Avalonia 的主参考源**，不是 Mac Swift。另有：
- `AVALONIA_FR_BASELINE.md:10`：FR 锚点口径＝WPF `MainWindow.xaml:行号` 实码；
- `windows-avalonia/VISUAL_TUNING_LOG.md`／`VISUAL_ALIGN_PLAN.md`：多处 WPF 实码锚；
- WPF `App.xaml.cs` 3769 行行为参考实码。

删除即全部悬空成死链，故冻结保留。

> 口径说明：另有「仅注释行 70 行」与「全文件 74 行（72＋csproj 2 行）」两种统计范围，
> 三者都没算错，差别只在范围。**统一引 23／72／2 这组＋上面三条命令**。

**衰减警示（预期，不是缺陷）**：WPF App 冻结后不再演进，而共享 Core 会继续演进 →
**App 参考源与 Core 的编译一致性不再维护**。阶段 1 表现为 App.Tests 步可能编译失配红；
阶段 2 后 WPF 全无构建，失配不再可见但参考实码与实际 Core API 逐渐脱节。
**处置规则**：**不得让 Core 演进被 WPF 阻塞**——失配时按第 4 节豁免不触发清债，
由协调席裁定「提前进入阶段 2」或「一次性最小兼容修复（走解冻流程）」，呈 BOSS 知会。

## 8. WPF 期规格书清单（历史身份，内容不改）

以下五本均为 WPF 期文档，**统一标注历史身份**，不代表当前 Windows 形态：

| 文档 | 说明 |
|---|---|
| `windows/MIGRATION-GUIDE.md` | WPF 期开工规格。**§1/§8 仍是 `LayeringGuardTests` 的分层红线源头**（Core 仍在，红线仍真）；§9 已知接受项继续有效 |
| `ISSUE3_WINDOWS_SPEC.md` | 订阅合并管道 WPF 实现规格 |
| `SERVICE_CHECKS_WINDOWS_SPEC.md` | 服务连通性检查 WPF 实现规格 |
| `PROXYGUARD_V2_WINDOWS_SPEC.md` | 自动代理守护 v2 WPF 实现规格 |
| `SYSTEMPROXY_AUTO_ENABLE_WINDOWS_SPEC.md` | 启动自动开系统代理 WPF 实现规格 |

其中「Core 层零 Win32/WPF 依赖」类红线表述**因 Core 仍在而依然为真**，不必因退役改写。
Windows 现行规格见 `windows-avalonia/`、`AVALONIA_UI_DESIGN_SPEC.md`、`AVALONIA_FR_BASELINE.md`。

## 9. 冻结强制的覆盖边界（诚实呈报）

`frozen-guard.yml` 只在 **GitHub Actions** 生效。**Gitee 镜像侧（`folowind/clashbarx`，
小T 的开发入口）无强制门禁**，靠流程约束：推 Gitee 前须经 GitHub CI 或协调席核改动面。
改动最终落 GitHub 时会被拦，风险有限，但**不得静默假称「全冻结」**。

## 关联

- **IL3HVD**：WPF 正式退役（本文件所属件）
- **IL3HVN**：发版门槛补 Core.Tests（第一层，已随阶段 1 落地）＋ App.Tests 247 用例全量平移（第二层，阶段 2 闸门）
- **IL3HVE**：Avalonia 异步异常点状补强（**先于平移施工**）
- **IL3HUY**：NU1701 知情接受记录（已关件，见 `MIGRATION-GUIDE.md` §9.1）
- **IL29G5**：Avalonia 形态与视觉轨（BOSS 已真机验收通过）
