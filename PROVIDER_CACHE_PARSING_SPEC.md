# ClashBarX 设计稿：地区锁定候选目录支持非 YAML 形态的节点提供者本地缓存

> 状态：**初版，待 BOSS 拍板 §4 决策点，随后走设计评审闭环；评审闭合前不派实施**。
>
> 日期：2027-01-02 ｜ 代码基准：`integration a379738e` ｜ 内核实证：仓库随包内核的无特权副本（隔离实验，§1）
>
> 来源：BOSS 2027-01-02 决定补齐「地区锁定候选目录读不到链接／base64 形态提供者缓存」的能力缺口，另立一件。本稿只写最终形态、约束与可执行口径。

### 阅读指引

§0.3 是整份设计的前提核实（含与任务书前提不符之处的如实记录）；§1 是隔离实验事实；§2 是方案；§3 改动面；§4 决策点；§5 验收口径；§6 风险与未确认项；§7 Windows 对等；§8 评审处置台账。

**术语**：**提供者缓存**指 `proxy-providers` 条目 `path` 指向的本地文件——`http`／`https` 类型由内核在拉取订阅后写入，`file` 类型即用户声明文件本身。**链接形态**指每行一个 `ss://`、`vmess://` 等节点链接的文本；**base64 形态**指整段链接文本再整体 base64 编码。**候选目录**指 `RegionCandidateResolver` 从原始组图与提供者内容算出的「每个地区有多少候选节点」，只用于候选计数与展示，最终以内核实际加载为准。

## 0. 范围与基准

### 0.1 范围

| 项 | 内容 |
|---|---|
| 做什么 | 候选目录读取提供者缓存时，在规范 YAML／JSON 之外，识别链接形态与 base64 形态，解码出**内核可加载的完整节点定义**，使这些提供者支撑的地区可被判定、可选、可锁定 |
| 不做什么 | 不改内核、不发起任何网络请求、不改写缓存文件；不改变规范 YAML 路径的既有语义；不加界面新控件（留痕走既有目录问题日志） |
| 前置关系 | 依赖现有候选目录、准入账本、受限产物合成链，不改变它们的契约 |

### 0.2 代码基线（实读位置，行号以 `a379738e` 为准）

- `Sources/ClashBar/Services/RegionCandidateResolver.swift`
  - `RegionProviderSnapshot`（39–43）：提供者内容快照，`nodes` 为 nil 即不可用并带 `unavailableReason`。
  - `RegionProviderContentLoader.load`（50–66）：`inline` 取 `payload`；其余类型交给 `loadLocalContent`。
  - `loadLocalContent`（73–109）：解析 `path`（相对路径越界判定 85–96），读不到时按「缺 path／尚无缓存／读取或解析失败」分别记因（77–81、101–107）。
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
- `RegionProviderContentLoader.load` 在源码中共 6 个调用点：`AppViewModel+RegionLockOrchestration.swift`（264、636、867、1045）、`AppViewModel+RegionLockSettings.swift`（461）、`AppViewModel+RegionLock.swift`（29）。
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
| H5 | 内核对提供者内容先按 YAML 解析，失败再按链接转换；base64 解码后还会再识别 YAML | 源码对照（§1.4） | 前半成立；后半**不成立**——base64 解码后只按行识别链接，不再回试 YAML。App 须与内核同口径（§2.1） |
| H6 | 内核有现成的「链接→规范节点」转换能力可复用 | `mihomo -h` 子命令清单、控制器接口形态 | 没有转换子命令；控制器 `/providers/proxies` 只暴露 name／type／延迟历史，不暴露节点参数。解码器只能在 App 内实现 |
| H7 | 缺口触发时的现状是安全但不可用 | §0.2 实读留痕与界面路径 | 成立：记「远程提供者缓存读取或解析失败」→ 目录 issues → warning 日志；地区标注「无法判定候选」且不可选 |

