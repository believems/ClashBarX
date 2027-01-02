# ClashBarX 设计稿：地区锁定候选目录支持非 YAML 形态的节点提供者本地缓存

> 状态：**评审意见已逐条处置（§8），待复验；BOSS 拍板 §4 决策点且评审闭合前不派实施**。
>
> 日期：2027-01-02 ｜ 代码基准：`integration a379738e` ｜ 内核实证：随包内核版本的无特权副本（隔离实验，§1）
>
> 来源：BOSS 2027-01-02 决定补齐「地区锁定候选目录读不到链接／base64 形态提供者缓存」的能力缺口，另立一件。本稿只写最终形态、约束与可执行口径。

### 阅读指引

§0.3 是整份设计的前提核实（含与任务书前提不符之处的如实记录）；§1 是隔离实验事实；§2 是方案；§3 改动面；§4 决策点；§5 验收口径；§6 风险、残余面与未确认项；§7 Windows 对等；§8 评审处置台账。

**术语**：**提供者缓存**指 `proxy-providers` 条目 `path` 指向的本地文件——`http`／`https` 类型由内核在拉取订阅后写入，`file` 类型即用户声明文件本身。**链接形态**指每行一个 `ss://`、`vmess://` 等节点链接的文本；**base64 形态**指整段链接文本再整体 base64 编码。**候选目录**指 `RegionCandidateResolver` 从原始组图与提供者内容算出的「每个地区有多少候选节点」，只用于候选计数与展示，最终以内核实际加载为准。**随包内核**指构建脚本打包时下载的 mihomo 最新发布版；本稿实验时为 v1.19.36（`-v`：`Mihomo Meta v1.19.36 darwin arm64 with go1.22.12`），实施与验收以实施时的随包版本为准。

## 0. 范围与基准

### 0.1 范围

| 项 | 内容 |
|---|---|
| 做什么 | 候选目录读取提供者缓存时，在规范 YAML／JSON 之外，识别链接形态与 base64 形态，解码出**内核可加载的完整节点定义**，使这些提供者支撑的地区可被判定、可选、可锁定；提供者不可用原因与解码说明本地化 |
| 不做什么 | 不改内核、不发起任何网络请求、不改写缓存文件；不改变规范 YAML 路径的既有语义（只新增文件字节数上限）；不解密 age 加密缓存；不加界面新控件（留痕走既有目录问题日志） |
| 前置关系 | 依赖现有候选目录、准入账本、受限产物合成链，不改变它们的契约 |

### 0.2 代码基线（实读位置，行号以 `a379738e` 为准）

- `Sources/ClashBar/Services/RegionCandidateResolver.swift`
  - `RegionProviderSnapshot`（39–43）：提供者内容快照，`nodes` 为 nil 即不可用并带 `unavailableReason`。
  - `RegionProviderContentLoader.load`（50–66）：`inline` 取 `payload`；其余类型交给 `loadLocalContent`。源码中共 6 个调用点：`AppViewModel+RegionLockOrchestration.swift`（264、636、867、1045）、`AppViewModel+RegionLockSettings.swift`（461）、`AppViewModel+RegionLock.swift`（29）。
  - `loadLocalContent`（73–109）：解析 `path`（相对路径越界判定 85–96），读不到时按「缺 path／尚无缓存／读取或解析失败」分别记因（77–81、101–107）；10 条原因文案均为中文字面量，未经本地化。
  - `readFileProviderNodes`（131–137）：`String(contentsOf:)` 整读 → `Yams.load` → 取 `root["proxies"]`；**没有任何文件大小限制**。
  - `RegionNodeIdentity.mark`（14–18）：身份标记＝配置＋提供者＋**整个节点 payload** 的规范化描述的 SHA-256 截断。
  - 节点字段直接消费点只有两处：`payload["name"]`（221、242）与 `payload["type"]`（359、536，供 `exclude-type`）。
- `Sources/ClashBar/Services/RegionLockProbeGlue.swift`
  - `nodeJSON`（129–135）：把**整个 payload** 序列化为 JSON，作为探测实例的 inline 快照节点（JSON 是 YAML 子集）。
  - `SubtreeWalker.walk`（70–102）与 `candidateCount`（120–125）：候选数 nil＝不可判定，0＝真空池。
- `Sources/ClashBar/Services/RegionRestrictedConfigBuilder.swift`
  - `registerInlinePayload`（1508–1511）→ `addInlineProvider`（1169–1177）：合格节点的**整个 payload** 写入受限运行产物的 inline 提供者，交给主核加载。
  - `verifyProviders`（780–806）：快照节点必须有 name、不重名、不与静态节点或组重名。
- `Sources/ClashBar/ViewModels/AppViewModel+RegionLockOrchestration.swift`：`regionLockCatalogContext`（1031–1041）读准备阶段的启动产物；`regionLockCurrentCatalog`（1043–1050）装载提供者并解析；`logRegionLockCatalogIssues`（1052–1065）按「配置＋问题签名」去重记 warning 日志。
- `Sources/ClashBar/ViewModels/AppViewModel+RegionLockSettings.swift`：`RegionLockRegionOption`（11–32）候选数 nil 显示「无法判定候选」（21–22），`guard target.candidateCount != nil`（249）使其不可选；`SystemTabView+RegionLock.swift:556` 同口径。文案 key：`ui.settings.region_lock_undeterminable`（zh-Hans 1123）、`log.region_lock.catalog_issues`（1180）。
- 本地化：`L10n.t(_ key:, language: AppLanguage, _ args:)`（`Core/UI/Localization.swift:21–28`，`AppLanguage` 只有 `zhHans` 与 `en`）；`AppViewModel.tr`（`AppViewModel+Logging.swift:62–67`）以 `uiLanguage` 为当前语言。
- 测试：`Tests/ClashBarTests/RegionCandidateResolverTests.swift`，`makeProvidersDirectory`（392–396）、`testRemoteProviderCacheCorruptRecordsUnavailable`（460，断言原因含「读取或解析失败」）、`testRemoteProviderEmptyCacheIsTrueEmptyPool`（488）、`testLoaderReadsHttpsAndUnknownTypeLocalCache`（512）。
- Windows：`windows/src` 下与地区锁定／候选目录相关的 C# 文件数为 0；Windows 端只经控制器 `/providers/proxies` 做展示（`MihomoEndpoint.cs:15、166–170`）。
- App 内没有任何节点链接／base64 订阅解码器（全仓源码检索 `ss://`、`vmess://` 等 scheme 字面值与 base64 解码调用均无命中；订阅合并只走 `Yams.compose`）。

### 0.3 设计假设核实台账

