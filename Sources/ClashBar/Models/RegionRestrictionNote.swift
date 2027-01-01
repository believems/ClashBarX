import Foundation

// v1.5 件L L2.1／L2.3d（CORE_UPGRADE_SPEC 件L）：受限运行产物的映射说明（纯数据模型，
// 原声明于 RegionRestrictedConfigBuilder.swift，因文件体量约束迁至 Models——内容未改）。
// 不含节点地址、密钥或订阅内容；v1.5 件L L2.3d 新增 verificationListener 摘要（端口／
// 分支／用户名——密码不进 note 持久化编码／日志／用户可见报告；受限产物 YAML 因内核
// users 认证需要由调用方包含密码并收紧文件权限，密码会话级随机）。

/// 受限产物映射说明（不含节点地址、密钥或订阅内容）。
struct RegionRestrictionNote: Codable, Equatable, Sendable {
    struct Replacement: Codable, Equatable, Sendable {
        /// restricted＝受限分支；sharedCopy＝为其他消费者生成的按代换名副本；removed＝无其他消费者直接移除。
        let kind: String
        let originalGroup: String
        let branchName: String?
        let admittedCount: Int
        let reasons: [String]
    }

    struct GeneralGroupStatus: Codable, Equatable, Sendable {
        let group: String
        let manualTarget: String?
        /// nil＝未知（无证据，不阻断）；true／false＝有证据时的同国可达判定。
        let sameCountryPathAvailable: Bool?
        let blocked: Bool
        let excluded: Bool
        /// D20 前半句：已收窄到准入集合（原组名整组换名）。
        let narrowed: Bool
        let narrowedBranchName: String?
    }

    struct ManualConflict: Codable, Equatable, Sendable {
        let group: String
        let manualTarget: String
        let lockedTarget: String
        let reason: String
    }

    struct SnifferRewrite: Codable, Equatable, Sendable {
        let performed: Bool
        let skippedReason: String?
        let removedReferences: [String]
        let unresolvableRemaining: [String]
    }

    /// 读回期望。锁定组成员恰为 REJECT 时 `expectedNow == "REJECT"` 表示阻断态
    /// （受保护路径显式拒绝），不是正常选中项——L2.3 读回核对不得按常规选择处理。
    struct ReadbackExpectation: Codable, Equatable, Sendable {
        let group: String
        let expectedAll: [String]
        let expectedNow: String?
    }

    let lockedGroup: String
    let lockedOption: String
    let lockedCountry: String
    /// 受保护路径进入显式拒绝（空准入或不可判定）。
    let rejected: Bool
    let rejectReason: String?
    /// 锁定组的原始选项目录（D16 改锁入口从原始目录取选项，不能从收窄后的 all 取）。
    let originalOptions: [String]
    let replacements: [Replacement]
    let generalGroups: [GeneralGroupStatus]
    let conflicts: [ManualConflict]
    let sniffer: SnifferRewrite
    let readback: [ReadbackExpectation]
    let inlineProviderName: String
    /// C1：受限产物已关闭内核选择缓存（profile.store-selected=false）。
    let storeSelectedDisabled: Bool
    /// v1.5 件L L2.3b：完整名称映射（受限组名 → 原组名），applyRenames 后从 renameMap
    /// （共享副本＋D20 引用改写）与受限分支换名记录（含受限树内部换名子组）全量导出。
    /// 键为受限组名（单射）：同名原组被受限分支与共享副本同时使用时两个受限名都在列，
    /// 界面与账本按原组名反查、正向解析经反转＋组成员消歧。方向与「原组名→受限组名」
    /// 的差异是刻意的：正向一对多无法用单值映射完整表达。
    let nameMapping: [String: String]
    /// v1.5 件L 协同修正（次要6）：被压平子组 → 宿主分支（D20「手选目标为子组」时，
    /// 子组整树压平进收窄分支、自身不再独立可解析；回放按此识别「已由宿主分支承载」，
    /// 不再对账本里的子组记录记误导性跳过日志）。
    var flattenedSubGroups: [String: String] = [:]
    /// v1.5 件L L2.3d：取证回环入口摘要（端口／分支／用户名——密码由调用方内存持有，
    /// 不写入 note：note 即使未来持久化也不含密钥）。nil＝产物无入口（拒绝产物或
    /// 调用方未分配端口）；解锁后产物不再含该监听器，重载即关闭入口（解锁清理）。
    let verificationListener: (port: Int, branch: String, username: String)?

    /// 显式 memberwise（自定义解码初始化器会使合成版失效）：flattenedSubGroups 与
    /// verificationListener 缺省，既有调用点（builder／coordinator 兜底构造／测试夹具）
    /// 无需传新字段。
    init(
        lockedGroup: String,
        lockedOption: String,
        lockedCountry: String,
        rejected: Bool,
        rejectReason: String?,
        originalOptions: [String],
        replacements: [Replacement],
        generalGroups: [GeneralGroupStatus],
        conflicts: [ManualConflict],
        sniffer: SnifferRewrite,
        readback: [ReadbackExpectation],
        inlineProviderName: String,
        storeSelectedDisabled: Bool,
        nameMapping: [String: String],
        flattenedSubGroups: [String: String] = [:],
        verificationListener: (port: Int, branch: String, username: String)? = nil)
    {
        self.lockedGroup = lockedGroup
        self.lockedOption = lockedOption
        self.lockedCountry = lockedCountry
        self.rejected = rejected
        self.rejectReason = rejectReason
        self.originalOptions = originalOptions
        self.replacements = replacements
        self.generalGroups = generalGroups
        self.conflicts = conflicts
        self.sniffer = sniffer
        self.readback = readback
        self.inlineProviderName = inlineProviderName
        self.storeSelectedDisabled = storeSelectedDisabled
        self.nameMapping = nameMapping
        self.flattenedSubGroups = flattenedSubGroups
        self.verificationListener = verificationListener
    }