**与任务书前提不符之处的处置**：任务书第 2 点「若实验证明正常流程下缓存恒为规范 YAML，则写明缺口不会触发」的前提被 H1／H2 否定，故本稿**不**采用「缺口在正常流程下不会触发」的表述，三种处置档位仍完整列出供裁定（§4 D1）；任务书建议的识别顺序「base64 解码后再识别（含 YAML）」按 H5 改为与内核一致（§2.1）；解码器行数按 H3 重估（§3），粗估的「200～400 行」只覆盖「仅取节点名」的口径。

## 1. 事实：提供者缓存的真实形态（隔离实验）

### 1.1 实验方法

- 内核：仓库随包内核的无特权副本 `/private/tmp/cbx-mihomo-unpriv/mihomo`（`-v` 输出：`Mihomo Meta v1.19.34 darwin arm64 with go1.26.11`）。每个实验独立 `-d` 临时目录，控制器以 `-ext-ctl 127.0.0.1:<系统分配空闲端口>` 覆盖，不碰生产内核与生产控制器。
- 订阅源：Python 本地 HTTP 服务，只绑 `127.0.0.1` 的系统分配空闲端口；节点全部为假地址 `example.invalid` 与占位凭据；关闭健康检查；规则只有 `MATCH,DIRECT`，内核不发任何出站流量。
- 最小配置：`proxy-providers.sub` 声明一个提供者，`proxy-groups.POOL` 以 `use: [sub]` 引入；先 `mihomo -t -d <目录> -f <配置>` 校验，再正式启动，经 `GET /providers/proxies` 读取内核实际解析结果，结束后检查 `path` 文件。
- 实验脚本：`/private/tmp/cbx-providercache-exp/run_exp.py`（不入库）。

### 1.2 结果

| 实验 | 提供者类型 | 提供的内容 | 内核解析结果（`/providers/proxies`） | `path` 文件最终形态 |
|---|---|---|---|---|
| E1 | http | 链接形态（ss／vmess／trojan／vless／hysteria2 各 1） | 5 节点 | **链接形态**，与订阅响应体逐字节一致（734 B） |
| E2 | http | base64 形态（E1 内容整体编码） | 5 节点 | **base64 形态**，逐字节一致（980 B） |
| E3 | http | 规范 YAML（2 节点） | 2 节点 | 规范 YAML，逐字节一致（169 B） |
| E4 | http | JSON（`{"proxies":[…]}`，2 节点） | 2 节点 | JSON，逐字节一致（258 B） |
| E5 | file | 链接形态 | 5 节点 | 文件本身，不变 |
| E6 | file | base64 形态 | 5 节点 | 文件本身，不变 |
| E7 | http | `path` 预置链接形态内容，订阅地址返回 404 | 5 节点（直接用预置缓存） | 链接形态，未被改写 |
| E8 | http | `path` 预置 base64 形态，订阅地址返回 404 | 5 节点 | base64 形态，未被改写 |
| E9 | file | 其它 scheme 各 1 行 | 解析出 6 个：ssr、hysteria、tuic、anytls、socks5、http | 不变；旧式整体 base64 的 ss 样例与 wireguard 样例未被解析 |
| E10 | http | `path` 预置链接形态，订阅地址可达且返回规范 YAML | 5 节点（仍是预置内容） | 链接形态；缓存未过期（`interval` 内）时内核不重新拉取 |

关键输出摘录（E1，脱敏，端口略）：

```
[providers/proxies] sub: type=HTTP node_count=5
    - name='US-ss-1' type='Shadowsocks'
    - name='US-vmess-1' type='Vmess'
    - name='US-trojan-1' type='Trojan'
    - name='US-vless-1' type='Vless'
    - name='US-hy2-1' type='Hysteria2'
[path 文件] providers/sub.yaml: 734 bytes, 形态=URI 行（5 行）
    > ss://…@example.invalid:8388#US-ss-1
    > vmess://…
    > trojan://…@example.invalid:443?…#US-trojan-1
    > vless://…@example.invalid:443?…#US-vless-1
    > hysteria2://…@example.invalid:443?…#US-hy2-1
```

### 1.3 结论

