import CryptoKit
import Foundation

// v1.5 件L L2.1（CORE_UPGRADE_SPEC 件L 配置项表）：地区锁定策略记录的存储层。
// 策略按本地配置稳定 ID 分域（口径与 ManualSelectionStore 一致），整份记录原子写入
// state/region-lock-policy.json，不按多个全局偏好键分步生效；损坏按「未启用」处理并可诊断。
// 本文件同时承载 L2.2 准入账本（state/region-admission.json）的读取侧契约，写入侧由件L2.2 承接。

/// 偏离处置（D14）：仅提示／提示＋重测准入／提示＋重测并保持阻断至确认。
enum RegionLockDriftAction: String, Codable, Equatable, Sendable {
    case notifyOnly
    case notifyAndRecheck
    case notifyRecheckAndBlock
}

/// 单个配置的地区锁定策略记录：配置项表整份提交，字段默认值按 D13～D20 的确认值。
struct RegionLockPolicyRecord: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    /// 配置项表默认值（含 D13～D20 确认值）。
    static func defaults() -> RegionLockPolicyRecord {
        RegionLockPolicyRecord()
    }

    var schemaVersion = RegionLockPolicyRecord.currentSchemaVersion
    /// 锁定 AI 出口地区（clashbar.regionlock.enabled），默认关。
    var enabled = false
    /// 锁定分组（clashbar.regionlock.group）。
    var group = ""
    /// 锁定地区（clashbar.regionlock.option）。
    var option = ""
    /// 期望国家（clashbar.regionlock.country，国家码）。
    var country = ""
    /// 落地实测频率小时（clashbar.regionlock.probe.interval.hours，D13 默认 6；0＝仅手动）。
    var probeIntervalHours = 6
    /// 校验 IPv6 出口（D13 默认开）。
    var probeIPv6 = true
    /// 偏离处置（D14 默认提示＋重测准入）。
    var driftAction = RegionLockDriftAction.notifyAndRecheck
    /// 粘性出口（D15 默认开）。
    var sticky = true
    /// 严格模式（D17 默认开）。
    var strict = true
    /// 通用代理出口与 AI 锁定地区同国（D20 默认开）。
    var alignGeneralExit = true
    /// 通用组在锁定国家无节点时阻断（默认关）。
    var generalBlockWhenEmpty = false
    /// D20 逐组例外（随配置保存，被排除的组不改写）。
    var generalExcludedGroups: [String] = []
    /// 账号所属地区（可选，只存地区码）。
    var accountRegion: String?
    /// 首次核对提示已显示。
    var firstCheckDone = false

    init() {}

    /// I5 判定口径指纹：覆盖会改变合格判定结论的策略项（是否校验 IPv6 出口、目标国家），
    /// 供准入账本区分陈旧结论；值为 SHA-256 十六进制，纯值拼接故稳定且与键序无关。
    /// 件L2.2 写入侧按同一命名（记录字段 policyFingerprint）落账。
    var judgmentFingerprint: String {
        let input = "probeIPv6=\(self.probeIPv6)|country=\(self.country)"
        return SHA256.hash(data: Data(input.utf8))
            .map { String(format: "%02x", $0) }.joined()
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // 损坏容错：缺键按默认值解码（缺失 enabled 按未启用方向收敛），schema 不符视为损坏。
        guard let schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion),
              schemaVersion == RegionLockPolicyRecord.currentSchemaVersion
        else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.schemaVersion = schemaVersion
        self.enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        self.group = try container.decodeIfPresent(String.self, forKey: .group) ?? ""
        self.option = try container.decodeIfPresent(String.self, forKey: .option) ?? ""
        self.country = try container.decodeIfPresent(String.self, forKey: .country) ?? ""
        self.probeIntervalHours = try container.decodeIfPresent(Int.self, forKey: .probeIntervalHours) ?? 6
        self.probeIPv6 = try container.decodeIfPresent(Bool.self, forKey: .probeIPv6) ?? true
        self.driftAction = try container.decodeIfPresent(
            RegionLockDriftAction.self, forKey: .driftAction) ?? .notifyAndRecheck
        self.sticky = try container.decodeIfPresent(Bool.self, forKey: .sticky) ?? true
        self.strict = try container.decodeIfPresent(Bool.self, forKey: .strict) ?? true
        self.alignGeneralExit = try container.decodeIfPresent(Bool.self, forKey: .alignGeneralExit) ?? true
        self.generalBlockWhenEmpty = try container.decodeIfPresent(
            Bool.self, forKey: .generalBlockWhenEmpty) ?? false
        self.generalExcludedGroups = try container.decodeIfPresent(
            [String].self, forKey: .generalExcludedGroups) ?? []
        self.accountRegion = try container.decodeIfPresent(String.self, forKey: .accountRegion)
        self.firstCheckDone = try container.decodeIfPresent(Bool.self, forKey: .firstCheckDone) ?? false
    }
}

