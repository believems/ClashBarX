import Foundation

public enum ProxyHelperConstants {
    /// v1.4.0 件G G1（上游 e4283c1a 同款改名）：旧服务名，迁移时清理。
    public static let legacyServiceName = "com.clashbar.helper"
    public static let machServiceName = "com.clashbar.proxyhelper"
    public static let daemonPlistName = "\(machServiceName).plist"
    public static let helperBundleProgram = "Contents/Library/HelperTools/\(machServiceName)"
    public static let helperBundlePlist = "Contents/Library/LaunchDaemons/\(daemonPlistName)"
    public static let installedHelperPath = "/Library/PrivilegedHelperTools/\(machServiceName)"
    public static let installedPlistPath = "/Library/LaunchDaemons/\(daemonPlistName)"
    public static let installedVersionPath = "\(installedHelperPath).version"
    /// v1.5：7→8，随「Helper 等待超时改单调时钟」升级（时间跳变不再改变 kill／等待语义）。
    public static let helperVersion = 8
    public static let allowedClientBundleIdentifiers = ["com.clashbar", "ClashBar"]
    public static let allowedClientRequirement = allowedClientBundleIdentifiers
        .map { "identifier \"\($0)\"" }
        .joined(separator: " or ")
}

/// 件N 提交确认（评审补条 3）：ping 的回包 message 携带 `helperVersion`，
/// 成功且回包版本与当前一致才算「新 Helper 应答」——防止存活但非本次安装件的应答
/// 被当成确认。协议签名（Bool, String?）不变，仅扩展 message 语义。
public enum HelperPing {
    public static func acknowledgesCurrentVersion(success: Bool, message: String?) -> Bool {
        guard success else { return false }
        return message?.trimmingCharacters(in: .whitespacesAndNewlines)
            == String(ProxyHelperConstants.helperVersion)
    }
}

@objc(ProxyHelperProtocol)
public protocol ProxyHelperProtocol {
    func ping(completion: @escaping (Bool, String?) -> Void)
    func setSystemProxy(
        host: String,
        httpPort: Int,
        httpsPort: Int,
        socksPort: Int,
        completion: @escaping (Bool, String?) -> Void)
    func clearSystemProxy(completion: @escaping (Bool, String?) -> Void)
    func getSystemProxyState(completion: @escaping (Bool, Bool, String?) -> Void)
    func getSystemProxyActiveTarget(completion: @escaping (Bool, String?, Int, String?) -> Void)
    func isSystemProxyConfigured(
        host: String,
        httpPort: Int,
        httpsPort: Int,
        socksPort: Int,
        completion: @escaping (Bool, Bool, String?) -> Void)
    func getSystemProxyExceptions(completion: @escaping (Bool, String?, String?) -> Void)
    func setSystemProxyExceptions(serializedExceptions: String, completion: @escaping (Bool, String?) -> Void)
    func terminateProcess(pid: Int32, expectedPath: String, completion: @escaping (Bool, String?) -> Void)
    /// v1.4.0 件H（上游 mh567 移植）：带启动时间身份校验的进程终结，防 PID 复用误杀。
    func terminateProcess(
        pid: Int32,
        startTime: UInt64,
        expectedExecutablePath: String,
        gracePeriod: Double,
        completion: @escaping (Int32, String?) -> Void)
    /// 查询端口 TCP 监听进程属主（root 视野）。
    func listenerOwner(
        port: Int,
        completion: @escaping (Bool, Int32, UInt64, String?, String?) -> Void)
}
