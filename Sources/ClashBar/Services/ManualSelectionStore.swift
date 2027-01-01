import Foundation
import Yams

// v1.5 件L L1（CORE_UPGRADE_SPEC r10）：手动选择恒定。本文件承载纯逻辑层——
// 手选账本（state/manual-selections.json）、外部改选识别判定与 default-selected 读取；
// 统一选择写入口与守护两道闸的接线在 AppViewModel+ProxySelection / +ProxyGuard。

/// 手选来源：user＝用户明确指定（应用内选择、右键保持、外部改选识别）；
/// auto＝代理守护改选。恢复操作不写入账本。
enum ManualSelectionOrigin: String, Codable, Equatable, Sendable {
    case user
    case auto
}

/// 单条手选记录：目标、来源、是否推断（外部改选识别而来的 user 记录）与修订号。
/// 修订号每次实质变更递增，供守护改选在下发前核对「手选修订是否已变化」。
struct ManualSelectionRecord: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    let target: String
    let origin: ManualSelectionOrigin
    let inferred: Bool
    var revision: Int
    let recordedAt: Date

    init(target: String, origin: ManualSelectionOrigin, inferred: Bool, revision: Int, recordedAt: Date = Date()) {
        self.schemaVersion = Self.currentSchemaVersion
        self.target = target
        self.origin = origin
        self.inferred = inferred
        self.revision = revision
        self.recordedAt = recordedAt
    }
}

/// 单组在途登记：目标、来源、请求 ID、前值与代次。仅存活于本进程内；
/// 代次与会话绑定（切换目标机器、内核重启后视为过期），上次进程遗留的标记不存在。
struct ManualSelectionInFlight: Equatable, Sendable {
    let group: String
    let target: String
    let origin: ManualSelectionOrigin
    let requestID: UUID
    let previousTarget: String?
    let sessionGeneration: Int
    let startedAt: Date
}

/// /proxies 快照的采样基线（now、成员、类型、固定值与本代健康样本）。
/// L1 外部改选识别用 now/成员/类型/fixed；件F 判定用成员/类型/delayHistory
/// （response 内原始样本，不用 UI 合并后的历史零值）。
struct ManualSelectionGroupBaseline: Equatable, Sendable {
    let now: String?
    let members: [String]
    let type: String?
    let fixed: String?
    let delayHistory: [Int]

    init(now: String?, members: [String], type: String?, fixed: String?, delayHistory: [Int] = []) {
        self.now = now
        self.members = members
        self.type = type
        self.fixed = fixed
        self.delayHistory = delayHistory
    }
}

/// 识别出的一次外部变化。
struct ManualSelectionExternalChange: Equatable, Sendable {
    let group: String
    let newSelection: String
    /// 该组的默认项（YAML `default-selected`，缺失或无效时为原成员首项）。
    let defaultItem: String
    var returnsToDefault: Bool { self.newSelection == self.defaultItem }
}

/// D10 外部改选识别（纯逻辑，供测试）。只认 `select` 组；要求同代、成员未变、
/// 非恢复期、无在途登记；首次快照、成员消失、自动组波动不识别。
enum ManualSelectionChangeDetector {
    struct Input: Sendable {
        /// nil＝首次快照（只建基线不识别）。
        let previous: [String: ManualSelectionGroupBaseline]?
        let current: [String: ManualSelectionGroupBaseline]
        /// 当前会话代次下有在途登记的组。
        let inFlightGroups: Set<String>
        let recoveryPeriod: Bool
        /// 组名 → YAML default-selected（原始值，未做成员校验）。
        let defaultSelected: [String: String]
    }

    static func externalChanges(_ input: Input) -> [ManualSelectionExternalChange] {
        guard let previous = input.previous, !input.recoveryPeriod else { return [] }
        var changes: [ManualSelectionExternalChange] = []
        for (name, current) in input.current.sorted(by: { $0.key < $1.key }) {
            guard let prior = previous[name], Self.isSelector(current.type), current.members == prior.members,
                  let newSelection = current.now?.trimmedNonEmpty,
                  newSelection != prior.now?.trimmedNonEmpty,
                  !input.inFlightGroups.contains(name) else { continue }
            let defaultItem = Self.defaultItem(
                for: name,
                members: current.members,
                defaultSelected: input.defaultSelected)
            changes.append(ManualSelectionExternalChange(
                group: name,
                newSelection: newSelection,
                defaultItem: defaultItem))
        }
        return changes
    }

