import Foundation

enum AdministratorShell {
    /// prompt 为 AppleScript with prompt 自定义说明。macOS 27.2 实测：系统授权弹窗以固定安全
    /// 警告覆盖该文案、不渲染（2026-12-13 截图实证）；保留参数供老版本/未来版本渲染，传了不显示
    /// 亦无副作用。当前有效的用户告知通道=调用方日志先行说明+弹窗标题中的应用名。
    static func run(
        _ shellCommand: String,
        prompt: String? = nil,
        cancelled: Error,
        failed: (String) -> Error) throws
    {
        var script = "do shell script \"\(self.appleScriptEscaped(shellCommand))\" with administrator privileges"
        if let prompt {
            script += " with prompt \"\(self.appleScriptEscaped(prompt))\""
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            throw failed(error.localizedDescription)
        }

        guard process.terminationStatus == 0 else {
            let stderr = String(data: stderrPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let stdout = String(data: stdoutPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let message = [stderr, stdout]
                .first(where: { !$0.isEmpty }) ?? "Unknown authorization error."
            if message.lowercased().contains("user canceled") || message.contains("-128") {
                throw cancelled
            }
            throw failed(message)
        }
    }

    static func shellQuoted(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "'\"'\"'"))'"
    }

    private static func appleScriptEscaped(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
