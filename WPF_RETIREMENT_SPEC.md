# WPF 保底轨正式退役 实施方案（设计稿 r5.1・**已定稿**）

> **【2026-12-27 修订】BOSS 指令「旧版本 Windows 代码彻底下线」超越本稿冻结口径：WPF 源码已删除（非冻结保留），exe 更名 `ClashBarX.exe`（去 Avalonia 后缀），`windows-avalonia/` 目录并入 `windows/`。删除授权与执行记录见 IL6BUZ 回执。**

> 状态：**评审闭环完成，已定稿，可派施工**
> **r5.1 修订（2026-12-17，阶段 1 施工后自查）**：V6 判据写错已改（不得用 `gh workflow list` 判停用）
> ＋新增 §5.1 归档过渡态＋§3.2 与归档件头部同族口径补齐＋§9 第 8 条纠正项。
> **施工面零变更**（只改验收判据与文档口径）。修订块快速复核 verdict **With fixes**
> （2 Important＋6 Minor）**已逐条处置闭环**（I-2 经 BOSS 2026-12-17 追认闭环），见 §13。
> 闭环链：第 1 轮 **No**（1 Critical＋11 Important）→ 逐条处置 → 第 2 轮 **With fixes**（2 Important＋6 Minor，
> 上轮 12 条经评审员本机实证确认全部真修、无一假修，M-15 反驳被接受）→ 处置 → **快速复核 Yes（放行定稿）**
> 累计处置：1 Critical＋13 Important＋17 Minor，全部闭环（§11／§12）
> 裁定：BOSS 2026-12-17「正式退役」（Gitee **IL3HVD**）；D1＝口径 1 全量平移（BOSS 同日拍板）
> 协调席：小M　勘察：explore-worker 影响面报告＋Avalonia 异步同族报告（均经协调席抽验）
> 评审：review-worker 第 1 轮 **No**（1 Critical＋11 Important＋Minor），处置见 §11
> 关联：**IL3HVN**（发版门槛缺口＋全量平移，第一层并入本稿阶段 1）、**IL3HVE**（Avalonia 异步点状补强，
> 稿已升 **r3.1**、施工回执已交、B8／B11 返工中；施工先于平移，见 §4.2）、IL3HUY（NU1701 已按 B 接受记录并关件 @ `4a75d9d`）、IL29G5（视觉轨 BOSS 已验收通过）

## 0. 背景与裁定依据

**发货面早已切换**：v1.3.0 起 Windows 正式发布形态是 Avalonia + NativeAOT。
`release-both.yml` 的 build-windows job 只构建 `windows-avalonia/`（测试 sln :316、portable :322、
installer :331、sha256 :339），版本号读 Avalonia csproj（:97）。CHANGELOG v1.3.0 原文：
「Windows 界面全量切换 Avalonia + NativeAOT 新形态」「WPF 旧界面保留为保底双轨（发版切换归批4）」。

**工程面没退役（精力误投的机制根因）**：`windows-ci.yml:42` 仍 `dotnet test windows/ClashBarX.sln`；
`release-win.yml` 仍是 WPF 单平台补发/回退通道。于是 WPF 告警持续进 CI 注解面，撞零遗留纪律
「当批清完」，把 IL3H6P／IL3HFP／IL3HUY 三件清债机制性吸进退役轨。其中 IL3HFP 纯改 WPF 私有
App 层（5 文件、150 处改造＋一轮返工），收益只是注解归零——投入产出失衡。

**退役的又一条实证**：commit `4a75d9d`（仅文档＋csproj 注释）触发 run 49923732043，首轮 full-tests
failure，根因＝WPF 私有 `MihomoProcessManagerTests.Job兜底_仅关闭Job句柄进程树被系统终结` 时序偶发
（上一轮同代码 247 全绿仅 3s，本轮该用例单独 24s 超时），rerun 后双 job success。
该 flaky 早在 win-v1.0.0 记档「待放宽系统终结等待预算」一直没治——**退役轨的 flaky 在拦发货轨的门禁**。

> **病根定义（本稿的治本判据）**：机制根因是「WPF 告警/flaky 进 CI 门禁 → 触发零遗留清债义务」。
> 只摘构建步而不断这条义务链，就是治标。故本稿必须同时落**过渡期豁免口径**（§4.1）。

## 1. 目标与非目标

**目标**
1. WPF 私有代码与产物链退出 CI 与发版门禁，今后其告警不再进零遗留范围。
2. `windows/` 的 WPF 私有部分**冻结只读保留**（不删除），保住 Avalonia 的参考源与文档锚点。
3. 共享内核 `ClashBarX.Core` 与其 539 用例回归网**零损伤**，并补进发版门槛（IL3HVN 第一层）。
4. 冻结具备**可执行强制**（不只是文档声明），解冻须 BOSS 明示。
5. 文档与实态一致（消除「双轨并存／CI 照常／选型已定 WPF」等失真表述）。
6. **平移完成前不出现覆盖真空窗口**（§4.1 两阶段）。

**非目标**
- 不删除任何 WPF 源码（删除会悬空 Avalonia 源码中 **23 处「源：WPF」注释**与 FR/视觉文档锚点，口径见 §2.2）。
- 不移动 `ClashBarX.Core` 出 `windows/`（纯成本：Avalonia sln:7、csproj:30、CI:26、
  check-anchors.py:39-42、Core.Tests csproj:25 全链要改）。
- 不在本稿做 Avalonia VM/Services 补测的**实施**（BOSS 已拍口径 1 全量平移，由 IL3HVN 独立任务书承接）；
  本稿负责其**顺序与门禁衔接**（§4.1／§4.2）。
- 不动 Mac 线（`Sources/`、`Scripts/`、`Tests/ClashBarTests`、`release-dmg*.yml`、`Makefile`）。
- 不改 CHANGELOG 已发布章节（历史记录）。

## 2. 影响面三分类（勘察产出＋协调席抽验＋评审更正）

### 2.1 必须保留（Avalonia／共享依赖）

| 对象 | 保留理由（锚点） |
|---|---|
| `windows/src/ClashBarX.Core/`（71 文件 10098 行） | `windows-avalonia/ClashBarX.Avalonia.sln:7` ＋ `ClashBarX.Avalonia.csproj:30` 双引用 |
| `windows/tests/ClashBarX.Core.Tests/` | `windows-ci.yml:26` ubuntu 保留步；`LayeringGuardTests.cs:5-7` 分层红线；`tools/check-anchors.py:39-42` 四条门禁锚点；`Core.csproj:10` InternalsVisibleTo 配对 |
| `windows/.gitignore` | Avalonia 构建 Core 必写 `windows/src/ClashBarX.Core/bin|obj`（ProjectReference 机制），靠它挡 untracked |
| `windows/MIGRATION-GUIDE.md` | `LayeringGuardTests.cs:5` 引其 §1/§8 为红线源头；§9/§9.1 是 BOSS 拍板的 NU1701 裁定记录 |
| `windows/scripts/generate-app-icon.ps1` | **双重身份，须说清**：①作为 WPF 私有物**冻结只读**（不改其内容）②作为**工具仍可用**——脚本已参数化 `-AppRoot`（:9），Avalonia 四个 tray ico 同名同源，**调用它再生 Avalonia 资产不算解冻**（调用不修改脚本本身）。故「冻结」与「保留可用」不矛盾（详见 §3.6） |

### 2.2 冻结只读保留（WPF 私有，不删）

**阶段 1 起冻结**：`windows/src/ClashBarX.App/`、`windows/installer/`（4 文件）、
`windows/prototypes/ui-draft.html`（**全仓零引用**；Avalonia 视觉基线在根 `design-mockup/`，
不在 `windows/` 内）、`windows/scripts/`。

**阶段 2 终态冻结项**：`windows/tests/ClashBarX.App.Tests/`——阶段 1 它仍是**活资产**
（作为平移基线对照网在 CI 执行，且可能需要修复），故**阶段 1 的 frozen-guard paths 不含该目录**，
阶段 2 摘步时同笔加入（评审 I-9 采纳）。

冻结保留的价值（**可复现口径，评审 I-1 采纳更正**）：
- Avalonia 源码「源：WPF」注释 **23 处**；含 `WPF` 字样的行 **72 行**；「源：Swift/Mac」**2 处**
  → WPF App 层是 Avalonia 的主参考源。复现命令：
  ```sh
  grep -rn "源：WPF" windows-avalonia/src --include='*.cs' --include='*.axaml' | wc -l   # 23
  grep -rn "WPF"     windows-avalonia/src --include='*.cs' --include='*.axaml' | wc -l   # 72
  grep -rnE "源：(Swift|Mac)" windows-avalonia/src --include='*.cs' --include='*.axaml' | wc -l  # 2
  ```
  （原稿沿用勘察报告的「44 处／3 处」**不可复现，已废弃**；评审报 70 行与本席实测 72 行差 2 行，
  以本席上述命令为权威口径。）
