import Foundation

/// 件O O2/O3：自定义出口检测站点与隐私确认标记的持久化状态。
/// 站点存为字符串数组（`clashbar.exitcheck.sites`，最多 10 个、去重、只收 https）；
/// 隐私确认存布尔（`clashbar.exitcheck.privacy_acknowledged`），设置界面可重置。
@MainActor
final class ExitCheckSiteStore: ObservableObject {
    static let maximumCustomSites = 10
    static let sitesStorageKey = "clashbar.exitcheck.sites"
    static let privacyStorageKey = "clashbar.exitcheck.privacy_acknowledged"

    @Published private(set) var sites: [ExitCheckSite] = []
    /// 最近一次非法输入的提示（视图按错误类型本地化）；合法保存后清除。
    @Published private(set) var validationError: ExitCheckSiteValidationError?

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.sites = Self.loadSites(from: defaults)
    }

    var siteURLStrings: [String] {
        self.sites.map(\.urlString)
    }

    var isPrivacyAcknowledged: Bool {
        self.defaults.bool(forKey: Self.privacyStorageKey)
    }

    func acknowledgePrivacy() {
        self.defaults.set(true, forKey: Self.privacyStorageKey)
    }

    func resetPrivacyAcknowledgement() {
        self.defaults.removeObject(forKey: Self.privacyStorageKey)
    }

    // MARK: - ExitCheckSiteStore + Sites

    @discardableResult
    func addSite(urlString: String) -> Bool {
        let normalizedExisting = self.siteURLStrings
        let maxSites = Self.maximumCustomSites
        let validated = ExitCheckSiteValidator.validate(urlString, existing: normalizedExisting)
        switch validated {
        case let .success(normalized):
            guard normalizedExisting.count < maxSites else {
                self.validationError = .limitReached
                return false
            }
            self.sites.append(ExitCheckSite(urlString: normalized))
            self.validationError = nil
            self.persist()
            return true
        case let .failure(error):
            self.validationError = error
            return false
        }
    }

    func removeSite(id: UUID) {
        guard self.sites.contains(where: { $0.id == id }) else { return }
        self.sites.removeAll { $0.id == id }
        self.persist()
    }

    /// 排序：`up` 为真把该站点前移一位。
    func moveSite(id: UUID, up: Bool) {
        guard let index = self.sites.firstIndex(where: { $0.id == id }) else { return }
        let target = up ? index - 1 : index + 1
        guard self.sites.indices.contains(target) else { return }
        self.sites.swapAt(index, target)
        self.persist()
    }

    private func persist() {
        self.defaults.set(self.siteURLStrings, forKey: Self.sitesStorageKey)
    }

    private static func loadSites(from defaults: UserDefaults) -> [ExitCheckSite] {
        let stored = defaults.stringArray(forKey: self.sitesStorageKey) ?? []
        var valid: [String] = []
        for candidate in stored {
            if case let .success(normalized) = ExitCheckSiteValidator.validate(candidate, existing: valid),
               valid.count < maximumCustomSites
            {
                valid.append(normalized)
            }
        }
        return valid.map { ExitCheckSite(urlString: $0) }
    }
}