| # | 假设 | 核实方式 | 结果 |
|---|---|---|---|
| H1 | 内核写出的提供者缓存是规范 YAML（JSON 作为 YAML 子集同样可读） | §1 隔离实验 E1–E4 逐字节比对 | **不成立**。内核把订阅响应体**原样**写入 `path`；缓存形态＝订阅形态。订阅为链接／base64 时缓存就是链接／base64 |
| H2 | 非 YAML 形态只在外部工具维护文件或旧内核时出现 | §1 E1、E2（正常拉取流程） | **不成立**。正常流程下，只要订阅服务返回非 YAML 内容即触发，与外部工具、内核版本无关 |
| H3 | 候选目录只需要节点名与少量标识 | §0.2 实读 `RegionNodeIdentity.mark`、`nodeJSON`、`registerInlinePayload` | **不成立**。payload 整体进入身份哈希、探测快照与受限产物 inline 快照，解码结果必须是**内核可加载的完整节点定义**，只取名字会让探测与受限产物拿到不可用节点 |
| H4 | 大小上限沿用现有读取限制 | §0.2 实读 `readFileProviderNodes` | **不成立**。现有读取没有任何大小限制，本件须新设上限（§2.6） |
| H5 | 内核对提供者内容先按 YAML 解析，失败再按链接转换；base64 解码后还会再识别 YAML；base64 解码不容忍换行 | 源码对照（§1.4）＋ E15 | 前半成立；「再识别 YAML」**不成立**（解码后只按行识别链接）；「不容忍换行」**不成立**（Go 的 base64 解码器忽略 `\r` 与 `\n`，带换行的 base64 实测可解码）。App 须与内核同口径（§2.1） |
| H6 | 内核有现成的「链接→规范节点」转换能力可复用 | `mihomo -h` 子命令清单、控制器接口形态 | 没有转换子命令；控制器 `/providers/proxies` 只暴露 name／type／延迟历史，不暴露节点参数。解码器只能在 App 内实现 |
| H7 | 缺口触发时的现状是安全但不可用 | §0.2 实读留痕与界面路径 | 成立：记「远程提供者缓存读取或解析失败」→ 目录 issues → warning 日志；地区标注「无法判定候选」且不可选 |
| H8 | Tab 缩进的 JSON 内核解析失败（YAML 规范禁止 Tab 缩进） | §1 E13＋libyaml 口径参考实测 | **不成立**。内核对 Tab 缩进 JSON 解析出 2 个节点。E13 夹具的 Tab 位于行首，但 JSON 全篇为流式集合写法，流式上下文允许 Tab 作分隔空白（libyaml 扫描器在 flow_level 大于 0 时跳过 Tab；块结构行首 Tab 才被拒绝——Ruby Psych 即 libyaml 0.2.1 对同一夹具解析成功、对块结构 Tab 对照组报错）。App 侧 Yams 的实际命中路径由 T5b 实证；JSON 回退分支按正式路径实现与测试（§2.1），不以 T5b 的结果为前提 |
| H9 | gzip 传输的订阅落盘为压缩体，解码入口需先识别 gzip | §1 E12 | **不成立**。内核透明解压，落盘的是解压后的链接行；解码入口不需要 gzip 识别 |
| H10 | 旧式整体 base64 的 `ss` 链接内核不解析 | §1 E11 | **不成立**（随包内核 v1.19.36）。带填充、无填充、URL 安全表三种变体全部解析为 Shadowsocks；v1.19.34 上带填充的变体被跳过（§1.5）。App 须实现该分支 |

**与任务书前提不符之处的处置**：任务书第 2 点「若实验证明正常流程下缓存恒为规范 YAML，则写明缺口不会触发」的前提被 H1／H2 否定，故本稿**不**采用「缺口在正常流程下不会触发」的表述，三种处置档位仍完整列出供裁定（§4 D1）；任务书建议的识别顺序「base64 解码后再识别（含 YAML）」按 H5 改为与内核一致（§2.1）；解码器行数按 H3 重估（§3），粗估的「200～400 行」只覆盖「仅取节点名」的口径。

## 1. 事实：提供者缓存的真实形态（隔离实验）

### 1.1 实验方法

- 内核：随包内核版本的无特权副本 `/private/tmp/cbx-mihomo-unpriv-36/mihomo`（自主检出的构建期下载件 `Sources/ClashBar/Resources/bin/mihomo` 复制，`-v` 为 v1.19.36；该文件不入库）。每个实验独立 `-d` 临时目录，控制器以 `-ext-ctl 127.0.0.1:<系统分配空闲端口>` 覆盖，不碰生产内核与生产控制器。
- 订阅源：Python 本地 HTTP 服务，只绑 `127.0.0.1` 的系统分配空闲端口；节点全部为假地址 `example.invalid` 与占位凭据；关闭健康检查；规则只有 `MATCH,DIRECT`，内核不发任何出站流量。
- 最小配置：`proxy-providers.sub` 声明一个提供者，`proxy-groups.POOL` 以 `use: [sub]` 引入；先 `mihomo -t -d <目录> -f <配置>` 校验，再正式启动，经 `GET /providers/proxies` 读取内核实际解析结果，结束后以 `cmp` 比对 `path` 文件与服务端提供的内容。
- 实验脚本：`/private/tmp/cbx-providercache-exp/run_exp.py`（不入库；`MIHOMO_BIN`／`MIHOMO_TAG`／`ONLY` 环境变量指定副本、输出目录与用例子集）。

### 1.2 结果（随包内核 v1.19.36）

| 实验 | 提供者 | 提供的内容 | 内核解析结果 | `path` 文件最终形态 |
|---|---|---|---|---|
| E1 | http | 链接形态（ss／vmess／trojan／vless／hysteria2 各 1） | 5 节点 | **链接形态**，与响应体逐字节一致（734 B） |
| E2 | http | base64 形态（E1 内容整体编码） | 5 节点 | **base64 形态**，逐字节一致（980 B） |
| E3 | http | 规范 YAML（2 节点） | 2 节点 | 规范 YAML，逐字节一致（169 B） |
| E4 | http | JSON（空格缩进，2 节点） | 2 节点 | JSON，逐字节一致（258 B） |
| E5／E6 | file | 链接形态／base64 形态 | 各 5 节点 | 文件本身，不变 |
| E7／E8 | http | `path` 预置链接／base64 形态，订阅地址返回 404 | 各 5 节点（直接用预置缓存） | 预置内容，未被改写 |
| E9 | file | 其它 scheme 各 1 行（含 mierus 4 种写法） | 10 节点：ssr、hysteria、tuic、anytls、socks5、http、mieru×4 | 不变 |
| E10 | http | `path` 预置链接形态，订阅地址可达且返回规范 YAML | 5 节点（仍是预置内容） | 链接形态；缓存未过期（`interval` 内）时内核不重新拉取 |
| E11 | file | 旧式整体 base64 的 ss：带填充／无填充／URL 安全表 | 3 节点（全部解析） | 不变 |
| E12 | http | 响应 `Content-Encoding: gzip`，正文为 E1 的 gzip 压缩体（392 B） | 5 节点 | **解压后**的链接行（734 B），与 E1 落盘内容一致 |
| E13 | http | JSON（Tab 缩进，2 节点） | 2 节点 | JSON，逐字节一致（224 B） |
| E14 | http | 链接形态，CRLF 行尾 | 5 节点 | 原样（含 CRLF），逐字节一致（739 B） |
| E15 | http | base64 形态，每 76 列换行 | 5 节点 | 原样（含换行），逐字节一致（993 B） |
| E16 | file | `proxies: 5`（类型错误） | 提供者初始化报错，节点数 0 | 不变 |
| E18 | file | 16 KiB 二进制 | 提供者初始化报错，节点数 0 | 不变 |

关键输出摘录（脱敏，端口略）：

```
[/providers/proxies] sub: type=HTTP node_count=5            （E1）
    - name='US-ss-1' type='Shadowsocks' … name='US-hy2-1' type='Hysteria2'
[path 文件] providers/sub.yaml: 734 bytes, 形态=链接行（5 行）
[/providers/proxies] sub: type=File node_count=10           （E9）
    - name='m1:8443/TCP' type='Mieru'   - name='fallback:8444/UDP' type='Mieru'
    - name='m3:8443/TCP' type='Mieru'   - name='m3:8444/UDP' type='Mieru'
[/providers/proxies] sub: type=File node_count=3            （E11）
    - name='legacy-pad' type='Shadowsocks'  - name='legacy-nopad' …  - name='legacy-urlsafe' …
[path 文件] providers/sub.yaml: 734 bytes, 形态=链接行（5 行）  （E12，服务端提供的是 392 B gzip 体）
[/providers/proxies] sub: type=File node_count=0            （E16）
    initial proxy provider sub error: yaml: unmarshal errors: cannot unmarshal !!int `5` into []map[string]interface {}, convert v2ray subscribe error: format invalid
```

### 1.3 结论

