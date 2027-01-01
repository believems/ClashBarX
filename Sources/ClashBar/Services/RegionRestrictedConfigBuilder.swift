import CryptoKit
import Foundation
import Yams

// v1.5 件L L2.1 第二、三条与 D21、粘性（CORE_UPGRADE_SPEC 件L）：受限运行产物合成。
// 有效锁定组只暴露一个选项（锁定地区）；共享子组生成独立且无重名的受限分支，组名含
// 作用域与准入集合短指纹、准入集合变化即换名（§0.6 重启选择缓存注入免疫）；受限分支消费
// inline 代理提供者承载的不可变成员快照，不直接消费可在后台换掉同名节点的原提供者；
// 空集合显式生成 REJECT 路径并给出 all／now 读回期望；D21 在白名单之后单独移除运行配置
// sniffer.skip-domain 中精确命中的 AI 规则集引用；粘性＝url-test＋内核接受的大容差且不设
// 手动固定；通用组默认保留原选择与路径；手选冲突只报告不改。产物为交给内核的运行时配置，
// 不改用户源文件；映射说明只含组名与状态，不含节点地址、密钥或订阅内容。

/// C 的准入输入：合格身份标记集合与是否存在证据（无证据＝首次启用／冷启动／记录过期）。
struct RegionAdmissionInput: Equatable, Sendable {
    let qualifiedIdentities: Set<String>
    let hasEvidence: Bool
}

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

    /// 显式 memberwise（自定义解码初始化器会使合成版失效）：flattenedSubGroups 缺省，
    /// 既有调用点（builder／coordinator 兜底构造／测试夹具）无需传新字段。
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
        flattenedSubGroups: [String: String] = [:])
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
    }

    /// 协同复验（次要建议3）：映射两字段缺键按默认空解码（decodeIfPresent，与策略
    /// 状态文件同口径）——当前类型不落盘，防未来持久化读旧文件踩坑；其余字段照常必填。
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
    }
}

/// 合成结果：受限运行产物与映射说明。
struct RegionRestrictedConfigResult {
    let yaml: String
    let note: RegionRestrictionNote
}

/// 受限运行产物合成器（纯逻辑）。语义树（Yams.load 展开锚点与合并键）上改写，
/// 非目标段逐段语义核对，不能安全表达时抛错拒绝变更。
enum RegionRestrictedConfigBuilder {
    enum BuildError: Error, Equatable, LocalizedError {
        case unparseable
        case lockedGroupMissing(String)
        case lockedGroupNotSelector(String)
        case verificationFailed(String)

        var errorDescription: String? {
            switch self {
            case .unparseable:
                "Cannot semantically parse the configuration."
            case let .lockedGroupMissing(name):
                "Locked group \(name) is not present in the effective configuration."
            case let .lockedGroupNotSelector(name):
                "Locked group \(name) is not a select group."
            case let .verificationFailed(reason):
                "Restricted product verification failed: \(reason)"
            }
        }
    }

    /// 大容差（§0.6 实测：该容差下仅按失效切换，健康时留用符合 D15）。
    static let largeTolerance = 65535

    /// 受限分支从原组保留的有效参数（健康检查、负载策略与展示字段；成员来源键一律重建，
    /// filter 由准入精确匹配重建、不保留原值——保留原 filter 会重新引入未核验成员路径）。
    /// strategy 仅在分支仍为 load-balance 时保留（类型转换后为无效字段）。
    static let preservedFieldKeys: [String] = [
        "url", "interval", "timeout", "lazy", "disable-udp", "hidden", "icon",
        "strategy", "idle-timeout", "expected-status",
    ]
    static let loadBalanceOnlyFieldKeys: Set<String> = ["strategy"]

    /// 组成员来源键（受限分支与锁定组重写时移除，不保留可引入未核验成员的路径）。
    static let membershipFieldKeys: Set<String> = [
        "proxies", "use", "filter", "exclude-filter", "exclude-type",
        "include-all", "include-all-proxies", "include-all-providers",
    ]

    /// 按代换名的受限分支（作用域＝L2，含准入集合短指纹）。
    static func restrictedBranchName(original: String, fingerprint: String) -> String {
        "\(original) [L2:\(fingerprint)]"
    }

    /// 按代换名的共享副本（作用域＝L2c，供其他消费者沿用未收窄内容）。
    static func sharedCopyName(original: String, fingerprint: String) -> String {
        "\(original) [L2c:\(fingerprint)]"
    }

    static func inlineProviderName(fingerprint: String) -> String {
        "clashbar-region-lock-\(fingerprint)"
    }