1. **正常流程下缓存不是规范 YAML**：内核把订阅响应体原样写入 `path`，缓存形态由订阅服务决定。订阅返回链接或 base64（订阅服务的常见形态）时，提供者缓存就是链接或 base64，而内核自身能正常解析使用。
2. `file` 类型提供者同样接受链接／base64 内容（E5、E6）。
3. 预置的非规范缓存会被内核直接读取使用且不被改写（E7、E8、E10）。
4. 因此本缺口在正常使用中会触发：凡配置里 `http` 提供者的订阅不是 YAML，该提供者支撑的地区在候选目录中就被判为「无法判定候选」且不可锁定，而内核实际有可用节点。

### 1.4 内核的识别顺序与链接转换规则（源码对照，`MetaCubeX/mihomo` 主干 `common/convert`，提交 `d3dadabf36a8`）

- 识别顺序（`adapter/provider/provider.go:384–394`）：先按 YAML 反序列化；**YAML 解析失败**才调用 `ConvertsV2Ray`；YAML 解析成功但没有 `proxies` 字段则直接报错，不回退。
- `ConvertsV2Ray`（`converter.go:16–733`）：先对整段内容做 base64 解码（`DecodeBase64`，先试无填充标准表、再试带填充标准表，失败则原文；**不**去除空白与换行），再按 `\n` 分行；每行去掉尾部空格与 `\r`；空行、不含 `://` 的行跳过；scheme 小写后查表；未知 scheme 或解析失败的行跳过；解析出的节点数为 0 则整体报错。
- 支持的 scheme：`hysteria`、`hysteria2`／`hy2`（含 `+realm` 变体）、`tuic`、`trojan`、`vless`、`vmess`、`ss`、`ssr`、`socks`／`socks5`／`socks5h`／`http`／`https`、`anytls`、`mierus`。无特权副本的二进制含 `realm-opts`、`xhttp-opts`、`buildRealmOpts`、`parseXHTTPExtra`、`uniqueName`、`splitHysteria2Ports` 符号，与该源码一致；`mieru` 在副本中未检出字面值，待验收实测（§6）。
- 重名规则（`uniqueName`，`converter.go:735–745`）：首次出现的名字原样使用；再次出现依次加 `-01`、`-02` 后缀。
- 各 scheme 的输出键见 §2.3。内核对 ws／httpupgrade 传输会写入随机 `User-Agent` 请求头（`RandUserAgent`），App 不生成。

## 2. 方案

### 2.1 识别顺序（与内核同口径）

```
读取 path 文件（受 §2.6 上限约束）
 ├─ ① YAML 解析成功且根为映射
 │    ├─ proxies 为节点数组 → 节点列表（既有路径，语义不变）
 │    └─ 否则 → 不可用「读取或解析失败」（与内核一致，不回退到链接解码）
 └─ ② YAML 解析失败或根不是映射 → 链接形态解码（新增）
      ├─ a. 整段 base64 解码：先试无填充、再试带填充；失败则用原文（不去空白）
      ├─ b. 按行识别：去尾部空白；空行跳过；无 "://" 跳过；scheme 小写查表
      ├─ c. 可识别行 → 完整节点定义；未知 scheme／解析失败／名字为空的行 → 跳过并计数
      └─ d. 节点数 ≥ 1 → 可用（附解码说明）；0 → 不可用「非规范形态且未识别出节点」
```

- JSON 缓存走 ①（E4 证明内核接受并原样缓存 JSON；App 侧由 Yams 读取 JSON 以 T5 单测实证）。
- base64 解码后的文本**只**按行识别链接，不再回试 YAML（H5，与内核一致；base64 包裹的 YAML 内核本身也不支持）。
- 不做比内核更宽松的识别（如容忍 base64 中的换行）：目录必须如实反映内核实际加载的节点集合，App 多识别出来的节点内核并没有加载。

### 2.2 解码器形态