1. **正常流程下缓存不是规范 YAML**：内核把订阅响应体原样写入 `path`，缓存形态由订阅服务决定。订阅返回链接或 base64（订阅服务的常见形态）时，提供者缓存就是链接或 base64，而内核自身能正常解析使用。
2. `file` 类型提供者同样接受链接／base64 内容（E5、E6）。
3. 预置的非规范缓存会被内核直接读取使用且不被改写（E7、E8、E10）。
4. 因此本缺口在正常使用中会触发：凡配置里 `http` 提供者**声明了 `path`** 且订阅不是 YAML，该提供者支撑的地区在候选目录中就被判为「无法判定候选」且不可锁定，而内核实际有可用节点。未声明 `path` 的 `http` 提供者由内核按订阅地址哈希选择缓存路径（`adapter/provider/parser.go:87`），App 无从读取，一律记「远程提供者未声明本地缓存路径（path）」——这是既有行为，列为本件之外的已知残余缺口（§6）。
5. gzip 由内核透明解压后落盘（E12）；CRLF 行尾与带换行的 base64 均被内核接受（E14、E15）；Tab 缩进 JSON 被内核接受（E13）；旧式整体 base64 的 `ss` 被随包内核解析（E11）。App 的识别口径须逐项对齐（§2.1）。
6. `proxies: 5` 与二进制内容在内核侧同样是提供者初始化失败、节点数 0（E16、E18），与 App 侧「不可用」结局等价。

### 1.4 内核的识别顺序、写入与链接转换规则（源码对照：`MetaCubeX/mihomo` 标签 `v1.19.36`，`common/convert` 四个文件与主干提交 `d3dadabf36a8` 逐字节一致）

- 写入链路：`Fetcher.loadBuf`（`component/resource/fetcher.go:155`，内容哈希变化才写）→ `HTTPVehicle.Write`（`component/resource/vehicle.go:114–116`，`safeWrite(path, buf)`），`buf` 即 `io.ReadAll(resp.Body)` 的原始字节——这是 §1.3 第 1 条的源码依据。
- 大小限制：提供者字段 `size-limit`（`adapter/provider/parser.go:38`）只在大于 0 时以 `io.LimitReader` 截断读取（`vehicle.go:157–158`），不设即无上限。
- 识别顺序（`adapter/provider/provider.go:384–394`）：先按 YAML 反序列化；**YAML 解析失败**才调用 `ConvertsV2Ray`；YAML 解析成功但没有 `proxies` 字段则直接报错，不回退。类型错误（如 `proxies: 5`）属于反序列化失败，同样进入链接转换，零节点后报错（E16）。
- `ConvertsV2Ray`（`converter.go:16–733`）：先对整段内容做 base64 解码（`DecodeBase64`／`tryDecodeBase64`，`base64.go:16–34`：先试无填充标准表、再试带填充标准表，失败则原文；Go 的解码器忽略输入中的 `\r` 与 `\n`，其它空白非法），再按 `\n` 分行；每行去掉尾部空格与 `\r`；空行、不含 `://` 的行跳过；scheme 小写后查表；未知 scheme 或解析失败的行跳过；解析出的节点数为 0 则整体报错。
- 支持的 scheme：`hysteria`、`hysteria2`／`hy2`（含 `+realm` 变体）、`tuic`、`trojan`、`vless`、`vmess`、`ss`、`ssr`、`socks`／`socks5`／`socks5h`／`http`／`https`、`anytls`、`mierus`（E1、E9 实证；两个副本的二进制均含 `mierus` 字面值）。
- 旧式整体 base64 的 `ss`（`converter.go:425–435`）：URL 无端口时把主机部分整体 base64 解码后重组 `ss://` 再解析（E11）。
- 重名规则（`uniqueName`，`converter.go:735–745`）：首次出现的名字原样使用；再次出现依次加 `-01`、`-02` 后缀。
- 各 scheme 的输出键见 §2.3。内核只在 trojan 与 vless／vmess-AEAD 两个分支的 ws／httpupgrade 传输写入随机 `User-Agent` 请求头（`RandUserAgent`，`converter.go:202`、`v.go:113`）；vmess v2rayN 的 ws 分支不写。App 不生成。

### 1.5 版本差异记录

v1.19.34 对照副本（`/private/tmp/cbx-mihomo-unpriv/mihomo`）已运行全部 E1～E18；除下表一项外结果与 v1.19.36 相同。

| 项 | v1.19.36（随包） | v1.19.34（对照副本） |
|---|---|---|
| E11 旧式整体 base64 的 ss | 带填充／无填充／URL 安全表三种变体全部解析 | 无填充与 URL 安全表两种解析，**带填充 `=` 的变体被跳过** |
| 其余 E1～E10、E12～E16、E18 | 见 §1.2 | 结果相同（含 `mierus` 解析、gzip 透明解压、CRLF 与带换行 base64 可读、Tab 缩进 JSON 可读、`proxies: 5` 与二进制内容提供者初始化失败） |

实施与验收一律以实施时的随包内核版本重跑 §5.2，并把新差异记入 §8。

## 2. 方案

### 2.1 识别顺序（与内核同口径）

```
读取 path 文件
 ├─ 文件不存在 → 不可用，走既有「远程提供者尚无本地缓存」／「提供者类型「X」本地内容不存在」原因
 ├─ 读取失败（非 UTF-8／超过文件字节数上限）→ 不可用，走既有「读取或解析失败」或「超过大小上限」原因
 └─ 读取成功
      ├─ ① YAML 解析成功且根为映射
      │    ├─ proxies 为节点数组 → 节点列表（既有路径，语义不变）
      │    └─ 否则 → 不可用「读取或解析失败」（内核对同样的内容也是提供者初始化失败，E16；不回退到链接解码）
      └─ ② YAML 解析失败或根不是映射
           ├─ ②a JSON 回退（正式路径）：文本以 { 或 [ 开头时用 JSONSerialization 解析为映射，成功则按 ① 的口径处理 proxies
           └─ ②b 否则 → 链接形态解码（新增）
                ├─ a. 整段 base64 解码：忽略 \r 与 \n，先试无填充、再试带填充；失败则用原文（解码后文本也受字节数上限约束）
                ├─ b. 按行识别：去掉尾部空格与 \r；空行跳过；无 "://" 跳过；scheme 小写查表
                ├─ c. 可识别行 → 完整节点定义；未知 scheme／解析失败／名字为空／超过单行长度上限的行 → 跳过并计数
                └─ d. 节点数 ≥ 1 → 可用（附解码说明）
                     0 且至少一行含 "://" → 不可用「非规范形态（链接或 base64），未识别出节点」
                     0 且没有任何行含 "://" → 不可用「读取或解析失败」（非链接形态：age 密文、其它文本等）
```

- JSON 缓存走 ①（E4、E13 证明内核接受空格与 Tab 两种缩进的 JSON 并原样缓存）。JSON 回退 ②a 是正式路径：Yams（libyaml）与内核的 YAML 解析器实现不同，Tab 缩进 JSON 之类边角的命运由 T5b 实证，无论命中 ① 还是 ②a 结果都须是 2 个节点；回退只在 YAML 失败且文本形似 JSON 时触发，方向是收窄与内核的差异（libyaml 比 yaml.v3 更严的情形），不会比内核更宽松。
- base64 解码后的文本**只**按行识别链接，不再回试 YAML（H5，与内核一致；base64 包裹的 YAML 内核本身也不支持）。
- 不做比内核更宽松的识别：目录必须如实反映内核实际加载的节点集合，App 多识别出来的节点内核并没有加载。
- 「非规范形态」原因只用于内容可辨认为链接形态的情况；二进制与 age 密文不冒充链接形态（§6 残余面）。

### 2.2 解码器形态

