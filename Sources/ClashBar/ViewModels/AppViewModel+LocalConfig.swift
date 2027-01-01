import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
extension AppViewModel {
    func seedBundledConfigIfNeeded() {
        let fileManager = FileManager.default
        let targetURL = workingDirectoryManager.configDirectoryURL
            .appendingPathComponent("ClashBar.yaml", isDirectory: false)

        if fileManager.fileExists(atPath: targetURL.path) {
            return
        }

        guard let bundledConfigURL = bundledDefaultConfigURL(fileManager: fileManager) else {
            return
        }

        do {
            let data = try Data(contentsOf: bundledConfigURL)
            try writeConfigData(data, to: targetURL)
        } catch {
            appendLog(
                level: "error",
                message: tr("log.config.import_local.failed", "ClashBar.yaml", error.localizedDescription))
        }
    }

    private func bundledDefaultConfigURL(fileManager: FileManager = .default) -> URL? {
        AppResourceBundleLocator.bundledConfigTemplateURL(fileManager: fileManager)
    }

    func selectConfig() async {
        // v1.5 件C 统一互斥（I1）：升级事务在途时提示后拒绝切换配置。
        guard !self.isCoreUpgradeInFlight else {
            self.noteCoreUpgradeInFlightRejection(tr("log.action_name.select_config"))
            return
        }
        guard !self.showsDashboard else { return }
        let previousSelectedURL = configService.selectedConfig
        let previousSelectedPath = configService.selectedConfig?.path
        guard configService.chooseConfigDirectory() != nil else { return }

        let nextSelectedURL = configService.selectedConfig
        let previousCanonicalPath = previousSelectedURL?.standardizedFileURL.resolvingSymlinksInPath().path
        let nextCanonicalPath = nextSelectedURL?.standardizedFileURL.resolvingSymlinksInPath().path

        if processManager.isRunning,
           let nextSelectedURL,
           previousCanonicalPath != nextCanonicalPath
        {
            let validationFailure = await self.configValidationFailureDetails(configPath: nextSelectedURL.path)
            let currentCanonicalPath = self.configService.selectedConfig?.standardizedFileURL
                .resolvingSymlinksInPath().path
            guard currentCanonicalPath == nextCanonicalPath else { return }
            if let validationFailure {
                await self.handleConfigValidationFailure(configPath: nextSelectedURL.path, details: validationFailure)
                if let previousSelectedURL {
                    configService.selectConfig(previousSelectedURL)
                }
                _ = self.syncSelectedConfigSelection(configService.selectedConfig)
                syncConfigDisplayState()
                return
            }
        }

        let nextSelectedPath = self.syncSelectedConfigSelection(configService.selectedConfig)
        syncConfigDisplayState()

        appendLog(level: "info", message: tr("log.config.loaded_count", configService.availableConfigs.count))
        await restartCoreIfNeededForConfigSwitch(previousPath: previousSelectedPath, nextPath: nextSelectedPath)
    }

    func selectConfigFile(named fileName: String) async {
        // v1.5 件C 统一互斥（I1）：升级事务在途时提示后拒绝切换配置。
        guard !self.isCoreUpgradeInFlight else {
            self.noteCoreUpgradeInFlightRejection(tr("log.action_name.select_config"))
            return
        }
        guard !self.showsDashboard else { return }
        let previousSelectedURL = configService.selectedConfig
        let previousSelectedPath = configService.selectedConfig?.path
        guard let matched = configService.availableConfigs.first(where: { $0.lastPathComponent == fileName }) else {
            appendLog(level: "error", message: tr("log.config.not_found", fileName))
            return
        }

        let previousCanonicalPath = previousSelectedURL?.standardizedFileURL.resolvingSymlinksInPath().path
        let targetCanonicalPath = matched.standardizedFileURL.resolvingSymlinksInPath().path

        if processManager.isRunning,
           previousCanonicalPath != targetCanonicalPath
        {
            guard !self.showsDashboard, !Task.isCancelled else { return }
            let validationFailure = await self.configValidationFailureDetails(configPath: matched.path)
            let currentCanonicalPath = self.configService.selectedConfig?.standardizedFileURL
                .resolvingSymlinksInPath().path
            guard currentCanonicalPath == previousCanonicalPath else { return }
            if let validationFailure {
                await self.handleConfigValidationFailure(configPath: matched.path, details: validationFailure)
                if let previousSelectedURL {
                    configService.selectConfig(previousSelectedURL)
                }
                _ = self.syncSelectedConfigSelection(configService.selectedConfig)
                syncConfigDisplayState()
                return
            }
        }

        configService.selectConfig(matched)
        let nextSelectedPath = self.syncSelectedConfigSelection(matched)
        syncConfigDisplayState()
        appendLog(level: "info", message: tr("log.config.selected", fileName))
        await restartCoreIfNeededForConfigSwitch(previousPath: previousSelectedPath, nextPath: nextSelectedPath)
    }

    func importLocalConfigFile() async {
        guard let configDirectory = ensureConfigDirectoryAvailable() else { return }

        self.prepareModalWindowPresentation()
        let panel = NSOpenPanel()
        self.configureModalWindow(panel)
        panel.title = tr("ui.quick.import_local_config")
        panel.directoryURL = configDirectory
        var allowedTypes: [UTType] = []
        if let yamlType = UTType(filenameExtension: "yaml") {
            allowedTypes.append(yamlType)
        }
        if let ymlType = UTType(filenameExtension: "yml"), !allowedTypes.contains(ymlType) {
            allowedTypes.append(ymlType)
        }
        if !allowedTypes.isEmpty {
            panel.allowedContentTypes = allowedTypes
        }
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let sourceURL = panel.url else { return }
        guard let fileName = normalizedConfigFileName(sourceURL.lastPathComponent) else {
            appendLog(level: "error", message: tr("log.config.import.invalid_filename", sourceURL.lastPathComponent))
            return
        }

        let targetURL = configDirectory.appendingPathComponent(fileName, isDirectory: false)
        let isOverwrite = FileManager.default.fileExists(atPath: targetURL.path)
        guard !isOverwrite || self.confirmOverwriteConfig(named: fileName) else {
            appendLog(level: "info", message: tr("log.config.import.cancelled", fileName))
            return
        }

        do {
            let data = try Data(contentsOf: sourceURL)
            // v1.4.0 件B D3：导入走 installConfigData 原子链（校验→写入→PUT→恢复→失败回写旧字节）。
            try await self.installConfigData(data, at: targetURL, expected: ConfigFileSignature(url: targetURL))

            self.removeRemoteConfigSubscription(for: fileName)
            self.refreshConfigStateAfterMutation()
            if !isOverwrite { self.reloadConfigFileList() }
            appendLog(level: "info", message: tr("log.config.import_local.success", fileName))
        } catch {
            appendLog(
                level: "error",
                message: tr("log.config.import_local.failed", fileName, self.coreErrorMessage(error)))
        }
    }
}
