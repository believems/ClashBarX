# Issue #3 订阅合并管道——Windows 侧实现规格（v1.1.0）

执行人：小Y。Mac 侧已实现定稿（分支 feature/issue3-merge-pipeline，本文件同 worktree），本规格是对等实现指南。产出走协调席评审后合入。

## 一、功能语义（与 Mac 一致）

远程模板订阅作 base + 本地覆写层自动重算生成运行时配置：

- 管道位置：组装链链首（ResolveCoreLaunchConfig，App.xaml.cs:1767 一带）——规则覆写（RuleOverride）与 corp 注入（CorpProxyInjector）都叠加在合并产物之上。
- 重算时机：每次内核启动 / 切换 / PUT /configs 热重载前重跑（对齐 corp 模式）——订阅更新（RefreshSubscriptionCoreAsync 的热重载分支）与切换自动覆盖，无需新增监听。
- 总原则：「覆写优先，未覆写跟随模板」——覆写文件里的顶层 key 替换/新增模板同名节，未覆写节原样保留（模板更新自动吸收）。
- 失败语义（与 corp 的静默降级刻意不同）：
  - 内核在跑（热重载路径）合并失败 → 抛错阻断，PUT 不发、内核保持旧运行态；
  - 冷启动（内核未跑）失败 → 降级裸模板 + 明确告警日志；
  - mihomo -t 对合并产物的校验失败 → 归因到合并管道（状态 + 日志）。

## 二、覆写文件格式（两平台共用用户语义）

`%APPDATA%\ClashBarX\merge-overrides\<配置文件名>.yaml`，与模板同为顶层 YAML 结构：

```yaml
enabled: true                      # 缺省视为启用；false 临时关闭管道
proxy-providers: {...}             # providers 重定向：整节接管，模板占位 provider 全部移除
area: &area { use: [my_link] }     # 锚点重写：覆写模板同名顶层键（带锚标签时模板内引用继续可用）
use: &use { use: [my_link] }
authentication: [...]              # 本地运行字段：任意顶层键覆写/新增
skip-auth-prefixes: [...]
inject-rulesets:                   # 追加段（不替换），每个规则集六处联动注入：
  - name: proxy@custom             #   ① rule-providers 加定义（type http/behavior/format mrs/interval 86400/path ./rules/<名>.mrs）
    behavior: domain               #   domain | ipcidr
    url: 'https://...mrs'          #   ② rules 行插在首个 MATCH 之前（v1.1.0 统一位置；精细顺序走整节替换）
    rules: [...]                   #   ③ sub-rules 加组（组名 → 行列表）
    sub-rules: {...}               #   ④ dns.fake-ip-filter 追加 RULE-SET,<名>,<mode> 行
    fake-ip: fake-ip               #   ⑤ dns.nameserver-policy 加键 rule-set:<名>（注意兼容模板的合并 key 形式 'rule-set:ai,download'）
    nameserver-policy: [...]       #   ⑥ sniffer.skip-domain 逗号串内追加裸名（值可能是字符串或单元素列表）
    skip-domain: true
```

顶层独立注释行与空行不进产物。inject-rulesets 段独立解析（不参与模板拼接，段内不允许引用模板锚）。

## 三、算法要点（Mac 实现已验证，Windows 对等）

- 拆覆写：顶层块扫描 → enabled 行、inject-rulesets 块（结构化提取）、其余为替换块。
- 原位替换（关键——不是尾部拼接）：替换块插回模板同名键的原始位置（模板没有的键拼尾部）。锚点与其引用保持模板相对顺序——用户覆写 direct-dns 等被前部引用的锚时不会悬空。从后往前处理避免索引失效。
- 单次全文解析：拼接后整体 parse——merge key（`<<: *providers`）与锚在全文范围解析，覆写块引用模板锚天然可行。YamlDotNet 必须用 `YamlStream.Save(writer, assignAnchors: false)` 保锚（true 会编造数字锚产出不可回读 YAML——CorpProxyInjector.cs:167 已有先例与注释）。
- 悬空 alias 主动校验：libyaml/YamlDotNet 对 undefined alias 的宽容度不同——Mac 侧 Yams compose 会抛「found undefined alias」；Windows 侧若 YamlDotNet 宽容则需递归扫描 Node 树（alias 引用集合 − anchor 定义集合 ≠ ∅ → 报「覆写删除了仍被引用的锚」）。错误信息要点名悬空锚名（比 mihomo -t 的报错可读）。
- 无规则集注入时输出原文形态（保留用户 YAML 格式）；有注入时输出序列化文本。
- 六处联动全部在 parse 后的 Node 树上做（详见第二节注释）。同名规则集以覆写为准（覆盖模板定义）。