- 新增 `Sources/ClashBar/Services/RegionProviderLinkDecoder.swift`，纯逻辑、无 I/O、无网络：输入缓存文本，输出 `nodes: [[String: Any]]`、`recognizedCounts: [scheme: Int]`、`skippedLineCount: Int`、`isBase64Wrapped: Bool`。
- scheme 表与「链接参数 → 节点字段」映射表以声明式静态表表达（每个 scheme 一条规格：输出 `type`、必填部分、参数映射、传输层映射），代码只保留固定的分派流程；大小与行数阈值集中在 `RegionProviderDecodeLimits` 一处，测试可注入。
- `RegionCandidateResolver.swift` 改动：`readFileProviderNodes` 改为统一的本地内容解码入口（YAML 路径不变，失败后调用链接解码器）；`RegionProviderSnapshot` 新增 `linkDecodeNote: String?`（缺省 nil，6 处构造点只改成功分支）；`loadLocalContent` 对「文件存在但链接解码零节点」给出新的不可用原因（§2.5）。
- 解码出的 `port`、`alterId` 等数值字段统一归一为整数（内核部分 scheme 输出字符串端口；mihomo 两种都接受，App 归一以保证身份标记稳定）。
- 名字为空的行跳过并计数（内核对部分 scheme 会保留空名节点；App 的精确匹配过滤与快照校验不适合空名，且空名节点无法被选择或展示）。

### 2.3 scheme → 节点字段映射（解码范围）

各 scheme 的输出键与来源以内核 `converter.go` 为准，下表为实施对照的摘要；实施须逐条对照源码，不能确定的变体一律跳过计数、不猜。

| scheme | 输出 `type` | 输出键（来源） |
|---|---|---|
| `ss` | `ss` | `name`（fragment）、`server`、`port`、`cipher`／`password`（userinfo 或其 base64url 解码后的 `cipher:password`）、`udp: true`、`udp-over-tcp`（`udp-over-tcp=true` 或 `uot=1`）、`plugin`／`plugin-opts`（`plugin` 参数：obfs 或 v2ray-plugin） |
| `vmess` | `vmess` | v2rayN 形态（base64 JSON）：`name`（`ps`）、`server`（`add`）、`port`、`uuid`（`id`）、`alterId`（`aid`，缺省 0）、`udp`／`xudp: true`、`tls`（`tls` 以 tls 结尾）、`cipher`（`scy`，缺省 auto）、`servername`（`sni`）、`alpn`、`network`（`net`）、`ws-opts`／`http-opts`／`h2-opts`／`grpc-opts`；Xray AEAD 形态走与 vless 共用的链接解析并补 `alterId: 0`、`cipher` |
| `vless` | `vless` | 共用链接解析：`name`、`server`、`port`、`uuid`、`udp: true`、`tls`／`client-fingerprint`（`security` 为 tls／reality；`fp` 缺省 chrome）、`alpn`、`servername`（`sni`）、`reality-opts`（`pbk`／`sid`）、`network`（`type`，缺省 tcp）及 `ws-opts`／`http-opts`／`h2-opts`／`grpc-opts`／`xhttp-opts`；另加 `flow`（小写）、`encryption` |
| `trojan` | `trojan` | `name`、`server`、`port`、`password`（userinfo）、`udp: true`、`skip-cert-verify`（`allowInsecure`）、`sni`、`alpn`、`network`（`type`）、`ws-opts`／`grpc-opts`、`client-fingerprint`（`fp`，缺省 chrome）、`fingerprint`（`pcs`） |
| `hysteria2`／`hy2` | `hysteria2` | `name`、`server`、`port`（缺省 443）、`ports`（端口跳跃段）、`obfs`、`obfs-password`、`sni`、`skip-cert-verify`（`insecure`）、`alpn`、`fingerprint`（`pinSHA256`）、`up`／`down`、`password`（userinfo 解码）；`+realm` 变体输出 `realm-opts` |
| `hysteria` | `hysteria` | `name`、`server`、`port`、`sni`（`peer`）、`obfs`、`alpn`、`auth_str`（`auth`）、`protocol`、`up`／`down`（或 `upmbps`／`downmbps`）、`skip-cert-verify`（`insecure`） |
| `tuic` | `tuic` | `name`、`server`、`port`、`udp: true`；有密码时 `uuid`＋`password`，否则 `token`；`congestion-controller`（`congestion_control`）、`alpn`、`sni`、`disable-sni`（`disable_sni=1`）、`udp-relay-mode`（`udp_relay_mode`） |
| `ssr` | `ssr` | `name`（`remarks` 解码）、`server`、`port`、`cipher`（method）、`password`、`obfs`、`protocol`、`udp: true`、`obfs-param`、`protocol-param` |
| `socks`／`socks5`／`socks5h` | `socks5` | `name`（fragment；空则 `server:port`）、`server`、`port`、`username`／`password`（userinfo base64 解码后按 `:` 拆分）、`skip-cert-verify: true` |
| `http`／`https` | `http` | 同上；`https` 另加 `tls: true` |
| `anytls` | `anytls` | `name`（fragment；空则 `server:port`）、`server`、`port`、`username`、`password`（缺省同 username）、`sni`、`fingerprint`（`hpkp`）、`skip-cert-verify`（`insecure=1`）、`udp: true` |
| `mierus` | `mieru` | `name`（`<名>:<端口>/<协议>`）、`server`、`transport`（`protocol` 列表）、`udp: true`、`username`、`password`、`port` 或 `port-range`、`multiplexing`、`handshake-mode`、`traffic-pattern`；`port` 与 `protocol` 列表长度不等则跳过（副本是否支持待实测，§6） |

