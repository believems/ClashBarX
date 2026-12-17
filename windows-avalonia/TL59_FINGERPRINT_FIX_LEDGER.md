# IL3K8F · TL-59 指纹去重三处回归修复对照表（发货轨 Avalonia）

基线 `integration @ 500aa41`，分支 `feature/win-tl59-fingerprint`。
改动面：**仅 `windows-avalonia/`**（产品 1 文件＋测试 1 新文件＋本对照表＋证据）。
`windows/`（已冻结）、`Sources/`、共享 Core 本体零触碰。

顺序遵守：IL3HVE 施工已完毕推双仓待评审（`9c5933e`，无返工在手），本件从最新 integration
建分支，**未与 IL3HVE 并行改同一文件**（IL3HVE 未触 `ProxyPageViewModel.cs`）。
本件基线不含 IL3HVE 的 12 例（尚未合入），合入后全套为 Core 539＋Avalonia 12＋12＋4。

---

## 1. 三实例逐处签核（修点行号为修后实测）

| 实例 | 根因锚点（修前） | 修点（修后行号） | 修法 |
|---|---|---|---|
| **实例1 切模式后列表不刷新** | `ApplyMode`（`ProxyPageViewModel.cs:584-591`）只发 4 个 PropertyChanged、不重排；`ReapplyBoard` 五个触发点全是视图开关 setter（`:308/:321/:334/:347/:388`），无模式；UI 点击处 `MainWindow.axaml.cs:1190-1192` 也只调 `ApplyMode`；随后轮询 `ApplyBoard` 数据未变 → 指纹早退（`:668`）→ 过滤仍按旧 `_mode` | **`:587-602`**：幂等守卫 **`:593`** `if (!SetProperty(ref _mode, …, nameof(Mode))) return;`；变更后 **`:601`** `ReapplyBoard();` | 与既有五个视图开关 setter **同族一致**。**幂等守卫保留**——轮询每轮调 `ApplyMode(snapshot.Mode)`（`AppHost.cs:948`），无守卫会每 4s 重排，破坏 TL-59 原意图 |
| **实例2 空板首帧不显示空态** | `_lastBoardFingerprint` 初值 `string.Empty`（`:678`）；`ProxyBoard.Empty`（Core `ProxyBoardService.cs:13-18`）经 `BuildBoardFingerprint`（`:681-696`）算出**恰为空串** → 首次 `ApplyBoard(Empty)` 早退 → `_lastBoard` 恒 null → `EmptyStateHint`（`:454-467`）的「`_lastBoard is not null && Groups.Count == 0`」不成立 → 返回 null，**与该方法自己的文档注释矛盾** | **`:692`** `private string? _lastBoardFingerprint;`（哨兵改 **null**） | null 永不等于任何真实指纹（含空串）→ 首帧空板不再早退 |
| **实例3 内核重启后同数据空白页** | `ApplyCoreRunning(false)`（`:441-445`）清 `_lastBoard=null`＋`Groups.Clear()`，**不清指纹**；重启后 `ApplyBoard(同一份 board)` 指纹仍等旧值 → 早退 → `_lastBoard` 恒 null、Groups 恒空 | **`:446`** `_lastBoardFingerprint = null;`（在 `!running` 分支内） | 清空路径同时重置指纹 |

**三条一并修，无单点修留同族残留**。修法**未偏离**派工单三条，无自行发挥。
产品改动量：`ProxyPageViewModel.cs` **17 insertions / 3 deletions**（仅此 1 文件）。

---

## 2. golden-failure（三例先在未修产品上跑挂，再修产品跑绿）

命令（两次同命令，仅产品代码状态不同）：

```
dotnet test tests/ClashBarX.Avalonia.Tests/ClashBarX.Avalonia.Tests.csproj -c Debug --nologo
  --filter "FullyQualifiedName~ProxyPageBoardFingerprintTests"
```

### 2.1 修前（未修产品代码）——**失败 3／通过 1**

```
[xUnit.net] ProxyPageBoardFingerprintTests.实例2_空板首帧_EmptyStateHint为暂无分组 [FAIL]
[xUnit.net] ProxyPageBoardFingerprintTests.实例1_切模式后重喂同值board_GLOBAL可见 [FAIL]
[xUnit.net] ProxyPageBoardFingerprintTests.实例3_内核重启后喂同一份board_分组非空 [FAIL]
  失败 …实例2… 错误消息: Assert.Equal() Failure: Strings differ
  失败 …实例1… 错误消息: Assert.Contains() Failure: Item not found in collection
  失败 …实例3… 错误消息: Assert.NotEmpty() Failure: Collection was empty
失败!  - 失败: 3，通过: 1，已跳过: 0，总计: 4
```

