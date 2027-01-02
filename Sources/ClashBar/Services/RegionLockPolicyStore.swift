import CryptoKit
import Foundation

// v1.5 件L L2.1（CORE_UPGRADE_SPEC 件L 配置项表）：地区锁定策略记录的存储层。
// 策略按本地配置稳定 ID 分域（口径与 ManualSelectionStore 一致），整份记录原子写入
// state/region-lock-policy.json，不按多个全局偏好键分步生效；损坏按「未启用」处理并可诊断。
// L2.2 准入账本（state/region-admission.json）的读写两侧统一在 RegionAdmissionStore.swift
// （读取契约 admissionView），本文件不再自带读取侧。

/// 偏离处置（D14）：仅提示／提示＋重测准入／提示＋重测并保持阻断至确认。
enum RegionLockDriftAction: String, Codable, Equatable, Sendable {
    case notifyOnly
    case notifyAndRecheck
    case notifyRecheckAndBlock
}

/// v1.5 件L L2.3c1：仅提醒记录（设计稿 :283/:296/:403——关闭严格模式解除锁定转仅提醒）。
/// 仅提醒不是锁定：不阻断、不改选、不后台探测，只在用户主动出口检测完成后比较实测国家。
struct RegionLockNotifyOnlyRecord: Codable, Equatable, Sendable {
    let group: String
    let option: String
    let country: String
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
    /// 通用代理出口与 AI 锁定地区同国（D20；BOSS 2027-01-02 拍板：默认关——默认只影响
    /// AI 分组，其他分组保持原有走法，能力保留由用户显式开启）。
    var alignGeneralExit = false
    /// 通用组在锁定国家无节点时阻断（默认关）。
    var generalBlockWhenEmpty = false
    /// D20 逐组例外（随配置保存，被排除的组不改写）。
    var generalExcludedGroups: [String] = []
    /// 账号所属地区（可选，只存地区码）。
    var accountRegion: String?
    /// 首次核对提示已显示。
    var firstCheckDone = false

    init() {}

    /// I-1：国家码边界归一化（大写）——解码与写入入口共用同一口径，保证同国家
    /// 不同大小写的记录解码后等价、指纹一致（探测写入侧已按大写落账）。
    mutating func normalizeCountryCase() {
        self.country = self.country.uppercased()
    }

    /// I5 判定口径指纹：覆盖会改变合格判定结论的策略项（是否校验 IPv6 出口、目标国家），
    /// 供准入账本区分陈旧结论；值为 SHA-256 十六进制，纯值拼接故稳定且与键序无关。
    /// 国家按归一化（大写）口径计算——同国家不同大小写的记录指纹一致（I-1）。
    /// 件L2.2 写入侧按同一命名（记录字段 policyFingerprint）落账。
    var judgmentFingerprint: String {
        let input = "probeIPv6=\(self.probeIPv6)|country=\(self.country.uppercased())"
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
        self.alignGeneralExit = try container.decodeIfPresent(Bool.self, forKey: .alignGeneralExit) ?? false
        self.generalBlockWhenEmpty = try container.decodeIfPresent(
            Bool.self, forKey: .generalBlockWhenEmpty) ?? false
        self.generalExcludedGroups = try container.decodeIfPresent(
            [String].self, forKey: .generalExcludedGroups) ?? []
        self.accountRegion = try container.decodeIfPresent(String.self, forKey: .accountRegion)
        self.firstCheckDone = try container.decodeIfPresent(Bool.self, forKey: .firstCheckDone) ?? false
        self.normalizeCountryCase()
    }
}

/// 地区锁定策略存储：`state/region-lock-policy.json`，键＝本地配置稳定 ID。
/// 损坏文件按「未启用」处理（查询返回 nil）并可诊断；写入失败保留内存上一份有效记录。
/// v1.5 件L 协同修正（重要2 持久化）：同文件附带「解除后待回放」标记集合
/// （配置稳定 ID 键；停核解除、跨重启均可见），与策略记录同一次原子提交。
@MainActor
final class RegionLockPolicyStore {
    private struct StateFile: Codable {
        let schemaVersion: Int
        var configs: [String: RegionLockPolicyRecord]
        /// 协同修正（重要2 持久化）：解除后待回放的配置集合；旧文件缺字段视为空。
        var postUnlockReplayPending: Set<String> = []
        /// v1.5 件L L2.3c1：仅提醒记录（配置稳定 ID 键）；旧文件缺字段视为空。
        var notifyOnly: [String: RegionLockNotifyOnlyRecord] = [:]

