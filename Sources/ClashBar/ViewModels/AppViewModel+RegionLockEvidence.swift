import Foundation

// v1.5 件L L2.3d（CORE_UPGRADE_SPEC 件L :341「纠偏取证」）：主核纠偏取证的接线。
// 四触发点（每轮准入完成且提交读回通过后、每次重载／内核就绪后、守护恢复成功改选
// 后、件E 手动出口检测完成后）统一经 regionLockVerifyEffectiveExit(reason:) 进入：
// 单飞行＋触发合并重跑（飞行中新触发收尾时按最新状态补跑一轮，旧结论由状态机的
// 对象指纹比对作废，不覆盖新状态）。取证输入取自当前确认运行产物的 note（端口／
// 分支／用户名）与会话凭据（内存持有）；结论回填 evidenceSettled 事件走既有状态机。
// 端口在链尾合成前经独立窗口分配（避让运行配置生产端口与探测／测试窗口）并先探测
// 可绑定；凭据会话内随机生成后稳定复用（产物逐字稳定优先）。密码不进 note 持久化
// 编码／日志／账本／用户可见报告——受限产物 YAML 因内核 users 认证需要必然包含
// 密码（监听只绑 127.0.0.1、凭据会话级随机），产物文件按 0600 收紧（见
// writeRegionLockedProduct）。不后台访问任何 AI 服务页面；结果不落盘原始 IP。

/// 取证触发原因（:341 四触发点；仅作调用点语义标注，核验行为不因触发源差异）。
enum RegionLockEvidenceReason: Equatable, Sendable {
    /// 每轮准入完成且提交读回通过后。
    case admissionRound
    /// 每次重载／内核就绪后（有受限产物时）。
    case reloadOrCoreReady
    /// 守护恢复成功改选后。
    case guardRecovery
    /// 件E 手动出口检测完成后。
    case manualExitCheck
}

@MainActor
extension AppViewModel {
    // MARK: 触发入口（四触发点共用；fire-and-forget 不阻塞调用方）

    /// 主核纠偏取证入口（:341）。reason 标记触发源（四触发点共用同一核验口径，行为
    /// 不因触发源差异——仅作调用点语义标注）。前置（受限产物带取证入口、内核运行、
    /// 非远程）不满足时静默返回——无入口可核验不是事件；结论经 evidenceSettled 回填
    /// 状态机。
    func regionLockVerifyEffectiveExit(reason: RegionLockEvidenceReason) {
        guard self.regionLockEvidenceTask == nil else {
            // 单飞行：新触发合并（收尾补跑一轮最新状态）。
            self.regionLockEvidenceRerunPending = true
            return
        }
        self.regionLockEvidenceTask = Task { [weak self] in
            await self?.regionLockEvidenceRunLoop()
        }
    }

    /// 取证收尾与合并重跑（任务体；退出前清句柄）。
    private func regionLockEvidenceRunLoop() async {
        while true {
            await self.regionLockEvidenceVerifyOnce()
            guard self.regionLockEvidenceRerunPending else { break }
            self.regionLockEvidenceRerunPending = false
        }
        self.regionLockEvidenceTask = nil
    }