    /// 协同复验（次要建议3）：映射两字段缺键按默认空解码（decodeIfPresent，与策略
    /// 状态文件同口径）——当前类型不落盘，防未来持久化读旧文件踩坑；其余字段照常必填。
    /// v1.5 件L L2.3d：verificationListener 同为缺键兼容（nil），元组形态经嵌套容器
    /// 逐字段编解码（密码不在此列——调用方内存持有）。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.lockedGroup = try container.decode(String.self, forKey: .lockedGroup)
        self.lockedOption = try container.decode(String.self, forKey: .lockedOption)
        self.lockedCountry = try container.decode(String.self, forKey: .lockedCountry)
        self.rejected = try container.decode(Bool.self, forKey: .rejected)
        self.rejectReason = try container.decodeIfPresent(String.self, forKey: .rejectReason)
        self.originalOptions = try container.decode([String].self, forKey: .originalOptions)
        self.replacements = try container.decode([Replacement].self, forKey: .replacements)
        self.generalGroups = try container.decode([GeneralGroupStatus].self, forKey: .generalGroups)
        self.conflicts = try container.decode([ManualConflict].self, forKey: .conflicts)
        self.sniffer = try container.decode(SnifferRewrite.self, forKey: .sniffer)
        self.readback = try container.decode([ReadbackExpectation].self, forKey: .readback)
        self.inlineProviderName = try container.decode(String.self, forKey: .inlineProviderName)
        self.storeSelectedDisabled = try container.decode(Bool.self, forKey: .storeSelectedDisabled)
        self.nameMapping = try container.decodeIfPresent([String: String].self, forKey: .nameMapping) ?? [:]
        self.flattenedSubGroups = try container.decodeIfPresent(
            [String: String].self, forKey: .flattenedSubGroups) ?? [:]
        if let nested = try? container.nestedContainer(
            keyedBy: VerificationListenerCodingKeys.self, forKey: .verificationListener),
            let port = try? nested.decode(Int.self, forKey: .port),
           let branch = try? nested.decode(String.self, forKey: .branch),
           let username = try? nested.decode(String.self, forKey: .username)
        {
            self.verificationListener = (port: port, branch: branch, username: username)
        } else {
            self.verificationListener = nil
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.lockedGroup, forKey: .lockedGroup)
        try container.encode(self.lockedOption, forKey: .lockedOption)
        try container.encode(self.lockedCountry, forKey: .lockedCountry)
        try container.encode(self.rejected, forKey: .rejected)
        try container.encodeIfPresent(self.rejectReason, forKey: .rejectReason)
        try container.encode(self.originalOptions, forKey: .originalOptions)
        try container.encode(self.replacements, forKey: .replacements)
        try container.encode(self.generalGroups, forKey: .generalGroups)
        try container.encode(self.conflicts, forKey: .conflicts)
        try container.encode(self.sniffer, forKey: .sniffer)
        try container.encode(self.readback, forKey: .readback)
        try container.encode(self.inlineProviderName, forKey: .inlineProviderName)
        try container.encode(self.storeSelectedDisabled, forKey: .storeSelectedDisabled)
        try container.encode(self.nameMapping, forKey: .nameMapping)
        try container.encode(self.flattenedSubGroups, forKey: .flattenedSubGroups)
        if let listener = self.verificationListener {
            var nested = container.nestedContainer(
                keyedBy: VerificationListenerCodingKeys.self, forKey: .verificationListener)
            try nested.encode(listener.port, forKey: .port)
            try nested.encode(listener.branch, forKey: .branch)
            try nested.encode(listener.username, forKey: .username)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case lockedGroup
        case lockedOption
        case lockedCountry
        case rejected
        case rejectReason
        case originalOptions
        case replacements
        case generalGroups
        case conflicts
        case sniffer
        case readback
        case inlineProviderName
        case storeSelectedDisabled
        case nameMapping
        case flattenedSubGroups
        case verificationListener
    }

    private enum VerificationListenerCodingKeys: String, CodingKey {
        case port
        case branch
        case username
    }

    /// 元组存储属性不参与 Equatable 自动合成，显式实现（逐字段＋元组按成员比较）。
    static func == (lhs: RegionRestrictionNote, rhs: RegionRestrictionNote) -> Bool {
        lhs.lockedGroup == rhs.lockedGroup
            && lhs.lockedOption == rhs.lockedOption
            && lhs.lockedCountry == rhs.lockedCountry
            && lhs.rejected == rhs.rejected
            && lhs.rejectReason == rhs.rejectReason
            && lhs.originalOptions == rhs.originalOptions
            && lhs.replacements == rhs.replacements
            && lhs.generalGroups == rhs.generalGroups
            && lhs.conflicts == rhs.conflicts
            && lhs.sniffer == rhs.sniffer
            && lhs.readback == rhs.readback
            && lhs.inlineProviderName == rhs.inlineProviderName
            && lhs.storeSelectedDisabled == rhs.storeSelectedDisabled
            && lhs.nameMapping == rhs.nameMapping
            && lhs.flattenedSubGroups == rhs.flattenedSubGroups
            && lhs.verificationListener?.port == rhs.verificationListener?.port
            && lhs.verificationListener?.branch == rhs.verificationListener?.branch
            && lhs.verificationListener?.username == rhs.verificationListener?.username
    }
}