传输层共用的参数映射：`type=ws|httpupgrade` → `ws-opts{path, headers{Host}}`（httpupgrade 另加 `network: ws` 与 `v2ray-http-upgrade: true`；`ed` → `max-early-data`＋`early-data-header-name`，`eh` 覆盖头名）；`type=grpc` → `grpc-opts{grpc-service-name}`（`serviceName`）；`type=http` → `h2-opts{host, path}`；`type=xhttp` → `xhttp-opts{path, host, mode}` 与 `extra` JSON 的展开。

### 2.4 行处置与可用口径

- 单行无法解析（未知 scheme、缺必填部分、参数非法、名字为空）：**跳过并计数**，不影响其余行。
- 识别出至少 1 个节点：提供者**可用**，节点集合为已识别子集；有跳过行时附解码说明进目录 issues（§2.5）。受限分支只会收入经探测核验的节点，子集不会放宽准入，只会缩小候选池。
- 识别出 0 个节点：提供者**不可用**（原因见 §2.5），地区判「无法判定候选」——不能冒充空池（0 个候选＝真空池的语义保留给 `proxies: []`）。

### 2.5 留痕与界面呈现

- 新增不可用原因（`loadLocalContent`）：文件存在、YAML 路径失败且链接解码零节点时记「远程提供者缓存为非规范形态（链接或 base64），未识别出节点：〈path〉」；`file` 类型为「file 提供者为非规范形态（链接或 base64），未识别出节点：〈path〉」。既有三类原因文案不变（测试 460 行断言不受影响）。
- 部分识别：`RegionProviderSnapshot.linkDecodeNote` 形如「链接形态缓存：识别 12 个节点，3 行未识别已跳过（scheme：xxx×2、无法解析×1）」，由 `RegionCandidateResolver.resolve` 转为一条目录 issue「提供者「〈名〉」〈说明〉」，经既有 `logRegionLockCatalogIssues` 按「配置＋问题签名」去重记 warning。全部行识别成功时不记 issue（不是问题）。
- 界面：地区选项恢复为可选并显示已识别节点数（已识别子集是内核实际节点数的下界）；本期不加新的界面标注（§4 D4）。
- 不可用原因字符串沿用该文件现有写法（中文字面量拼入本地化的日志模板 `log.region_lock.catalog_issues`），不新增文案 key。

能力—入口—操作路径—权限对照：