- 新增 `Sources/ClashBar/Services/RegionProviderLinkDecoder.swift`，纯逻辑、无 I/O、无网络：输入缓存文本，输出 `nodes: [[String: Any]]`、`recognizedCounts: [scheme: Int]`、`skippedLineCount: Int`、`isBase64Wrapped: Bool`。
- scheme 表与「链接参数 → 节点字段」映射表以声明式静态表表达（每个 scheme 一条规格：输出 `type`、必填部分、参数映射、传输层映射），代码只保留固定的分派流程；阈值集中在 `RegionProviderDecodeLimits` 一处，测试可注入。
- `RegionProviderContentLoader.load` 新增 `language: AppLanguage` 参数（6 个调用点传 `uiLanguage`），不可用原因与解码说明经 `L10n.t(key, language:, args)` 生成；`RegionProviderSnapshot` 新增 `linkDecodeNote: String?`（缺省 nil，6 处构造点只改成功分支）。
- `RegionCandidateResolver.swift` 其余改动：`readFileProviderNodes` 改为统一的本地内容解码入口（读取失败与解析失败分别记因，YAML 路径不变，失败后调用链接解码器）；`loadLocalContent` 对「非规范形态零节点」与「超过大小上限」给出新的不可用原因（§2.5）；`resolve` 把部分识别的解码说明转为一条目录 issue。
- 解码出的 `port`、`alterId` 等数值字段统一归一为整数（内核对除 mieru 外的全部 scheme——ss、vmess、vless、trojan、hysteria、hysteria2 缺省、tuic、ssr、socks／http、anytls——都输出字符串端口；mihomo 两种都接受，App 归一以保证身份标记稳定）。
- 名字为空的行跳过并计数（内核对部分 scheme 会保留空名节点；App 的精确匹配过滤与快照校验不适合空名，且空名节点无法被选择或展示）。

### 2.3 scheme → 节点字段映射（解码范围）

各 scheme 的输出键与来源以内核 `v1.19.36` 的 `converter.go`／`v.go` 为准，下表为实施对照的摘要；实施须逐条对照源码，不能确定的变体一律跳过计数、不猜。

| scheme | 输出 `type` | 输出键（来源） |
|---|---|---|
| `ss` | `ss` | `name`（fragment）、`server`、`port`、`cipher`／`password`（userinfo，或其 base64url／base64 解码后的 `cipher:password`）、`udp: true`、`udp-over-tcp`（`udp-over-tcp=true` 或 `uot=1`）、`plugin`／`plugin-opts`（`plugin` 参数：obfs 或 v2ray-plugin）。URL 无端口时按旧式整体 base64 解码重组后再解析（E11 三种变体） |
| `vmess` | `vmess` | v2rayN 形态（base64 JSON）：`name`（`ps`）、`server`（`add`）、`port`、`uuid`（`id`）、`alterId`（`aid`，缺省 0）、`udp`／`xudp: true`、`tls: false`（`tls` 以 tls 结尾时改 true）、`skip-cert-verify: false`、`cipher`（`scy`，缺省 auto）、`servername`（`sni`）、`alpn`、`network`（`net`）、`ws-opts`／`http-opts`／`h2-opts`／`grpc-opts`；Xray AEAD 形态走与 vless 共用的链接解析（主机部分不做 base64 解码）并补 `alterId: 0`、`cipher`（`encryption` 覆盖） |
| `vless` | `vless` | 主机部分先整体尝试 base64 解码，成功则以解码结果替换主机再解析（`converter.go:239–241`）。共用链接解析：`name`、`server`、`port`、`uuid`、`udp: true`、`tls`／`client-fingerprint`（`security` 为 tls／reality；`fp` 缺省 chrome）、`alpn`、`fingerprint`（`pcs`）、`servername`（`sni`）、`reality-opts{public-key: pbk, short-id: sid, support-x25519mlkem768}`（`support-x25519mlkem768` 参数可解析为布尔时写入）、`packetEncoding` 三分支（缺省 → `xudp: true`；`packet` → `packet-addr: true`；`none` → 不写）、`network`（`type`，缺省 tcp）及 `ws-opts`／`http-opts`／`h2-opts`／`grpc-opts`／`xhttp-opts`；另加 `flow`（小写）、`encryption`（非空时） |
| `trojan` | `trojan` | `name`、`server`、`port`、`password`（userinfo）、`udp: true`、`skip-cert-verify`（`allowInsecure`）、`sni`、`alpn`、`network`（`type` 非空时）、`ws-opts`／`grpc-opts`、`client-fingerprint`（`fp`，缺省 chrome）、`fingerprint`（`pcs`） |
| `hysteria2`／`hy2` | `hysteria2` | `name`、`server`、`port`（缺省 443）、`ports`（端口跳跃段）、`obfs`、`obfs-password`、`sni`、`skip-cert-verify`（`insecure`）、`alpn`、`fingerprint`（`pinSHA256`）、`up`／`down`、`password`（userinfo 解码）；`+realm` 变体输出 `realm-opts` |
| `hysteria` | `hysteria` | `name`、`server`、`port`、`sni`（`peer`）、`obfs`、`alpn`、`auth_str`（`auth`）、`protocol`、`up`／`down`（或 `upmbps`／`downmbps`）、`skip-cert-verify`（`insecure`） |
| `tuic` | `tuic` | `name`、`server`、`port`、`udp: true`；有密码时 `uuid`＋`password`，否则 `token`；`congestion-controller`（`congestion_control`）、`alpn`、`sni`、`disable-sni`（`disable_sni=1`）、`udp-relay-mode`（`udp_relay_mode`） |
| `ssr` | `ssr` | `name`（`remarks` 解码）、`server`、`port`、`cipher`（method）、`password`、`obfs`、`protocol`、`udp: true`、`obfs-param`、`protocol-param` |
| `socks`／`socks5`／`socks5h` | `socks5` | `name`（fragment；空则 `server:port`）、`server`、`port`、`username`／`password`（userinfo base64 解码后按 `:` 拆分）、`skip-cert-verify: true` |
| `http`／`https` | `http` | 同上；`https` 另加 `tls: true` |
| `anytls` | `anytls` | `name`（fragment；空则 `server:port`）、`server`、`port`、`username`、`password`（缺省同 username）、`sni`、`fingerprint`（`hpkp`）、`skip-cert-verify`（`insecure=1`）、`udp: true` |
| `mierus` | `mieru` | **一行生成 N 个节点**：`port` 与 `protocol` 为等长的重复参数，第 i 个 `port` 与第 i 个 `protocol` 配对各生成一个节点（两列表长度不等则整行跳过；单个参数内用逗号分隔的值在端口转整数时失败，**只跳过该组，其余组仍生成**）。每个节点：`name`＝`<基名>:<端口>/<协议>`（基名回退链：fragment → `profile` 参数 → server）、`server`、`transport`（单值）、`udp: true`、`username`、`password`、`port`（整数）或 `port-range`（端口含 `-`）、`multiplexing`、`handshake-mode`、`traffic-pattern` |

传输层共用的参数映射：`type=ws|httpupgrade` → `ws-opts{path, headers{Host}}`（httpupgrade 另加 `network: ws` 与 `v2ray-http-upgrade: true`）；`type=grpc` → `grpc-opts{grpc-service-name}`（`serviceName`）；`type=http` → `h2-opts{host, path}`；`type=xhttp` → `xhttp-opts{path, host, mode}` 与 `extra` JSON 的展开。早期数据参数按分支各自处理（`converter.go:197–220、384–397`，`v.go:122–137`）：

| 分支 | `ed` | `eh` |
|---|---|---|
| trojan | 不处理 | 不处理 |
| vless／vmess-AEAD，`ws` | `max-early-data`＝ed，`early-data-header-name`＝`Sec-WebSocket-Protocol`；ed 非整数则整行跳过 | 非空时写 `early-data-header-name` |
| vless／vmess-AEAD，`httpupgrade` | `v2ray-http-upgrade-fast-open: true`；ed 非整数则整行跳过 | 同上 |
| vmess v2rayN，`ws`／`httpupgrade` | 在 `path` 参数的查询串里解析，映射同上两行，解析成功后从 path 中删去 `ed` 并以改写后的 path 写入 `ws-opts.path`；ed 非整数则忽略、不报错 | 查询串内非空时写 `early-data-header-name`（不从 path 中删除） |