三例各自挂在**对应实例的缺陷断言**上（不是构造/环境错），证明用例真能抓缺陷；
第 4 例（TL-59 不回退）修前即绿，证明它守的是既有正确行为。

### 2.2 修后——**失败 0／通过 4**

```
已通过! - 失败: 0，通过: 4，已跳过: 0，总计: 4
```

原始输出入库：`test-evidence/il3k8f/golden-failure-before.txt`、`green-after.txt`。

---

## 3. 用例（一实例一例 ＋ TL-59 原意图不回退一例）

| 用例 | 断言 |
|---|---|
| `实例1_切模式后重喂同值board_GLOBAL可见` | rule 模式下 GLOBAL 被过滤 → `ApplyMode("global")` → **重喂同值 board** → `Groups` 含 GLOBAL |
| `实例2_空板首帧_EmptyStateHint为暂无分组` | `ApplyCoreRunning(true)` → `ApplyBoard(ProxyBoard.Empty)` → `EmptyStateHint == CoreL10n.T("proxy.empty.no_groups")` 且 `HasEmptyStateHint` |
| `实例3_内核重启后喂同一份board_分组非空` | 喂非空 board → `ApplyCoreRunning(false)`（Groups 空）→ `ApplyCoreRunning(true)` → **喂同一份 board** → `Groups` 非空 |
| `TL59不回退_同值board重复喂且视图条件未变_不重建集合` | `CollectionChanged` 计数 **0**、行数不变、**逐行 `Assert.Same` 行 VM 实例未被重建**；并额外喂 `ApplyMode("rule")` 同值验证幂等守卫不触发重排 |

断言强度：用 `Assert.Same` 实例级＋`CollectionChanged` 事件计数双重断言「不重建」，
不以「行数相同」弱断言充数。文案断言走 `CoreL10n.T` 取键值，**语言无关**、不硬编码中文。

---

## 4. 全套用例数（只增不减）

| 套件 | 数 | 结果 |
|---|---|---|
| Core.Tests | **539** | 全绿 |
| WPF App.Tests | **247** | 全绿（IL3HVD 已把 App.Tests 从 `windows/ClashBarX.sln` 摘面，故直跑工程核；WPF 侧 `ApplyBoard` 无条件重排，本件未触，那两例断言原样成立） |
| Avalonia.Tests（本件基线） | 12 → **16** | 全绿（新增 4） |
| Avalonia.Tests（IL3HVE 合入后） | **28** | 12＋IL3HVE 12＋本件 4 |
| build | **0 warn 0 error** | Avalonia sln Debug |

---

## 5. 零压制声明

无新增 `NoWarn` / `.editorconfig` / ruleset / `SuppressMessage` / 丢弃式 `_=`；
无用例删除、无断言放宽；**修产品而不是改测试迁就缺陷**（测试先写、先挂、后修产品转绿）。
`RelayCommand.cs` 既有 `#pragma warning disable CS0067` 属仓库现状，非本件引入。

---

## 6. 返工（协调席 Critical：实例1 真实 UI 点击路径未修好）

### 6.1 Critical 事实链认账

首修只统一了 `ApplyMode` 一条写入路径。**真实 UI 必经另一条**：`MainWindow.axaml:268/272/276`
RadioButton `IsChecked="{Binding IsMode*}"`＋Click；Avalonia **11.3.23** `ToggleButton.IsCheckedProperty`
注册 `defaultBindingMode: TwoWay`，`OnClick` 内 **Toggle 先于 base.OnClick()**，`RadioButton.Toggle`
`SetCurrentValue(IsCheckedProperty, true)`；11.3.23 `BindingExpression.OnTargetPropertyChanged`
**无 IsPublishingValue 守卫**（main 后来才加）→ 必回写 VM。回写走 `IsModeGlobal` setter →
`Mode` setter：写 `_mode`、发 `Mode`＋`ModeChanged`，**既不重排也不发三个 IsMode\* 通知**；
随后 Click 的 `ApplyMode("global")` 被幂等守卫早退、轮询 `ApplyBoard(同值)` 指纹早退
⇒ GLOBAL 仍不出现。首修用例直调 `vm.ApplyMode` 未模拟绑定回写，故绿而缺陷仍在。
**协调席先前 grep `\.Mode = ` 零命中误判非活路径，已自纠；本件认账补修。**

### 6.2 修法（定死，未自行发挥）：统一两路径到 `SetModeCore`