    /// 自动组显式固定（`fixed`）是手选证据：非 select 组读回 fixed 视为固定事实。
    static func fixedAutoGroupPins(_ groups: [String: ManualSelectionGroupBaseline]) -> [String: String] {
        var pins: [String: String] = [:]
        for (name, group) in groups where !Self.isSelector(group.type) {
            if let fixed = group.fixed?.trimmedNonEmpty {
                pins[name] = fixed
            }
        }
        return pins
    }

    /// 默认项：YAML `default-selected` 非空且在成员内才有效，否则取原成员首项。
    static func defaultItem(
        for group: String,
        members: [String],
        defaultSelected: [String: String]) -> String
    {
        if let declared = defaultSelected[group]?.trimmedNonEmpty,
           !members.isEmpty, members.contains(declared)
        {
            return declared
        }
        return members.first ?? ""
    }

    static func isSelector(_ type: String?) -> Bool {
        self.normalizedGroupType(type) == "selector"
    }

    /// 组类型归一：去连字符小写（兼容 YAML 声明风格 url-test/load-balance 与
    /// /proxies 实值 URLTest/LoadBalance）。类型判断一律经此归一后精确匹配，
    /// 避免 contains 模糊匹配将来误命中新类型。
    static func normalizedGroupType(_ type: String?) -> String {
        (type ?? "").lowercased().replacingOccurrences(of: "-", with: "")
    }
}

/// 选中配置 YAML 的 `proxy-groups` → `default-selected` 只读解析（Yams 语义解析，
/// 锚点与合并键展开后读取，lsr 重锚点产物同样可读；只读不改写）。
enum ProxyGroupYAMLDefaults {
    static func defaultSelectedMap(yaml: String) -> [String: String] {
        guard let loaded = try? Yams.load(yaml: yaml) as? [String: Any],
              let groups = loaded["proxy-groups"] as? [[String: Any]]
        else { return [:] }
        var map: [String: String] = [:]
        for group in groups {
            guard let name = group["name"] as? String,
                  let declared = group["default-selected"] as? String,
                  declared.trimmedNonEmpty != nil
            else { continue }
            map[name] = declared
        }
        return map
    }
}

/// 手选账本：`~/.config/clashbarx/state/manual-selections.json`。
/// 键＝本地配置稳定 ID（配置文件规范化绝对路径：不同目录的同名配置天然隔离，
/// 配置内容更新不改变 ID、不抹掉手选）。磁盘写入失败保留内存保护，同一持续性
/// 故障只告警一次，持久化恢复后复位（新故障再报）；写入降级与账本损坏两个
/// 状态分别可查（评审 I4）。
@MainActor
final class ManualSelectionStore {
    private struct StateFile: Codable {
        let schemaVersion: Int
        var configs: [String: [String: ManualSelectionRecord]]
    }

    let fileURL: URL
    private let fileManager: FileManager
    private var cachedRecords: [String: [String: ManualSelectionRecord]]
    private var inFlightRegistry: [String: [String: ManualSelectionInFlight]] = [:]
    private var didEmitDiagnostic = false
    /// 最近一次磁盘写入是否失败（失败时内存保护仍生效，重启会丢最近手选）。
    private(set) var isPersistenceDegraded = false
    /// 评审 I4：账本文件损坏（加载失败，旧手选全部未加载）——与写入降级分开
    /// 可查、分开提示（写入降级横幅称「当前会话保护仍在」，对损坏场景是错误
    /// 陈述）。首次成功写入后按恢复口径复位。
    private(set) var isLedgerCorrupted = false

    /// 状态文件损坏、写入失败等持续性故障的日志出口（AppViewModel 装配时接到 appendLog；
    /// 同一持续性故障只报一次，持久化恢复成功后复位、新故障再报）。
    var onDiagnostic: (@MainActor (String) -> Void)?

    /// 写入健康状态翻转时通知（供界面显示持续提示，不依赖通知授权）。
    var onPersistenceHealthChanged: (@MainActor (Bool) -> Void)?