ws 请求头语义按 scheme 复刻：trojan 只在 `host` 非空时写 `headers.Host`；vless 与 vmess-AEAD 恒写 `Host`（可为空串）；vmess v2rayN 只在 `host` 非空时写 `Host` 且 `ws-opts.path` 缺省 `/`。

### 2.4 行处置与可用口径

- 单行无法解析（未知 scheme、缺必填部分、参数非法、名字为空、超过单行长度上限）：**跳过并计数**，不影响其余行。
- 识别出至少 1 个节点：提供者**可用**，节点集合为已识别子集；有跳过行时附解码说明进目录 issues（§2.5）。受限分支只会收入经探测核验的节点，子集不会放宽准入，只会缩小候选池。
- 识别出 0 个节点：提供者**不可用**，原因按 §2.1 的 d 分支；地区判「无法判定候选」——不能冒充空池（0 个候选＝真空池的语义保留给 `proxies: []`）。

### 2.5 留痕、本地化与界面呈现

- 不可用原因全部本地化（既有 10 条中文字面量改为 `L10n.t`，zh-Hans 与 en 成对；新增原因同样走本地化），key 统一前缀 `region_lock.provider.*`：既有 `file_missing_path`、`remote_missing_path`、`type_no_local_content`、`working_directory_unavailable`、`path_escapes_working_directory`、`file_read_or_parse_failed`、`remote_cache_missing`、`type_local_content_missing`、`remote_cache_read_or_parse_failed`、`type_local_content_read_or_parse_failed`（中文文案与现有一字不改，英文按同义撰写）；新增 5 个 key 的成对文案示例：

| key | zh-Hans | en |
|---|---|---|
| `remote_cache_unrecognized_links` | 远程提供者缓存为非规范形态（链接或 base64），未识别出节点：%@ | Remote provider cache is in a non-canonical form (links or base64) and no node was recognized: %@ |
| `file_unrecognized_links` | file 提供者为非规范形态（链接或 base64），未识别出节点：%@ | File provider is in a non-canonical form (links or base64) and no node was recognized: %@ |
| `cache_over_size_limit` | 缓存超过大小上限：%@ | Provider cache exceeds the size limit: %@ |
| `link_decode_partial` | 链接形态缓存：识别 %d 个节点，%d 行未识别已跳过（%@） | Link-form cache: %d nodes recognized, %d unrecognized lines skipped (%@) |
| `issue_link_decode` | 提供者「%@」%@ | Provider "%@": %@ |

- 部分识别：`RegionProviderSnapshot.linkDecodeNote` 由 `RegionCandidateResolver.resolve` 转为一条目录 issue，经既有 `logRegionLockCatalogIssues` 按「配置＋问题签名」去重记 warning。全部行识别成功时不记 issue（不是问题）。
- `resolve` 内其余目录问题文案（策略组重名、组引用成环等约 20 条）不在本件本地化范围，记入 §6。
- 界面：地区选项恢复为可选并显示已识别节点数（已识别子集是内核实际节点数的下界）；本期不加新的界面标注（§4 D4）。

能力—入口—操作路径—权限对照：

| 能力 | 入口 | 操作路径 | 权限 |
|---|---|---|---|
| 链接／base64 形态提供者的地区变为可选并显示候选数 | 菜单栏面板 ›「设置」页 › AI 出口地区锁定区块（`SystemTabView+RegionLock.swift`，既有入口，无新增控件） | 打开面板 › 设置 › 在「锁定分组」下的地区选项中，原本标注「无法判定候选」的地区变为可选并显示已识别节点数 › 选中后按既有启用流程探测与锁定 | 无需特权；只读内核工作目录内的提供者缓存文件（既有路径解析与越界判定） |
| 未识别行与零节点的留痕 | 菜单栏面板 ›「日志」页（既有入口） | 目录装载时自动写入 warning「地区锁定候选目录检出问题：…」；同一配置同一问题只记一次 | 无 |

### 2.6 安全面

- 只读本地文件：路径解析与相对路径越界判定沿用 `resolveFileProviderURL`／`escapesWorkingDirectory`，不改。
- 不发起网络请求、不执行任何内容、不写任何文件；解码只做 base64、JSON 与 URL 分量解析，产物只含字符串、整数、布尔、数组与字典。
- 上限（新增，`RegionProviderDecodeLimits` 单一来源）分路径施加：
  - **两条路径共有**：文件字节数 16 MiB；链接路径的 base64 解码后文本 16 MiB。超限 → 不可用「缓存超过大小上限：〈path〉」，不判空池。16 MiB 只是安全兜底，不是卡顿缓解手段——整读发生在主线程属既有问题，不在本件处理。内核侧对应的是提供者字段 `size-limit`（不设即无上限，§1.4），App 上限与之无派生关系，取远大于真实缓存的常量。
  - **只约束链接解码路径**：行数 20 000、单行 64 KiB。规范 YAML 路径不受这两项约束——两千节点以上的订阅每节点七到十行，会超过行数上限，施加会使现有可用提供者翻转为不可用。
- 解码出的节点字段进入 inline 快照的信任级别与规范 YAML 缓存相同（都来自同一份本地文件），不新增信任面。

### 2.7 与内核实际加载结果不一致时的口径

- 候选目录只负责候选计数与展示，**最终以内核为准**。App 解码器与内核转换器规则相同但实现独立；两者不一致时，普通路由仍由内核自己的提供者决定，受限分支只会使用 App 解码出、且经出口探测核验的节点——不一致最多缩小候选池，不会放入未核验节点。
- 候选数显示的是 App 已识别节点数；与内核不一致时以 §2.5 的解码说明留痕。
- 身份标记按 App 归一后的 payload 计算；同一份缓存内容重复读取得到相同标记。订阅日后切换形态（如改为 YAML）时同一节点的标记会变化，账本中的旧记录自然失效并等待重新探测——这是身份「同名换内容必须得到不同标记」的既有语义。
- 与内核的有意差异有三处：名字为空的行跳过（§2.2）；不生成随机 `User-Agent`（内核加载时自行补默认值）；App 跳过了内核会解析的行时，其后同名节点的 `-01／-02` 编号会与内核错位——后果有界，只影响展示名与候选池大小，准入仍以探测为准。

## 3. 改动面估算（按阶段）

| 阶段 | 文件 | 改动 | 估算行数 |
|---|---|---|---|
| 第一阶段 | `Sources/ClashBar/Services/RegionProviderLinkDecoder.swift` | 新增：行循环、base64、URL／查询解析、重名规则、共用链接解析，ss（含旧式整体 base64）／vmess／vless／trojan／hysteria2 | 400～450 |
| 第一阶段 | `Sources/ClashBar/Services/RegionCandidateResolver.swift` | 统一解码入口与上限；`language` 参数；`RegionProviderSnapshot` 加 `linkDecodeNote`；原因本地化；新原因；解码说明转 issue | 约 90 |
| 第一阶段 | `zh-Hans.lproj/Localizable.strings`、`en.lproj/Localizable.strings` | 成对新增 15 个 key | 各 15 |
| 第一阶段 | `Tests/ClashBarTests/RegionProviderLinkDecoderTests.swift` | 新增 §5.1 第一阶段用例 | 约 300 |
| 第一阶段 | `Tests/ClashBarTests/RegionCandidateResolverTests.swift` | 追加 §5.1 装载路径用例 | 约 180 |
| 第二阶段 | `RegionProviderLinkDecoder.swift` | 扩展 hysteria／tuic／ssr／socks／http／anytls／mierus | 220～260 |
| 第二阶段 | `RegionProviderLinkDecoderTests.swift` | 扩展用例 | 约 150 |
| 不改 | Windows（§7） | 无改动 | 0 |

合计约 1 350～1 500 行（含测试）。等价性验证通道（§5.2 V3）两阶段共用。

## 4. 决策点

