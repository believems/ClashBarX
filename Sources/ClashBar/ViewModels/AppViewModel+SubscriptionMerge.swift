import Foundation

/// 订阅合并管道（Issue #3）：模板订阅 + merge-overrides/<配置名>.yaml 覆写层，
/// 在组装链链首生成 state/merged/ 产物——规则覆写与前置代理注入叠加其上，
/// 每次内核启动 / 切换 / 重载前重算，订阅更新与切换自动重跑，个性化永不丢失。
///
/// 失败语义（与 corp 的静默降级刻意不同——静默降级会让个性化「看起来生效其实丢了」）：
/// 内核在跑（热重载路径）时合并失败抛错阻断，PUT 不发、内核保持旧运行态；
/// 冷启动（内核未跑）降级裸模板并告警，起比不起好。
@MainActor
extension AppViewModel {
    var subscriptionMergeService: SubscriptionMergeService {
        SubscriptionMergeService(workingDirectoryManager: self.workingDirectoryManager)
    }

    // MARK: - Launch integration

    /// 组装链链首：配置有覆写且管道启用时生成合并产物（state/merged/），否则原样返回。
    func applySubscriptionMergeToLaunch(_ launch: CoreLaunchConfig) throws -> CoreLaunchConfig {
        let service = self.subscriptionMergeService
        guard service.hasOverride(forOriginal: launch.path) else { return launch }

        do {
            guard let runtimeURL = try service.writeRuntimeConfig(originalConfigPath: launch.path) else {
                // 覆写文件存在但 enabled: false——管道关闭，原样通过。
                return launch
            }
            let configName = URL(fileURLWithPath: launch.path).lastPathComponent
            self.subscriptionMergeStore.status = .applied(configName: configName, at: Date())
            self.appendLog(
                level: "info",
                message: self.tr("log.merge.applied", configName))
            return CoreLaunchConfig(
                path: runtimeURL.path,
                workingDirectory: MihomoProcessManager.resolveWorkingDirectoryURL(configPath: launch.path),
                overrideContent: launch.overrideContent,
                isMergePipelined: true)
        } catch {
            self.markSubscriptionMergeFailed(error.localizedDescription)
            if self.processManager.isRunning {
                throw error
            }
            return launch
        }
    }

    func markSubscriptionMergeFailed(_ message: String) {
        self.subscriptionMergeStore.status = .failed(message: message, at: Date())
        self.appendLog(level: "error", message: self.tr("log.merge.failed", message))
    }

    // MARK: - Editor

    /// 配置名 → 配置文件路径（对齐 selectConfigFile 的查找口径）。
    private func configPath(forConfigName name: String) -> String? {
        self.configService.availableConfigs
            .first { $0.lastPathComponent == name }?.path
    }

    /// 配置是否有个性化覆写（ProxyTab 列表项徽标与入口显隐）。
    func hasSubscriptionMergeOverride(forConfigName name: String) -> Bool {
        guard let path = self.configPath(forConfigName: name) else { return false }
        return self.subscriptionMergeService.hasOverride(forOriginal: path)
    }

    /// 打开编辑窗（ProxyTab 入口动作）：加载草稿并呈现独立窗口。
    func openSubscriptionMergeEditor(named name: String) {
        self.loadSubscriptionMergeEditor(named: name)
        SubscriptionMergeEditorWindowController.shared.show(appViewModel: self)
    }

    /// 打开编辑窗：读既有覆写（无则模板），加载进草稿。UI 层负责呈现窗口。
    func loadSubscriptionMergeEditor(named name: String) {
        let store = self.subscriptionMergeStore
        guard let path = self.configPath(forConfigName: name) else { return }
        let service = self.subscriptionMergeService
        do {
            store.editorDraft = try service.loadOverrideYAML(forOriginal: path) ?? Self.emptyOverrideTemplate
            store.editorSavedText = store.editorDraft
            store.editorConfigName = name
        } catch {
            self.markSubscriptionMergeFailed(error.localizedDescription)
        }
    }

    /// 保存草稿：落盘覆写文件并在内核运行时重载（组装链会重新合并）。
    func saveSubscriptionMergeEditorDraft() async {
        let store = self.subscriptionMergeStore
        guard let name = store.editorConfigName, store.isEditorDirty,
              let path = self.configPath(forConfigName: name) else { return }
        let service = self.subscriptionMergeService
        do {
            try service.writeOverrideYAML(store.editorDraft, forOriginal: path)
        } catch {
            self.markSubscriptionMergeFailed(error.localizedDescription)
            return
        }
        store.editorSavedText = store.editorDraft
        guard !self.isRemoteTarget, self.processManager.isRunning else { return }
        await self.reloadConfig()
    }

    func closeSubscriptionMergeEditor() {
        let store = self.subscriptionMergeStore
        store.editorConfigName = nil
        store.editorDraft = ""
        store.editorSavedText = ""
    }

    /// 删除该配置的个性化覆写（关闭管道）并在内核运行时重载。
    func removeSubscriptionMergeOverride(forConfigName name: String) async {
        guard let path = self.configPath(forConfigName: name) else { return }
        let service = self.subscriptionMergeService
        do {
            try service.deleteOverride(forOriginal: path)
        } catch {
            self.markSubscriptionMergeFailed(error.localizedDescription)
            return
        }
        guard !self.isRemoteTarget, self.processManager.isRunning else { return }
        await self.reloadConfig()
    }

    /// 新建覆写文件的初始模板（注释引导语义，保存时才落盘）。
    static let emptyOverrideTemplate = """
    # 订阅个性化覆写：与模板同构的顶层 YAML。
    # 总原则「覆写优先，未覆写跟随模板」——这里的任意顶层 key 替换/新增模板同名节，
    # 模板中未覆写的节原样保留（模板更新自动吸收）。
    # enabled: false 可临时关闭管道。
    #
    # providers 重定向（整节接管，模板占位 provider 全部移除）：
    # proxy-providers:
    #   my_link: { <<: *providers, url: 'https://example.com/sub', path: ./providers/my.yaml }
    # 锚点重写（带锚标签时模板内引用继续可用）：
    # use: &use { use: [my_link] }
    # 自定义规则集（六处联动：rule-providers / rules / sub-rules / fake-ip-filter /
    # nameserver-policy / skip-domain）：
    # inject-rulesets:
    #   - name: proxy@custom
    #     behavior: domain
    #     url: 'https://example.com/proxy.mrs'
    #     rules: ['SUB-RULE,(RULE-SET,proxy@custom),sub-custom-proxy']
    #     sub-rules:
    #       sub-custom-proxy: ['MATCH,代理连接']
    #     fake-ip: fake-ip
    #     nameserver-policy: ['rcode://success']
    #     skip-domain: true
    """
}