```csharp
private void SetModeCore(string mode, bool raiseModeChanged)
{
    string next = string.IsNullOrWhiteSpace(mode) ? "rule" : mode;
    if (_mode == next) return;                 // 幂等守卫保留（TL-59 原意图）
    _mode = next;
    PropertyChanged(Mode / IsModeRule / IsModeGlobal / IsModeDirect);
    ReapplyBoard();                            // 视图条件变了必须重排
    if (raiseModeChanged) ModeChanged?.Invoke(next);
}
// Mode setter   → SetModeCore(value, raiseModeChanged: true)   保住用户切换上抛供 PATCH
// ApplyMode     → SetModeCore(mode,  raiseModeChanged: false)  保住初始化不触发事件
// IsMode* setter 保持转写 Mode 不改
```

无论绑定回写先到还是 Click 先到，**先到的那条重排，后到的被幂等守卫挡掉不重复重排**。

### 6.3 新增 4 例＋golden-failure（在 a090a2f 上跑挂）

| 用例 | 断言 | a090a2f（修前） | 修后 |
|---|---|---|---|
| `实例1b_真实点击时序_绑定回写先于Click_GLOBAL可见` | `ApplyBoard(rule)`→`IsModeGlobal=true`（模拟 TwoWay 回写）→`ApplyMode("global")`（模拟 Click）→同值重喂→GLOBAL 可见 | **FAIL** | PASS |
| `ModeSetter_通知完整且重排` | `Mode="global"` 收到 Mode＋IsModeRule＋IsModeGlobal＋IsModeDirect 四通知＋Groups 按 global 重排 | **FAIL** | PASS |
| `TL59不回退_双触发只重排一次_随后同值不重建` | 回写＋Click 合计**重排 1 次**（不是 2 不是 0）；随后同值重喂/同值 ApplyMode 不再重排、行 VM `Assert.Same` 稳定 | **FAIL** | PASS |
| `ApplyMode不触发ModeChanged_ModeSetter触发` | ApplyMode 不上抛 ModeChanged；Mode setter 上抛 | PASS（守语义） | PASS |

修前 **失败 3／通过 5**（原始输出 `test-evidence/il3k8f/rework-golden-before.txt`，
用**最终版用例**在未修产品上重取：stash 产品修→跑→pop）；修后 **0／8**
（`rework-green-after.txt`）。既有 4 例**保留未删改断言**。

**计数口径说明（非放宽断言）**：`ReapplyBoard` 先 `Groups.Clear()`（发 1 个 Reset）再逐组 Add
（发 N 个 Add），故**原始 CollectionChanged 总数＝1+N／次重排**；「重排次数」以 **Reset 事件计数**
度量（双触发＝1），并另断言原始总数＝1+Groups.Count 佐证确已重建。直接断言原始计数=1 会把
「一次重排」误判为失败。

### 6.4 全套（只增不减）

Avalonia 12→**20**（原 4＋新 4＋IL3HVE 合入后另 12）；Core **539**；WPF App **247**（直跑工程，
sln 已摘面）；build **0 warn 0 error**。≥19 达标。

### 6.5 真机判据

门内（`ForensicMode.IsVisualDump` 且 `CLASHBARX_ASYNC_FAULT` 含 `mode-bind`）在**在跑 app** 内
写 `IsModeGlobal = true`（RadioButton TwoWay 回写的就是该属性，经 Mode setter 真实路径），
**触发当下即渲染** `mode-bind-proxy` 面＋`FatalLog.Info("[mode-bind] mode=… groups=… global=…")`
留痕——轮询每 4s 以核心快照 `ApplyMode` 可能刷回模式，故不等主题采集时点（首轮 `runs/tl59-mode`
即因时点被刷回致 dump 面不见 GLOBAL，改触发当下取证）。证据见 `runs/tl59-mode2/`。
**literal 三选点击目检留 BOSS/协调席抽看**（standing 指令：不 computer-use 点真机 UI）。

实测留痕：`[mode-bind] mode=global groups=9 global=True`（在跑 app 内经真实绑定回写路径
GLOBAL 即时入列）＋`evidence/mode-bind-proxy.png` 渲染面。
**门禁口径**：`tl59-mode2` 的 `over=3200／attrZeroTolerance=8` 全来自**故意渲染 global 态的
取证面** `mode-bind-proxy`（与 rule 态基线比必然有差），**非产品视觉漂移**；产品视觉门禁引
`runs/tl59-mode`（`over=3190 attrZero=0 systematic=0`）与 IL3HVE 各跑（全 PASS）。

### 6.6 零压制

无新增 NoWarn/editorconfig/ruleset/SuppressMessage/丢弃式 `_=`；无断言放宽；修产品而非改测试迁就。