| 编号 | 决策点 | 选项 | 建议与理由 |
|---|---|---|---|
| D1 | 处置档位 | **A** 补齐链接／base64 解码（完整节点定义）<br>**B** 只识别形态、改进留痕与提示（地区仍不可选）<br>**C** 不做 | **A**。实验证明缺口在正常流程下触发（§1.3），订阅为链接／base64 的提供者在内核里明明可用，目录却判「无法判定」；按「可以不用不能没有」应补齐。B 的留痕改进已包含在 A 中（未识别行的计数与说明），C 放弃的是一项已证实会触发的常用能力 |
| D2 | 解码范围 | **A2 分两阶段**：第一阶段做 ss（含旧式整体 base64）／vmess／vless／trojan／hysteria2 五种并跑通等价性验证通道（同一份链接行分别经 App 解码与内核加载，比对**节点名列表**——数量相等、逐一相等，含 `-01` 重名后缀；字段级一致性没有比对通道，因控制器不暴露节点参数，以 V2「内核可加载」与运行时出口探测核验兜底）；第二阶段按同一通道扩展其余 scheme（hysteria／tuic／ssr／socks／http／anytls／mierus）<br>**A1** 只做五种 | **A2 分两阶段**。范围默认全收；先以五种最常见 scheme 打通「App 解码结果＝内核加载结果」的验证通道，再按同一通道扩展，每一步都有内核实证兜底。两阶段的中间态：第一阶段完成后，只含其余 7 种 scheme 的提供者仍不可判定，混合提供者可用但其中未覆盖的行落入「跳过并计数」、候选数偏少；A1 则把这一中间态固定为终态 |
| D3 | 部分识别时的可用口径 | **可用**（按已识别节点计候选，日志留痕跳过数）<br>**整体不可用** | **可用**。受限分支只收入探测核验过的节点，子集不放宽准入；整体不可用会让一行特殊链接拖垮整个提供者，退回现状 |
| D4 | 界面是否标注「部分识别」 | **不加标注**（仅日志留痕）<br>地区选项上增加标注 | **不加标注**。目录问题走既有 warning 日志是已定口径；已识别数是下界，锁定功能不受影响。若 BOSS 要求可视化，可在选项行加信息角标，需新增文案 key 与界面改动，建议另立小件 |

> BOSS 2027-01-02 拍板：D1＝A、D2＝A2（第一阶段）、D3＝可用、D4＝不加标注，均同建议；本稿定稿。

## 5. 验证计划

### 5.1 单元测试（`swift test`，每条写明断言；装载路径用例显式传 `.zhHans`）

| 编号 | 用例 | 断言 |
|---|---|---|
| T1 | 链接形态五种 scheme 各 1 行（E1 同款夹具） | 解码出 5 个节点；每个节点的 `name`、`type`、`server`、`port` 与凭据键（ss 的 `cipher`／`password`、vmess 的 `uuid`／`alterId`、trojan 与 hysteria2 的 `password`、vless 的 `uuid`／`tls`）与预期一致 |
| T2 | base64 整段（E2 同款夹具） | 结果与 T1 逐节点相等；`isBase64Wrapped == true` |
| T2b | base64 整段每 76 列换行（E15 同款夹具） | 结果与 T1 逐节点相等 |
| T2c | 链接形态 CRLF 行尾（E14 同款夹具） | 结果与 T1 逐节点相等 |
| T3 | 规范 YAML 缓存经统一入口 | 节点数与内容与现状一致；`linkDecodeNote == nil` |
| T4 | YAML 可解析但 `proxies` 不是节点数组（`proxies: 5`） | 不可用；原因含「读取或解析失败」；不进入链接解码（内核对同样内容也是提供者初始化失败，E16） |
| T5a | JSON 缓存，空格缩进（E4 同款夹具） | 走 YAML 路径解出 2 个节点（实证 Yams 读取 JSON） |
| T5b | JSON 缓存，Tab 缩进（E13 同款夹具），经统一入口 | 解出 2 个节点，与内核实测一致；记录实际命中的路径（YAML 路径或 JSON 回退 ②a），两者皆为通过 |
| T5c | JSON 回退函数直测：空格与 Tab 两种缩进的 JSON 文本 | 均解析为映射且 `proxies` 为 2 个节点的数组 |
| T5d | JSON 回退的边界：`proxies: 5`、链接形态文本、二进制字节 | 均不进入 JSON 回退（分别走 ① 的不可用分支、②b、读取失败） |
| T6 | 3 行有效＋2 行未知 scheme＋1 行无 `://`＋2 个空行 | 3 个节点；`skippedLineCount == 3`（空行不计数）；说明含「未识别」 |
| T7 | 全部为未知 scheme（每行都含 `://`） | `nodes == nil`；原因含「未识别出节点」；对应地区 `isDeterminable == false`；`candidateCount` 为 nil（不是 0） |
| T8 | 两行同名 fragment | 名字为 `US-1` 与 `US-1-01` |
| T9 | 名字为空的非兜底 scheme 行（如 vless 无 fragment） | 该行跳过并计数 |
| T10a | 注入 1 KiB 文件上限，写入 2 KiB 缓存 | 不可用；原因含「超过大小上限」 |
| T10b | 单行超过 64 KiB 的链接行，前后各有 1 行有效 | 该行跳过并计数；解出 2 个节点；说明含「未识别」 |
| T10c | 注入 1 KiB 解码后文本上限，base64 整段解码后超限 | 不可用；原因含「超过大小上限」 |
| T11 | 旧式整体 base64 的 ss 三种变体（E11 同款夹具） | 3 节点；`cipher`／`password`／`server`／`port` 正确 |
| T12 | scheme 覆盖表：`hy2`→`hysteria2`、`socks`／`socks5h`→`socks5`、`https`→`http` 且 `tls == true`、`hysteria`、`tuic`、`anytls`、`ssr`、`mierus`→`mieru` | 各自 `type` 与表一致 |
| T12b | mierus 多值与名称回退（E9 同款夹具） | 重复参数 `port=8443&port=8444&protocol=TCP&protocol=UDP` 展开为 `m3:8443/TCP` 与 `m3:8444/UDP` 两个节点，`transport` 分别为 `TCP`、`UDP`；无 fragment 时名称取 `profile`；单参数内逗号分隔的行跳过并计数 |
| T13 | 端口归一：hysteria2 缺省端口、hysteria、ssr、socks、http、anytls 的字符串端口 | `port` 均为整数且值正确；两次读取身份标记相同 |
| T14 | vless 的 ws（`host`／`path`／`ed`）、grpc（`serviceName`）、reality（`pbk`／`sid`／`support-x25519mlkem768`）、xhttp（`mode`／`path`） | 嵌套键 `ws-opts`／`grpc-opts`／`reality-opts`／`xhttp-opts` 的值与 §2.3 一致 |
| T14b | vless 与 vmess-AEAD 的 `packetEncoding` 缺省／`packet`／`none` | 分别为 `xudp: true`／`packet-addr: true`／两者都不写 |
| T14c | ws 请求头与早期数据按分支：trojan `host` 为空与非空；vless `host` 为空；vmess v2rayN `host` 为空；vless `httpupgrade`＋`ed=2048`；vless `ws`＋`eh`；vmess v2rayN `ws` 的 path 查询串含 `ed=2048`；trojan 带 `ed` | trojan 空 `host` 不写 `headers.Host`；vless 恒写且为空串；vmess v2rayN 不写 `Host` 且 `ws-opts.path` 为 `/`；vless `httpupgrade`＋`ed` 得 `ws-opts["v2ray-http-upgrade-fast-open"] == true` 且无 `max-early-data`；vless `ws`＋`eh` 得 `early-data-header-name` 为 `eh` 值；vmess v2rayN 的 path 中 `ed` 被删去且 `max-early-data == 2048`；trojan 带 `ed` 不产生任何早期数据键 |
| T15 | `RegionProviderContentLoader.load` 读链接形态缓存文件（`type: http` 与 `type: file` 各一） | `nodes` 数为 5；`linkDecodeNote` 非 nil 且不含「未识别」；无目录 issue |
| T16 | 链接形态缓存与等价 YAML 缓存 | 两者解出的 `name`／`type`／`server`／`port` 相同；身份标记不同（形态不同即内容不同，符合既有语义） |
| T17 | 二进制文件；`age-encryption.org/v1` 头＋二进制正文 | 均不可用；原因含「读取或解析失败」；不含「非规范形态」 |
| T18 | 规范 YAML 缓存超过 20 000 行（2 500 个节点） | 可用；节点数 2 500；不因行数上限翻转为不可用 |
| T19 | 本地化成对：全部不可用原因与解码说明 | `zhHans` 文案与现有中文一字不改（既有断言继续成立）；`en` 文案非空且不等于 key |