- `AVALONIA_FR_BASELINE.md:10` 的 FR 锚点口径＝WPF `MainWindow.xaml:行号` 实码；
  `VISUAL_TUNING_LOG.md`／`VISUAL_ALIGN_PLAN.md` 多处 WPF 实码锚；WPF `App.xaml.cs` 3769 行行为参考实码。
  删除即全部悬空成死链。

**衰减呈报（评审 M-6 采纳）**：WPF App 冻结后不再演进，而共享 Core 会继续演进 →
WPF App 可能**编译失配**。阶段 1 表现为 App.Tests 步红；阶段 2 后 WPF 全无构建，失配不再可见但
参考实码与实际 Core API 逐渐脱节。**处置规则**：若阶段 1 因 Core 演进致 App 编译失败，
**不得让 Core 演进被 WPF 阻塞**——按 §4.1 豁免口径不触发清债，并由协调席裁定「提前进入阶段 2」
或「一次性最小兼容修复（走解冻流程）」，呈 BOSS 知会。

### 2.3 需改造

`.github/workflows/windows-ci.yml`、`.github/workflows/release-win.yml`（归档）、
`.github/workflows/release-both.yml`（注释＋补 Core.Tests 门槛）、`windows/ClashBarX.sln`、
`windows-avalonia/README.md`、`ClashBarX.Avalonia.csproj`（注释＋重复 Version）、
`windows/MIGRATION-GUIDE.md`（头部退役声明＋§9.1 补注）、`PLATFORM-ROADMAP.md`、
`docs/content/docs/about.mdx`、`CHANGELOG.md`（**需新建 Unreleased 节**，现顶部直接是 `## v1.3.0`）、
新增 `windows/FROZEN.md`、新增 `.github/workflows/frozen-guard.yml`、新增 `windows-avalonia/tools/ICONS.md`。

## 3. 逐项改法（精确到文件与改后形态，**分阶段**）

### 3.1 `windows-ci.yml`（评审 C-1：必须分两版，否则照稿施工会造成覆盖真空）

**阶段 1 改法**
- **摘除** :41-42 的 `Run all tests`（`dotnet test windows/ClashBarX.sln`）整步。
- **新增一步**（落在 **`full-tests` job，`runs-on: windows-latest`**，置于 :44-45 Avalonia 步之后）：
  ```yaml
      - name: Run WPF App tests (translation baseline, temporary)
        run: dotnet test windows/tests/ClashBarX.App.Tests --configuration Debug
  ```
  **job 归属必须写死**（评审 M-12）：App.Tests 是 `net8.0-windows` + `UseWPF=true` 工程，
  **ubuntu 跑不了**，只能在 windows-latest。
- **保留不动** :25-26（ubuntu Core.Tests，分层红线）与 :44-45（Avalonia tests）。
- **保留** :8 的 `paths: ['windows/**', ...]`——Core 仍在 `windows/` 下，Core 改动必须触发 CI。
- **注释文案（阶段 1 版）**：:13「LayeringGuard + 211 用例」→ 539（CI 展开口径）；
  :28-30 `full-tests` 注释 →
  「Windows 全套：Avalonia 发货轨（App + 共享 Core + Avalonia.Tests）。WPF **产品 sln** 已退出 CI；
  App.Tests 作为平移基线对照网**暂留**（IL3HVN 阶段 2 摘除）。其依赖构建产生的 WPF 告警与 NU1701
  按 IL3HVD 退役裁定**豁免**，不进零遗留清债。」
  **不得写「WPF 不再进 CI」**——阶段 1 该表述为假（评审 C-1）。

**阶段 2 改法（IL3HVN 平移验收通过后，由其收尾工单执行）**
- 摘掉阶段 1 新增的 App.Tests 步。
- 注释改终态文案：「WPF 轨已退役冻结，不再进 CI」。
- frozen-guard paths 同笔加入 `windows/tests/ClashBarX.App.Tests/**`。

**job 名 `full-tests` 不改**（避免历史 run 对照与分支保护 required check 失配）。

### 3.2 `release-win.yml` 归档停用

- **移到** `.github/workflows-archive/release-win.yml`（GitHub Actions 只加载 `.github/workflows/`，
  移走即停用，文件与历史完整保留）。**「停用」有过渡态**：workflow 注册与 `workflow_dispatch`
  以**默认分支 main** 上的文件为准，main 未同步前该通道仍可被手动触发——见 §5.1 与 V6 修正判据。
- 头部补注释：退役日期、IL3HVD、**恢复方法（评审 I-5 采纳，须完整）**：
  1. 先走解冻流程（BOSS 明示＋`[unfreeze]`）；
  2. 移回 `.github/workflows/`；
  3. **必须同时 revert `windows/ClashBarX.sln` 的改造提交**——否则恢复后归档件里
     `dotnet test windows/ClashBarX.sln` 那一步（**不写行号：头部注释增删会使行号漂移，
     原引 :148 已漂到 :169，复核 M1 抓出；治本改为按命令文本定位**）
     跑的是已改造的 sln（只含 Core+Core.Tests），**WPF App 与 App.Tests 把关静默消失**，
     恢复出来的是「能出包但无测试门槛」的降级形态；
  4. 恢复后须跑全套并真机回归托盘/安装器，因 WPF 代码已冻结不再演进，回退能力随时间衰减。
- 不删文件（保留考据与应急恢复路径）。

### 3.3 `release-both.yml`（含 IL3HVN 第一层）

- :313 注释「WPF 保底轨留仓库不发资产」→「WPF 轨已退役冻结（IL3HVD），留仓库作参考源不发资产」。
- **新增一步**（在 :316 `Run all tests` 之后、Build portable 之前）：
  ```yaml
      - name: Run shared Core tests
        shell: pwsh
        run: dotnet test windows/tests/ClashBarX.Core.Tests --configuration Release
  ```
  理由：Avalonia 直接 ProjectReference 引用 Core，Core 是发货轨业务内核，其 539 用例原先
  **从不参与发版把关**（发版门槛只跑 Avalonia sln 的 12 个环境隔离用例）。补此步使 Windows
  发版门槛与 Mac 侧「swift test 全量」口径对等。
- 其余（:97 版本号、:322/:331 installer、:339-353 产物）**不动**。

### 3.4 `windows/ClashBarX.sln`

改造为**共享内核专用 sln**。**待删行须点名全部六组（评审 M-1，漏删 NestedProjects 会留悬空嵌套引用）**：

| 组 | 行 | 内容 |
|---|---|---|
| 1 | :10-11 | `ClashBarX.App` 工程条目＋`EndProject`（GUID `{F78EB4CC-…}`） |
| 2 | :16-17 | `ClashBarX.App.Tests` 工程条目＋`EndProject`（GUID `{FA1F837D-…}`） |
| 3 | :31-34 | `ProjectConfigurationPlatforms` 内 App 的四行（Debug/Release × ActiveCfg/Build.0） |
| 4 | :39-42 | 同节内 App.Tests 的四行 |
| 5 | :46 | `NestedProjects` 内 App → src 虚拟文件夹的嵌套行 |
| 6 | :48 | `NestedProjects` 内 App.Tests → tests 虚拟文件夹的嵌套行 |

保留 Core（:8-9、:27-30、:45）与 Core.Tests（:14-15、:35-38、:47）；`src`/`tests` 虚拟文件夹
（:6-7、:12-13）保留（仍有子工程）。文件名不改（避免锚点断裂）。
**等价判据**：删后全文 grep 两个待删 GUID **零命中**（防漏删任一组）。
**须核**：Core.Tests 对 Core 的相对路径与 `InternalsVisibleTo` 配对不受影响（两者均为工程级配置，
不依赖 sln）。sln 不在冻结清单内，允许改。

### 3.5 冻结的可执行化（新增两件）

**`windows/FROZEN.md`**（退役声明）须含以下**九项**（逐项对应评审意见，缺一即口径不齐）：
1. 退役裁定与日期、IL3HVD/IL3HVN/IL3HVE 关联。
2. 冻结清单（§2.2，**标注阶段态**：阶段 1 起冻结 / 阶段 2 终态冻结 App.Tests）。
3. 必须保留清单与理由（§2.1，**含图标脚本双重身份**：冻结内容≠禁止调用，评审 M-2）。
4. **过渡期豁免口径**（§4.1）＋**豁免记录表**（run id／第几次 rerun／结论／裁定，评审 N-3）。
5. 解冻流程（BOSS 明示＋commit message 带 `[unfreeze]`＋议题记明授权；超 20 提交须写 head commit）。
6. 恢复 WPF 出包的完整步骤（§3.2 四步，含必须 revert sln 改造）。
7. 参考源锚点价值与**衰减警示**（§2.2）：统一引 **23／72／2** 三口径＋§2.2 三条命令，
   **不得再出现「44 处」旧数字**（评审 Recommendation 2）；明写「App 参考源与 Core 的编译一致性
   不再维护，属冻结固有衰减」（评审 M-6）。