| 能力 | 入口 | 操作路径 | 权限 |
|---|---|---|---|
| 链接／base64 形态提供者的地区变为可选并显示候选数 | 菜单栏面板 ›「设置」页 › AI 出口地区锁定区块（`SystemTabView+RegionLock.swift`，既有入口，无新增控件） | 打开面板 › 设置 › 在「锁定分组」下的地区选项中，原本标注「无法判定候选」的地区变为可选并显示已识别节点数 › 选中后按既有启用流程探测与锁定 | 无需特权；只读内核工作目录内的提供者缓存文件（既有路径解析与越界判定） |
| 未识别行与零节点的留痕 | 菜单栏面板 ›「日志」页（既有入口） | 目录装载时自动写入 warning「地区锁定候选目录检出问题：…」；同一配置同一问题只记一次 | 无 |

### 2.6 安全面

- 只读本地文件：路径解析与相对路径越界判定沿用 `resolveFileProviderURL`／`escapesWorkingDirectory`，不改。
- 不发起网络请求、不执行任何内容、不写任何文件；解码只做 base64、JSON 与 URL 分量解析，产物只含字符串、整数、布尔、数组与字典。
- 大小上限（新增，`RegionProviderDecodeLimits` 单一来源）：文件 16 MiB、base64 解码后文本 16 MiB、行数 20 000、单行 64 KiB。超限 → 不可用「缓存超过大小上限：〈path〉」，不判空池。上限同时施加于规范 YAML 路径（同一读取入口、同样在主线程执行；真实提供者缓存远低于该值）。
- 解码出的节点字段进入 inline 快照的信任级别与规范 YAML 缓存相同（都来自同一份本地文件），不新增信任面。

### 2.7 与内核实际加载结果不一致时的口径

- 候选目录只负责候选计数与展示，**最终以内核为准**。App 解码器与内核转换器规则相同但实现独立；两者不一致时，普通路由仍由内核自己的提供者决定，受限分支只会使用 App 解码出、且经出口探测核验的节点——不一致最多缩小候选池，不会放入未核验节点。
- 候选数显示的是 App 已识别节点数；与内核不一致时以 §2.5 的解码说明留痕。
- 身份标记按 App 归一后的 payload 计算；同一份缓存内容重复读取得到相同标记。订阅日后切换形态（如改为 YAML）时同一节点的标记会变化，账本中的旧记录自然失效并等待重新探测——这是身份「同名换内容必须得到不同标记」的既有语义。
- 与内核的有意差异只有两处：名字为空的行跳过（§2.2）；不生成随机 `User-Agent`（内核加载时自行补默认值）。

## 3. 改动面估算

| 文件 | 改动 | 估算行数 |
|---|---|---|
| `Sources/ClashBar/Services/RegionProviderLinkDecoder.swift` | 新增：scheme 规格表、行循环、base64、URL／查询解析、共用链接解析、各 scheme 处理、重名规则 | 550～750 |
| `Sources/ClashBar/Services/RegionCandidateResolver.swift` | `readFileProviderNodes` 改为统一解码入口并接上限；`RegionProviderSnapshot` 加 `linkDecodeNote`；`loadLocalContent` 新原因；`resolve` 把解码说明转为 issue | 约 60 |
| `Tests/ClashBarTests/RegionProviderLinkDecoderTests.swift` | 新增：§5.1 的 T1、T2、T6～T13 | 350～450 |
| `Tests/ClashBarTests/RegionCandidateResolverTests.swift` | 追加：§5.1 的 T3～T5、T14、T15 | 约 120 |
| 本地化文件 | 无新增 key | 0 |
| Windows | 无改动（§7） | 0 |

若只做任务书点名的五种 scheme（§4 D2 的备选档），解码器约 400～450 行。

## 4. 决策点