    /// 一轮取证：装配输入 → 执行（live 或注入替身）→ 偏离叶子身份按目录解析 → 回填。
    private func regionLockEvidenceVerifyOnce() async {
        guard let confirmed = self.confirmedRunningLaunchForCurrentSource,
              let note = confirmed.launch.regionLockMapping,
              let listener = note.verificationListener,
              let credential = self.regionLockEvidenceCredential,
              credential.username == listener.username,
              !self.isRemoteTarget,
              self.processManager.isRunning
        else { return }
        let request = RegionLockEvidenceRequest(
            port: listener.port,
            branch: listener.branch,
            username: credential.username,
            password: credential.password,
            expectedCountry: note.lockedCountry)
        let verdict: RegionLockEvidenceVerdict
        if let override = self.regionLockEvidenceVerdictOverride {
            verdict = await override(request)
        } else if let client = try? self.regionLockLocalControllerClient() {
            let verifier = RegionLockEvidenceVerifier(
                fetcher: RegionLockEvidenceVerifier.makeFetcher(
                    port: listener.port,
                    credential: credential,
                    requestTimeout: 8),
                connections: {
                    let snapshot: ConnectionRoutesSnapshot = try await client.request(.connections(interval: nil))
                    return snapshot
                })
            verdict = await verifier.verify(request: request)
        } else {
            // :343 控制器失联也无法验证：保护未确认（持续告警，可重试）。
            verdict = .protectionUnconfirmed(reason: "local controller unavailable")
        }
        // 偏离：叶子身份按目录解析（无法定位 → 状态机走隔离受保护路径）。
        var identity: String?
        if case let .deviated(_, leafNodeName, _) = verdict, let leafNodeName {
            identity = self.regionLockEvidenceResolveIdentity(leafName: leafNodeName)
        }
        await self.regionLockHandle(
            .evidenceSettled(RegionLockEvidenceOutcome(
                verdict: verdict,
                branch: listener.branch,
                port: listener.port,
                expectedCountry: note.lockedCountry,
                identity: identity)),
            effects: self.regionLockEffectsOverride)
    }

    /// 叶子身份解析：原始候选目录（地区锁定收尾之前的组图——受限分支的叶子名＝原
    /// 始节点名）；同名多候选（理论不至：受污染名已被排除出分支）或目录缺失＝无法
    /// 定位，不猜。
    func regionLockEvidenceResolveIdentity(leafName: String) -> String? {
        if let override = self.regionLockEvidenceIdentityResolverOverride {
            return override(leafName)
        }
        guard let catalog = self.regionLockCurrentCatalog() else { return nil }
        let candidates = catalog.nodes[leafName] ?? []
        guard candidates.count == 1 else { return nil }
        return candidates.first?.identity
    }

    // MARK: 会话与端口（链尾合成消费）

    /// 取证监听输入（端口＋会话凭据）：受限产物合成前经此取得。会话内稳定复用（端口
    /// 不落入新的生产端口集合即沿用；凭据不轮换——产物逐字稳定优先）；首次按独立
    /// 窗口分配可绑定端口并随机生成会话凭据。
    func regionLockEnsureVerificationListenerInput(yaml: String) -> (port: Int, credential: RegionProbeCredential)? {
        var taken = RegionLockEvidencePortPlanner.productionPorts(yaml: yaml)
        if let controllerPort = self.controller.split(separator: ":").last.flatMap({ Int($0) }) {
            taken.insert(controllerPort)
        }
        if let credential = self.regionLockEvidenceCredential,
           let port = self.regionLockEvidenceListenerPort,
           !taken.contains(port)
        {
            return (port: port, credential: credential)
        }
        guard let port = RegionLockEvidencePortPlanner.allocate(
            taken: taken,
            isLocallyAvailable: RegionLockEvidencePortProbe.isLocallyBindable)
        else {
            self.appendLog(
                level: "warning",
                message: self.tr("log.region_lock.evidence_port_exhausted"))
            return nil
        }
        let credential = RegionProbeRandomCredentialGenerator().makeListenerCredential()
        self.regionLockEvidenceCredential = credential
        self.regionLockEvidenceListenerPort = port
        return (port: port, credential: credential)
    }

    /// 解除锁定（产物不再受限）时清取证会话：下一轮锁定重新分配端口与凭据；在途取
    /// 证任务的旧结论由状态机的对象指纹比对作废（「解锁清理」——产物不再含监听器，
    /// 重载即关闭主核上的入口）。
    func regionLockResetEvidenceSession() {
        self.regionLockEvidenceCredential = nil
        self.regionLockEvidenceListenerPort = nil
        self.regionLockEvidenceRerunPending = false
    }

    /// 测试收尾：停取证任务（生产路径由任务自然收束）。
    func regionLockCancelEvidenceTaskForTesting() {
        self.regionLockEvidenceTask?.cancel()
        self.regionLockEvidenceTask = nil
        self.regionLockEvidenceRerunPending = false
    }
}