8. **WPF 期规格书清单**（评审 M-7）：`windows/MIGRATION-GUIDE.md`、`ISSUE3_WINDOWS_SPEC.md`、
   `SERVICE_CHECKS_WINDOWS_SPEC.md`、`PROXYGUARD_V2_WINDOWS_SPEC.md`、
   `SYSTEMPROXY_AUTO_ENABLE_WINDOWS_SPEC.md` ——统一标注**历史身份**（内容不改，
   其中 Core 零 WPF 依赖类红线因 Core 仍在而依然为真）。
9. **冻结强制的覆盖边界**（评审 M-8／D10）：frozen-guard 只在 **GitHub Actions** 生效，
   **Gitee 镜像侧（`folowind/clashbarx`，小T 开发入口）无强制**；靠流程约束——
   推 Gitee 前须经 GitHub CI 或协调席核改动面。改动最终落 GitHub 时会被拦，风险有限但**不得静默**。

**`.github/workflows/frozen-guard.yml`**（轻量门禁，评审 I-2/I-3 采纳重写）：

```yaml
name: Frozen Guard
on:
  push:
    branches: [integration, main]
    paths:
      - 'windows/src/ClashBarX.App/**'
      - 'windows/installer/**'
      - 'windows/prototypes/**'
      - 'windows/scripts/**'
      # 阶段 2 追加：'windows/tests/ClashBarX.App.Tests/**'
jobs:
  guard:
    runs-on: ubuntu-latest
    steps:
      - name: Check unfreeze authorization
        shell: bash
        env:
          COMMIT_MESSAGES: ${{ toJSON(github.event.commits.*.message) }}
          HEAD_MESSAGE: ${{ github.event.head_commit.message }}
        run: |
          if printf '%s\n%s' "$COMMIT_MESSAGES" "$HEAD_MESSAGE" | grep -qF '[unfreeze]'; then
            echo "解冻标记在位，放行。授权须已在 Gitee 议题记明 BOSS 明示。"
            exit 0
          fi
          echo "::error::触碰 WPF 冻结路径且无 [unfreeze] 授权标记。解冻流程见 windows/FROZEN.md。"
          exit 1
```

设计要点（逐条对应评审意见）：
- **不用 `github.event.before→sha` 做 diff**（评审 I-2）：force-push 后 before 可能成孤儿不可 fetch、
  首推多提交时 `HEAD~1` 只覆盖一条、且需 `fetch-depth` 配合。**改为事件层 `paths` 过滤**——
  GitHub 已保证只有触碰冻结路径的 push 才触发本 workflow，故 job 内**只需判有无授权标记**，
  无需自己算 diff，上述不可靠场景全部消失，也不需要 checkout。
- **`[unfreeze]` 取哪条 message（评审 I-3）**：取 push 载荷 `commits[*].message` 全体
  ＋ `head_commit.message` 兜底，任一含标记即放行。**已知限制须写明**：GitHub push 载荷
  `commits` 数组上限 20 条，超过 20 提交的推送**须把标记写在 head commit**。
- **注入安全**：commit message 经 **env 变量**传入并加引号，**不得**把 `${{ }}` 直接插进 run 脚本
  （commit message 可含 shell 元字符）。
- **授权真实性边界（诚实呈报）**：guard 只做机械拦截，`[unfreeze]` 是否真获 BOSS 授权靠议题记录约束，
  workflow 本身无法验证授权真伪。
- 阶段 1 paths **不含 App.Tests**（评审 I-9，它仍是活资产）；`windows/ClashBarX.sln`、
  `MIGRATION-GUIDE.md`、`.gitignore`、`FROZEN.md` 也不在 paths 内（允许改的共享/文档面）。

### 3.6 图标再生成能力（纠正勘察结论后的处置）

**不改造 WPF 脚本**（随冻结保留，调用它不算解冻）。新增 `windows-avalonia/tools/ICONS.md`：
- 四个 tray ico 再生成：
  `powershell -NoProfile -File windows/scripts/generate-app-icon.ps1 -AppRoot windows-avalonia/src/ClashBarX.Avalonia`
  → 产 `Assets/tray.ico`、`tray-run.ico`、`tray-sleep.ico`、`tray-tun.ico`（与 Avalonia csproj:36-39 逐名对应）。
  副作用：会在 Avalonia 工程根多产一个 `app.ico`（Avalonia 不用它，`ApplicationIcon` 指
  `Assets\tray.ico`，csproj:13）→ 文档注明可删或忽略。
- `Assets/app.png`（csproj:41，标题栏图标，口径＝「tray.ico 64px 帧转 PNG」）**不在脚本产出范围**，
  文档记录来源与手工再生步骤；**不补脚本**（D5 已定，零产品改动）。
- **待 Windows 席实跑验证**（Mac 侧无 System.Drawing/Windows PowerShell）→ V7。

### 3.7 文档同步

| 文件 | 改法 |
|---|---|
| `PLATFORM-ROADMAP.md:11` | Windows 行「C# / .NET 8 + WPF｜选型已定，待 macOS 发版后开工」→「Avalonia 11.3.23 + NativeAOT（v1.3.0 起发货形态）；WPF 保底轨已退役冻结（IL3HVD）」 |
| 同文件 **:19**（架构分层图的 `ClashBarX.App (WPF)` 行）与 **:25-32**（`### 为什么是 WPF（排除项一览）` 标题＋排除项正文）——评审 M-4 更正锚点 | 加**历史注记**（原文保留作决策考据，标题下标「以下为 v1.0.0 期选型论证，已被 Avalonia 重写取代」）；:19 架构图行补注「WPF 层已退役冻结，现为 ClashBarX.Avalonia」。**不删历史** |
| `docs/content/docs/about.mdx:6` | 「v1.1.0 起提供 Windows 版（WPF + .NET 8）」→ v1.1.0 起提供 Windows 版，v1.3.0 起界面为 Avalonia + NativeAOT |
| `windows-avalonia/README.md:3-5` | 「双轨并存…WPF 轨与 CI 照常」→「WPF 轨已退役冻结（IL3HVD），产品 sln 不再进 CI（App.Tests 平移基线暂留至 IL3HVN 阶段 2）；本目录为 Windows 唯一发货形态。共享内核仍引用主线 windows/src/ClashBarX.Core」 |
| 同文件 **:1 标题**（评审 M-11） | 「（IL29G5 批2+批3a WIP）」已过时（批3 随 v1.3.0 发布）→ 改「Windows 发货形态（v1.3.0 起）；WPF 保底轨已退役冻结」。**历史小节处置须显式声明**：`:58 批3a 工作现场（2026-12-12 暂停待新设计）`、`:99 批3 A+B壳 工作现场`、`:243 批 A 视觉返工工作现场` 等**保留作考据**，在标题下加一句「以下『工作现场』小节为历史过程记录，不代表当前状态」——**不得只改标题留小节口径残**（评审 M-11 补充提醒） |
| `ClashBarX.Avalonia.csproj:29` | 注释「与 WPF 版同一 Core 工程，双轨并存」→「主线共享内核（WPF 轨已退役冻结，Core 仍原位共享）」 |
| `windows/MIGRATION-GUIDE.md` 头部 | 加退役声明块：本册为 WPF 期开工规格，**已冻结保留**；§1/§8 仍是 `LayeringGuardTests` 的分层红线源头（Core 仍在），§9 已知接受项继续有效；现行规格见 `windows-avalonia/` 与 `AVALONIA_UI_DESIGN_SPEC.md` |
| 同文件 §9.1 | 补注：WPF 已退役冻结 → **复核触发条件 1（升 net10）在冻结期失效**；条件 2/3/4 仅在解冻后才可能触发。记录留档不删 |
| `CHANGELOG.md` | **需新建 `## Unreleased` 节**（评审 I-7：现顶部直接是 `## v1.3.0`，无 Unreleased 节）。新增 🚀 WPF 保底轨正式退役（CI 摘面、发版通道归档、代码冻结保留作参考源）；🚀 发版门槛补共享内核 539 用例。**已发布章节不动** |

### 3.8 顺手清（发货轨、零风险、勘察外新发现）

`ClashBarX.Avalonia.csproj` **有两个 `<Version>1.3.0</Version>`（:7 与 :15）**。现值相同故无害，
但 `release-both.yml:97` 用 `grep -oP '(?<=<Version>)[^<]+' | head -n 1` 取**第一个**——
两处一旦不一致，发版版本号会静默取错。

**改法（评审 M-5：连带注释去向须说明）**：删 **:14-15 两行**（:14 是「应用版本（关于窗
「ClashBarX v{版本}」与状态栏版本项同源）：协调席定值 1.3.0（CHANGELOG 顶部 Unreleased=v1.3.0 在途，§14.8）」
注释，:15 是重复 Version）。**:14 注释里有价值的信息（关于窗与状态栏版本项同源）合并进 :6 的注释**，
其余内容（「Unreleased=v1.3.0 在途」）**已过时**（v1.3.0 已发布、CHANGELOG 顶部现无 Unreleased 节）故不保留。
保留 :7 的 `<Version>`（其 :6 注释已写明「安装器/便携/工作流产物名读此值」）。
**授权记录见 §8 D9**。