| 编号 | 决策点 | 选项 | 建议与理由 |
|---|---|---|---|
| D1 | 处置档位 | **A** 补齐链接／base64 解码（完整节点定义）<br>**B** 只识别形态、改进留痕与提示（地区仍不可选）<br>**C** 不做 | **A**。实验证明缺口在正常流程下触发（§1.3），订阅为链接／base64 的提供者在内核里明明可用，目录却判「无法判定」；按「可以不用不能没有」应补齐。B 的留痕改进已包含在 A 中（未识别行的计数与说明），C 放弃的是一项已证实会触发的常用能力 |
| D2 | 解码范围 | **A2** 对齐内核支持的全部 scheme（§2.3 表）<br>**A1** 仅 ss／vmess／trojan／vless／hysteria2 五种 | **A2**。范围默认全收；多出的 scheme 复用同一套解析骨架，增量约 200 行；未覆盖的 scheme 会落入「跳过并计数」，但用户看到的候选数会偏少 |
| D3 | 部分识别时的可用口径 | **可用**（按已识别节点计候选，日志留痕跳过数）<br>**整体不可用** | **可用**。受限分支只收入探测核验过的节点，子集不放宽准入；整体不可用会让一行特殊链接拖垮整个提供者，退回现状 |
| D4 | 界面是否标注「部分识别」 | **不加标注**（仅日志留痕）<br>地区选项上增加标注 | **不加标注**。目录问题走既有 warning 日志是已定口径；已识别数是下界，锁定功能不受影响。若 BOSS 要求可视化，可在选项行加信息角标，需新增文案 key 与界面改动，建议另立小件 |

## 5. 验证计划

### 5.1 单元测试（`swift test`，每条写明断言）

| 编号 | 用例 | 断言 |
|---|---|---|
| T1 | 链接形态五种 scheme 各 1 行（E1 同款夹具） | 解码出 5 个节点；每个节点的 `name`、`type`、`server`、`port` 与凭据键（ss 的 `cipher`／`password`、vmess 的 `uuid`／`alterId`、trojan 与 hysteria2 的 `password`、vless 的 `uuid`／`tls`）与预期一致 |
| T2 | base64 整段（E2 同款夹具） | 结果与 T1 逐节点相等；`isBase64Wrapped == true` |
| T3 | 规范 YAML 缓存经统一入口 | 节点数与内容与现状一致；`linkDecodeNote == nil` |
| T4 | YAML 可解析但 `proxies` 不是节点数组（`proxies: 5`） | 不可用；原因含「读取或解析失败」；不进入链接解码 |
| T5 | JSON 缓存（E4 同款夹具，含 Tab 与空格两种缩进） | 走 YAML 路径解出 2 个节点（实证 Yams 读取 JSON） |
| T6 | 3 行有效＋2 行未知 scheme＋1 行无 `://`＋2 个空行 | 3 个节点；`skippedLineCount == 3`（空行不计数）；说明含「未识别」 |
| T7 | 全部为未知 scheme | `nodes == nil`；原因含「未识别出节点」；对应地区 `isDeterminable == false`；`candidateCount` 为 nil（不是 0） |
| T8 | 两行同名 fragment | 名字为 `US-1` 与 `US-1-01` |
| T9 | 名字为空的非兜底 scheme 行（如 vless 无 fragment） | 该行跳过并计数 |
| T10 | 注入 1 KiB 文件上限，写入 2 KiB 缓存 | 不可用；原因含「超过大小上限」 |
| T11 | scheme 覆盖表：`hy2`→`hysteria2`、`socks`／`socks5h`→`socks5`、`https`→`http` 且 `tls == true`、`hysteria`、`tuic`、`anytls`、`ssr`、`mierus`→`mieru` | 各自 `type` 与表一致 |
| T12 | 端口归一：hysteria2 缺省端口、socks 字符串端口 | `port` 为整数 443／对应值；两次读取身份标记相同 |
| T13 | vless 的 ws（`host`／`path`／`ed`）、grpc（`serviceName`）、reality（`pbk`／`sid`）、xhttp（`mode`／`path`） | 嵌套键 `ws-opts`／`grpc-opts`／`reality-opts`／`xhttp-opts` 的值与 §2.3 一致 |
| T14 | `RegionProviderContentLoader.load` 读链接形态缓存文件（`type: http` 与 `type: file` 各一） | `nodes` 数为 5；`linkDecodeNote` 非 nil 且不含「未识别」；无目录 issue |
| T15 | 链接形态缓存与等价 YAML 缓存 | 两者解出的 `name`／`type`／`server`／`port` 相同；身份标记不同（形态不同即内容不同，符合既有语义） |

