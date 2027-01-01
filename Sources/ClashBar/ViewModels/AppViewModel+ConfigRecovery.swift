import Foundation

/// v1.4.0 件B（上游 b0bc7fee ConfigRecovery 移植）：本地配置修订快照与 last-good 回滚。
struct LocalConfigRevision: Codable, Equatable {
    let name: String
    let data: Data

    init(name: String, data: Data) {
        self.name = name
        self.data = data
    }

    var isBlank: Bool {
        self.data.allSatisfy { $0 == 32 || $0 == 9 || $0 == 10 || $0 == 13 }
    }

    init(file: URL) throws {
        self.name = file.lastPathComponent
        self.data = try Data(contentsOf: file)
    }
}

extension WorkingDirectoryManager {
    var recoveryDirectory: URL {
        self.stateDirectoryURL.appendingPathComponent("recovery", isDirectory: true)
    }

    private var lastGoodURL: URL {
        self.recoveryDirectory.appendingPathComponent("last-good.plist")
    }

    func readLastGoodConfig() throws -> LocalConfigRevision? {
        guard FileManager.default.fileExists(atPath: self.lastGoodURL.path) else { return nil }
        return try PropertyListDecoder().decode(LocalConfigRevision.self, from: Data(contentsOf: self.lastGoodURL))
    }

    func saveLastGoodConfig(_ revision: LocalConfigRevision) throws {
        try self.prepareRecoveryDirectory()
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(revision).write(to: self.lastGoodURL, options: .atomic)
    }

    func discardLastGoodConfig(named name: String) throws {
        if try self.readLastGoodConfig()?.name == name {
            try FileManager.default.removeItem(at: self.lastGoodURL)
        }
    }

    /// Never replace a later editor save or follow a symlink when rolling back.
    func restoreConfig(_ data: Data, at file: URL, replacing rejected: Data, archiveEdit: Bool) throws -> URL? {
        let parent = file.deletingLastPathComponent().resolvingSymlinksInPath()
        guard parent.path == self.configDirectoryURL.resolvingSymlinksInPath().path,
              try file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true,
              try Data(contentsOf: file) == rejected else { throw CocoaError(.fileWriteFileExists) }
        var copy: URL?
        if archiveEdit {
            try self.prepareRecoveryDirectory()
            let url = self.recoveryDirectory.appendingPathComponent("rejected-\(UUID().uuidString).yaml")
            try rejected.write(to: url, options: .withoutOverwriting)
            copy = url
            guard try Data(contentsOf: file) == rejected else { throw CocoaError(.fileWriteFileExists) }
        }
        try data.write(to: file, options: .atomic)
        return copy
    }

    private func prepareRecoveryDirectory() throws {
        try FileManager.default.createDirectory(
            at: self.recoveryDirectory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
    }
}

struct ConfigReloadFailure: LocalizedError {
    let reason: String
    var errorDescription: String? { self.reason }
}

@MainActor
extension AppViewModel {
    /// Apply a local import or subscription as a single change. A failed reload must
    /// leave both the selection and the subscription pointing at the old file.
    func installConfigData(_ data: Data, at file: URL, expected: ConfigFileSignature) async throws {
        guard !self.isCoreActionProcessing, !self.showsDashboard else { throw CancellationError() }
        guard expected == ConfigFileSignature(url: file) else { throw CocoaError(.fileWriteFileExists) }
        let previous = expected.size >= 0 ? try Data(contentsOf: file) : nil
        try self.configService.configImportService.validateImport(data)
        _ = try self.localController(from: data)
        guard previous != data else { return }
        self.coreActionState = .reloading
        defer { self.coreActionState = .idle }
        if self.processManager.isRunning || self.hasInstalledManagedMihomoCore() {
            try await self.validateCandidate(data, beside: file)
        }
        try Task.checkCancellation()
        guard expected == ConfigFileSignature(url: file) else { throw CocoaError(.fileWriteFileExists) }
        let wasRunning = self.processManager.isRunning
        let reload = self.canUseController && self.configService.isSelected(file)
        try data.write(to: file, options: .atomic)
        self.recordConfigWrite(to: file)
        guard reload, let previous else { return }

        // 件C 统一互斥（0.2 自动事件按配置身份合并）：导入/订阅更新写盘照常，
        // 重载并入待办由升级收尾重算（不丢用户编辑、不与升级并发回写）。
        if self.isCoreUpgradeInFlight {
            self.deferConfigReloadDuringUpgradeTransaction()
            return
        }

        self.settingsUpdateGeneration += 1
        let settings = self.currentEditableSettingsSnapshot()
        var accepted = false
        do {
            let client = try self.clientOrThrow()
            // T01（0.2 导入行）：候选经完整合成链（prepareCoreLaunchConfig）后按内容提交，
            // 不再直接提交原文件路径——订阅合并、规则覆写、进程覆写、企业代理注入
            // 与内核能力适配一并生效。
            let outcome = try await self.putSelectedConfig(configPath: file.path)
            accepted = true
            guard case .applied = outcome else {
                // 超时等结果不明：候选可能已被接受，按失败进入恢复链。
                let reason: String = if case let .unverified(message) = outcome { message } else { "" }
                throw ConfigReloadFailure(reason: reason)
            }
            try await self.restoreCoreSettingsAfterUpdate(settings, target: .local)
            guard self.processManager.isRunning, client === self.apiClient else { throw APIError.invalidResponse }
            let revision = LocalConfigRevision(name: file.lastPathComponent, data: data)
            self.rememberRunningConfig(revision, at: file)
            self.appendLog(
                level: "info",
                message: self.tr("log.action.success", self.tr("log.action_name.reload_config")))
        } catch {
            // The downloaded/imported candidate still exists at its source. Only
            // archive edits to the user's own file, not every failed download.
            _ = try self.workingDirectoryManager.restoreConfig(previous, at: file, replacing: data, archiveEdit: false)
            self.recordConfigWrite(to: file)
            var needsRestart = wasRunning && !self.processManager.isRunning
            if !needsRestart, accepted || error is URLError {
                if self.isCoreUpgradeInFlight {
                    // 件C 统一互斥：恢复重推与设置恢复同样并入待办（升级收尾重算时
                    // 走完整重载链，含设置恢复），不与升级并发回写。
                    self.deferConfigReloadDuringUpgradeTransaction()
                } else {
                    do {
                        // T01（0.2 恢复行）：恢复改推「之前已确认的运行产物」（统一提交点、
                        // 按记录内容提交），不再把原订阅字节当作运行产物；记录不可得时
                        // 保持既有保守行为（按路径提交恢复后的源文件）并记录原因。
                        if try await !(self.submitConfirmedRunningLaunch()) {
                            self.appendLog(
                                level: "warning",
                                message: self.tr("log.config.restore_source_fallback"))
                            try await self.clientOrThrow().requestNoResponse(
                                .putConfigs(force: false, path: file.path, payload: nil))
                        }
                        try await self.restoreCoreSettingsAfterUpdate(settings, target: .local)
                    } catch {
                        needsRestart = wasRunning
                        self.appendLog(
                            level: "error",
                            message: self.tr("log.config.recovery_failed", self.coreErrorMessage(error)))
                    }
                }
            }
            if needsRestart, !Task.isCancelled, !self.showsDashboard {
                // 评审 M2（复核修正）：升级在途时不并发启动旧核（事务在基线复核处
                // 感知旧核退出并中止、内核由事务自管）；记待办由收尾按运行态重算。
                if self.isCoreUpgradeInFlight {
                    self.deferConfigReloadDuringUpgradeTransaction()
                } else {
                    await self.launchSelectedCore(trigger: .restart)
                }
            }
            throw ConfigReloadFailure(reason: self.coreErrorMessage(error))
        }
    }