## 4. 覆盖真空处置（IL3HVN）

**第一层（本稿阶段 1 施工）**：发版门槛补 Core.Tests 539（§3.3）。Core 回归网在
push CI（ubuntu :26）与发版门槛双覆盖，**无真空**。

**第二层：BOSS 2026-12-17 拍板＝口径 1「逐类平移对等 247 用例」**（最全口径，接受发版推后）。

**精确口径（评审 M-15 采纳，但其理由部分反驳）**：`windows/tests/ClashBarX.App.Tests/` 下
`.cs` 共 **26 个**，构成为 **25 个测试文件（全在 `Core/`，逐个含 `[Fact]`/`[Theory]`）
＋1 个辅助 `TestInfrastructure/AppTestHelper.cs`**。
（评审称「26 含 csproj/AssemblyInfo」**不准确**：`find -name '*.cs'` 不含 csproj，
且该工程**无 AssemblyInfo.cs**——本席实测非 `Core/` 的只有 `AppTestHelper.cs` 一个。
结论「26 个测试文件口径微偏」成立，理由更正。）
用例数：`[Fact]`+`[Theory]` 属性 **211**，CI 展开 **247**。**验收一律以 CI 展开数为准**。

**筛除与复刻口径（评审 I-10 采纳）**：
- WPF 专属项可筛（如 `FireAndForgetHelperTests` 4 用例系 WPF Dispatcher 封装专属），
  但**断言意图**「异步失败不逃逸＋有日志」在 Avalonia 仍适用，须以 Avalonia 形态**复刻**；
  **复刻项计入应移数**（形态转换不是删除）。对照表口径写死：`应移数 = 直接平移 + 重写 + 复刻`，
  `筛除数` 单列且逐条给理由。
- **不得整类静默丢弃**；不得把 WPF 侧的**弱断言**（`Assert.True(true)` 形式）与**长期 flaky**
  （`Job兜底_仅关闭Job句柄进程树被系统终结`）一起搬过去——须治本。

### 4.1 施工顺序（两阶段，杜绝覆盖真空窗口）——**协调席裁定，呈 BOSS 知会**

若先摘 App.Tests 再平移，中间会出现 **247 用例无人跑**的真空窗口（违硬约束）；
若「先平移后摘步」单阶段，则退役推迟整个平移周期，期间 WPF 告警持续触发清债义务，
**最违背 BOSS「别再往退役轨投精力」的原话**。故**两阶段是唯一同时满足「退役尽快生效」与
「覆盖零真空」的解，协调席直接定两阶段**（评审 Recommendation 2 采纳：不再把工程执行细节抛回 BOSS）。

**阶段 1（本稿施工）**
- §3.1 阶段 1 改法（摘 sln 整步 ＋ 新增 App.Tests 单跑步，落 windows-latest）。
- §3.2 归档、§3.3 发版门槛补 Core.Tests、§3.4 sln 改造、§3.5 FROZEN.md＋frozen-guard、
  §3.6 ICONS.md、§3.7 文档同步、§3.8 csproj 清理。

**阶段 1 的目标达成度（诚实表述，评审判定 2 采纳）**：
- **已达成**：WPF **产品 sln** 退出 CI；WPF 发版通道归档；WPF 产品代码冻结；
  共享内核回归补进发版门槛；文档与实态一致。
- **未达成（过渡态）**：App.Tests 仍 ProjectReference 构建 WPF App（`App.Tests.csproj:25` →
  `App.csproj`，`App.csproj:13` 引 `H.NotifyIcon.Wpf 2.4.1`），故 **WPF App 仍在 CI 上被编译**，
  **CS 告警与 NU1701 仍进注解面**，且 §0 那条 flaky（正是 App.Tests 的用例）**仍拦 windows-ci 门禁**。
  目标 1 在阶段 1 **只达成一半**，到阶段 2 才完全达成。

**过渡期豁免口径（评审 I-8 采纳——这是断病根的关键，缺它就只是治标）**：
> 阶段 1 期间，App.Tests 依赖构建产生的 **WPF 编译告警与 NU1701**，以及 **App.Tests 自身的时序 flaky**，
> 按 **IL3HVD 退役裁定豁免**：不进零遗留清债范围、不触发 IL3HFP 式清债派工。
> flaky 处置口径＝`gh run rerun --failed` 重跑确认偶发（**锁定预算：同一 run 最多重跑 2 次**）。
> **执行主体与计数（评审 N-3）**：由**协调席**执行重跑，并把「run id ／ 第几次重跑 ／ 结论」
> 记入 `windows/FROZEN.md` 的豁免记录表；**同一 run 第 3 次仍红即停**，呈报 BOSS 裁定
> （不得无限重跑刷绿）。**不得**用 NoWarn／放宽断言／删测试消警。
> 本豁免写入 `windows/FROZEN.md` 与 `windows-ci.yml` 注释，并呈 BOSS 知会。
> **这不是压制**——压制是消掉信号，豁免是信号保留但不再触发清债义务，且明文记档有期限（至阶段 2）。

**阶段 2（IL3HVN 平移验收通过后，由其收尾工单执行——评审 M-13）**
- 摘 App.Tests 步、注释改终态、frozen-guard paths 加入该目录、更新 FROZEN.md 与本稿状态。
- 记明平移覆盖率与筛除/复刻清单（逐类交代）。

**阶段 2 验收闸门（评审 I-10 采纳，改为客观可验）**
1. **应移数基线前置锁死**：在 **IL3HVN 任务书定稿时**（平移动工之前）按 25 个测试文件逐类锁定
   「应移 N 条 / 筛除 M 条＋逐条理由 / 复刻 K 条（计入应移）」，任务书定稿即冻结该基线；
   验收只对照基线，**禁止平移方事后定义应移数**（否则「已移＝应移」永远达标，闸门失效）。
   **基线数值（映射勘察＋协调席抽验＋BOSS D11 裁定后确定）**：
   `应移 247 ＝ A 直接平移 204 ＋ B 需重写 35 ＋ C 自启 4（D11 已拍加注入点）＋ E 复刻 4（IL3HVE 承接）`；
   **筛除 0**。口径一律 CI 展开数（199 Fact＋48 InlineData＝247，本席 grep 复核）。
2. **筛除清单须协调席初审 ＋ 随基线呈 BOSS 拍板**（防筛除滥用凑数）。
3. **用例数口径写死 CI 展开数**（不得混用 211 属性数放宽）。
4. **断言强度可验（执行方与范围写死，评审 N-2）**：对照表加一列「关键 Assert 逐条映射
   （原断言 → 新断言）」＋ **golden-failure 抽查**（人为注入同类错误，新用例必须失败）。
   **执行方＝Windows 席（小Y／小T）**——需真跑 Avalonia 测试，协调席本机无 dotnet 跑不了，
   只核结果入对照表。**抽查范围＝每类至少 1 条 ＋ 全部复刻项 ＋ 全部筛除项对应的意图复刻用例**
   （防只抽 1 条走过场）。注入手法与复跑输出须留证入对照表。
5. CI 全绿（Avalonia 侧新用例 + Core.Tests 539 + Avalonia.Tests 12）。
6. **逐类对照表入库**：App.Tests 文件 → Avalonia 测试文件 → 用例映射 → 筛除/复刻理由。

### 4.2 发版绑定与件间施工顺序（评审 I-11 采纳）

- **发版门禁绑定**：BOSS 选口径 1 已接受发版推后 → **下一版（v1.3.1，版本号 BOSS 2026-12-17 拍板，见 D12）
  发版以 IL3HVN 平移验收通过为门禁**。
  此口径须写入 CHANGELOG Unreleased 说明与发版流程文档，**不得到发版时点临时裁决**。
  > **版本号纠正记档（2026-12-17）**：本行原写 `v1.4.0`，系协调席处置评审 I-11「须有发版绑定」时
  > **自行按 semver 推填**，BOSS 从未拍过该号（D8 原文只裁「门禁含平移验收」且标注「呈 BOSS 知会」）。
  > BOSS 质疑「为啥出来个1.4」后拍板 **v1.3.1**。**版本号属发版决策，归 BOSS，协调席不得自填**——
  > 同族全仓触点 4 处（CHANGELOG:10、本稿 §4.2／I-11、平移稿 §0）已一并改正，复查零残留。