    /// 账本损坏状态翻转时通知（评审 I4：损坏与写入降级分列两条提示）。
    var onLedgerCorruptedChanged: (@MainActor (Bool) -> Void)?

    init(stateDirectory: URL, fileManager: FileManager = .default) {
        self.fileURL = stateDirectory.appendingPathComponent("manual-selections.json", isDirectory: false)
        self.fileManager = fileManager
        switch Self.loadRecords(from: self.fileURL) {
        case let .loaded(records):
            self.cachedRecords = records
        case let .failed(reason):
            self.cachedRecords = [:]
            self.pendingLoadDiagnostic = reason
            // 复审观察 2：置位也经统一回调出口（与 onPersistenceHealthChanged 的
            // setPersistenceDegraded 对称——翻转必回调；构造期回调未挂时无效果，
            // 装配方经初值读取同步，运行期翻转有回调）。
            self.setLedgerCorrupted(true)
        }
    }

    private var pendingLoadDiagnostic: String?

    /// 装配后首次访问时输出加载诊断（避免在 init 里回调还接不上的 onDiagnostic）。
    private func flushLoadDiagnosticIfNeeded() {
        if let reason = self.pendingLoadDiagnostic {
            self.pendingLoadDiagnostic = nil
            self.diagnoseOnce(reason)
        }
    }

    // MARK: - Records

    /// 某配置下全部手选记录。
    func records(configID: String) -> [String: ManualSelectionRecord] {
        self.flushLoadDiagnosticIfNeeded()
        return self.cachedRecords[configID] ?? [:]
    }

    /// 该组是否存在用户明确的手选（user 来源）。
    func isManualGroup(configID: String, group: String) -> Bool {
        guard let record = self.cachedRecords[configID]?[group] else { return false }
        return record.origin == .user
    }

    /// 记录一次选择。规则：显式 user 可覆盖一切；推断 user（外部识别）不覆盖已有显式
    /// user（冲突保留保护）；auto 不把既有 user 改写、也不覆盖其目标。返回生效后的记录。
    @discardableResult
    func record(
        configID: String,
        group: String,
        target: String,
        origin: ManualSelectionOrigin,
        inferred: Bool) -> ManualSelectionRecord?
    {
        self.flushLoadDiagnosticIfNeeded()
        guard target.trimmedNonEmpty != nil else { return nil }
        let existing = self.cachedRecords[configID]?[group]

        // 既有 user 记录与本次写入的关系，三分支保留、一分支覆盖：
        // - 目标相同：幂等返回（不递增修订）。
        // - 本次为 auto（守护改选）：不覆盖用户意图。
        // - 本次为推断 user（外部识别）：与明确手选冲突时保留保护与原目标。
        // 其余（显式 user 改选，或无既有 user——不存在、既有为 auto）：按本次来源写入
        // （显式 user 覆盖旧 user/auto，修订递增；auto 更新 auto；推断 user 覆盖 auto）。
        if let existing, existing.origin == .user {
            if existing.target == target {
                return existing
            }
            if origin == .auto {
                return existing
            }
            if origin == .user, inferred {
                return existing
            }
        }

        let next = ManualSelectionRecord(
            target: target,
            origin: origin,
            inferred: inferred,
            revision: (existing?.revision ?? 0) + 1,
            recordedAt: Date())
        var configRecords = self.cachedRecords[configID] ?? [:]
        configRecords[group] = next
        self.cachedRecords[configID] = configRecords
        self.persist()
        return next
    }

    /// 外部回默认项：清除该组的推断记录；显式 user 记录保留。
    func clearInferredRecord(configID: String, group: String) {
        guard let existing = self.cachedRecords[configID]?[group], existing.inferred else { return }
        var configRecords = self.cachedRecords[configID] ?? [:]
        configRecords.removeValue(forKey: group)
        self.cachedRecords[configID] = configRecords
        self.persist()
    }

    /// 取消保持：整条移除（地区锁优先级由 L2 承接，本层不判断）。
    func removeRecord(configID: String, group: String) {
        guard self.cachedRecords[configID]?[group] != nil else { return }
        var configRecords = self.cachedRecords[configID] ?? [:]
        configRecords.removeValue(forKey: group)
        self.cachedRecords[configID] = configRecords
        self.persist()
    }