### 5.2 随包内核副本的隔离验证

以下步骤只用随包内核版本的无特权副本、独立临时目录与系统分配的空闲端口，不碰生产内核与控制器；订阅内容只含 `example.invalid` 假地址。副本按 §1.1 的方式取得（复制构建期下载件，不入库）。

- V1 复现 §1：按 §1.1 方法跑 E1～E18，断言 `path` 文件与服务端内容 `cmp` 逐字节一致（E12 断言与解压后的 E1 内容一致），并把与 §1.5 的差异记入 §8。
- V2 App 解码产物可被内核加载：由单测把 T1、T11、T12、T14 夹具的解码结果以 JSON 落到临时目录（测试在设置了环境变量 `CBX_DUMP_DECODED_NODES_DIR` 时落盘，默认不落盘）；写成 `proxy-providers: {sub: {type: inline, payload: <JSON>}}` 的最小配置，先 `mihomo -t` 通过，再正式启动后 `GET /providers/proxies` 断言 `node_count` 等于落盘节点数。
- V3 等价性验证通道：对 E1、E2、E9、E11、E14、E15 的夹具分别比较「内核 `/providers/proxies` 的节点名列表」与「App 解码的节点名列表」，断言数量相等、名字逐一相等（含 `-01` 重名后缀）；第一阶段跑通通道，第二阶段每扩展一个 scheme 跑一次。
- V4 实验后 `pgrep -fl mihomo` 只剩生产内核一个进程；本地订阅服务已退出。

### 5.3 四步验证

实施提交前按仓库纪律依次通过 `swiftformat --lint`、`swiftlint`（对照基线零恶化）、`swift build`、`swift test`。

## 6. 风险、残余面与未确认事项

| 项 | 说明 | 处置 |
|---|---|---|
| 转换器漂移 | 内核新增 scheme 或参数后 App 不认识 | 未识别行跳过并计数、不猜；实施对照随包版本的 `converter.go`／`v.go`，验收 V3 以副本实测兜底；内核升级件的升级校验可追加「转换器对照」检查，不在本件范围 |
| 解码产物内核不可加载 | 参数映射错误会让探测实例或主核的 inline 提供者加载失败 | 探测实例加载失败＝该次探测不可判定（失败即拒绝，不放行）；V2 逐 scheme 验证可加载 |
| 主线程解析开销 | 目录在主线程装载，6 个调用点，整读文件为既有行为 | §2.6 的上限只是安全兜底；主线程整读问题不在本件处理 |
| age 加密缓存（残余面） | 提供者配置了 `age-secret-key`（`parser.go:40`）时 `path` 是二进制密文，内核自行解密；App 不解密，缓存按「读取或解析失败」记不可用，该提供者支撑的地区仍不可选 | 不在本件范围；如需支持须另立件评估在 App 内解密的密钥保管与安全面 |
| 未声明 `path` 的 http 提供者（残余面） | 内核按订阅地址哈希选择缓存路径（`parser.go:87`），App 无从读取，一律「远程提供者未声明本地缓存路径（path）」 | 既有行为，不在本件范围；记入已知残余缺口 |
| `resolve` 内其余目录问题文案 | 约 20 条中文字面量（策略组重名、组引用成环等）未本地化 | 本件只本地化提供者不可用原因与解码说明（评审 M4 范围）；其余另立件 |
| Yams 对 Tab 缩进 JSON 的命中路径未实证 | 内核可读（E13）；libyaml 口径参考实测（Ruby Psych，libyaml 0.2.1）对同一夹具可读，预期 Yams 走 YAML 路径；JSON 回退 ②a 已是正式路径，不以此为前提 | T5b 实证并记录命中路径；T5c／T5d 锁定回退分支 |
| 内核版本差异 | v1.19.34 对带填充的旧式 ss 跳过，随包 v1.19.36 解析（§1.5） | 以实施时随包版本为准；V1 重跑并记录差异 |
| 实施期回写（2027-01-02） | 第一阶段实施时集成测试实测：v1.19.34 除带填充的旧式整体 base64 `ss` 外，**URL 安全表变体也跳过**（本稿 §1.5 原记录为「无填充与 URL 安全表两种可解析」，以实测为准）；随包 v1.19.36 三种变体全部解析 | App 按 v1.19.36 口径实现三种变体；集成测试对 v1.19.34 副本按实测收窄预期（`RegionProviderLinkEquivalenceIntegrationTests`）；本地化 key 实际新增 17 个（本稿 §2.5 表 15 个＋`type_local_content_unrecognized_links`、`link_decode_note`） | §1.5、§2.5 |

## 7. Windows 对等

Windows 端目前没有地区锁定与候选目录功能（`windows/src` 相关文件数为 0），本件**无对等实现需求**。Windows 后续引入地区锁定时，须同步实现同样的链接形态解码，并以同一份 scheme 规格表为数据来源，避免两端转换规则分叉。

## 8. 评审处置台账

评审意见按严重级逐条处置；处置前先在代码、内核源码或隔离实验上核实，核实结果与处置记录如下。

