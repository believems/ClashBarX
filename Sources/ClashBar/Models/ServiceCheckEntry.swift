import Foundation

struct ServiceCheckEntry: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var name: String
    var url: URL
    var isEnabled: Bool

    init(
        id: UUID = UUID(),
        name: String,
        url: URL,
        isEnabled: Bool = true)
    {
        self.id = id
        self.name = name
        self.url = url
        self.isEnabled = isEnabled
    }
}

extension ServiceCheckEntry {
    /// 面板表单输入校验：名称非空、URL 为完整 HTTP/HTTPS 地址（口径对齐 ServiceEndpoint.validatedURL）。
    static func validated(name: String, urlString: String) -> ServiceCheckEntry? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty,
              let url = ServiceEndpoint.validatedURL(urlString)
        else { return nil }
        return ServiceCheckEntry(name: trimmedName, url: url)
    }
}