    // MARK: - In-flight

    /// 当前会话代次下该组是否在途（过期登记不算）。
    func isInFlight(configID: String, group: String, sessionGeneration: Int) -> Bool {
        guard let entry = self.inFlightRegistry[configID]?[group] else { return false }
        return entry.sessionGeneration == sessionGeneration
    }

    /// 当前会话代次下全部在途组名。
    func inFlightGroups(configID: String, sessionGeneration: Int) -> Set<String> {
        guard let entries = self.inFlightRegistry[configID] else { return [] }
        return Set(entries.filter { $0.value.sessionGeneration == sessionGeneration }.keys)
    }

    /// 在途登记（含目标、来源、请求 ID、前值与代次）；同组已有登记时拒绝返回 false。
    @discardableResult
    func registerInFlight(
        configID: String,
        entry: ManualSelectionInFlight) -> Bool
    {
        var configInFlight = self.inFlightRegistry[configID] ?? [:]
        if let existing = configInFlight[entry.group], existing.requestID != entry.requestID {
            return false
        }
        configInFlight[entry.group] = entry
        self.inFlightRegistry[configID] = configInFlight
        return true
    }

    /// 收束在途登记（失败、取消、超时、完成都调用）；只清自己的请求。
    func clearInFlight(configID: String, group: String, requestID: UUID) {
        guard var configInFlight = self.inFlightRegistry[configID],
              configInFlight[group]?.requestID == requestID
        else { return }
        configInFlight.removeValue(forKey: group)
        self.inFlightRegistry[configID] = configInFlight
    }

    /// 会话代次切换（切机、重启）后：清掉过期在途标记。
    func dropStaleInFlight(sessionGeneration: Int) {
        for (configID, entries) in self.inFlightRegistry {
            let live = entries.filter { $0.value.sessionGeneration == sessionGeneration }
            if live.count != entries.count {
                self.inFlightRegistry[configID] = live
            }
        }
    }

    // MARK: - Persistence

    private enum RecordsLoadResult {
        case loaded([String: [String: ManualSelectionRecord]])
        case failed(String)
    }

    private static func loadRecords(from url: URL) -> RecordsLoadResult {
        guard let data = try? Data(contentsOf: url) else { return .loaded([:]) }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let state = try decoder.decode(StateFile.self, from: data)
            guard state.schemaVersion == ManualSelectionRecord.currentSchemaVersion else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return .loaded(state.configs)
        } catch {
            return .failed(String(describing: error))
        }
    }

    private func persist() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(StateFile(
                schemaVersion: ManualSelectionRecord.currentSchemaVersion,
                configs: self.cachedRecords))
            try self.fileManager.createDirectory(
                at: self.fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try data.write(to: self.fileURL, options: .atomic)
            // 持久化恢复：复位诊断标志与降级／损坏状态，下一次新故障会再次告警。
            if self.isPersistenceDegraded {
                self.setPersistenceDegraded(false)
            }
            self.setLedgerCorrupted(false)
            self.didEmitDiagnostic = false
        } catch {
            // 磁盘写入失败：内存保护保留，降级状态可查询，同一持续性故障只告警一次。
            self.setPersistenceDegraded(true)
            self.diagnoseOnce("\(error)")
        }
    }

    /// 损坏态翻转的统一出口（复审观察 2：置位与复位都回调，装配方先读初值
    /// 再挂回调——构造期置位经初值同步、运行期翻转经回调通知）。
    private func setLedgerCorrupted(_ corrupted: Bool) {
        guard self.isLedgerCorrupted != corrupted else { return }
        self.isLedgerCorrupted = corrupted
        self.onLedgerCorruptedChanged?(corrupted)
    }

    private func setPersistenceDegraded(_ degraded: Bool) {
        guard self.isPersistenceDegraded != degraded else { return }
        self.isPersistenceDegraded = degraded
        self.onPersistenceHealthChanged?(degraded)
    }

    private func diagnoseOnce(_ reason: String) {
        guard !self.didEmitDiagnostic else { return }
        self.didEmitDiagnostic = true
        self.onDiagnostic?(reason)
    }
}