- **工作量量级（映射勘察已回，协调席抽验对账成立，N-6 前置条件已满足）**：
  25 测试文件＋1 基建文件；**199 `[Fact]` ＋ 12 `[Theory]`（48 `[InlineData]`）＝ CI 展开 247**
  （本席 grep 逐数复核一致）。分类：

  | 类 | 用例数 | 性质 | 工作量定性 |
  |---|---|---|---|
  | **A 直接平移** | **204** | 改命名空间＋using 即可（7 个文件与 WPF 逐字 diff 仅差 1 行 namespace，其余同构＋additive） | 机械改动，量大但无难度 |
  | **B 需重写** | **35** | `RulesPageViewModel.StatsText` 已被双 chip（`RulesCount`/`RuleSetCount`）取代须换断言；`ProxyGroupViewOptionsTests.GroupIcon_CarriedToRow` 会触发**真实 HTTP 下载＋写真实 %APPDATA% 图标缓存**，须 `ScopedEnv` 重定向数据根 | 中等重写，单文件级局部 |
  | **C 需先改产品代码** | **4** | `Interop/AutostartService.cs` 是 `internal static`、`ValueName` 硬编码 `"ClashBarX.Avalonia"`、`SetEnabled` **恒附加 `--minimized`**（本席亲读 :11-38 核实），无值名/参数注入点 → 照抄测试会**写真实 HKCU Run 键** | 须产品改造＋另行评审，**呈 BOSS 裁定** |
  | **D 筛除** | **0** | 无「断言意图在 Avalonia 完全不适用」的纯 WPF 专属类 | — |
  | **E 无对应物** | **4** | `FireAndForgetHelperTests` 4 例：Avalonia 全仓无 fire-and-forget 安全投递助手（grep `PostUi\|FireAndForget\|SafeLog` 零命中） | **由 IL3HVE 补强件承接**（建 helper＋补 catch），本件不重复施工 |

  **施工排序建议**：基建（`AppTestHelper` 整文件平移＋`ScopedEnv`）→ A 类按文件批量 → B 类 →
  C/E 裁定后收尾。C/E 未裁定不阻塞 A/B，但 **E 不落地则「不逃逸」意图持续裸奔**，须显式标注未闭合风险。
- **基建结论（省一大笔成本）**：**不需要引入 `Avalonia.Headless.XUnit`**——被测 VM 全为
  INotifyPropertyChanged＋RelayCommand 纯逻辑，`RulesPageViewModel.Res` 对 `Application.Current`
  null 安全回退、图标路径的 `InvokeAsync` 在无泵环境只挂起不抛。`InternalsVisibleTo` 已配
  （src `AssemblyInfo.cs:6`）；`[assembly: SupportedOSPlatform("windows")]` 决定**只能 windows-latest**；
  现有 `DisableTestParallelization` **不得移除**（大量文案断言隐式依赖 `CoreL10n.Language` 默认中文）。
  **`ScopedEnv` 是 Avalonia.Tests 既有 internal 基建**（`EnvironmentIsolationTests.cs:10`），
  平移工程复用时须走 `InternalsVisibleTo` 或同构复制——属 IL3HVN 任务书级细节，本稿只提一句（快速复核尾注 2）。
- **定稿前置条件（评审 N-6）**：量级已填入，前置满足。
- **与 IL3HVE 的施工先后**：**IL3HVE 点状补强先做，IL3HVN 平移后做**。理由：平移是对等 WPF 断言，
  而 WPF 清债后「失败有日志＋用户反馈」；Avalonia 现状是静默失败无反馈，若先平移会对着**未补强的行为**
  写断言，补强后又要改断言（双重返工）。先补强再平移，断言一次写对。
  两件施工区域同处 `windows-avalonia/src/`（非冻结面），**不得并行写同一文件**，冲突先呈报协调席。

## 5. 验证口径（可执行，**分阶段**，缺一不可）

| # | 阶段 | 验证项 | 判据 | 执行方 |
|---|---|---|---|---|
| V1 | 1&2 | 共享内核回归零损伤 | **CI `core-tests` job（ubuntu）539 全绿**（`windows-ci.yml:26` 保留步）。**协调席本机无 dotnet SDK（`which dotnet` → not found），不得把「本机跑 dotnet test」写进验收口径** | CI（小M 核 job 级结论） |
| V2 | 1&2 | Avalonia 不受损 | CI `windows-ci` 双 job success；Avalonia tests 12 全绿。**与豁免联动（评审 N-7）**：阶段 1 若 App.Tests flaky 复发致 job 红，先走 §4.1 豁免 rerun 流程，**按预算内最终结果判本项**，不得据首轮红判施工回归 | CI |
| **V3a** | **1** | WPF sln 步已摘、对照网在位 | run 日志**不再出现** `dotnet test windows/ClashBarX.sln`；**出现** App.Tests 单跑步且 **247 全绿**；注解面按**豁免口径**核（NU1701/WPF 告警允许在位，须与豁免清单一致，**不得要求 0 条**） | 小M |
| **V3b** | **2** | 终态摘净 | App.Tests 步消失；注解面 **0 条**（按本轮 job id 核） | 小M |
| V4 | 1 | 发版门槛新增步生效 | `gh workflow run release-both.yml --repo believems/ClashBarX **--ref integration** -f dry_run=true`（评审 I-6：**必须带 `--ref integration`**，否则跑默认分支 main 的旧代码，新步不出现）→ build-windows 日志出现 `Run shared Core tests` 且 539 全绿、不推 tag 不发 release | 小M |
| V5 | 1 | frozen-guard 双向真能拦/PASS | **A/B 提交序列（评审 I-4 采纳，不用临时分支）**：A＝改一个冻结文件（如 `windows/src/ClashBarX.App/App.xaml.cs` 加一行注释），message **不含** `[unfreeze]`，推 integration → guard **FAIL**（预期）；B＝**还原 A 的改动**，message **含** `[unfreeze]`，推 integration → guard **PASS**（预期）。核：A 的 run FAIL、B 的 run PASS、**A 自身 diff 只含该冻结文件那一行、B 自身 diff 只还原该行**（评审 N-4：不用 `git diff A~1 B`，验证窗口若有并发推送会混入他人改动）。**B 必须带标记**，因 revert 冻结改动同样命中 paths——这正好双向验证。**执行窗口须与 V4 dry-run 错开**（评审 Recommendation 3：A 的预期红叉不得被误判为施工回归）。**预期管理（评审 M-10）**：推 A 时 `windows-ci` 双 job **预期仍绿**，只有 frozen-guard 红——该红属预期，**不计入「CI 全绿才提交」纪律**；A/B 收尾后 integration 恢复全绿。**授权前置（r5.1 复核 I-2 采纳，硬约束）**：B 笔还原同样命中 paths 故必须带 `[unfreeze]`，**执行前须取得 BOSS 对「门禁双向自检探针」的明示授权一句话**，并按 `windows/FROZEN.md` **§5.1 合规路径**在议题记明授权来源／范围／净 diff 为零承诺（声明先于 A 笔）；**不得以「技术标记非真实授权」自行放行**——那会把授权链写断、留门禁绕过先例 | 小M |
| V6 | 1 | release-win 归档到位（**判据已修正，见下**） | ①`git ls-tree HEAD .github/workflows/` **不含** release-win.yml；②归档文件在 `.github/workflows-archive/` 且头部有四步恢复说明。**不得用 `gh workflow list` 判「已停用」**——实测（2026-12-17，commit 9394af8）该命令**仍列出 Release Windows active**：GitHub 保留历史 workflow 条目，且 `workflow_dispatch` 以**默认分支 main** 上的文件为准，而 main 尚未同步本次归档（`git ls-tree origin/main` 实证仍在）。**彻底停用随发版合入 main 后达成**，属预期过渡态，非施工缺陷 | 小M |
| V7 | 1 | 图标再生成口径可用 | Windows 席按 `ICONS.md` 实跑 `-AppRoot` 命令，产四个 tray ico 且与现资产字节一致（或差异可解释） | 小Y／小T |
| V8 | 1&2 | Mac 线零影响 | 改动面不含 `Sources/`、`Scripts/`、`Tests/ClashBarTests`、`release-dmg*.yml`、`Makefile`；与本机 8 个未提交 Mac 文件零重叠（逐文件 `git add`，禁 `git add -A`） | 小M |
| V9 | 1 | 文档站解析不坏 | `cd docs && pnpm types:check` 过；`node docs/scripts/parse-changelog.mjs` **不报错**且打印 `wrote N releases`——**N 与 CHANGELOG 已发布版本节数一致**（评审 I-7：该脚本打印的是 **releases 数不是条目数**，原judge「条目数一致」不可执行）；另读 `docs/src/data/changelog.generated.json` 核对已发布版本条目未因新建 Unreleased 节而错乱。**文档站不部署**（BOSS 2026-12-05 已决定放弃） | 小M |
| V10 | 2 | 平移闸门 | §4.1 阶段 2 六条闸门逐条核（应移数基线对照、断言映射列、golden-failure 抽查、CI 展开数、对照表入库） | **Windows 席执行注入与复跑，小M 核报告入对照表**（本机无 dotnet，不得写小M 跑测试） |

**禁压制**：不得用 NoWarn／editorconfig／ruleset／SuppressMessage／丢弃式 `_=` 消告警；
不得靠删测试或放宽断言让门禁变绿。**豁免≠压制**（§4.1 已界定）。

