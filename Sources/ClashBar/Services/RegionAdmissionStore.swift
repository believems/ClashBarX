import Foundation

// v1.5 件L L2.2 第 6 条（CORE_UPGRADE_SPEC r14）：准入账本。
// `state/region-admission.json` 只记录作用域（配置稳定 ID＋锁定组）、节点的不可逆本地
// 身份标记（L2.1 生成，由调用方传入）、国家码、证据状态、采样时间、有效期与端口提示。
// 手工与自动结果同一套判据。重启、更新、策略变更、内容身份不符或到期不得沿用陈旧合格
// 结论；原始 IP、探测凭据、跳转 URL 不入账（字段层面即无此三者）。有效期以配置的复核
// 周期为上限；系统时钟倒退（采样时间晚于当前）或有效期无法判定则要求重新验证。
// 原子写入与损坏处理参照 ManualSelectionStore。

// MARK: - 证据状态

/// 证据状态（L2.2.6）：合格／不合格／未知／不适用。
/// 「不适用」仅当调用方能验证该地址族不可用且已被有效禁用时才可写入（探测层不产生）。
enum RegionAdmissionStatus: String, Codable, Equatable, Sendable {
    case qualified
    case unqualified
    case unknown
    case notApplicable
}

// MARK: - 记录

/// 单节点准入记录（不含原始 IP、探测凭据、跳转 URL）。
struct RegionAdmissionRecord: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    /// 不可逆本地身份标记（L2.1 生成；同名换内容＝换身份）。
    let identity: String
    /// 实测国家码（证据支持时；未知可为 nil）。
    var country: String?
    var status: RegionAdmissionStatus
    /// 用户关闭 IPv6 验证后为 true（仅核验 IPv4，不显示双栈合格）。
    var ipv4Only: Bool
    var sampledAt: Date
    /// 有效期；nil＝无法判定（按须重新验证处理）。
    var validUntil: Date?
    /// 端口提示：仅作下次尝试顺序，不是占用证明。
    var portHint: Int?
    /// 策略指纹（件L2.1 `RegionLockPolicyRecord.judgmentFingerprint`，十六进制）：
    /// 覆盖「是否校验 IPv6 出口」等会改变判定结论的策略项，由调用方在写入时传入。
    /// nil＝旧记录或调用方未提供：按「需重新验证」处理（读取侧过滤见同文件
    /// `admissionView(configID:group:expectedCountry:policyFingerprint:now:)`）。
    var policyFingerprint: String?
    /// 未知原因（v1.5 件L L2.3c2）：`RegionProbeUnknownReason.rawValue`，仅状态为
    /// unknown 时由落账方写入；旧记录缺字段解码为 nil。同样不含 IP／凭据／跳转 URL。
    var unknownReason: String?
    /// r19 B39①②：未知原因细分（URLError 码短名或探测核拨号错误类别；只存类别，
    /// 不存地址）；旧记录缺字段解码为 nil（decodeIfPresent 向后兼容）。
    var unknownReasonDetail: String?
}

/// 记账入参（与记录字段一致；同样不含 IP／凭据／跳转 URL）。
struct RegionAdmissionEntry: Equatable, Sendable {
    let identity: String
    let country: String?
    let status: RegionAdmissionStatus
    let ipv4Only: Bool
    let sampledAt: Date
    let validUntil: Date?
    let portHint: Int?
    let policyFingerprint: String?
    /// 未知原因（v1.5 件L L2.3c2）：枚举 rawValue；缺省 nil 保持既有构造点兼容。
    let unknownReason: String?
    /// r19 B39①②：未知原因细分（只存类别，不存地址）；缺省 nil 保持既有构造点兼容。
    let unknownReasonDetail: String?

    /// 显式 memberwise：unknownReason／unknownReasonDetail 缺省 nil，既有构造点无需传新字段。
    init(
        identity: String,
        country: String?,
        status: RegionAdmissionStatus,
        ipv4Only: Bool,
        sampledAt: Date,
        validUntil: Date?,
        portHint: Int?,
        policyFingerprint: String?,
        unknownReason: String? = nil,
        unknownReasonDetail: String? = nil)
    {
        self.identity = identity
        self.country = country
        self.status = status
        self.ipv4Only = ipv4Only
        self.sampledAt = sampledAt
        self.validUntil = validUntil
        self.portHint = portHint
        self.policyFingerprint = policyFingerprint
        self.unknownReason = unknownReason
        self.unknownReasonDetail = unknownReasonDetail
    }
}

// MARK: - 诊断种类

/// 账本诊断种类：加载损伤（状态文件不可读，按无记录处理）与持久化写入失败
/// （内存保护保留，持久化恢复后可再报）。
enum RegionAdmissionDiagnosticKind: Equatable, Sendable {
    case loadDamaged
    case persistFailed
}