    func rememberRunningConfig(_ revision: LocalConfigRevision, at url: URL) {
        guard self.processManager.isRunning, !self.showsDashboard,
              self.configService.isSelected(url),
              (try? Data(contentsOf: url)) == revision.data else { return }
        do {
            try self.workingDirectoryManager.saveLastGoodConfig(revision)
            self.defaults.set(url.path, forKey: self.lastSuccessfulConfigPathKey)
        } catch {
            self.appendLog(level: "error", message: self.tr("log.config.recovery_failed", error.localizedDescription))
        }
    }

    func validateCandidate(_ data: Data, beside file: URL) async throws {
        // Keep the same Mihomo working directory for relative provider and rule paths.
        let staged = file.deletingLastPathComponent().appendingPathComponent(".check-\(UUID().uuidString).yaml")
        guard FileManager.default.createFile(
            atPath: staged.path,
            contents: data,
            attributes: [.posixPermissions: 0o600]) else { throw CocoaError(.fileWriteUnknown) }
        defer { try? FileManager.default.removeItem(at: staged) }
        try await self.processManager.validateConfig(configPath: staged.path, workingDirectory: nil)
        try Task.checkCancellation()
    }

    func recoverableConfig(after failure: LocalConfigRevision) async throws -> URL? {
        let saved = try self.workingDirectoryManager.readLastGoodConfig()
        let legacyPath = self.defaults.string(forKey: self.lastSuccessfulConfigPathKey)
        guard let file = self.configService.availableConfigs.first(where: {
            if let saved { return $0.lastPathComponent == saved.name }
            return $0.path == legacyPath
        }) else { return nil }
        let current = try LocalConfigRevision(file: file)
        let backup = saved ?? current
        guard backup != failure, !backup.isBlank else { return nil }
        if current != backup {
            // A different file may contain unrelated unsaved work. Leave it alone.
            guard current == failure else { return nil }
            _ = try self.localController(from: backup.data)
            try await self.validateCandidate(backup.data, beside: file)
            if let copy = try self.workingDirectoryManager.restoreConfig(
                backup.data, at: file, replacing: current.data, archiveEdit: true)
            {
                self.appendLog(level: "warning", message: self.tr("log.config.rejected_copy", copy.path))
            }
            self.recordConfigWrite(to: file)
        }
        self.configService.selectConfig(file)
        guard self.configService.isSelected(file) else { throw CocoaError(.fileReadNoSuchFile) }
        self.syncSelectedConfigSelection(file)
        return file
    }

    func announceConfigRecovery(_ file: URL) {
        let title = self.tr("app.config.recovered")
        self.appendLog(level: "warning", message: "\(title) · \(file.lastPathComponent)")
        self.statusItemBanner = StatusItemBanner(
            symbolName: "arrow.uturn.backward.circle.fill",
            title: title,
            primaryDetail: file.lastPathComponent,
            secondaryDetail: nil)
    }
}