### 5.1 归档停用的过渡态（实测发现，诚实记档）

`release-win.yml` 移到 `.github/workflows-archive/` **只在 integration 生效**。
GitHub 的 `workflow_dispatch` 以**默认分支 main** 上的 workflow 文件为准，main 未同步前
`Release Windows` 仍出现在 `gh workflow list` 且仍可被手动 dispatch。

- **这是分支模型的必然过渡态**（integration → main 随发版同步），**不是施工缺陷**，
  不得为消除它而提前动 main（违分支纪律）。
- **彻底停用判据**：发版合入 main 后，`git ls-tree origin/main .github/workflows/` 不含该文件，
  且 `gh workflow run release-win.yml` 报找不到 workflow。
  **执行方＝协调席；时点＝发版合入 main 的当笔提交后**（复核 M5 采纳：原判据无人认领、无时点）。
- 过渡期风险有限：该 workflow 已是 `workflow_dispatch`-only（无 tag 触发），需有权限者手动触发才会跑；
  且 WPF 代码已冻结，误触发也只是出一个旧形态包，不影响发货资产。

## 6. 回滚方案

- 全部改动落**分组可 revert 的提交序列**（CI／归档／冻结声明／文档分组），`git revert` 即回滚。
- `release-win.yml` 恢复须走 §3.2 **四步**（含 revert sln 改造，否则降级为无测试门槛）。
- frozen-guard 可直接删文件停用（不影响其它 job）。
- **不动任何产品运行时代码** → 回滚零用户影响。
- 阶段 1 回滚后 App.Tests 回到 sln 整步内执行，覆盖不丢。

## 7. 施工边界与派工

- 改动面：`.github/workflows/`（含新增 archive 目录与 frozen-guard）、`windows/`（sln／FROZEN.md／
  MIGRATION-GUIDE 头部与 §9.1 补注）、`windows-avalonia/`（README／csproj 注释与重复 Version／tools/ICONS.md）、
  根 `PLATFORM-ROADMAP.md`、`docs/content/docs/about.mdx`、`CHANGELOG.md`、本稿。
- **零触碰**：`Sources/`、`Scripts/`、`Tests/ClashBarTests`、`release-dmg*.yml`、`Makefile`、
  `windows/src/ClashBarX.Core/`（共享内核本体一行不改）、`windows/tests/ClashBarX.Core.Tests/`（同）、
  冻结清单内文件（除 sln 与文档；App.Tests 阶段 1 为活资产不冻）。
- 与本机 8 个未提交 Mac 文件**零重叠**，逐文件 `git add`，禁 `git add -A`。
- 派工：CI/文档/sln 面由协调席自做或派 general-worker；V7 图标实跑须 Windows 席；
  阶段 2 摘步由 IL3HVN 收尾工单执行。**评审-修复闭环未完成不得派工**。

## 8. 决策点与裁定状态

| # | 决策点 | 状态 | 理由 |
|---|---|---|---|
| D1 | Avalonia VM/Services 补测范围 | **BOSS 已拍：口径 1 全量平移 247** | 覆盖最全，接受发版推后；筛除逐条给理由、断言意图须复刻 |
| D2 | `windows/ClashBarX.sln` | 协调席定：改造成 Core+Core.Tests 专用（不删文件） | 本地跑共享内核回归仍便利，零锚点断裂 |
| D3 | `windows-ci.yml:8` 的 `windows/**` paths | 协调席定：**保留** | Core 仍在该目录，摘了会漏共享内核回归 |
| D4 | frozen-guard 是否加 | 协调席定：**加** | 让「只读」可执行；只在碰冻结物时触发，日常零成本 |
| D5 | `app.png` 是否补再生成脚本 | 协调席定：**不补**，ICONS.md 记手工口径 | 零产品改动；四个 tray ico 已可参数化再生 |
| D6 | `full-tests` job 名 | 协调席定：**不改** | 避免分支保护 required check 失配 |
| D7 | 施工顺序与过渡期豁免 | **协调席裁定两阶段＋豁免口径（§4.1），呈 BOSS 知会** | 评审 Recommendation 2：工程执行细节不该抛回 BOSS；豁免是断病根的关键 |
| D8 | 下一版发版门禁是否含平移验收 | **含**（§4.2），呈 BOSS 知会；**版本号不在本条裁定范围，另见 D12** | BOSS 选口径 1 已接受推后，须明文绑定避免临时裁决 |
| D9 | `ClashBarX.Avalonia.csproj` 重复 `<Version>` 清理（§3.8） | **协调席定：删 :15 重复行**（评审 M-5：原稿此项无决策点授权记录，补此行使产品文件改动有授权凭据） | 现值相同故无害，但发版链 `grep\|head -n 1` 取第一个，两处不一致时版本号静默取错；零风险纯清理 |
| D10 | 冻结强制的覆盖边界 | **只覆盖 GitHub push**（frozen-guard 在 GitHub Actions）；**Gitee 镜像侧无 guard**，须靠流程约束：推 Gitee 前须经 GitHub CI 或协调席核改动面（评审 M-8，边界须写入 FROZEN.md） | 本仓协作是 GitHub＋Gitee 双仓，只在一侧设门禁会留绕过口，须诚实呈报而非假称全冻结 |
| D11 | C 类：Avalonia `AutostartService` 是否加测试注入点（4 例自启用例） | **BOSS 已拍：加注入点**（2026-12-17） | 现 `internal static`＋值名硬编码＋恒附加 `--minimized`，照抄 WPF 测试会写真实 HKCU Run 键。加 internal 级值名/参数可选参后 4 例达标平移，并复刻「空参数只写路径」意图。**应移数因此凑齐 247**。属产品改动，随 IL3HVN 任务书走评审闭环 |
| D12 | **下一版版本号** | **BOSS 已拍：v1.3.1**（2026-12-17） | 原稿 `v1.4.0` 系**协调席越权自填**：处置评审 I-11「须有发版绑定」时按 semver 自推「下一版」写死进 CHANGELOG 与本稿，**BOSS 从未拍过该号**（D8 只裁门禁内容且标「呈 BOSS 知会」）。BOSS 质疑「为啥出来个1.4」后拍板 v1.3.1。**教训：版本号属发版决策归 BOSS，协调席为满足评审意见不得自行填号**；实证当时无 1.4 实体（csproj 仍 `1.3.0`、远端无 v1.4.0 tag、release 最新 1.3.0）。4 处触点已全改，见 §4.2 记档 |

## 9. 勘察/评审口径纠正项（记档防误传）

1. **「Avalonia 侧无图标生成脚本可跑」不准确**：`generate-app-icon.ps1:9` 已参数化 `-AppRoot`，
   四个 tray ico 同名同源，指过去即可再生。真正缺的只有 `app.png`。处置从「改造脚本」降为「补文档」。
2. **勘察未抓到的隐患**：`ClashBarX.Avalonia.csproj` 两个 `<Version>`（:7/:15）＋发版链取第一个
   → 值不一致时版本号静默取错。纳入 §3.8。
3. **注释计数「44 处／3 处」不可复现，已废弃**（评审 I-1）。**三口径并存，双方都没算错，
   差别只在统计范围（评审 N-5，写清防再误解）**：
   - 「源：WPF」严格匹配 **23 处**（`windows-avalonia/src`，`*.cs`＋`*.axaml`）——权威引文口径；
   - 含 `WPF` 字样 **72 行**（同上范围）／ **70 行**（仅注释行口径，评审第 1 轮用的）／
     **74 行**（全文件口径，72 ＋ csproj 内 2 行）；
   - 「源：Swift/Mac」**2 处**。
   后续 FROZEN.md 与 IL3HVN 任务书**统一引 23／72／2 这组＋§2.2 的三条命令**，不得再出现「44 处」。
4. **「26 个测试文件」口径微偏**（评审 M-15 结论采纳、理由部分反驳）：实为 **25 测试文件（全在 Core/）
   ＋1 辅助 AppTestHelper.cs**；该工程**无 AssemblyInfo.cs**，`find -name '*.cs'` 也不含 csproj。
5. **用例数口径**：属性数（App.Tests 211／Core.Tests 396／Avalonia.Tests 12）与 CI 展开数
   （247／539／12）并列，**验收一律以 CI 展开数为准**。
6. **CHANGELOG 现无 Unreleased 节**（评审 I-7）：顶部直接 `## v1.3.0`，须新建。
7. **parse-changelog.mjs 打印 releases 数不是条目数**（评审 I-7）：V9 判据已据此改写。
8. **V6 判据「`gh workflow list` 不再列出＝已停用」写错**（协调席施工后自查，2026-12-17 @ 9394af8）：
   实测仍列 `Release Windows active`，`git ls-tree origin/main .github/workflows/` 实证 main 上文件仍在
   → 归档只在 integration 生效，属分支模型必然过渡态。V6 判据已改、新增 §5.1。
   **同族一致性一并修**：§3.2 与 `.github/workflows-archive/release-win.yml` 头部原写「移走即停用」
   未带过渡态限定，与 §5.1 冲突，两处均已补「main 未同步前仍可 dispatch、过渡期不得用本通道发版」。