### 5.2 无特权内核副本的隔离验证

以下步骤只用 `/private/tmp/cbx-mihomo-unpriv/mihomo`、独立临时目录与系统分配的空闲端口，不碰生产内核与控制器；订阅内容只含 `example.invalid` 假地址。

- V1 复现 §1：按 §1.1 方法跑 E1～E4，断言 `path` 文件与订阅响应体 `cmp` 逐字节一致。
- V2 App 解码产物可被内核加载：由单测把 T1、T11、T13 夹具的解码结果以 JSON 落到临时目录（测试在设置了环境变量 `CBX_DUMP_DECODED_NODES_DIR` 时落盘，默认不落盘）；写成 `proxy-providers: {sub: {type: inline, payload: <JSON>}}` 的最小配置，先 `mihomo -t` 通过，再正式启动后 `GET /providers/proxies` 断言 `node_count` 等于落盘节点数。
- V3 与内核转换结果对齐：对 E1、E2、E9 的夹具分别比较「内核 `/providers/proxies` 的节点名列表」与「App 解码的节点名列表」，断言数量相等、名字逐一相等（含 `-01` 重名后缀）；`mierus` 行以副本实测结果决定是否保留在 T11。
- V4 实验后 `pgrep -fl mihomo` 只剩生产内核一个进程；本地订阅服务已退出。

### 5.3 四步验证

实施提交前按仓库纪律依次通过 `swiftformat --lint`、`swiftlint`（对照基线零恶化）、`swift build`、`swift test`。

## 6. 风险与未确认事项

| 项 | 说明 | 处置 |
|---|---|---|
| 转换器漂移 | 内核新增 scheme 或参数后 App 不认识 | 未识别行跳过并计数、不猜；实施对照提交 `d3dadabf36a8`，验收 V3 以副本实测兜底；内核升级件的升级校验可追加「转换器对照」检查，不在本件范围 |
| 解码产物内核不可加载 | 参数映射错误会让探测实例或主核的 inline 提供者加载失败 | 探测实例加载失败＝该次探测不可判定（失败即拒绝，不放行）；V2 逐 scheme 验证可加载 |
| 主线程解析开销 | 目录在主线程装载，6 个调用点 | §2.6 的四项上限兜底；链接解码为线性扫描 |
| `mierus` 支持未确认 | 副本二进制未检出 `mieru` 字面值 | 按 §2.3 实现，V3 实测后决定保留或移出 T11 |
| 旧式整体 base64 的 `ss`、`wireguard` | E9 样例未被内核解析（前者源码有分支，可能是样例带填充符导致 URL 解析失败；后者源码表无此 scheme） | 不纳入范围；实施时以副本实测为准，源码有分支的旧式 ss 若实测可解析则一并实现 |
| 不可用原因为中文字面量 | `RegionCandidateResolver` 现有原因文案未走 `tr()`，本件沿用同写法 | 既有本地化欠账，不在本件扩大范围；记录待另立件统一处理 |

## 7. Windows 对等

Windows 端目前没有地区锁定与候选目录功能（`windows/src` 相关文件数为 0），本件**无对等实现需求**。Windows 后续引入地区锁定时，须同步实现同样的链接形态解码，并以同一份 scheme 规格表为数据来源，避免两端转换规则分叉。

## 8. 评审处置台账

本稿尚未评审。评审意见按严重级逐条处置并记录于下表（编号／意见／核实结果／处置／涉及章节），严重与重要两级全部闭合后方可定稿派工。

| 编号 | 评审意见 | 核实结果 | 处置 | 涉及章节 |
|---|---|---|---|---|
| — | — | — | — | — |