## 四、文件与路径

| 项 | 值 |
| --- | --- |
| 覆写文件目录 | `%APPDATA%\ClashBarX\merge-overrides\` |
| 运行时产物 | `state\merged\runtime-<原文件名>`（原子写，惯例对齐 state/runtime 与 state/corp） |
| 产物加载口径 | 生成版必须 PUT /configs 推 payload 全文 + 显式传原配置目录作内核 -d（App.xaml.cs:1793-1800 既有口径，isGenerated 判定需含合并标记） |
| 路径校验 | 对齐 RuleOverrideService 的根目录内校验（CorpProxy 的 state/corp 手拼路径是历史遗留，勿学） |

## 五、组装链接入（App.xaml.cs）

ResolveCoreLaunchConfig 链首插段，形态对齐 corp：

```csharp
// 伪代码
var launch = original;
if (mergeOverrideExists(configPath)) {
    try {
        var mergedPath = SubscriptionMergeService.WriteRuntimeConfig(configPath);
        if (mergedPath != null) {
            launch = new CoreLaunchConfig(mergedPath, workingDirectory: 原配置目录, isMergePipelined: true);
        }
    } catch (Exception e) {
        MarkMergeFailed(e);              // 状态 + 日志
        if (processManager.IsRunning) throw;   // 热重载阻断
        // 冷启动：降级裸模板（launch 保持 original）
    }
}
// 后续 RuleOverride 段输入改为 launch.path（原代码读 configPath，会丢合并结果——Mac 侧已踩过）
// corp 段透传 isMergePipelined 标记
```

注意：RuleOverride 段的 WriteRuntimeConfig(originalConfigPath: ...) 输入要改成合并产物路径（链路串联），workingDirectory 透传链首算好的原配置目录。

## 六、UI 对等

- 编辑窗：独立 Window（WPF），主编辑区为等宽 TextBox（关自动替换防写坏 YAML）+ 底部「恢复 / 保存并重载 / 关闭」+ 未保存标记 + 最近合并状态行。
- 入口：网络页订阅管理卡的订阅列表项 contextMenu「个性化…」+ 已个性化徽标。
- 状态：徽标显隐 = 覆写文件存在性；保存后内核在跑即热重载。

## 七、测试口径（对齐 Mac 11 用例）

核心服务测试用例（Mac 侧 SubscriptionMergeServiceTests.swift 为准）：

1. providers 整节接管（占位 provider 消失）
2. 锚点重定义 + 未覆写节保留
3. 原位替换保锚序（覆写前部被引用锚）
4. 规则集六处联动全断言
5. 同名规则集覆盖模板定义
6. skip-domain 纯字符串/列表两形态
7. enabled 开关（缺省 true）
8. 悬空 alias 抛错
9. inject-rulesets 缺 name/url 抛结构错
10. 锚 + merge key 经管道存活
11. 黄金样例：真实 echs-top 模板（Tests/ClashBarTests/Fixtures/echs-template.yaml，213 行可直接复用）+ 覆写实例语义 → 产物用 mihomo -t 校验通过。

黄金样例要点：覆写 providers + 重定义 area1/area2/download/use 锚（必须带锚标签，模板 ¹² 分组经锚引用 provider）+ 2 个 @custom 规则集。缺锚标签重定义会断链——mihomo -t 报 `proxy group: 'link3' not found`（Mac 侧实证踩过）。

## 八、与 corp 的共享边界

无跨平台共享代码（现状即如此，靠注释互指 + 测试口径对齐）。共享五件套：①链首插槽位置 ②YAML 节级手法（parse→Node 操作→serialize，锚保留）③产物路径惯例（state/merged/runtime-<名>）④失败语义（上文）⑤测试用例口径。Core.Tests 不碰 Win32（分层红线）。