| 编号 | 评审意见 | 核实结果 | 处置 | 涉及章节 |
|---|---|---|---|---|
| C1 | 行数／单行长度上限不得施加于规范 YAML 路径；写明与内核 `size-limit` 的对齐依据；补「超过 20 000 行的规范 YAML 不回归」用例 | 成立。两千节点订阅每节点七到十行会超过行数上限；内核 `size-limit` 为提供者可选字段，不设即无上限（`parser.go:38`、`vehicle.go:157–158`） | 行数与单行长度上限改为只约束链接解码路径；YAML 路径只保留 16 MiB 字节上限并写明与 `size-limit` 无派生关系；新增 T18 | §2.6、§5.1 T18 |
| I1 | mieru 证据写错：副本二进制含 `mierus`；E9 无 mierus 夹具 | 成立。宽松匹配在两个副本均检出 `mierus://`；补 4 种夹具后 v1.19.36 与 v1.19.34 均解析 | 更正证据表述；E9 补夹具并实测；T11、T12b 保留 mierus | §1.2 E9、§1.4、§2.3、§5.1 |
| I2 | 旧式整体 base64 的 ss 机制为「base64 落入 userinfo、Host 为空」；App 实施同款跳过逻辑 | **部分不成立**。E11 实测：随包内核 v1.19.36 对带填充／无填充／URL 安全表三种变体**全部解析**（源码 `converter.go:425–435` 有该分支，标签源码与对照源码一致）；v1.19.34 只跳过带填充 `=` 的一种。按「同款跳过」实施会让 App 漏掉内核已加载的节点 | 机制表述以实测为准（§1.4、§1.5）；App **实现**该分支并用 T11 锁定三种变体；删除「若实测可解析则一并实现」的悬置表述 | §0.3 H10、§1.2 E11、§1.4、§1.5、§2.3、§5.1 T11 |
| I3 | mierus 一行→N 个节点、`transport` 单值、名称回退链 fragment→`profile`→server | 成立（源码 `converter.go:657–724`；E9：`m3:8443/TCP`、`m3:8444/UDP`、`fallback:8444/UDP`）。补充实测：配对按序号而非笛卡尔积，单参数内逗号分隔的值被跳过 | 更正表格；T12b 断言展开后的完整节点集合 | §2.3、§5.1 T12b |
| I4 | 共用解析补 `packetEncoding` 三分支与 `support-x25519mlkem768` | 成立（`v.go:46–65`） | 补入映射表；新增 T14b | §2.3、§5.1 T14b |
| I5 | 分支顺序写死；age 加密缓存列为残余面并补用例 | 成立（`parser.go:40` 有 `age-secret-key`；E18 二进制内容内核侧提供者初始化失败） | 读取失败→既有原因；读取成功→YAML→链接解码；「非规范形态」原因只用于至少一行含 `://` 的内容；age 列入 §6 残余面；新增 T17 | §2.1、§2.5、§5.1 T17、§6 |
| I6 | 内核版本锚定：实验副本是 v1.19.34，随包为 v1.19.36；重跑关键实验并记差异 | 成立。已复制构建期下载件 v1.19.36 为无特权副本 `/private/tmp/cbx-mihomo-unpriv-36/mihomo`，重跑 E1～E18；v1.19.34 对照副本的覆盖范围见 §1.5（E12／E14／E16／E18 四项为复验后补跑，见 N1）；除 E11 带填充变体外结果相同；`common/convert` 四个文件在标签 v1.19.36 与对照提交 `d3dadabf36a8` 逐字节一致 | 全文改为「随包内核版本」口径；§1 以 v1.19.36 结果为准；新增 §1.5 版本差异记录；V1～V4 改为对实施时随包版本执行 | 阅读指引、§0.3、§1、§5.2、§6 |
| I7 | 单行超 64 KiB 的处置写明；T10 补单行超限用例 | 成立 | 单行超限→跳过并计数；文件或解码后文本超限→不可用；T10 拆为 T10a／T10b／T10c | §2.1、§2.4、§2.6、§5.1 |
| I8 | Tab 缩进 JSON 预期内核与 App 都不可用，实测后再定 | **内核侧不成立**。E13 实测 v1.19.36 与 v1.19.34 均对 Tab 缩进 JSON 解析出 2 个节点 | T5 拆为 T5a／T5b；T5b 断言与内核一致（解出 2 节点），JSON 回退先按「Yams 不可读时启用」写入；复验 N2 后改为正式路径（见 N2 行） | §0.3 H8、§1.2 E13、§2.1、§5.1 T5a／T5b、§6 |
| M1 | §2.7 补第三处有意差异（跳行导致重名编号错位） | 成立 | 补入 | §2.7 |
| M2 | §1.3.4 补「且声明了 path」；未声明 path 列为残余缺口 | 成立（`parser.go:87` 无 path 时按 URL 哈希选路径） | 补入 §1.3 与 §6 | §1.3、§6 |
| M3 | ws 头语义按 scheme 差异写明 | 成立（`converter.go:198–208、368–405`，`v.go:110–116`） | 补入 §2.3；新增 T14c | §2.3、§5.1 T14c |
| M4 | 本地化欠账本件内一并修 | 成立（`loadLocalContent` 10 条原因均为中文字面量） | `load` 增 `language` 参数，原因与解码说明经 `L10n.t` 生成，zh-Hans 与 en 成对共 15 个 key；`resolve` 内其余文案另立件；新增 T19 | §0.2、§2.2、§2.5、§3、§5.1 T19、§6 |
| M5 | 补 CRLF 与 gzip 夹具；端口归一覆盖全部字符串端口 scheme | 成立。E12：内核透明解压，落盘为解压后内容，解码入口不需识别 gzip；E14：CRLF 解析；E15：带换行 base64 解析（Go 解码器忽略 `\r`／`\n`，原稿「不去空白」有误） | 补实验与结论；§2.1 解码忽略 `\r`／`\n`；新增 T2b、T2c；T13 覆盖全部 scheme | §0.3 H5／H9、§1.2、§1.3、§1.4、§2.1、§5.1 |
| M6 | `proxies: 5` 加注释说明结局等价 | 成立。E16：内核报「cannot unmarshal !!int into []map[string]interface」并转入链接转换后零节点报错 | 补入 §1.3、§1.4、§2.1 与 T4 | §1.3、§1.4、§2.1、§5.1 T4 |
| M7 | 16 MiB 上限只是安全兜底 | 成立 | 补入 §2.6 与 §6 | §2.6、§6 |
| M8 | 改动面按阶段重估 | 成立 | §3 按两阶段重估，合计约 1 350～1 500 行 | §3 |
| D2 写法 | 改为「A2 分两阶段」 | 采纳 | D2 改写；D1、D3、D4 保持 | §4 |

聚焦复验意见（N1～N12）处置：

| 编号 | 复验意见 | 核实结果 | 处置 | 涉及章节 |
|---|---|---|---|---|
| N1 | §1.5 与台账 I6 声称 E12／E14／E16／E18 在 v1.19.34「结果相同」，但当时未运行 | 成立：当时 v1.19.34 只运行过 E1～E11、E13、E15 | 补跑四项（无特权副本、独立临时目录、回环随机端口、假地址），结果与 v1.19.36 一致；§1.5 改为「v1.19.34 已运行全部 E1～E18」并逐项列明；I6 行同步 | §1.5、§8 I6 |
| N2 | I8 的解释方向写反（E13 的 Tab 是行首缩进）；H8 与 §6 自相矛盾；JSON 回退按正式路径实现与测试 | **部分成立**。自相矛盾成立；「Yams（libyaml）对 Tab 缩进预期报错」**不成立**：E13 夹具全篇为流式集合写法，行首 Tab 落在流式上下文内，libyaml 扫描器在 flow_level 大于 0 时跳过 Tab；Ruby Psych（libyaml 0.2.1）对同一夹具解析成功，块结构行首 Tab 的对照组才报错 | H8 与 §6 改为如实表述、去掉预设结果；JSON 回退 ②a 作为正式路径写入 §2.1（不以 T5b 结果为前提）；T5b 改为记录命中路径，新增 T5c、T5d | §0.3 H8、§2.1、§5.1、§6 |
| N3 | D2「比对关键字段」与 V3／H6 矛盾；补 A1 后果与两阶段中间态 | 成立（控制器不暴露节点参数，无字段级比对通道） | D2 改为比对节点名列表，字段级一致性以 V2 与运行时探测兜底；补 A1 后果与中间态 | §4 D2 |
| N4 | ed／eh「共用」表述与源码不符 | 成立（`converter.go:197–220、384–397`，`v.go:122–137`） | §2.3 增按分支的早期数据参数表；T14c 补 `httpupgrade`＋`ed` 等断言 | §2.3、§5.1 T14c |
| N5 | 流程图「文件不存在」应单列 | 成立（`RegionCandidateResolver.swift:103–105` 分别记因） | §2.1 单列 | §2.1 |
| N6 | 随机 `User-Agent` 限定为 trojan 与 vless／vmess-AEAD 分支 | 成立（`converter.go:202`、`v.go:113`） | §1.4 限定 | §1.4 |
| N7 | vmess 行补 `tls: false`、`skip-cert-verify: false` | 成立（`converter.go:308–309`） | 补入 | §2.3 |
| N8 | vless 行补「主机整体 base64 解码后再解析」 | 成立（`converter.go:239–241`；vmess AEAD 分支无此步） | 补入 | §2.3 |
| N9 | 字符串端口的 scheme 列举补齐 | 成立 | 改为「除 mieru 外全部 scheme」 | §2.2 |
| N10 | `file_unrecognized_links` 补中英文案（成对） | 成立 | §2.5 增 5 个新 key 的成对文案表 | §2.5 |
| N11 | 「含 `mierus://`」改为「含 `mierus` 字面值」 | 成立 | 已改 | §1.4 |
| N12 | mierus 多参数混合场景补「仅跳过该组，其余组仍生成」 | 成立（`converter.go:688` 长度不等整行跳过；`706–709` 单组端口非整数只跳过该组） | 补入 | §2.3 |