## 10. 评审闭环记录

- [x] BOSS 确认退役形态与 D1（2026-12-17）；D2~D10 协调席裁定/呈知会；**D11（C 类自启注入化）BOSS 已拍：加注入点**
- [x] requesting-code-review 派 review-worker（第 1 轮，含 D1 更新与两阶段顺序专项质询）
- [x] 第 1 轮 verdict **No**：1 Critical（C-1）＋11 Important（I-1~I-12，其中 I-12 合并重申上轮 7 条）＋Minor
- [x] receiving-code-review 逐条处置（§11）：先验证再改，采纳/部分反驳均附证据
- [x] **第 2 轮复验 verdict `With fixes`**：上轮 12 条经评审员**本机实证逐条确认真修好、无一假修**；
      M-15 反驳评审员实测后**接受并认错**；本轮新增 2 Important（N-1/N-2）＋6 Minor（N-3~N-8），无新 Critical
- [x] 第 2 轮意见逐条处置（§12）：N-1~N-7 与 M-1/M-4/M-5/M-7/M-8/M-10/M-11 全部落点，M-9 作废
- [x] **快速复核 verdict `Yes`（放行定稿，可派施工）**：评审员本机逐条实证 r4 新增落点
      （sln 六组行号 awk 核对、csproj 引文逐字、README 三处小节、量级表双口径对账 247、
      C/E/B 类事实亲读、`ScopedEnv` 查证后撤销自身疑点），**未发现新矛盾**；
      特别确认「§3.4 sln 删 App.Tests 条目」与「§3.1 阶段 1 单跑 App.Tests」**不冲突**
      （sln 条目与 `dotnet test <csproj>` 直引互不依赖）
- [x] 两条收尾尾注已收（§10 的 D2~D10、§4.2 的 ScopedEnv 跨工程可见性半句）
- [x] **D11（C 类自启注入化）BOSS 已拍：加注入点** → 应移数凑齐 **247**
- [x] **定稿**（r5）。施工按 §7 边界执行；阶段 2 由 IL3HVN 收尾工单承接

## 11. 评审意见逐条处置表（第 1 轮）

| 编号 | 评审意见 | 处置 | 落点 |
|---|---|---|---|
| **C-1** | §3.1/§5 仍是单阶段终态，照稿施工会造成 247 覆盖真空；V3「注解 0 条」阶段 1 不可达 | **采纳，立即修** | §3.1 拆阶段 1/阶段 2 两版改法（含新增步 YAML 与 job 归属）；§5 加「阶段」列，V3 拆 V3a/V3b |
| I-1 | 「44 处／3 处」不可复现 | **采纳**（本席实测 23/72/2，附命令；评审 70 与本席 72 差 2 行，以本席命令为权威） | §1、§2.2、§9.3 |
| I-2 | guard 用 before→sha diff 在 force-push/首推多提交不可靠、未写 fetch-depth | **采纳**：改事件层 paths 过滤＋只判授权标记，无需 checkout/diff | §3.5 |
| I-3 | `[unfreeze]` 取哪条 message 未定义 | **采纳**：commits[*] 全体＋head_commit 兜底，写明 20 条上限 | §3.5 |
| I-4 | V5 临时分支与 branches 过滤矛盾；revert 会二次命中 guard | **采纳**：改 A/B 提交序列，B 带标记且还原 A | §5 V5 |
| I-5 | §3.2「移回即恢复」忽略 sln 已改造 → 恢复后 App.Tests 把关静默消失 | **采纳**：恢复四步，含必须 revert sln | §3.2、§6 |
| I-6 | V4 缺 `--ref integration` | **采纳**（`gh workflow run --help` 实证有 `-r, --ref`） | §5 V4 |
| I-7 | V9 判据与脚本实际行为不符；CHANGELOG 无 Unreleased 节 | **采纳**（亲核脚本 :240 打印 `wrote N releases`；CHANGELOG 顶部确为 `## v1.3.0`） | §5 V9、§3.7、§9.6/9.7 |
| I-8 | 过渡期豁免口径缺失 → 病根未断，只是治标 | **采纳**（这是本轮最关键一条）：豁免明文入稿＋FROZEN.md＋CI 注释，含 rerun 预算上限、豁免≠压制界定 | §4.1、§0 病根定义、§3.1 注释、D7 |
| I-9 | guard paths 含 App.Tests 与「活资产」矛盾；§2.2/§4.1 清单互搏 | **采纳**：阶段 1 paths 不含 App.Tests，阶段 2 同笔加入；§2.2 标阶段态 | §2.2、§3.5、§3.1 阶段 2 |
| I-10 | 「应移数」「断言强度不降」不可客观执行 | **采纳**：基线前置锁死于任务书、筛除清单 BOSS 过目、CI 展开数写死、断言映射列＋golden-failure、复刻计入应移数 | §4、§4.1 闸门六条、V10 |
| I-11 | 发版推后代价呈报不完整（无量级、无发版绑定、无件间先后） | **采纳**：发版门禁绑定下一版、量级待映射勘察定量后填、IL3HVE 先于 IL3HVN 并说明理由。**采纳时越权自填版本号 `v1.4.0`（BOSS 未拍），2026-12-17 经 BOSS 质疑后纠正为 v1.3.1，见 D12／§4.2 记档** | §4.2、D8、D12 |
| I-12 | 上轮 7 条未修（即 I-1~I-7） | **采纳**，已逐条修（见上） | — |
| M-12 | 新增步 job 归属未写 | **采纳**：写死 full-tests / windows-latest（UseWPF 工程 ubuntu 跑不了） | §3.1 |
| M-13 | 阶段 2 摘步执行归属未写 | **采纳**：IL3HVN 收尾工单 | §3.1、§4.1、§7 |
| M-14 | §10 勾选未随 D1 更新 | **采纳** | §10 |
| M-15 | 「26 个测试文件」口径微偏 | **结论采纳、理由部分反驳**：实为 25 测试＋1 辅助；该工程无 AssemblyInfo.cs，find 不含 csproj | §4、§9.4 |
| M-2 | 图标脚本双重身份表述 | **采纳**：明确「冻结内容」与「调用可用」不矛盾（调用不改脚本） | §2.1、§3.6 |
| M-6 | Core 演进致 WPF 编译失配的衰减未呈报 | **采纳**：呈报衰减＋处置规则（不得让 Core 演进被 WPF 阻塞） | §2.2 |
| M-1 | sln 待删行须点名全部六组（漏删 NestedProjects 留悬空嵌套） | **采纳**（本席亲读 sln 全 50 行核实六组行号） | §3.4 六组表＋「删后 grep 两 GUID 零命中」等价判据 |
| M-3 | CHANGELOG 无 Unreleased 节须先新建 | **采纳**（随 I-7 一并修） | §2.3、§3.7 |
| M-4 | PLATFORM-ROADMAP 锚点微偏（:19 是架构图行，标题在 :25，正文 :27-32） | **采纳**（本席亲读 :17-33 核实） | §3.7 改「:19 架构图行」＋「:25-32 标题＋正文」 |
| M-5 | 删 csproj:15 连带 :14 注释去向未说明；且无决策点授权记录 | **采纳**：删 :14-15，有价值信息（关于窗与状态栏同源）合并进 :6 注释，过时部分（Unreleased 在途）不保留；补 D9 授权 | §3.8、§8 D9 |
| M-7 | 另 4 本 WPF 期规格书不在退役声明面内，口径不齐 | **采纳**：FROZEN.md 列 WPF 期规格书清单统一标历史身份（内容不改） | §3.5 第 8 项 |
| M-8 | frozen-guard 只对 GitHub push 生效，Gitee 镜像侧无强制 | **采纳**：稿内如实呈报边界＋流程约束，不静默 | §3.5 第 9 项、§8 D10 |
| M-9 | 口径 3 的复核触发条件未指定载体 | **作废**（评审员自认）：D1 已拍口径 1，口径 3 不存在；口径 2 的「另立施工单」已由 §4.1 阶段 2 覆盖 | 无需处置，记档 |
| M-10 | V5 期间 integration 短暂红叉与「全绿才提交」纪律的预期管理 | **采纳**：补半句「windows-ci 双 job 预期仍绿、仅 guard 红属预期，不计入该纪律」 | §5 V5 |
| M-11 | README:1 标题「批2+批3a WIP」过时；历史小节口径仍残 | **采纳**：改标题＋显式声明「工作现场小节为历史过程记录，不代表当前状态」（本席亲核 :58/:99/:243 三处小节） | §3.7 新增行 |
| Recommendation 1 | 先做两阶段化整合再复审，避免第三轮往返 | **采纳**：本轮一并修完 C-1＋I-8~I-11＋I-1~I-7 | 本稿 r3 |
| Recommendation 2 | 「抛给 BOSS」句改协调席裁定 | **采纳**：删去二选一抛回句，D7 记裁定＋呈知会 | §4.1、§8 D7 |
| Recommendation 3 | 应移数基线两稿互引防漂移 | **采纳**：本稿 §4.1 与 IL3HVN 任务书互引同一基线 | §4.1 |
| Recommendation 4 | 发版计划挂钩写入 CHANGELOG/流程说明 | **采纳** | §4.2、§3.7 |