// MARK: - 账本

/// 准入账本：`~/.config/clashbarx/state/region-admission.json`。
/// 键＝配置稳定 ID → 锁定组 → 身份标记。磁盘写入失败保留内存保护，同一持续性故障只
/// 告警一次，持久化恢复后复位（对齐 ManualSelectionStore 的降级口径）。
@MainActor
final class RegionAdmissionStore {
    private struct StateFile: Codable {
        let schemaVersion: Int
        var configs: [String: [String: [String: RegionAdmissionRecord]]]
    }

    let fileURL: URL
    private let fileManager: FileManager
    private var cachedRecords: [String: [String: [String: RegionAdmissionRecord]]]
    private var didEmitPersistDiagnostic = false
    private var pendingLoadDiagnostic: String?
    private(set) var isPersistenceDegraded = false

    /// 状态文件损坏、写入失败等持续性故障的日志出口（装配时接到 appendLog）。
    /// kind 区分两类：加载损伤按无记录处理；持久化写入失败内存保护保留、恢复后可再报。
    var onDiagnostic: (@MainActor (RegionAdmissionDiagnosticKind, String) -> Void)?

    /// 写入健康状态翻转时通知（供界面持续提示）。
    var onPersistenceHealthChanged: (@MainActor (Bool) -> Void)?

    init(stateDirectory: URL, fileManager: FileManager = .default) {
        self.fileURL = stateDirectory.appendingPathComponent("region-admission.json", isDirectory: false)
        self.fileManager = fileManager
        switch Self.loadRecords(from: self.fileURL) {
        case let .loaded(records):
            self.cachedRecords = records
        case let .failed(reason):
            self.cachedRecords = [:]
            self.pendingLoadDiagnostic = reason
        }
    }

    // MARK: - Records

    /// 某作用域下的全部记录。
    func records(configID: String, group: String) -> [RegionAdmissionRecord] {
        self.flushLoadDiagnosticIfNeeded()
        return Array(self.cachedRecords[configID]?[group]?.values ?? [:].values)
    }

    /// 生效记录查询：身份不符（查不到该身份的记录）、到期、系统时钟倒退
    /// （采样时间晚于当前）、有效期无法判定（缺失或区间不自洽）一律返回 nil
    /// （要求重新验证）；手工与自动结果同一套判据。
    func effectiveRecord(
        configID: String,
        group: String,
        identity: String,
        now: Date = Date()) -> RegionAdmissionRecord?
    {
        self.flushLoadDiagnosticIfNeeded()
        guard let record = self.cachedRecords[configID]?[group]?[identity] else { return nil }
        return Self.isRecordUsable(record, identity: identity, now: now) ? record : nil
    }

    /// 端口提示（identity → 端口）：仅作下次尝试顺序。
    func portHints(configID: String, group: String) -> [String: Int] {
        self.flushLoadDiagnosticIfNeeded()
        var hints: [String: Int] = [:]
        for (identity, record) in self.cachedRecords[configID]?[group] ?? [:] {
            hints[identity] = record.portHint
        }
        return hints
    }

    /// 记录一次证据（手工与自动同一入口、同一判据字段）。
    func record(configID: String, group: String, entry: RegionAdmissionEntry) {
        self.flushLoadDiagnosticIfNeeded()
        let next = RegionAdmissionRecord(
            schemaVersion: RegionAdmissionRecord.currentSchemaVersion,
            identity: entry.identity,
            country: entry.country,
            status: entry.status,
            ipv4Only: entry.ipv4Only,
            sampledAt: entry.sampledAt,
            validUntil: entry.validUntil,
            portHint: entry.portHint,
            policyFingerprint: entry.policyFingerprint,
            unknownReason: entry.unknownReason,
            unknownReasonDetail: entry.unknownReasonDetail)
        self.cachedRecords[configID, default: [:]][group, default: [:]][entry.identity] = next
        self.persist()
    }

    /// 策略变更／解除锁定：作废整个作用域（不沿用任何陈旧结论）。
    func invalidateScope(configID: String, group: String) {
        guard self.cachedRecords[configID]?[group] != nil else { return }
        self.cachedRecords[configID]?[group] = nil
        if let configRecords = self.cachedRecords[configID], configRecords.isEmpty {
            self.cachedRecords[configID] = nil
        }
        self.persist()
    }

    // MARK: - 判定（纯函数，供单测直测）

    /// 记录是否可沿用：身份相符且有效期可判定、未到期、未发生时钟倒退。
    static func isRecordUsable(_ record: RegionAdmissionRecord, identity: String, now: Date) -> Bool {
        guard record.identity == identity, let validUntil = record.validUntil, record.sampledAt <= now,
              validUntil >= record.sampledAt, now <= validUntil else { return false }
        return true
    }