/// 地区锁定策略存储：`state/region-lock-policy.json`，键＝本地配置稳定 ID。
/// 损坏文件按「未启用」处理（查询返回 nil）并可诊断；写入失败保留内存上一份有效记录。
@MainActor
final class RegionLockPolicyStore {
    private struct StateFile: Codable {
        let schemaVersion: Int
        var configs: [String: RegionLockPolicyRecord]
    }

    private enum LoadResult {
        case loaded([String: RegionLockPolicyRecord])
        case failed(String)
    }

    let fileURL: URL
    private let fileManager: FileManager
    private var cachedPolicies: [String: RegionLockPolicyRecord]
    private var pendingLoadDiagnostic: String?
    private var didEmitDiagnostic = false

    /// 状态文件损坏等持续性故障的一次性日志出口（装配时接到 appendLog）。
    var onDiagnostic: (@MainActor (String) -> Void)?

    /// 损坏文件可查询：损坏≠已锁定，调用方按未启用处理并提示诊断。
    private(set) var isStateDamaged = false

    /// M3：损坏诊断跨实例只发一次（链尾每次合成都会新建 store 读盘）。
    private static var didEmitDamageDiagnostic = false

    /// 测试复位：允许新一轮损坏诊断。
    static func resetDamageDiagnostics() {
        self.didEmitDamageDiagnostic = false
    }

    init(stateDirectory: URL, fileManager: FileManager = .default) {
        self.fileURL = stateDirectory.appendingPathComponent("region-lock-policy.json", isDirectory: false)
        self.fileManager = fileManager
        switch Self.loadPolicies(from: self.fileURL) {
        case let .loaded(policies):
            self.cachedPolicies = policies
        case let .failed(reason):
            self.cachedPolicies = [:]
            self.pendingLoadDiagnostic = reason
        }
    }

    /// 该配置的策略记录；无记录或状态文件损坏返回 nil（按未启用处理）。
    func policy(configID: String) -> RegionLockPolicyRecord? {
        self.flushLoadDiagnosticIfNeeded()
        return self.cachedPolicies[configID]
    }

    /// 整份原子替换（写入成功才更新内存；失败返回 false 且内存保持上一份有效记录）。
    @discardableResult
    func replacePolicy(configID: String, _ policy: RegionLockPolicyRecord) -> Bool {
        self.flushLoadDiagnosticIfNeeded()
        var next = self.cachedPolicies
        next[configID] = policy
        do {
            try self.persist(next)
            self.cachedPolicies = next
            return true
        } catch {
            self.diagnoseOnce("\(error)")
            return false
        }
    }

    /// 移除该配置的策略记录。
    @discardableResult
    func removePolicy(configID: String) -> Bool {
        self.flushLoadDiagnosticIfNeeded()
        guard self.cachedPolicies[configID] != nil else { return false }
        var next = self.cachedPolicies
        next.removeValue(forKey: configID)
        do {
            try self.persist(next)
            self.cachedPolicies = next
            return true
        } catch {
            self.diagnoseOnce("\(error)")
            return false
        }
    }

    // MARK: - Persistence

    private func flushLoadDiagnosticIfNeeded() {
        guard let reason = self.pendingLoadDiagnostic else { return }
        self.pendingLoadDiagnostic = nil
        self.isStateDamaged = true
        guard !Self.didEmitDamageDiagnostic else { return }
        Self.didEmitDamageDiagnostic = true
        self.diagnoseOnce(reason)
    }