**技术反驳（仅一处，附证据）**：M-15 的理由「26 含 csproj/AssemblyInfo」不成立——
`find windows/tests/ClashBarX.App.Tests -name '*.cs'` 实测 26 个，分布为 `Core/` 25 ＋
`TestInfrastructure/` 1（`AppTestHelper.cs`），**无 AssemblyInfo.cs**，且 `-name '*.cs'` 不会匹配 csproj。
其**结论**（「26 个测试文件」口径微偏）成立，已改为 25＋1。
**评审员第 2 轮本机实测后接受反驳并认错**（其复核：`Core/` 25 个 .cs 逐个含 Fact/Theory、
`grep -L` 零输出、无 AssemblyInfo.cs、`find -name '*.cs'` 确不含 csproj）。

## 12. 第 2 轮复验意见逐条处置表

第 2 轮 verdict **`With fixes`**：上轮 1 Critical＋11 Important **全部真修好**（评审员本机实证，
无一假修）；本轮 2 Important＋6 Minor，无新 Critical。

| 编号 | 意见 | 处置 | 落点 |
|---|---|---|---|
| **N-1** | §11「其余 Minor 记档、定稿前顺手收」未逐条列清单与落点＝「待将来」尾巴；其中 M-5（产品文件改动无授权记录）与 M-8（Gitee 侧无 guard 边界未呈报）不是文字打磨 | **采纳**：向评审员取回 M-1~M-11 逐条原文，全部展开为独立处置行（M-1/M-3/M-4/M-5/M-7/M-8/M-10/M-11 采纳落点，M-9 作废，M-2/M-6 已在稿） | §11 展开九行、§3.4/§3.5/§3.7/§3.8/§5/§8 D9-D10 |
| **N-2** | 闸门 4 golden-failure 未写死执行方与抽查范围；V10 执行方「小M」与本机无 dotnet 矛盾 | **采纳**：执行方＝Windows 席（小Y/小T）注入与复跑、协调席核报告入对照表；范围＝**每类≥1 条＋全部复刻项＋全部筛除项对应的意图复刻用例**；V10 执行方同步改 | §4.1 闸门 4、§5 V10 |
| N-3 | rerun 预算 2 次的执行主体与计数记录未写死 | **采纳**：协调席执行并记「run id／第几次／结论」入 FROZEN.md 豁免记录表，第 3 次仍红即停呈报 BOSS | §4.1 豁免块、§3.5 第 4 项 |
| N-4 | V5 判据 `git diff A~1 B` 在并发推送时混入他人改动 | **采纳**：改核「A 自身 diff 只含该冻结文件一行、B 自身 diff 只还原该行」 | §5 V5 |
| N-5 | 「评审 70 vs 本席 72 差 2 行」易被误读为一方错 | **采纳**：写清**三口径并存**（70 仅注释行／72 cs+axaml 行／74 全文件行＝72+csproj 2 行），双方都没算错 | §9.3 |
| N-6 | §4.2 量级「待勘察填入」未写定稿前置条件 | **采纳，且前置已满足**：映射勘察已回，量级已填（A204/B35/C4/D0/E4＝247，本席 grep 复核 199 Fact+48 InlineData 对账成立）；并写明缺席时须显式注明 | §4.2 |
| N-7 | V2/V3a 与 flaky 豁免的联动未写 | **采纳**：补「阶段 1 flaky 复发先走豁免 rerun，按预算内最终结果判本项，不得据首轮红判施工回归」 | §5 V2 |
| N-8 | 「文档站不部署」为 BOSS 级裁定，评审员无从核真伪，按事实接受；与 AGENTS.md 无冲突 | **无需处置**（评审员明示不需改），记档 | 本表 |
| Recommendation 1 | 两条 Important 是补写级，本轮改完即可，不开完整第 3 轮 | **采纳**：本轮一并改完，送**快速复核** | §10 |
| Recommendation 2 | 三口径计数作为 FROZEN.md 与 IL3HVN 任务书统一引文，禁再现「44 处」 | **采纳** | §3.5 第 7 项、§9.3 |
| Recommendation 3 | V5 与 V4 执行窗口错开，避免预期红被误判回归 | **采纳** | §5 V5 |
| Recommendation 4 | M-15 的「结论采纳、理由附证据反驳」格式可作范例沿用 | **采纳**：本表与 §11 沿用该格式 | §11/§12 |

**本轮无技术反驳**（N-1~N-7 全部核实成立并采纳；N-8 评审员自行接受为事实）。

## 13. r5.1 修订块复核处置表（2026-12-17，review-worker）

verdict **With fixes**（2 Important＋6 Minor，无 Critical）。评审员独立实证：V6 判据错误成立
（`gh workflow list` 仍列 active、`gh api .../contents/.github/workflows/release-win.yml?ref=main`
实证 main 上文件仍在）、同族触点「仅此两处」属实无第三处、`git diff --stat 979654e 59cd671` 零输出
（净 diff 为零属实）、声明 #52957073（10:59:40）**先于** A 提交 53aeca2（10:59:50）、「施工面零变更」属实。

| # | 级别 | 意见 | 处置 | 落点 |
|---|---|---|---|---|
| I-2 | Important | **V5 B 笔 `[unfreeze]` 授权链留白**：FROZEN.md:67 须 BOSS 明示授权（不接受开发者自行解冻），guard 已机械放行 B 笔，而议题与 message 自称「BOSS 未授权」→ 第三方回溯会读成**门禁绕过先例** | **采纳，但修法措辞按证据收紧**：评审员修法 a 建议写「授权来源＝BOSS 拍板定稿稿含 V5 条目」，然**评审员自列「BOSS 对 r5 全文拍板范围无法验证」**——不得把无法验证的事写成已验证。改为：①如实记档本次授权链瑕疵（BOSS 拍的是退役这件事与形态，V5 探针手法属评审建议＋协调席采纳的验收执行细节，**未逐条明示**）；②**治本补流程**：FROZEN.md 新增 §5.1「门禁双向自检合规路径」（事前须 BOSS 明示授权一句话＋议题记授权来源/范围/净 diff 承诺＋声明先于 A 笔＋禁「技术标记」自行放行）；③本稿 V5 条目补引该合规路径；④**呈 BOSS 追认 → BOSS 2026-12-17 已追认**（选项「追认本次探针验证」；范围**仅限还原探针那一行**、净 diff 为零、**不构成解冻先例**、不授权任何 WPF 功能演进），FROZEN.md 瑕疵表已回填「**已追认闭环**」＋明写今后不得援引本次当「探针可免授权」依据 → **I-2 闭环** | `windows/FROZEN.md` §5.1＋瑕疵记档表；本稿 §5 V5；Gitee IL3HVD #52959174 |
| M-1 | Minor | **`release-win.yml:148` 锚点漂移 21 行**（头部注释 9394af8 加 18 行、979654e 再加 6 行），实际 `dotnet test` 在 **:169**；同病引文三处 | **采纳，治本不写行号**（行号会随注释增删再漂移）：三处一律改「`dotnet test windows/ClashBarX.sln` 那一步」＋注明原引 :148 已漂到 :169 | 归档件头部、本稿 §3.2 第 3 步、`windows/FROZEN.md` §6 第 3 步 |
| M-2 | Minor | 归档件头部第 5 行「移走即停用」仍为无条件断言，过渡态只在下方 ⚠️ 块，与 §3.2 修法不对称，扫读第 5 行仍误读 | **采纳** | 第 5 行句末补「（**在默认分支 main 同步后生效**；过渡态见下方 ⚠️ 块）」 |
| M-5 | Minor | §5.1「彻底停用判据」缺执行方与时点，V6 表只覆盖阶段 1，发版后核验无人认领 | **采纳** | §5.1 补「**执行方＝协调席；时点＝发版合入 main 的当笔提交后**」 |
| M-6 | Minor | 两稿互引版本号漂移 | **采纳** | 本稿关联行标 IL3HVE **r3.1**；Avalonia 稿 :14 改 **r5.1** |

**I-1（E7 散行）属 Avalonia 稿**，处置见该稿 §12——小M 首次「已修好」声称不实（只移说明块未删空行），
评审员 pandoc 渲染实证抓出，已真修并复验（`<td><strong>E7</strong></td>`、`<p>|` 计数 0）。
**教训记档**：格式类修复也须**渲染实证**（pandoc/GFM 渲染看实际输出），不得只看源码位置就声称修好。

**本轮无技术反驳**；I-2 的修法措辞收紧属**证据不足时不加强断言**，不是反驳评审员的问题定性
（问题定性完全成立，小M 认账）。