    /// 有效期（以配置的复核周期为上限；仅手动（周期 0）时沿用 D13 的 6 小时上限）。
    static func effectiveValidUntil(
        sampledAt: Date,
        recheckIntervalHours: Int,
        manualOnlyCapHours: Int = 6) -> Date
    {
        let hours = recheckIntervalHours > 0 ? Double(recheckIntervalHours) : Double(manualOnlyCapHours)
        return sampledAt.addingTimeInterval(hours * 3600)
    }

    // MARK: - Persistence

    private enum RecordsLoadResult {
        case loaded([String: [String: [String: RegionAdmissionRecord]]])
        case failed(String)
    }

    private static func loadRecords(from url: URL) -> RecordsLoadResult {
        guard let data = try? Data(contentsOf: url) else { return .loaded([:]) }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let state = try decoder.decode(StateFile.self, from: data)
            guard state.schemaVersion == RegionAdmissionRecord.currentSchemaVersion else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return .loaded(state.configs)
        } catch {
            return .failed(String(describing: error))
        }
    }

    private func flushLoadDiagnosticIfNeeded() {
        if let reason = self.pendingLoadDiagnostic {
            self.pendingLoadDiagnostic = nil
            self.onDiagnostic?(.loadDamaged, reason)
        }
    }

    private func persist() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(StateFile(
                schemaVersion: RegionAdmissionRecord.currentSchemaVersion,
                configs: self.cachedRecords))
            try self.fileManager.createDirectory(
                at: self.fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try data.write(to: self.fileURL, options: .atomic)
            if self.isPersistenceDegraded {
                self.setPersistenceDegraded(false)
            }
            self.didEmitPersistDiagnostic = false
        } catch {
            // 磁盘写入失败：内存保护保留，降级状态可查询，同一持续性故障只告警一次
            // （持久化恢复后复位，可再报）。
            self.setPersistenceDegraded(true)
            guard !self.didEmitPersistDiagnostic else { return }
            self.didEmitPersistDiagnostic = true
            self.onDiagnostic?(.persistFailed, "\(error)")
        }
    }

    private func setPersistenceDegraded(_ degraded: Bool) {
        guard self.isPersistenceDegraded != degraded else { return }
        self.isPersistenceDegraded = degraded
        self.onPersistenceHealthChanged?(degraded)
    }
}

// MARK: - 读取侧视图（件L2.1 链尾的统一读取契约）

/// 准入视图：本配置、锁定组作用域下当前合格（状态合格、国家相符、未到期、指纹相符）
/// 的身份标记集合，以及作用域内是否存在证据。
struct RegionAdmissionView: Equatable, Sendable {
    let qualifiedIdentities: Set<String>
    let hasEvidence: Bool
}

/// 准入账本读取结果。
enum RegionAdmissionLoadResult: Equatable, Sendable {
    /// 无账本（首次启用／冷启动／L2.3 未接线）。
    case noRecords
    case loaded(RegionAdmissionView)
    /// 账本加载损伤：按无记录处理并给出原因（受保护路径走显式拒绝产物）。
    case damaged(String)
}

extension RegionAdmissionStore {
    /// 读取侧准入视图：按「配置稳定 ID＋锁定组」作用域取本实例记录并求合格集合。
    /// 合格 = `status == .qualified` 且 `country` 与 `expectedCountry` 大小写不敏感相等（nil 不等）且记录可沿用
    /// （`isRecordUsable`：未到期、无时钟倒退、有效期可判定），且（未传指纹，或记录
    /// 指纹相符；缺字段视为不符、需重新验证）。`hasEvidence` = 作用域内记录非空
    /// （unknown 记录不据此当成「确证无同国路径」，该三态判定属 builder 的 reachability）。
    /// 文件加载损伤时返回 damaged（下游按无记录处理，原因经诊断出口告警）。
    func admissionView(
        configID: String,
        group: String,
        expectedCountry: String,
        policyFingerprint: String? = nil,
        now: Date = Date()) -> RegionAdmissionLoadResult
    {
        if let reason = self.pendingLoadDiagnostic {
            self.flushLoadDiagnosticIfNeeded()
            return .damaged(reason)
        }
        let scoped = self.cachedRecords[configID]?[group] ?? [:]
        guard !scoped.isEmpty else { return .noRecords }
        let qualified = scoped.values.filter { record in
            record.status == .qualified
                && record.country?.uppercased() == expectedCountry.uppercased()
                && Self.isRecordUsable(record, identity: record.identity, now: now)
                && (policyFingerprint == nil || record.policyFingerprint == policyFingerprint)
        }
        return .loaded(RegionAdmissionView(
            qualifiedIdentities: Set(qualified.map(\.identity)),
            hasEvidence: true))
    }
}