    private static func loadPolicies(from url: URL) -> LoadResult {
        guard let data = try? Data(contentsOf: url) else { return .loaded([:]) }
        do {
            let decoder = JSONDecoder()
            let state = try decoder.decode(StateFile.self, from: data)
            guard state.schemaVersion == RegionLockPolicyRecord.currentSchemaVersion else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return .loaded(state.configs)
        } catch {
            return .failed(String(describing: error))
        }
    }

    private func persist(_ configs: [String: RegionLockPolicyRecord]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(StateFile(
            schemaVersion: RegionLockPolicyRecord.currentSchemaVersion,
            configs: configs))
        try self.fileManager.createDirectory(
            at: self.fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true)
        try data.write(to: self.fileURL, options: .atomic)
    }

    private func diagnoseOnce(_ reason: String) {
        guard !self.didEmitDiagnostic else { return }
        self.didEmitDiagnostic = true
        self.onDiagnostic?(reason)
    }
}

/// L2.2 准入账本的读取侧契约：`state/region-admission.json` 仅记录作用域、不可逆的本地
/// 身份标记、国家码、证据状态、采样时间、有效期及端口提示（写入侧由件L2.2 承接）。
struct RegionAdmissionEntry: Codable, Equatable, Sendable {
    let scope: String
    let identity: String
    let country: String?
    var evidence: String?
    /// I5：核验时的策略判定口径指纹（RegionLockPolicyRecord.judgmentFingerprint，十六进制）；
    /// 读取侧按当前指纹过滤，缺失或不符＝需重新验证（件L2.2 写入侧落账）。
    var policyFingerprint: String?
    var sampledAt: Date?
    var validUntil: Date?
    var portHint: Int?

    init(
        scope: String,
        identity: String,
        country: String?,
        evidence: String?,
        policyFingerprint: String? = nil,
        sampledAt: Date? = nil,
        validUntil: Date? = nil,
        portHint: Int? = nil)
    {
        self.scope = scope
        self.identity = identity
        self.country = country
        self.evidence = evidence
        self.policyFingerprint = policyFingerprint
        self.sampledAt = sampledAt
        self.validUntil = validUntil
        self.portHint = portHint
    }
}

/// 准入视图：本配置当前合格（已核验、未过期、国家相符）的身份标记集合，以及是否存在证据。
struct RegionAdmissionView: Equatable, Sendable {
    let qualifiedIdentities: Set<String>
    let hasEvidence: Bool
}

/// 准入账本读取结果。
enum RegionAdmissionLoadResult: Equatable, Sendable {
    /// 无账本（首次启用／冷启动／L2.2 未接入）。
    case noRecords
    case loaded(RegionAdmissionView)
    /// 账本损坏：按无记录处理并给出原因（受保护路径走显式拒绝产物）。
    case damaged(String)
}

enum RegionAdmissionLedger {
    /// M2：账本自身 schema 版本（不与策略记录共用）。
    static let currentSchemaVersion = 1

    struct StateFile: Codable {
        let schemaVersion: Int
        let records: [RegionAdmissionEntry]
    }

    /// 读取本配置、期望国家的合格准入视图；有效期无法判定的记录不沿用（设计稿 L2.2：
    /// 系统时钟倒退或有效期无法判定则要求重新验证）。
    static func load(
        stateDirectory: URL,
        configID: String,
        expectedCountry: String,
        policyFingerprint: String? = nil,
        now: Date = Date()) -> RegionAdmissionLoadResult
    {
        let fileURL = stateDirectory.appendingPathComponent("region-admission.json", isDirectory: false)
        guard let data = try? Data(contentsOf: fileURL) else { return .noRecords }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let state = try decoder.decode(StateFile.self, from: data)
            guard state.schemaVersion == RegionAdmissionLedger.currentSchemaVersion else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let scoped = state.records.filter { $0.scope == configID }
            guard !scoped.isEmpty else { return .noRecords }
            let qualified = scoped.filter { entry in
                guard entry.evidence == "verified", entry.country == expectedCountry,
                      let validUntil = entry.validUntil, validUntil > now,
                      policyFingerprint == nil || entry.policyFingerprint == policyFingerprint
                else { return false }
                return true
            }
            return .loaded(RegionAdmissionView(
                qualifiedIdentities: Set(qualified.map(\.identity)),
                hasEvidence: true))
        } catch {
            return .damaged(String(describing: error))
        }
    }
}