    /// 作用域＋准入集合的短指纹：准入集合变化即换名。
    static func fingerprint(policy: RegionLockPolicyRecord, admission: RegionAdmissionInput) -> String {
        let identity = [
            policy.group, policy.option, policy.country,
            admission.qualifiedIdentities.sorted().joined(separator: ","),
        ].joined(separator: "|")
        return SHA256.hash(data: Data(identity.utf8))
            .prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    static func build(
        yaml: String,
        policy: RegionLockPolicyRecord,
        admission: RegionAdmissionInput,
        catalog: RegionCandidateCatalog,
        manualSelections: [String: String]) throws -> RegionRestrictedConfigResult
    {
        let inputs = try Self.validatedInputs(
            yaml: yaml,
            policy: policy,
            admission: admission,
            catalog: catalog,
            manualSelections: manualSelections)
        let composer = Self.makeComposer(inputs: inputs)
        // C2：锁定组不可判定或选项失效 → 拒绝产物（受保护路径阻断、其余业务照常）。
        let outcome: RestrictionComposer.Outcome = if let lockRejection = inputs.lockRejection {
            .undeterminable([lockRejection])
        } else if let optionMember = inputs.optionMember {
            composer.composeOption(optionMember)
        } else {
            .undeterminable(["锁定选项已不在锁定分组内"])
        }

        var draft = RestrictionDraft(
            root: inputs.originalRoot,
            groupList: inputs.originalRoot["proxy-groups"] as? [[String: Any]] ?? [],
            nodeList: inputs.originalRoot["proxies"] as? [[String: Any]] ?? [])
        draft.applyOutcome(outcome, composer: composer, inputs: inputs)
        draft.rewriteLockedGroup(inputs: inputs)
        if !draft.rejected {
            // C2：拒绝产物只重写锁定组为显式 REJECT，原成员保持原样（其余路径照常）；
            // 成员换名／移除只在成功产物执行（§0.6 免疫对拒绝产物由锁定组单成员＋缓存关闭承载）。
            draft.replaceOriginalMembers(inputs: inputs, composer: composer)
        }
        // D20 收窄发生在引用统一换名之前：收窄并入 renameMap，引用一并改写。
        Self.evaluateGeneralGroups(&draft, inputs: inputs, composer: composer)
        // 收窄在 applyOutcome 之后仍会追加读回／冲突，此处统一并入。
        draft.mergeComposerReport(composer)
        draft.appendBranches(composer: composer)
        draft.applyRenames(originalRoot: inputs.originalRoot)
        // v1.5 件L L2.3b：applyRenames 后全量导出完整名称映射（受限组名 → 原组名）——
        // renameMap（共享副本＋D20 引用改写，键为原组名，反转导出）合并受限分支换名
        // 记录（分支名键：含受限树内部子组与 D20 递归重复合成的去重分支）。
        var nameMapping: [String: String] = [:]
        for (original, kernel) in draft.renameMap {
            nameMapping[kernel] = original
        }
        for (branch, original) in composer.branchClaims {
            nameMapping[branch] = original
        }
        // v1.5 件L 协同修正（次要6）：被压平子组 → 宿主分支条目（D20 手选目标为子组时，
        // 子组整树压平进收窄分支、自身不再独立可解析——回放按此识别「已由宿主分支
        // 承载」，不记误导性跳过日志）。
        let flattenedSubGroups = composer.flattenedSubGroups
        draft.addInlineProvider(composer: composer)
        draft.disableStoreSelected()
        let snifferRewrite = Self.rewriteSniffer(
            root: &draft.root, originalRoot: inputs.originalRoot, lockedGroup: inputs.policy.group)

        let failure = Self.verify(VerificationContext(
            original: inputs.originalRoot,
            product: draft.root,
            renameMap: draft.renameMap,
            catalog: inputs.catalog,
            lockedGroup: inputs.policy.group,
            lockedMembers: draft.rejected ? [] : inputs.lockedMemberNames,
            optionStaticNodeName: inputs.optionStaticNodeName,
            narrowedOriginals: draft.narrowedOriginals,
            branchName: draft.branchName,
            inlineProviderName: composer.inlineProviderName,
            inlinePayloadCount: composer.inlinePayloads.count))
        if let failure {
            throw BuildError.verificationFailed(failure)
        }

        let output = try Yams.dump(object: draft.root, indent: 2, width: 120, allowUnicode: true)
        let note = RegionRestrictionNote(
            lockedGroup: inputs.policy.group,
            lockedOption: inputs.policy.option,
            lockedCountry: inputs.policy.country,
            rejected: draft.rejected,
            rejectReason: draft.rejectReason,
            originalOptions: inputs.memberNames,
            replacements: draft.replacements,
            generalGroups: draft.generalStatuses,
            conflicts: draft.conflicts,
            sniffer: snifferRewrite,
            readback: draft.readback,
            inlineProviderName: composer.inlineProviderName,
            storeSelectedDisabled: true,
            nameMapping: nameMapping,
            flattenedSubGroups: flattenedSubGroups)
        return RegionRestrictedConfigResult(yaml: output, note: note)
    }

    private static func validatedInputs(
        yaml: String,
        policy: RegionLockPolicyRecord,
        admission: RegionAdmissionInput,
        catalog: RegionCandidateCatalog,
        manualSelections: [String: String]) throws -> ValidatedInputs
    {
        guard let originalRoot = RegionProviderContentLoader.parse(yaml) else {
            throw BuildError.unparseable
        }
        guard let lockedInfo = catalog.groups[policy.group] else {
            throw BuildError.lockedGroupMissing(policy.group)
        }
        guard RegionCandidateResolver.normalizedGroupType(lockedInfo.type) == "select" else {
            throw BuildError.lockedGroupNotSelector(policy.group)
        }
        var lockRejection: String?
        var optionMember: RegionMemberRef?
        if !lockedInfo.isDeterminable {
            // C2：含 http 提供者等混合形态——成员集合不可证明，受保护路径走拒绝产物。
            lockRejection = "锁定分组成员不可判定：\(lockedInfo.undeterminableReasons.joined(separator: "；"))"
        } else if let member = lockedInfo.members.first(where: { $0.displayName == policy.option }),
                  Self.isLockableMember(member)
        {
            optionMember = member
        } else {
            lockRejection = "锁定选项「\(policy.option)」已不在锁定分组内"
        }
        var groupEntries: [String: [String: Any]] = [:]
        for entry in originalRoot["proxy-groups"] as? [[String: Any]] ?? [] {
            if let name = entry["name"] as? String { groupEntries[name] = entry }
        }
        let staticNodeNames = Set(
            (originalRoot["proxies"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String })
        return ValidatedInputs(
            policy: policy,
            admission: admission,
            catalog: catalog,
            manualSelections: manualSelections,
            originalRoot: originalRoot,
            lockedInfo: lockedInfo,
            optionMember: optionMember,
            lockRejection: lockRejection,
            fingerprint: Self.fingerprint(policy: policy, admission: admission),
            groupEntries: groupEntries,
            staticNodeNames: staticNodeNames,
            taintedNames: Self.taintedProviderLeafNames(
                catalog: catalog, admission: admission, staticNodeNames: staticNodeNames),
            memberNames: lockedInfo.members.map(\.displayName))
    }

    private static func makeComposer(inputs: ValidatedInputs) -> RestrictionComposer {
        let nodesByIdentity = Dictionary(
            inputs.catalog.nodes.values.flatMap(\.self).map { ($0.identity, $0) },
            uniquingKeysWith: { first, _ in first })
        let providerNames = Set((inputs.originalRoot["proxy-providers"] as? [String: Any] ?? [:]).keys)
        var usedNames = inputs.staticNodeNames
            .union(inputs.groupEntries.keys)
            .union(providerNames)
            .union(inputs.catalog.nodes.keys)
        return RestrictionComposer(
            policy: inputs.policy,
            admission: inputs.admission,
            catalog: inputs.catalog,
            nodesByIdentity: nodesByIdentity,
            groupEntries: inputs.groupEntries,
            manualSelections: inputs.manualSelections,
            fingerprint: inputs.fingerprint,
            taintedNames: inputs.taintedNames,
            usedNames: &usedNames)
    }

    /// 通用组（D20）：有同国合格节点时收窄到准入集合（原组名整组换名、复用受限分支递归）；
    /// 确证无同国节点时默认保留原路径并提醒，空池阻断开启则生成拒绝路径；
    /// 无证据不改写；排除的组不改写。收窄不得触碰 AI 受限分支与 inline 快照提供者。
    private static func evaluateGeneralGroups(
        _ draft: inout RestrictionDraft, inputs: ValidatedInputs, composer: RestrictionComposer)
    {
        guard inputs.policy.alignGeneralExit else { return }
        let targets = Self.ruleTargets(root: inputs.originalRoot)
        let excluded = Set(inputs.policy.generalExcludedGroups)
        for target in targets {
            guard target != inputs.policy.group, !inputs.lockedMemberNames.contains(target),
                  inputs.groupEntries[target] != nil,
                  !draft.generalStatuses.contains(where: { $0.group == target })
            else { continue }
            let manualTarget = inputs.manualSelections[target]
            if excluded.contains(target) {
                draft.generalStatuses.append(.init(
                    group: target,
                    manualTarget: manualTarget,
                    sameCountryPathAvailable: nil,
                    blocked: false,
                    excluded: true,
                    narrowed: false,
                    narrowedBranchName: nil))
                continue
            }
            let domain = manualTarget ?? target
            let availability = Self.availability(
                of: domain,
                catalog: inputs.catalog,
                admission: inputs.admission)
            if availability == true {
                // D20 前半句：收窄到准入集合（手选域时只在该目标内取成员）。
                switch composer.composeGeneralGroup(target: target, domain: domain) {
                case let .built(branchName, _):
                    draft.replaceGeneralGroupWithBranch(original: target, branchName: branchName)
                    draft.generalStatuses.append(.init(
                        group: target,
                        manualTarget: manualTarget,
                        sameCountryPathAvailable: true,
                        blocked: false,
                        excluded: false,
                        narrowed: true,
                        narrowedBranchName: branchName))
                case .empty, .undeterminable:
                    // 收窄落空（叶子不合格或同名歧义等）：保留原路径＋提醒。
                    draft.generalStatuses.append(.init(
                        group: target,
                        manualTarget: manualTarget,
                        sameCountryPathAvailable: true,
                        blocked: false,
                        excluded: false,
                        narrowed: false,
                        narrowedBranchName: nil))
                }
                continue
            }
            let blocked = inputs.policy.generalBlockWhenEmpty && availability == false
            if blocked {
                draft.blockGeneralGroup(target)
            }
            draft.generalStatuses.append(.init(
                group: target,
                manualTarget: manualTarget,
                sameCountryPathAvailable: availability,
                blocked: blocked,
                excluded: false,
                narrowed: false,
                narrowedBranchName: nil))
        }
    }

    // MARK: - Name & member helpers

    private static func isLockableMember(_ member: RegionMemberRef) -> Bool {
        switch member {
        case .node, .group:
            true
        case .builtin, .unresolved:
            false
        }
    }

    private static func uniqueName(_ base: String, used: inout Set<String>) -> String {
        var candidate = base
        var suffix = 2
        while used.contains(candidate) {
            candidate = "\(base)-\(suffix)"
            suffix += 1
        }
        used.insert(candidate)
        return candidate
    }

    /// 同名快照歧义：同名多来源均合格（名字无法唯一绑定身份），或合格提供者节点与
    /// 产物静态节点同名（名字解析歧义）——这些提供者节点不进入快照。
    private static func taintedProviderLeafNames(
        catalog: RegionCandidateCatalog, admission: RegionAdmissionInput, staticNodeNames: Set<String>) -> Set<String>
    {
        var counts: [String: Int] = [:]
        for list in catalog.nodes.values {
            for candidate in list where candidate.provider != nil
                && admission.qualifiedIdentities.contains(candidate.identity)
            {
                counts[candidate.name, default: 0] += 1
            }
        }
        var tainted = Set(counts.filter { $0.value > 1 }.keys)
        for name in counts.keys where staticNodeNames.contains(name) {
            tainted.insert(name)
        }
        return tainted
    }

    /// 其余消费者是否仍引用该名（锁定组自身的成员引用将被丢弃，不计）。
    static func hasNonLockedReferences(
        to name: String, root: [String: Any], lockedGroup: String) -> Bool
    {
        for entry in root["proxy-groups"] as? [[String: Any]] ?? [] {
            guard let groupName = entry["name"] as? String else { continue }
            if groupName == lockedGroup { continue }
            if (entry["proxies"] as? [String])?.contains(name) == true { return true }
            if entry["dialer-proxy"] as? String == name { return true }
        }
        for entry in root["proxies"] as? [[String: Any]] ?? []
            where entry["dialer-proxy"] as? String == name
        {
            return true
        }
        if (root["rules"] as? [String])?.contains(where: { Self.ruleTarget(of: $0) == name }) == true {
            return true
        }
        let subRuleLines = root["sub-rules"] as? [String: [String]] ?? [:]
        for lines in subRuleLines.values
            where lines.contains(where: { Self.ruleTarget(of: $0) == name })
        {
            return true
        }
        if (root["listeners"] as? [[String: Any]])?.contains(where: { $0["proxy"] as? String == name }) == true {
            return true
        }
        return false
    }

    /// 规则尾部选项段（口径同 ProcessSource 的 options 白名单）。
    static let ruleOptionSuffixes: Set<String> = ["no-resolve", "src", "tcp", "udp"]

    static func ruleTarget(of rule: String) -> String? {
        let segments = Self.ruleSegments(of: rule)
        guard let target = segments.last else { return nil }
        let trimmed = target.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// 去除尾部选项段后的规则段列表（TYPE,PAYLOAD,…,TARGET）。
    private static func ruleSegments(of rule: String) -> [String] {
        var segments = rule.components(separatedBy: ",")
        while segments.count > 2,
              let last = segments.last,
              Self.ruleOptionSuffixes.contains(last.trimmingCharacters(in: .whitespaces))
        {
            segments.removeLast()
        }
        return segments
    }

    static func ruleType(of rule: String) -> String {
        guard let separator = rule.firstIndex(of: ",") else { return rule }
        return String(rule[..<separator])
    }

    /// 规则引用换名：改写真实目标段，尾部选项段（no-resolve 等）原样保留
    /// （SUB-RULE 的段是子规则名，不会命中换名表）。
    static func rewrittenRule(_ rule: String, renames: [String: String]) -> String {
        let segments = Self.ruleSegments(of: rule)
        guard let target = segments.last?.trimmingCharacters(in: .whitespaces),
              let renamed = renames[target], !segments.isEmpty
        else { return rule }
        let suffixes = rule.components(separatedBy: ",")
            .dropFirst(segments.count)
            .map { String($0) }
        return (segments.dropLast() + [renamed] + suffixes).joined(separator: ",")
    }

    static func renamedReferenceEntry(
        _ entry: [String: Any], renames: [String: String]) -> [String: Any]
    {
        var next = entry
        if let proxies = next["proxies"] as? [String] {
            next["proxies"] = proxies.map { renames[$0] ?? $0 }
        }
        if let dialer = next["dialer-proxy"] as? String, let renamed = renames[dialer] {
            next["dialer-proxy"] = renamed
        }
        return next
    }

    // MARK: - General group evaluation (D20)

    private enum Availability {
        case exists
        case noneFound
        case unknown
    }

    /// 规则目标（含子规则内部递归），按首次出现顺序。
    private static func ruleTargets(root: [String: Any]) -> [String] {
        var targets: [String] = []
        let subRules = root["sub-rules"] as? [String: [String]]
        func walk(_ lines: [String], visited: Set<String>) {
            for line in lines {
                guard let target = Self.ruleTarget(of: line) else { continue }
                if Self.ruleType(of: line) == "SUB-RULE" {
                    if !visited.contains(target), let lines = subRules?[target] {
                        walk(lines, visited: visited.union([target]))
                    }
                    continue
                }
                if !targets.contains(target) { targets.append(target) }
            }
        }
        walk(root["rules"] as? [String] ?? [], visited: [])
        return targets
    }

    private static func availability(
        of domain: String, catalog: RegionCandidateCatalog, admission: RegionAdmissionInput) -> Bool?
    {
        guard admission.hasEvidence else { return nil }
        switch self.reachability(of: domain, catalog: catalog, admission: admission, visited: []) {
        case .exists:
            return true
        case .noneFound:
            return false
        case .unknown:
            return nil
        }
    }

    /// 同国可达判定：域内存在任一合格节点为 exists；全展开无合格为 noneFound；
    /// 域内含不可判定分支（无法证明成员集合）为 unknown（不据此阻断）。
    private static func reachability(
        of name: String,
        catalog: RegionCandidateCatalog,
        admission: RegionAdmissionInput,
        visited: Set<String>) -> Availability
    {
        if let candidates = catalog.nodes[name] {
            if candidates.contains(where: { admission.qualifiedIdentities.contains($0.identity) }) {
                return .exists
            }
            return .noneFound
        }
        guard let info = catalog.groups[name] else { return .unknown }
        guard !visited.contains(name) else { return .noneFound }
        var nextVisited = visited
        nextVisited.insert(name)
        guard info.isDeterminable else { return .unknown }
        var sawQualified = false
        var sawUnknown = false
        var sawNode = false
        for member in info.members {
            switch member {
            case let .node(_, identity):
                sawNode = true
                if admission.qualifiedIdentities.contains(identity) { sawQualified = true }
            case let .group(subName):
                switch Self.reachability(
                    of: subName, catalog: catalog, admission: admission, visited: nextVisited)
                {
                case .exists:
                    sawQualified = true
                case .unknown:
                    sawUnknown = true
                case .noneFound:
                    break
                }
            case .builtin, .unresolved:
                sawUnknown = true
            }
        }
        if sawQualified { return .exists }
        if sawUnknown { return .unknown }
        if sawNode || !info.members.isEmpty { return .noneFound }
        return .noneFound
    }

    // MARK: - D21 sniffer rewrite

    @discardableResult
    private static func rewriteSniffer(
        root: inout [String: Any], originalRoot: [String: Any], lockedGroup: String) -> RegionRestrictionNote
        .SnifferRewrite
    {
        guard let sniffer = originalRoot["sniffer"] as? [String: Any],
              sniffer["enable"] as? Bool == true
        else {
            return .init(
                performed: false,
                skippedReason: "嗅探未开启，跳过 AI 引用移除",
                removedReferences: [],
                unresolvableRemaining: [])
        }
        let aiRulesets = Self.aiRulesetNames(root: originalRoot, lockedGroup: lockedGroup)
        let skipDomain = (sniffer["skip-domain"] as? [Any])?.compactMap { $0 as? String } ?? []
        let removed = skipDomain.filter { aiRulesets.contains(Self.normalizedRuleSetReference($0)) }
        let remaining = skipDomain.filter { !aiRulesets.contains(Self.normalizedRuleSetReference($0)) }
        let ruleProviderNames = Set((originalRoot["rule-providers"] as? [String: Any] ?? [:]).keys)
        let unresolvable = remaining.filter {
            $0.hasPrefix(Self.ruleSetReferencePrefix)
                && !ruleProviderNames.contains(Self.normalizedRuleSetReference($0))
        }
        if !removed.isEmpty {
            var nextSniffer = sniffer
            nextSniffer["skip-domain"] = remaining
            root["sniffer"] = nextSniffer
        }
        return .init(
            performed: true,
            skippedReason: nil,
            removedReferences: removed,
            unresolvableRemaining: unresolvable)
    }

    private static let ruleSetReferencePrefix = "rule-set:"

    private static func normalizedRuleSetReference(_ entry: String) -> String {
        entry.hasPrefix(self.ruleSetReferencePrefix)
            ? String(entry.dropFirst(self.ruleSetReferencePrefix.count))
            : entry
    }

    /// AI 规则集：目标（直接或经子规则链）为锁定组的规则行内引用的 RULE-SET 名。
    private static func aiRulesetNames(root: [String: Any], lockedGroup: String) -> Set<String> {
        let scanner = try? NSRegularExpression(pattern: "RULE-SET,([^,\\s\\)\\(]+)")
        let subRules = root["sub-rules"] as? [String: [String]]
        var names: Set<String> = []
        func walk(_ lines: [String], visited: Set<String>) {
            for line in lines {
                guard let target = Self.ruleTarget(of: line) else { continue }
                if Self.ruleType(of: line) == "SUB-RULE" {
                    if !visited.contains(target), let lines = subRules?[target] {
                        walk(lines, visited: visited.union([target]))
                    }
                    continue
                }
                guard target == lockedGroup, let scanner else { continue }
                for match in scanner.matches(in: line, range: NSRange(line.startIndex..., in: line)) {
                    if match.numberOfRanges > 1, let found = Range(match.range(at: 1), in: line) {
                        names.insert(String(line[found]))
                    }
                }
            }
        }
        walk(root["rules"] as? [String] ?? [], visited: [])
        return names
    }

    // MARK: - Verification

    /// 核对输入快照：改写前后逐段语义比对，不能保真即拒绝变更。
    private struct VerificationContext {
        let original: [String: Any]
        let product: [String: Any]
        let renameMap: [String: String]
        let catalog: RegionCandidateCatalog
        let lockedGroup: String
        let lockedMembers: Set<String>
        /// I2：锁定选项自身的静态节点名（内容冻结＋缓存关闭，豁免可解析性检查）。
        let optionStaticNodeName: String?
        /// D20：整组换名走原名的通用组。
        let narrowedOriginals: Set<String>
        let branchName: String?
        let inlineProviderName: String
        let inlinePayloadCount: Int
    }

    private static func verify(_ context: VerificationContext) -> String? {
        if let failure = verifyNonTargetSections(context) { return failure }
        if let failure = Self.verifyStoreSelected(context) { return failure }
        if let failure = Self.verifyRulesAndListeners(context) { return failure }
        if let failure = Self.verifyStaticNodes(context) { return failure }
        if let failure = Self.verifyProviders(context) { return failure }
        if let failure = Self.verifyGroupReferences(context) { return failure }
        return Self.verifyLockedShape(context)
    }

    /// C1：受限产物必须关闭选择缓存（§0.6 实测免疫手段），其余 profile 字段原样保留。
    private static func verifyStoreSelected(_ context: VerificationContext) -> String? {
        guard let profile = context.product["profile"] as? [String: Any],
              profile["store-selected"] as? Bool == false
        else {
            return "受限产物未关闭选择缓存（profile.store-selected 应为 false）"
        }
        let originalProfile = context.original["profile"] as? [String: Any] ?? [:]
        for (key, value) in originalProfile where key != "store-selected" {
            guard Self.semanticEqual(profile[key], value) else {
                return "profile 字段「\(key)」被改写"
            }
        }
        return nil
    }

    /// 非目标段（锚点合并展开后的语义等价；profile 的 store-selected 为有意变更，
    /// 由 verifyStoreSelected 单独断言）。
    private static func verifyNonTargetSections(_ context: VerificationContext) -> String? {
        let targetKeys: Set = [
            "proxy-groups", "proxy-providers", "proxies", "rules", "sub-rules", "listeners", "sniffer",
            "profile",
        ]
        for key in context.original.keys where !targetKeys.contains(key) {
            guard Self.semanticEqual(context.original[key], context.product[key]) else {
                return "非目标段「\(key)」语义改变"
            }
        }
        for key in context.product.keys where !targetKeys.contains(key) {
            guard context.original.keys.contains(key) else {
                return "产物新增了非目标段「\(key)」"
            }
        }
        return nil
    }

    /// 规则／子规则／监听：目标段经换名映射后逐一相等（优先级不变）。
    private static func verifyRulesAndListeners(_ context: VerificationContext) -> String? {
        let mappedRules = (context.original["rules"] as? [String] ?? []).map {
            Self.rewrittenRule($0, renames: context.renameMap)
        }
        guard mappedRules == context.product["rules"] as? [String] ?? [] else {
            return "规则段与换名映射不一致"
        }
        if let subRules = context.original["sub-rules"] as? [String: [String]] {
            let mapped = subRules.mapValues {
                $0.map { Self.rewrittenRule($0, renames: context.renameMap) }
            }
            guard Self.semanticEqual(mapped, context.product["sub-rules"]) else {
                return "子规则段与换名映射不一致"
            }
        }
        if let listeners = context.original["listeners"] as? [[String: Any]] {
            let mapped = listeners.map { entry -> [String: Any] in
                var next = entry
                if let proxy = next["proxy"] as? String, let renamed = context.renameMap[proxy] {
                    next["proxy"] = renamed
                }
                return next
            }
            guard Self.semanticEqual(mapped, context.product["listeners"]) else {
                return "监听段与换名映射不一致"
            }
        }
        return nil
    }

    /// 静态节点：逐个保留原内容（可换名）或整体移除（移除后不得仍被引用）。
    private static func verifyStaticNodes(_ context: VerificationContext) -> String? {
        let productNodes = Self.staticNodeIndex(context.product)
        for entry in context.original["proxies"] as? [[String: Any]] ?? [] {
            guard let name = entry["name"] as? String else { continue }
            let productKey = context.renameMap[name] ?? name
            if let kept = productNodes[productKey] {
                var expected = entry
                if productKey != name { expected["name"] = productKey }
                // M7：改名静态节点的拨号依赖同步映射，避免核对误报。
                if let dialer = expected["dialer-proxy"] as? String,
                   let renamed = context.renameMap[dialer]
                {
                    expected["dialer-proxy"] = renamed
                }
                guard Self.semanticEqual(expected, kept) else {
                    return "静态节点「\(name)」内容被改写"
                }
            } else {
                guard Self.references(to: name, in: context.product).isEmpty else {
                    return "已移除节点「\(name)」仍被引用"
                }
            }
        }
        return nil
    }

    /// 提供者：原提供者逐项不变；inline 快照为新增且与既有名字不冲突。
    private static func verifyProviders(_ context: VerificationContext) -> String? {
        let originalProviders = context.original["proxy-providers"] as? [String: [String: Any]] ?? [:]
        let productProviders = context.product["proxy-providers"] as? [String: [String: Any]] ?? [:]
        for (name, def) in originalProviders {
            guard let kept = productProviders[name], Self.semanticEqual(def, kept) else {
                return "原提供者「\(name)」被改写"
            }
        }
        guard context.inlinePayloadCount > 0 else { return nil }
        guard let inline = productProviders[context.inlineProviderName],
              (inline["payload"] as? [[String: Any]])?.count == context.inlinePayloadCount
        else {
            return "inline 快照提供者缺失"
        }
        let productGroupNames = Self.productGroupNames(context.product)
        let payload = inline["payload"] as? [[String: Any]] ?? []
        var seen: Set<String> = []
        let staticNames = Set(Self.staticNodeIndex(context.product).keys)
        for entry in payload {
            guard let name = entry["name"] as? String else { return "快照节点缺少 name" }
            guard seen.insert(name).inserted else { return "快照节点重名「\(name)」" }
            guard !staticNames.contains(name), !productGroupNames.contains(name) else {
                return "快照节点「\(name)」与静态节点或组重名"
            }
        }
        return nil
    }

    /// 组：无重名、成员与拨号依赖可解析（合成改动的条目）、锁定组原成员名不再可解析（缓存注入免疫）。
    /// 原样保留的原始条目不背书原始输入自身的可解析性（那是内核校验的职责）；被移除名的
    /// 引用必然伴随条目改写，未改写的条目不会因此悬空。
    private static func verifyGroupReferences(_ context: VerificationContext) -> String? {
        let productGroups = context.product["proxy-groups"] as? [[String: Any]] ?? []
        var groupNames: Set<String> = []
        for entry in productGroups {
            guard let name = entry["name"] as? String else { return "组条目缺少 name" }
            guard groupNames.insert(name).inserted else { return "组重名「\(name)」" }
        }
        let originalGroups = Dictionary(
            (context.original["proxy-groups"] as? [[String: Any]] ?? []).compactMap { entry -> (
                String,
                [String: Any])? in
                guard let name = entry["name"] as? String else { return nil }
                return (name, entry)
            }, uniquingKeysWith: { first, _ in first })
        let staticNames = Set(Self.staticNodeIndex(context.product).keys)
        let providerNames = Set((context.product["proxy-providers"] as? [String: [String: Any]] ?? [:]).keys)
        let builtinNames = RegionCandidateResolver.builtinPolicyNames
        for entry in productGroups {
            let entryName = entry["name"] as? String ?? ""
            if let original = originalGroups[entryName], Self.semanticEqual(entry, original) {
                continue
            }
            for member in entry["proxies"] as? [String] ?? [] {
                guard groupNames.contains(member) || staticNames.contains(member) || builtinNames.contains(member)
                else {
                    return "组「\(entryName)」成员「\(member)」不可解析"
                }
            }
            for provider in entry["use"] as? [String] ?? [] {
                guard providerNames.contains(provider) else {
                    return "组「\(entryName)」引用不存在的提供者「\(provider)」"
                }
            }
            if let dialer = entry["dialer-proxy"] as? String {
                guard groupNames.contains(dialer) || staticNames.contains(dialer) || builtinNames.contains(dialer)
                else {
                    return "组「\(entryName)」拨号依赖「\(dialer)」不可解析"
                }
            }
        }
        let originalNodes = Self.staticNodeIndex(context.original)
        for entry in Self.staticNodeIndex(context.product).values {
            guard let dialer = entry["dialer-proxy"] as? String else { continue }
            if let name = entry["name"] as? String, let original = originalNodes[name],
               Self.semanticEqual(entry, original)
            {
                continue
            }
            guard groupNames.contains(dialer) || staticNames.contains(dialer) || builtinNames.contains(dialer) else {
                let entryName = entry["name"] as? String ?? ""
                return "节点「\(entryName)」拨号依赖「\(dialer)」不可解析"
            }
        }
        // I2：锁定选项自身的静态节点名豁免（产物内内容冻结且缓存已关闭）。
        // I3：提供者内节点名经保留提供者仍可解析——注入由 store-selected=false 封住
        // （verifyStoreSelected 已独立断言），组名与静态节点名维持硬检查。
        let providerNodeNames = Set(context.catalog.nodes.keys)
        for name in context.lockedMembers.union(context.narrowedOriginals)
            where name != context.optionStaticNodeName
        {
            if groupNames.contains(name) || staticNames.contains(name) || providerNames.contains(name) {
                return "原成员名「\(name)」仍可被缓存解析"
            }
            if providerNodeNames.contains(name) { continue }
        }
        return nil
    }

    /// 锁定组与受限分支形态：成员恰为预期（读回核对的配置侧前提）。
    private static func verifyLockedShape(_ context: VerificationContext) -> String? {
        let productGroups = context.product["proxy-groups"] as? [[String: Any]] ?? []
        guard let lockedEntry = productGroups.first(where: { $0["name"] as? String == context.lockedGroup }) else {
            return "锁定组缺失"
        }
        guard (lockedEntry["proxies"] as? [String]) == [context.branchName ?? "REJECT"] else {
            return "锁定组成员与预期不符"
        }
        if let branchName = context.branchName {
            guard Self.productGroupNames(context.product).contains(branchName) else {
                return "受限分支缺失"
            }
        }
        return nil
    }

    private static func staticNodeIndex(_ root: [String: Any]) -> [String: [String: Any]] {
        var map: [String: [String: Any]] = [:]
        for entry in root["proxies"] as? [[String: Any]] ?? [] {
            if let name = entry["name"] as? String { map[name] = entry }
        }
        return map
    }

    private static func productGroupNames(_ root: [String: Any]) -> Set<String> {
        Set((root["proxy-groups"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String })
    }

    private static func references(to name: String, in product: [String: Any]) -> [String] {
        var found: [String] = []
        for entry in product["proxy-groups"] as? [[String: Any]] ?? []
            where (entry["proxies"] as? [String])?.contains(name) == true
        {
            found.append("组「\(entry["name"] ?? "")」")
        }
        if (product["rules"] as? [String])?.contains(where: { Self.ruleTarget(of: $0) == name }) == true {
            found.append("规则")
        }
        return found
    }

    static func semanticEqual(_ left: Any?, _ right: Any?) -> Bool {
        switch (left, right) {
        case (nil, nil):
            true
        case let (left as [String: Any], right as [String: Any]):
            left.count == right.count
                && left.keys.allSatisfy { Self.semanticEqual(left[$0], right[$0]) }
        case let (left as [Any], right as [Any]):
            left.count == right.count
                && zip(left, right).allSatisfy { Self.semanticEqual($0, $1) }
        case let (left as String, right as String):
            left == right
        case let (left as Bool, right as Bool):
            left == right
        case let (left as Int, right as Int):
            left == right
        case let (left as Double, right as Double):
            left == right
        default:
            false
        }
    }
}

/// 输入校验与派生索引（builder 与草稿共用）。
private struct ValidatedInputs {
    let policy: RegionLockPolicyRecord
    let admission: RegionAdmissionInput
    let catalog: RegionCandidateCatalog
    let manualSelections: [String: String]
    let originalRoot: [String: Any]
    let lockedInfo: RegionGroupResolution
    let optionMember: RegionMemberRef?
    /// C2：锁定组不可判定或选项失效的拒绝原因（nil＝正常合成受限分支）。
    let lockRejection: String?
    let fingerprint: String
    let groupEntries: [String: [String: Any]]
    let staticNodeNames: Set<String>
    let taintedNames: Set<String>
    let memberNames: [String]
    var lockedMemberNames: Set<String> { Set(self.memberNames) }

    /// I2：锁定选项本身是静态节点时的名字（产物内内容冻结＋缓存已关闭，豁免可解析性检查）。
    var optionStaticNodeName: String? {
        guard case let .node(name, _) = self.optionMember,
              (self.catalog.nodes[name] ?? []).contains(where: { $0.provider == nil })
        else { return nil }
        return name
    }
}

// MARK: - Restriction draft

/// 合成过程的可变中间态：各阶段值传递派生，只改本阶段负责的字段。
private struct RestrictionDraft {
    var root: [String: Any]
    var groupList: [[String: Any]]
    var nodeList: [[String: Any]]
    var renameMap: [String: String] = [:]
    var replacements: [RegionRestrictionNote.Replacement] = []
    var readback: [RegionRestrictionNote.ReadbackExpectation] = []
    var conflicts: [RegionRestrictionNote.ManualConflict] = []
    var generalStatuses: [RegionRestrictionNote.GeneralGroupStatus] = []
    /// D20：被收窄换名走原名的通用组（核对时不得仍可解析）。
    var narrowedOriginals: Set<String> = []
    var rejected = false
    var rejectReason: String?
    var branchName: String?

    /// 受限分支结果落到草稿（含锁定组手选与拟锁目标矛盾的冲突报告）。
    /// 读回／冲突不在此时整体拷贝：D20 收窄在之后仍会向 composer 追加（见 mergeComposerReport）。
    mutating func applyOutcome(
        _ outcome: RestrictionComposer.Outcome, composer: RestrictionComposer, inputs: ValidatedInputs)
    {
        switch outcome {
        case let .built(name, reasons):
            self.branchName = name
            self.replacements.append(.init(
                kind: "restricted",
                originalGroup: inputs.policy.option,
                branchName: name,
                admittedCount: composer.admittedIdentities.count,
                reasons: reasons))
        case let .undeterminable(reasons):
            self.rejected = true
            self.rejectReason = "锁定地区分支不可判定：\(reasons.joined(separator: "；"))"
        case let .empty(reasons):
            self.rejected = true
            let detail = reasons.isEmpty ? "" : "（\(reasons.joined(separator: "；"))）"
            self.rejectReason = inputs.admission.hasEvidence
                ? "锁定地区「\(inputs.policy.option)」无合格准入节点\(detail)"
                : "尚无准入记录（首次启用／冷启动），受保护路径先显式拒绝\(detail)"
        }
        if let manualTarget = inputs.manualSelections[inputs.policy.group],
           manualTarget != inputs.policy.option
        {
            self.conflicts.append(.init(
                group: inputs.policy.group,
                manualTarget: manualTarget,
                lockedTarget: inputs.policy.option,
                reason: "lockedOptionMismatch"))
        }
    }

    /// 锁定组只暴露受限分支（或显式 REJECT），default-selected 只作启动偏好。
    mutating func rewriteLockedGroup(inputs: ValidatedInputs) {
        let lockedGroup = inputs.policy.group
        self.groupList = self.groupList.map { entry -> [String: Any] in
            guard entry["name"] as? String == lockedGroup else { return entry }
            var next = entry
            for key in RegionRestrictedConfigBuilder.membershipFieldKeys {
                next.removeValue(forKey: key)
            }
            if let branchName {
                next["proxies"] = [branchName]
                next["default-selected"] = branchName
            } else {
                next["proxies"] = ["REJECT"]
                next.removeValue(forKey: "default-selected")
            }
            return next
        }
        self.readback.append(.init(
            group: lockedGroup,
            expectedAll: [self.branchName ?? "REJECT"],
            expectedNow: self.branchName ?? "REJECT"))
    }

    /// 锁定组原成员（含锁定选项原名）：有其余消费者的按代换名复制，否则移除；
    /// 原名在产物中不再可解析（§0.6 重启选择缓存注入免疫）。
    mutating func replaceOriginalMembers(inputs: ValidatedInputs, composer: RestrictionComposer) {
        let policy = inputs.policy
        let siblingNames = (inputs.memberNames.filter { $0 != policy.option }
            + (inputs.groupEntries[policy.option] != nil ? [policy.option] : []))
            .filter { !RegionCandidateResolver.builtinPolicyNames.contains($0) }
        for name in siblingNames where self.renameMap[name] == nil {
            // I3：名字经保留提供者仍可解析（L 直接 use／include-all* 的叶子）——不换名、
            // 不移除（提供者内容不动，且该名常为准入成员），注入由关闭选择缓存封住。
            let providerResolvable = (inputs.catalog.nodes[name] ?? []).contains { $0.provider != nil }
            if providerResolvable {
                self.replacements.append(.init(
                    kind: "resolvableViaProvider",
                    originalGroup: name,
                    branchName: nil,
                    admittedCount: 0,
                    reasons: ["经保留提供者仍可解析；注入由关闭选择缓存封住"]))
                continue
            }
            let hasConsumers = RegionRestrictedConfigBuilder.hasNonLockedReferences(
                to: name, root: inputs.originalRoot, lockedGroup: policy.group)
            if hasConsumers {
                let copyName = composer.claimSharedCopyName(original: name)
                self.renameMap[name] = copyName
                if let entry = inputs.groupEntries[name] {
                    var copy = entry
                    copy["name"] = copyName
                    self.groupList.removeAll { $0["name"] as? String == name }
                    self.groupList.append(copy)
                } else if let index = self.nodeList.firstIndex(where: { $0["name"] as? String == name }) {
                    var copy = self.nodeList[index]
                    copy["name"] = copyName
                    self.nodeList.remove(at: index)
                    self.nodeList.append(copy)
                } else {
                    continue
                }
                self.replacements.append(.init(
                    kind: "sharedCopy",
                    originalGroup: name,
                    branchName: copyName,
                    admittedCount: 0,
                    reasons: []))
            } else {
                if inputs.groupEntries[name] != nil {
                    self.groupList.removeAll { $0["name"] as? String == name }
                } else {
                    self.nodeList.removeAll { $0["name"] as? String == name }
                }
                self.replacements.append(.init(
                    kind: "removed",
                    originalGroup: name,
                    branchName: nil,
                    admittedCount: 0,
                    reasons: []))
            }
        }
    }

    mutating func appendBranches(composer: RestrictionComposer) {
        self.groupList.append(contentsOf: composer.branchEntries)
    }

    /// 合成器累计的读回期望与冲突报告并入草稿（applyOutcome 不再整体拷贝，
    /// 以容纳 D20 收窄在其后追加的条目）。
    mutating func mergeComposerReport(_ composer: RestrictionComposer) {
        self.readback.insert(contentsOf: composer.readback, at: 0)
        self.conflicts.insert(contentsOf: composer.conflicts, at: 0)
    }

    /// 引用换名：组、节点（dialer-proxy）、规则、子规则与监听的引用统一映射。
    mutating func applyRenames(originalRoot: [String: Any]) {
        self.root["proxy-groups"] = self.groupList
        self.root["proxies"] = self.nodeList
        guard !self.renameMap.isEmpty else { return }
        self.root["rules"] = (originalRoot["rules"] as? [String] ?? []).map {
            RegionRestrictedConfigBuilder.rewrittenRule($0, renames: self.renameMap)
        }
        if var subRules = originalRoot["sub-rules"] as? [String: [String]] {
            for (name, lines) in subRules {
                subRules[name] = lines.map {
                    RegionRestrictedConfigBuilder.rewrittenRule($0, renames: self.renameMap)
                }
            }
            self.root["sub-rules"] = subRules
        }
        if let listeners = originalRoot["listeners"] as? [[String: Any]] {
            self.root["listeners"] = listeners.map { entry in
                var next = entry
                if let proxy = next["proxy"] as? String, let renamed = self.renameMap[proxy] {
                    next["proxy"] = renamed
                }
                return next
            }
        }
        self.root["proxy-groups"] = (self.root["proxy-groups"] as? [[String: Any]] ?? []).map {
            RegionRestrictedConfigBuilder.renamedReferenceEntry($0, renames: self.renameMap)
        }
        self.root["proxies"] = (self.root["proxies"] as? [[String: Any]] ?? []).map {
            RegionRestrictedConfigBuilder.renamedReferenceEntry($0, renames: self.renameMap)
        }
    }

    /// 新增 inline 快照提供者（payload 为平铺节点列表）；原提供者不动。
    mutating func addInlineProvider(composer: RestrictionComposer) {
        guard !composer.inlinePayloads.isEmpty else { return }
        var providers = self.root["proxy-providers"] as? [String: [String: Any]] ?? [:]
        providers[composer.inlineProviderName] = [
            "type": "inline",
            "payload": composer.inlinePayloads,
        ]
        self.root["proxy-providers"] = providers
    }

    /// 空池阻断：通用组改为单成员 REJECT（生成拒绝路径，不另选）。
    /// 作用于 groupList（引用统一换名之前的权威列表，随后由 applyRenames 落回 root）。
    mutating func blockGeneralGroup(_ target: String) {
        self.groupList = self.groupList.map { entry in
            guard entry["name"] as? String == target else { return entry }
            var next = entry
            for key in RegionRestrictedConfigBuilder.membershipFieldKeys {
                next.removeValue(forKey: key)
            }
            next["type"] = "select"
            next["proxies"] = ["REJECT"]
            next.removeValue(forKey: "default-selected")
            return next
        }
        self.readback.append(.init(group: target, expectedAll: ["REJECT"], expectedNow: "REJECT"))
    }

    /// D20 收窄落地：原组名整组换名（组条目移除、引用并入统一改写），原名不再可解析。
    mutating func replaceGeneralGroupWithBranch(original: String, branchName: String) {
        self.groupList.removeAll { $0["name"] as? String == original }
        self.renameMap[original] = branchName
        self.narrowedOriginals.insert(original)
    }

    /// C1：受限产物一律关闭选择缓存（§0.6 实测免疫手段），其他 profile 字段原样保留。
    mutating func disableStoreSelected() {
        var profile = self.root["profile"] as? [String: Any] ?? [:]
        profile["store-selected"] = false
        self.root["profile"] = profile
    }
}

// MARK: - Restriction composer

/// 受限分支计算器：按锁定选项递归求「原成员集合 ∩ 准入集合」，静态合格节点经显式名引用，
/// 提供者合格节点进 inline 快照；不可判定与被剔除原因累积供映射说明。
private final class RestrictionComposer {
    enum Outcome {
        case undeterminable([String])
        case empty([String])
        case built(name: String, reasons: [String])
    }

    private let policy: RegionLockPolicyRecord
    private let admission: RegionAdmissionInput
    private let catalog: RegionCandidateCatalog
    private let nodesByIdentity: [String: RegionNodeCandidate]
    private let groupEntries: [String: [String: Any]]
    private let manualSelections: [String: String]
    private let fingerprint: String
    private let taintedNames: Set<String>
    private var usedNames: Set<String>

    private(set) var branchEntries: [[String: Any]] = []
    private(set) var inlinePayloads: [[String: Any]] = []
    private(set) var admittedIdentities: Set<String> = []
    private(set) var readback: [RegionRestrictionNote.ReadbackExpectation] = []
    private(set) var conflicts: [RegionRestrictionNote.ManualConflict] = []
    /// v1.5 件L L2.3b：受限分支换名记录（最终分支名 → 原组名，含受限树内部换名子组、
    /// 节点选项分支与 D20 收窄分支）。以分支名为键（唯一）：同名原组被锁定选项与
    /// D20 递归同时受限引用时每个分支名都在列，不互相覆盖。
    private(set) var branchClaims: [String: String] = [:]
    /// v1.5 件L 协同修正（次要6）：被压平子组 → 宿主分支（D20「手选目标为子组」时，
    /// 该子组整树压平进收窄分支、自身不再独立可解析——子组的账本记录已由宿主分支承载）。
    private(set) var flattenedSubGroups: [String: String] = [:]
    let inlineProviderName: String

    init(
        policy: RegionLockPolicyRecord,
        admission: RegionAdmissionInput,
        catalog: RegionCandidateCatalog,
        nodesByIdentity: [String: RegionNodeCandidate],
        groupEntries: [String: [String: Any]],
        manualSelections: [String: String],
        fingerprint: String,
        taintedNames: Set<String>,
        usedNames: inout Set<String>)
    {
        self.policy = policy
        self.admission = admission
        self.catalog = catalog
        self.nodesByIdentity = nodesByIdentity
        self.groupEntries = groupEntries
        self.manualSelections = manualSelections
        self.fingerprint = fingerprint
        self.taintedNames = taintedNames
        self.usedNames = usedNames
        self.inlineProviderName = Self.claim(
            RegionRestrictedConfigBuilder.inlineProviderName(fingerprint: fingerprint), used: &usedNames)
    }

    private static func claim(_ base: String, used: inout Set<String>) -> String {
        var candidate = base
        var suffix = 2
        while used.contains(candidate) {
            candidate = "\(base)-\(suffix)"
            suffix += 1
        }
        used.insert(candidate)
        return candidate
    }

    // MARK: Option entry

    func composeOption(_ member: RegionMemberRef) -> Outcome {
        switch member {
        case let .group(name):
            self.composeGroup(name)
        case let .node(name, identity):
            self.composeNodeOption(name: name, identity: identity)
        case .builtin, .unresolved:
            .undeterminable(["锁定选项不可用"])
        }
    }

    /// 锁定选项本身是节点（用户锁到具体节点）：静态节点显式引用，提供者节点走快照。
    private func composeNodeOption(name: String, identity: String) -> Outcome {
        guard let candidate = self.nodesByIdentity[identity],
              self.admission.qualifiedIdentities.contains(identity)
        else { return .empty([]) }
        let branchName = self.claimBranchName(original: name)
        var entry: [String: Any] = [
            "name": branchName,
            "type": "select",
            "empty-fallback": "REJECT",
        ]
        if candidate.provider == nil {
            entry["proxies"] = [name]
        } else if self.taintedNames.contains(name) {
            return .empty(["同名快照歧义，剔除「\(name)」"])
        } else {
            entry["use"] = [self.inlineProviderName]
            entry["filter"] = Self.exactMatchPattern([name])
            self.registerInlinePayload(candidate)
        }
        self.branchEntries.append(entry)
        let expectedAll = (entry["proxies"] as? [String]) ?? [name]
        self.readback.append(.init(group: branchName, expectedAll: expectedAll, expectedNow: expectedAll.first))
        return .built(name: branchName, reasons: [])
    }

    // MARK: Group recursion

    /// 分支成员清单（子分支、静态叶子、提供者叶子；合成过程中的值分组，避免参数散传）。
    private struct BranchMembers {
        var subBranchNames: [String] = []
        var staticLeafNames: [String] = []
        var providerLeafNames: [String] = []

        var isEmpty: Bool {
            self.subBranchNames.isEmpty && self.staticLeafNames.isEmpty && self.providerLeafNames.isEmpty
        }

        var expectedAll: [String] {
            self.subBranchNames + self.staticLeafNames + self.providerLeafNames
        }
    }

    /// 通用出口收窄入口（D20）：domain 为组 → 沿该子树递归（分支形态沿用被替换的原组）；
    /// domain 为叶子 → 恰有一个合格候选时收窄为单成员分支，歧义或无合格则落空（保留原路径）。
    /// 协同修正（次要6）：手选目标为子组（domain ≠ target）时该子组整树压平进收窄分支，
    /// 记「被压平子组 → 宿主分支」供映射导出。
    func composeGeneralGroup(target: String, domain: String) -> Outcome {
        if self.catalog.groups[domain] != nil {
            let outcome = self.composeGroup(domain, branchOriginal: target)
            if case let .built(branchName, _) = outcome, domain != target {
                self.flattenedSubGroups[domain] = branchName
            }
            return outcome
        }
        let candidates = self.catalog.nodes[domain] ?? []
        let qualified = candidates.filter { self.admission.qualifiedIdentities.contains($0.identity) }
        guard qualified.count == 1, let candidate = qualified.first else {
            return .empty(candidates.count > 1 ? ["「\(domain)」同名候选歧义，收窄落空"] : [])
        }
        if candidate.provider != nil { self.registerInlinePayload(candidate) }
        let branchName = self.claimBranchName(original: target)
        var members = BranchMembers()
        if candidate.provider == nil {
            members.staticLeafNames = [domain]
        } else {
            members.providerLeafNames = [domain]
        }
        let entry = self.makeBranchEntry(
            branchName: branchName,
            typeSourceName: target,
            members: members,
            preservedManualTarget: nil)
        self.branchEntries.append(entry)
        self.readback.append(.init(
            group: branchName,
            expectedAll: [domain],
            expectedNow: (entry["type"] as? String) == "select" ? domain : nil))
        return .built(name: branchName, reasons: [])
    }

    private func composeGroup(_ name: String, branchOriginal: String? = nil) -> Outcome {
        guard let info = self.catalog.groups[name] else {
            return .undeterminable(["组「\(name)」不在候选目录"])
        }
        guard info.isDeterminable else {
            return .undeterminable(info.undeterminableReasons)
        }
        var members = BranchMembers()
        var subBranchOriginals: [String] = []
        var reasons: [String] = []

        for member in info.members {
            switch member {
            case let .node(nodeName, identity):
                self.admitLeaf(nodeName: nodeName, identity: identity, members: &members, reasons: &reasons)
            case let .group(subName):
                switch self.composeGroup(subName) {
                case let .undeterminable(memberReasons):
                    reasons.append("子组「\(subName)」不可判定，已剔除：\(memberReasons.joined(separator: "；"))")
                case .empty:
                    break
                case let .built(branchName, _):
                    members.subBranchNames.append(branchName)
                    subBranchOriginals.append(subName)
                }
            case let .builtin(builtinName):
                reasons.append("剔除内置策略：\(builtinName)")
            case let .unresolved(nodeName, memberReason):
                reasons.append("剔除未解析成员：\(nodeName)（\(memberReason)）")
            }
        }

        if members.isEmpty {
            return .empty(reasons)
        }

        // I4：该组已有手选且目标保留在受限分支内 → 手选作分支启动偏好（成员仍为全部合格，不设 fixed）；
        // 目标被剔除 → 冲突只报告不阻断。
        var preservedManualTarget: String?
        if let manualTarget = self.manualSelections[name] {
            if let index = subBranchOriginals.firstIndex(of: manualTarget) {
                preservedManualTarget = members.subBranchNames[index]
            } else if members.staticLeafNames.contains(manualTarget) || members.providerLeafNames
                .contains(manualTarget)
            {
                preservedManualTarget = manualTarget
            } else {
                self.conflicts.append(.init(
                    group: name,
                    manualTarget: manualTarget,
                    lockedTarget: self.policy.option,
                    reason: "targetRemovedByRestriction"))
            }
        }

        let branchName = self.claimBranchName(original: branchOriginal ?? name)
        let entry = self.makeBranchEntry(
            branchName: branchName,
            typeSourceName: branchOriginal ?? name,
            members: members,
            preservedManualTarget: preservedManualTarget)
        self.branchEntries.append(entry)
        let expectedAll = members.expectedAll
        self.readback.append(.init(
            group: branchName,
            expectedAll: expectedAll,
            expectedNow: (entry["default-selected"] as? String)
                ?? ((entry["type"] as? String) == "select" ? expectedAll.first : nil)))
        return .built(name: branchName, reasons: reasons)
    }

    /// 叶子准入：静态合格节点显式名引用，提供者合格节点进快照，同名歧义剔除。
    private func admitLeaf(
        nodeName: String, identity: String, members: inout BranchMembers, reasons: inout [String])
    {
        guard let candidate = self.nodesByIdentity[identity],
              self.admission.qualifiedIdentities.contains(identity)
        else { return }
        if candidate.provider == nil {
            if !members.staticLeafNames.contains(nodeName) { members.staticLeafNames.append(nodeName) }
        } else if self.taintedNames.contains(nodeName) {
            reasons.append("同名快照歧义，剔除「\(nodeName)」")
        } else if !members.providerLeafNames.contains(nodeName) {
            members.providerLeafNames.append(nodeName)
            self.registerInlinePayload(candidate)
        }
    }

    /// 受限分支条目：合格手选保留为启动偏好（I4，select＋default-selected，不设 fixed）；粘性转
    /// url-test＋大容差（自动池）；类型与参数沿用 typeSourceName（D20 收窄时＝被换名的原组），
    /// strategy 仅在分支仍为 load-balance 时保留（M6，类型转换后为无效字段）；成员来源一律重建。
    private func makeBranchEntry(
        branchName: String,
        typeSourceName: String,
        members: BranchMembers,
        preservedManualTarget: String?) -> [String: Any]
    {
        var entry: [String: Any] = [
            "name": branchName,
            "empty-fallback": "REJECT",
        ]
        let sourceEntry = self.groupEntries[typeSourceName] ?? [:]
        let originalType = sourceEntry["type"] as? String ?? "select"
        let normalized = RegionCandidateResolver.normalizedGroupType(originalType)
        let isAutoPool = ["urltest", "fallback", "loadbalance", "smart"].contains(normalized)
        if let preservedManualTarget {
            entry["type"] = "select"
            entry["default-selected"] = preservedManualTarget
        } else if self.policy.sticky, isAutoPool {
            entry["type"] = "url-test"
            entry["tolerance"] = RegionRestrictedConfigBuilder.largeTolerance
        } else {
            entry["type"] = originalType
        }
        let branchNormalized = RegionCandidateResolver.normalizedGroupType(
            entry["type"] as? String ?? "select")
        for key in RegionRestrictedConfigBuilder.preservedFieldKeys where sourceEntry[key] != nil {
            if RegionRestrictedConfigBuilder.loadBalanceOnlyFieldKeys.contains(key),
               branchNormalized != "loadbalance"
            { continue }
            entry[key] = sourceEntry[key]
        }
        let explicitNames = members.subBranchNames + members.staticLeafNames
        if !explicitNames.isEmpty {
            entry["proxies"] = explicitNames
        }
        if !members.providerLeafNames.isEmpty {
            entry["use"] = [self.inlineProviderName]
            entry["filter"] = Self.exactMatchPattern(members.providerLeafNames)
        }
        return entry
    }

    private func registerInlinePayload(_ candidate: RegionNodeCandidate) {
        guard self.admittedIdentities.insert(candidate.identity).inserted else { return }
        self.inlinePayloads.append(candidate.payload)
    }

    /// 共享副本名（供其余消费者沿用未收窄内容，按代换名）。
    func claimSharedCopyName(original: String) -> String {
        let base = RegionRestrictedConfigBuilder.sharedCopyName(original: original, fingerprint: self.fingerprint)
        var candidate = base
        var suffix = 2
        while self.usedNames.contains(candidate) {
            candidate = "\(base)-\(suffix)"
            suffix += 1
        }
        self.usedNames.insert(candidate)
        return candidate
    }

    private func claimBranchName(original: String) -> String {
        let base = RegionRestrictedConfigBuilder.restrictedBranchName(
            original: original, fingerprint: self.fingerprint)
        var candidate = base
        var suffix = 2
        while self.usedNames.contains(candidate) {
            candidate = "\(base)-\(suffix)"
            suffix += 1
        }
        self.usedNames.insert(candidate)
        // v1.5 件L L2.3b：换名记录（含去重后缀后的最终名，键为分支名防同名原组覆盖）。
        self.branchClaims[candidate] = original
        return candidate
    }

    /// 精确匹配正则（锚定＋逐名转义）：快照提供者成员恰为该分支的准入叶子。
    static func exactMatchPattern(_ names: [String]) -> String {
        let escaped = names.map { NSRegularExpression.escapedPattern(for: $0) }
        return "^(?:" + escaped.joined(separator: "|") + ")$"
    }
}