        init(
            schemaVersion: Int,
            configs: [String: RegionLockPolicyRecord],
            postUnlockReplayPending: Set<String> = [],
            notifyOnly: [String: RegionLockNotifyOnlyRecord] = [:])
        {
            self.schemaVersion = schemaVersion
            self.configs = configs
            self.postUnlockReplayPending = postUnlockReplayPending
            self.notifyOnly = notifyOnly
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
            self.configs = try container.decode([String: RegionLockPolicyRecord].self, forKey: .configs)
            self.postUnlockReplayPending = try container.decodeIfPresent(
                Set<String>.self, forKey: .postUnlockReplayPending) ?? []
            self.notifyOnly = try container.decodeIfPresent(
                [String: RegionLockNotifyOnlyRecord].self, forKey: .notifyOnly) ?? [:]
        }
    }

    private enum LoadResult {
        case loaded(StateFile)
        case failed(String)
    }

    let fileURL: URL
    private let fileManager: FileManager
    private var cachedPolicies: [String: RegionLockPolicyRecord]
    /// 协同修正（重要2 持久化）：解除后待回放标记（内存镜像，写入成功才更新）。
    private var cachedPostUnlockReplayPending: Set<String>
    /// v1.5 件L L2.3c1：仅提醒记录（内存镜像，写入成功才更新；与策略同文件原子提交）。
    private var cachedNotifyOnly: [String: RegionLockNotifyOnlyRecord]
    /// 协同复验（次要建议1）：清除写盘失败后本进程已抑制重复回放的配置（进程内、
    /// 不落盘——磁盘标记仍在，下次启动自然重试）。
    private var postUnlockReplaySuppressed: Set<String> = []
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
        case let .loaded(state):
            self.cachedPolicies = state.configs
            self.cachedPostUnlockReplayPending = state.postUnlockReplayPending
            self.cachedNotifyOnly = state.notifyOnly
        case let .failed(reason):
            self.cachedPolicies = [:]
            self.cachedPostUnlockReplayPending = []
            self.cachedNotifyOnly = [:]
            self.pendingLoadDiagnostic = reason
        }
    }

    /// 该配置的策略记录；无记录或状态文件损坏返回 nil（按未启用处理）。
    func policy(configID: String) -> RegionLockPolicyRecord? {
        self.flushLoadDiagnosticIfNeeded()
        return self.cachedPolicies[configID]
    }

    /// 协同修正（重要2 持久化）：该配置解除后是否有待回放的锁期手选（停核解除、跨
    /// 重启均可见；状态文件损坏按空处理，与策略「损坏＝未启用」同口径）。协同复验
    /// （次要建议1）：清除写盘失败后本进程已抑制（不再重复触发回放），磁盘标记仍在、
    /// 下次启动自然重试。
    func isPostUnlockReplayPending(configID: String) -> Bool {
        self.flushLoadDiagnosticIfNeeded()
        return self.cachedPostUnlockReplayPending.contains(configID)
            && !self.postUnlockReplaySuppressed.contains(configID)
    }

    /// 解除成功路径置位（运行中解除读回通过、切回本地补解除在编排侧写入；停核／远程
    /// 持久化意愿经 markPostUnlockReplay 意图写入）：与策略记录同文件、同一次原子提交；
    /// 写失败返回 false（内存保持上一份有效状态，经诊断出口告警）。新一轮解除意图
    /// 同时解除本进程抑制（此前的清除失败只抑制旧一轮的重复回放）。
    @discardableResult
    func markPostUnlockReplayPending(configID: String) -> Bool {
        self.flushLoadDiagnosticIfNeeded()
        self.postUnlockReplaySuppressed.remove(configID)
        guard !self.cachedPostUnlockReplayPending.contains(configID) else { return true }
        var next = self.cachedPostUnlockReplayPending
        next.insert(configID)
        return self.persistIfPossible(
            configs: self.cachedPolicies, postUnlockReplayPending: next, notifyOnly: self.cachedNotifyOnly)
    }

    /// 回放轮收束（确认完成或整轮跳过）后清除并落盘。写盘失败：内存与磁盘保持一致
    /// （不乐观清除），本进程抑制该配置的重复回放（磁盘标记仍在，下次启动自然重试）。
    @discardableResult
    func clearPostUnlockReplayPending(configID: String) -> Bool {
        self.flushLoadDiagnosticIfNeeded()
        guard self.cachedPostUnlockReplayPending.contains(configID) else { return true }
        var next = self.cachedPostUnlockReplayPending
        next.remove(configID)
        if self.persistIfPossible(
            configs: self.cachedPolicies, postUnlockReplayPending: next, notifyOnly: self.cachedNotifyOnly)
        {
            self.postUnlockReplaySuppressed.remove(configID)
            return true
        }
        self.postUnlockReplaySuppressed.insert(configID)
        return false
    }

    /// 整份原子替换（写入成功才更新内存；失败返回 false 且内存保持上一份有效记录）。
    @discardableResult
    func replacePolicy(configID: String, _ policy: RegionLockPolicyRecord) -> Bool {
        self.flushLoadDiagnosticIfNeeded()
        var normalized = policy
        normalized.normalizeCountryCase()
        var next = self.cachedPolicies
        next[configID] = normalized
        return self.persistIfPossible(
            configs: next,
            postUnlockReplayPending: self.cachedPostUnlockReplayPending,
            notifyOnly: self.cachedNotifyOnly)
    }

    /// 移除该配置的策略记录（「解除后待回放」标记不受影响——与策略记录同文件但
    /// 语义独立，停核解除先删策略再置标记正是依赖这一点）。
    /// v1.5 件L L2.3c1：notifyOnly 非 nil 时同一次原子提交写入仅提醒记录（关闭严格
    /// 模式解除转仅提醒）；nil 时清除既有记录（普通解除不保留仅提醒）。
    @discardableResult
    func removePolicy(configID: String, notifyOnly: RegionLockNotifyOnlyRecord? = nil) -> Bool {
        self.flushLoadDiagnosticIfNeeded()
        guard self.cachedPolicies[configID] != nil else { return false }
        var next = self.cachedPolicies
        next.removeValue(forKey: configID)
        var nextNotifyOnly = self.cachedNotifyOnly
        if let notifyOnly {
            nextNotifyOnly[configID] = notifyOnly
        } else {
            nextNotifyOnly.removeValue(forKey: configID)
        }
        return self.persistIfPossible(
            configs: next,
            postUnlockReplayPending: self.cachedPostUnlockReplayPending,
            notifyOnly: nextNotifyOnly)
    }

    // MARK: - 仅提醒记录（v1.5 件L L2.3c1）

    /// 该配置的仅提醒记录；无记录或状态文件损坏返回 nil。
    func notifyOnlyRecord(configID: String) -> RegionLockNotifyOnlyRecord? {
        self.flushLoadDiagnosticIfNeeded()
        return self.cachedNotifyOnly[configID]
    }

    /// 写入／清除仅提醒记录（与策略记录同文件、同一次原子提交；写入成功才更新内存）。
    @discardableResult
    func setNotifyOnlyRecord(configID: String, _ record: RegionLockNotifyOnlyRecord?) -> Bool {
        self.flushLoadDiagnosticIfNeeded()
        var next = self.cachedNotifyOnly
        if let record {
            next[configID] = record
        } else {
            next.removeValue(forKey: configID)
        }
        return self.persistIfPossible(
            configs: self.cachedPolicies,
            postUnlockReplayPending: self.cachedPostUnlockReplayPending,
            notifyOnly: next)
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
        guard let data = try? Data(contentsOf: url) else {
            return .loaded(StateFile(
                schemaVersion: RegionLockPolicyRecord.currentSchemaVersion,
                configs: [:]))
        }
        do {
            let decoder = JSONDecoder()
            let state = try decoder.decode(StateFile.self, from: data)
            guard state.schemaVersion == RegionLockPolicyRecord.currentSchemaVersion else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return .loaded(state)
        } catch {
            return .failed(String(describing: error))
        }
    }

    private func persistIfPossible(
        configs: [String: RegionLockPolicyRecord],
        postUnlockReplayPending: Set<String>,
        notifyOnly: [String: RegionLockNotifyOnlyRecord]) -> Bool
    {
        do {
            try self.persist(StateFile(
                schemaVersion: RegionLockPolicyRecord.currentSchemaVersion,
                configs: configs,
                postUnlockReplayPending: postUnlockReplayPending,
                notifyOnly: notifyOnly))
            self.cachedPolicies = configs
            self.cachedPostUnlockReplayPending = postUnlockReplayPending
            self.cachedNotifyOnly = notifyOnly
            return true
        } catch {
            self.diagnoseOnce("\(error)")
            return false
        }
    }

    private func persist(_ state: StateFile) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(state)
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
