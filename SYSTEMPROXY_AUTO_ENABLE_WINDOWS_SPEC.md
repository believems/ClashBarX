# 启动时自动开启系统代理 · Windows 对等实现规格（IL28TQ）

蓝本：Mac 侧已实现并经 BOSS 试用确认（integration @ 48988a9，提交 f6ce095
合流退出记忆恢复链 + 759f727 设置页开关；四步验证 174 测试全绿）。本规格供
Windows 开发席（小Y）对等实现；语义逐条对齐 Mac 实证形态，出处标注 Mac 文件。

## 开关与持久化

- 设置页基础段新增「启动时自动开启系统代理」开关，**默认关（opt-in）**；
  持久化 `AppSettings.AutoEnableSystemProxyOnLaunch`（bool，默认 false——
  旧 JSON 缺字段=默认值，无迁移问题，对齐 Mac @AppStorage 缺键语义）。
- 开关关闭 = 完全现行为，零变化（全短路）。
- 开关开启语义：每次 App 启动（手动/自启均含）自动开启系统代理。

## 核心设计：合流既有恢复链（Mac 底稿，Windows 按现状适配）

Mac 侧不新造探测/轮询/超时——启动求值（开关快照 × 退出记忆）产出**挂起恢复
意图**，就绪后的实际设置由**既有退出状态恢复链**消费（guard 内核运行中），
「内核未就绪不设置」由既有链天然保证。Windows 侧按现状二选一：

1. **若 Windows 侧已有等价的退出状态记忆/恢复链先例**：对齐 Mac 合流设计
   ——启动早期求值挂起意图，就绪后由既有链消费；
2. **若无对应链**：独立实现等价时序——启动早期仅求值记挂起意图（**勿在启动
   路径直接设置系统代理**），挂内核就绪信号（核心启动完成事件/代理端口可探
   测的既有先例）触发消费；内核始终未就绪不设置+记日志（下次手动开），不做
   无限等待。

**护栏三条（与 Mac 同，勿越）**：
- 内核未就绪不设置系统代理（防断网黑洞——启动早期代理端口未监听就把系统
  代理指向本机=整机断网）；
- 设置失败仅记日志不自愈（不重试循环）；
- 开关关路径零变化。

## 状态机（纯逻辑，Core.Tests 红线）

对齐 Mac `SystemProxyLaunchRestorePolicy` / `SystemProxyLaunchRestoreMachine`
（AppViewModel+SystemProxy.swift 文件末尾）的行为语义（形态可按 C# 惯例等价
实现，判据=语义对齐非逐字移植）：

- 求值纯函数：`autoEnableOnLaunch || quitStateWasEnabled` → 挂起；
- 挂起来源三态：quitMemory / launchAutoEnable / both（来源固化于求值时——
  会话中途切开关零副作用；仅来源含 launchAutoEnable 才记「已挂起」info 日志）；
- 事件：启动求值 / 内核启动失败 / 内核意外退出 / 恢复已消费；
- 失败路径（启动失败+意外退出）仅挂起来源含开关时记一条 warning「请手动
  开启」，且**幂等**（跨失败事件只记一次）；
- 状态机只记账不执行（动作由调用方执行）——纯逻辑可测，零 IO 零 WPF。

## remote 目标行为（Mac 裁决对齐）

开关开时远程目标 = 挂起不设置 + 退出即消失（远程机器不被动接管，与护栏
语义一致）；UI 开关标注「(本地)」后缀对齐既有 localOnly 先例（若有）。

## UI

- 设置页基础段开关行（跟随既有开关三件套样式：勾选框+标题+InfoHint
  tooltip 收说明，**不放解释文字行**——仓库铁律）；位置=「开机自启」附近
  的基础段（对齐 Mac「登录启动→内核自启→本开关」序列）。
- 开关即时落盘（下次启动生效），无确认弹窗。

## 本地化（CoreL10n zh/en 成对）

- 开关标题 + tooltip + 两条日志（挂起 info「等待内核就绪后自动开启」语义 /
  失败 warning「未自动开启系统代理，请手动处理」语义）——对齐 Mac 4 键
  （ui.settings.auto_enable_system_proxy(.help) + log.system_proxy.auto_enable_
  armed/skipped）语义。

## 单元测试（对齐 Mac 14 条覆盖面）

- 求值纯函数全组合（开关×退出记忆）；
- 状态机事件流转：挂起来源固化、失败日志幂等（两次失败一条）、消费清账、
  会话中途切开关零副作用；
- 旧 JSON 缺字段默认值；开关关路径零变化（不挂起不设置）；
- 纯逻辑进 Core.Tests（Linux 分层红线零 WPF）；UI 挂接如有测试进 App 测试。

## 交付流程与纪律

- 分支：`feature/win-proxy-auto-enable` 推 GitHub（小Y 直推 origin）→
  协调席评审（对照本 SPEC 与 Mac 源码抽查）→ --no-ff 合入 → windows-ci
  双 job 复验 → BOSS 真机验证 → 随 v1.3.0 发版。
- 只动 windows/ 范围，Mac Sources 零触碰；CHANGELOG 由协调席统一维护。
- 提交风格 `<emoji> <type>: <中文摘要>`，逻辑/UI/测试可分批。
- 验收：dotnet build 零错误（既有警告不新增）+ 全套测试绿（Core+App）+
  真机冒烟三态（开启→启动自动生效 / 关闭→零变化 / 内核未就绪→不设置+日志
  ——可用「内核目录故意清空/改名」构造未就绪场景实测）。

## 坑速记

- 勿在启动路径直接调用系统代理设置（哪怕内核看起来马上要起）——挂起意图
  等就绪信号是唯一合法路径。
- 勿新造轮询/超时探测链（就绪信号用仓库既有先例）。
- Mac 侧 seedCoreFeatureRecoveryFromPersistedQuitState 改造的等价性先例：
  若 Windows 恢复链 seed 需要返回记忆值，用等价最小改造（勿顺手重构）。
