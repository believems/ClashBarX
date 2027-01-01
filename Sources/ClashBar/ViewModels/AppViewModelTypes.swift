import Foundation

struct SettingsPortField: Equatable {
    let key: String
    let value: String
}

/// v1.4.0 件D A9（上游 4e8d41bb 移植）：远程端口编辑的键与取值。
enum ProxyPortKey: String, CaseIterable {
    case http = "port"
    case socks = "socks-port"
    case mixed = "mixed-port"
    case redir = "redir-port"
    case tproxy = "tproxy-port"

    func value(in config: ConfigSnapshot) -> Int? {
        switch self {
        case .http: config.port
        case .socks: config.socksPort
        case .mixed: config.mixedPort
        case .redir: config.redirPort
        case .tproxy: config.tproxyPort
        }
    }
}

enum RuntimeVisualStatus {
    case stopped
    case starting
    case runningHealthy
    case runningDegraded
    case failed
}

enum StartTrigger {
    case manual
    case auto
    case networkRecovery
}

enum StopTrigger {
    case manual
    case networkLoss
}

enum CoreActionState {
    case idle
    case starting
    case stopping
    case restarting
    case reloading
}

/// v1.5 件C：内核升级全状态。远程接口升级沿用 running／succeeded／alreadyLatest／failed；
/// 本地写事务按「空闲 → 查询 → 下载（版本与进度，可取消）→ 校验／必要授权 → 安装或切换 →
/// 恢复 → 已安装／成功」推进，另有已取消、回滚中、已回滚、恢复失败。查询提示本身不占
/// 写锁（isCoreUpgradeInFlight 只覆盖写事务中间态）；恢复失败保留提示，不进自动清除。
enum CoreUpgradeState: Equatable {
    case idle
    case running
    case checking
    /// progress 为 nil 表示总长不明（不定进度，不显示伪百分比）。
    case downloading(version: String, progress: Double?)
    case verifying(version: String?)
    case installing
    case restoring
    case succeeded
    case alreadyLatest(version: String?)
    case cancelled(message: String?)
    case failed(message: String)
    case rollingBack
    case rolledBack(message: String?)
    case recoveryFailed(message: String)
}

/// v1.5 件C：本机托管内核可用性——不能只依赖默认 false 的 isMihomoCoreAvailable 与
/// 只判文件存在的 hasInstalledManagedMihomoCore()；区分检查中、确实缺失、文件异常、
/// 已安装未运行、运行中（异常文件给诊断，不当缺失覆盖）。
enum ManagedCoreAvailability: Equatable {
    case checking
    case missing
    /// 文件异常：reasonKey 为本地化 key 后缀（诊断文案）。
    case irregular(reasonKey: String)
    case installedNotRunning
    case running
}

enum GeoUpdateState: Equatable {
    case idle
    case updating
    case succeeded
    case failed(message: String)
}

/// v1.5 件K：内核内置面板界面（POST /upgrade/ui）的升级状态。
enum DashboardUIUpgradeState: Equatable {
    case idle
    case running
    case succeeded
    case failed(message: String)
}

enum ConfigLogLevel: String, CaseIterable, Identifiable {
    case silent
    case error
    case warning
    case info
    case debug

    var id: String {
        self.rawValue
    }
}

enum ConfigPatchValue: Equatable {
    case bool(Bool)
    case int(Int)
    case string(String)
    indirect case object([String: ConfigPatchValue])

    var jsonValue: JSONValue {
        switch self {
        case let .bool(value):
            .bool(value)
        case let .int(value):
            .int(value)
        case let .string(value):
            .string(value)
        case let .object(value):
            .object(value.mapValues(\.jsonValue))
        }
    }
}

enum StatusBarDisplayMode: String, CaseIterable, Identifiable {
    case iconOnly = "icon_only"
    case iconAndSpeed = "icon_and_speed"
    case speedOnly = "speed_only"

    var id: String {
        rawValue
    }
}

enum AppAppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String {
        rawValue
    }
}

struct DataAcquisitionPolicy: Equatable {
    let enableTrafficStream: Bool
    let enableMemoryStream: Bool
    let enableConnectionsStream: Bool
    let connectionsIntervalMilliseconds: Int?
    let enableLogsStream: Bool
    let mediumFrequencyIntervalNanoseconds: UInt64
    let lowFrequencyIntervalNanoseconds: UInt64
}

struct ProxyLatencyTestKey: Hashable {
    let group: String
    let node: String
}

struct EditableSystemProxyException: Identifiable, Equatable {
    let id: UUID
    var value: String

    init(id: UUID = UUID(), value: String) {
        self.id = id
        self.value = value
    }
}

enum ProviderRefreshTrigger {
    case start
    case restart
    case configSwitch
}

enum ProviderRefreshPhase {
    case idle
    case updating
    case succeeded
    case failed
    case cancelled
}

enum RemoteConfigRefreshPhase: Equatable {
    case idle
    case refreshing
    case failed
}

struct RemoteConfigMenuState: Equatable {
    let updatedAt: Date?
    let phase: RemoteConfigRefreshPhase
    let autoUpdateEnabled: Bool
    let nextUpdateAt: Date?

    static let idle = RemoteConfigMenuState(
        updatedAt: nil,
        phase: .idle,
        autoUpdateEnabled: false,
        nextUpdateAt: nil)
}

struct ProviderRefreshStatus: Equatable {
    let phase: ProviderRefreshPhase
    let trigger: ProviderRefreshTrigger?
    let progressDone: Int
    let progressTotal: Int
    let message: String?
    let updatedAt: Date?

    static let idle = ProviderRefreshStatus(
        phase: .idle,
        trigger: nil,
        progressDone: 0,
        progressTotal: 0,
        message: nil,
        updatedAt: nil)
}

struct MenuBarSpeedLines: Equatable {
    let up: String
    let down: String

    static let zero = MenuBarSpeedLines(up: "0K↑", down: "0K↓")
}

struct MenuBarDisplay: Equatable {
    let mode: StatusBarDisplayMode
    let symbolName: String?
    let speedLines: MenuBarSpeedLines?
    let isRunning: Bool
    let isTunEnabled: Bool
    /// 件M I1：内核停摆且系统代理悬挂期间菜单栏状态项显示持续警示。
    var showsProxyStallWarning: Bool = false
}

struct StatusItemBanner: Equatable, Identifiable {
    let id = UUID()
    let symbolName: String
    let title: String
    let primaryDetail: String
    let secondaryDetail: String?
}

/// v1.5 件M M2/M3/M5/M6：内核停摆或启动对账后的系统代理持续横幅档位。
/// 保留档（dangling）与释放档互斥；releaseFailed 保留凭据并提示可能仍指向本机；
/// ownershipUnknown＝凭据损坏、归属无法确认，不自动清理。
enum SystemProxyStallNotice: Equatable {
    /// 内核已停止，系统代理仍指向本机，流量不会直连外泄（D23/D24 开启档）。
    case dangling
    /// 内核已停止，系统代理已关闭，当前流量直连（D23 关闭档或用户确认关闭）。
    case released
    /// 已关闭上次遗留的系统代理，内核就绪后重新开启（D24 关闭档）。
    case releasedOnLaunch
    /// 无法确认系统代理状态，可能仍指向 host:port（M5 释放失败）。
    case releaseFailed(host: String, port: Int)
    /// 凭据损坏，归属无法确认（M6），提供手动关闭入口。
    case ownershipUnknown
}

struct CoreFeatureRecoveryState {
    let systemProxyEnabled: Bool
    let tunEnabled: Bool

    var shouldRecoverAnyFeature: Bool {
        self.systemProxyEnabled || self.tunEnabled
    }
}

struct EditableSettingsSnapshot: Equatable, Codable {
    let mode: CoreMode
    let allowLan: Bool
    let ipv6: Bool
    let tcpConcurrent: Bool
    let tunEnabled: Bool
    let logLevel: String
    let port: String
    let socksPort: String
    let mixedPort: String
    let redirPort: String
    let tproxyPort: String

    private enum CodingKeys: String, CodingKey {
        case mode
        case allowLan
        case ipv6
        case tcpConcurrent
        case tunEnabled
        case logLevel
        case port
        case socksPort
        case mixedPort
        case redirPort
        case tproxyPort
    }

    init(config: ConfigSnapshot) {
        self.mode = CoreMode(rawValue: (config.mode ?? "").lowercased()) ?? .rule
        self.allowLan = config.allowLan ?? false
        self.ipv6 = config.ipv6 ?? false
        self.tcpConcurrent = config.tcpConcurrent ?? false
        self.tunEnabled = config.tunEnabled ?? false
        self.logLevel = ConfigLogLevel(rawValue: config.logLevel ?? "")?.rawValue ?? ConfigLogLevel.info.rawValue
        self.port = config.port.map(String.init) ?? ""
        self.socksPort = config.socksPort.map(String.init) ?? ""
        self.mixedPort = config.mixedPort.map(String.init) ?? ""
        self.redirPort = config.redirPort.map(String.init) ?? ""
        self.tproxyPort = config.tproxyPort.map(String.init) ?? ""
    }

    init(
        mode: CoreMode,
        allowLan: Bool,
        ipv6: Bool,
        tcpConcurrent: Bool,
        tunEnabled: Bool,
        logLevel: String,
        port: String,
        socksPort: String,
        mixedPort: String,
        redirPort: String,
        tproxyPort: String)
    {
        self.mode = mode
        self.allowLan = allowLan
        self.ipv6 = ipv6
        self.tcpConcurrent = tcpConcurrent
        self.tunEnabled = tunEnabled
        self.logLevel = logLevel
        self.port = port
        self.socksPort = socksPort
        self.mixedPort = mixedPort
        self.redirPort = redirPort
        self.tproxyPort = tproxyPort
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.mode = try container.decodeIfPresent(CoreMode.self, forKey: .mode) ?? .rule
        self.allowLan = try container.decode(Bool.self, forKey: .allowLan)
        self.ipv6 = try container.decode(Bool.self, forKey: .ipv6)
        self.tcpConcurrent = try container.decodeIfPresent(Bool.self, forKey: .tcpConcurrent) ?? false
        self.tunEnabled = try container.decodeIfPresent(Bool.self, forKey: .tunEnabled) ?? false
        self.logLevel = try container.decode(String.self, forKey: .logLevel)
        self.port = try container.decode(String.self, forKey: .port)
        self.socksPort = try container.decode(String.self, forKey: .socksPort)
        self.mixedPort = try container.decode(String.self, forKey: .mixedPort)
        self.redirPort = try container.decode(String.self, forKey: .redirPort)
        self.tproxyPort = try container.decode(String.self, forKey: .tproxyPort)
    }
}

extension EditableSettingsSnapshot {
    func withTunEnabled(_ enabled: Bool) -> EditableSettingsSnapshot {
        EditableSettingsSnapshot(
            mode: self.mode,
            allowLan: self.allowLan,
            ipv6: self.ipv6,
            tcpConcurrent: self.tcpConcurrent,
            tunEnabled: enabled,
            logLevel: self.logLevel,
            port: self.port,
            socksPort: self.socksPort,
            mixedPort: self.mixedPort,
            redirPort: self.redirPort,
            tproxyPort: self.tproxyPort)
    }
}

struct SystemProxyPorts: Codable, Equatable, Sendable {
    let httpPort: Int?
    let httpsPort: Int?
    let socksPort: Int?

    static let disabled = SystemProxyPorts(httpPort: nil, httpsPort: nil, socksPort: nil)

    var hasEnabledPort: Bool {
        self.httpPort != nil || self.httpsPort != nil || self.socksPort != nil
    }

    var primaryPort: Int? {
        self.httpPort ?? self.httpsPort ?? self.socksPort
    }
}

extension EditableSettingsSnapshot {
    func withProxyPorts(_ ports: ProxyPortValues) -> EditableSettingsSnapshot {
        EditableSettingsSnapshot(
            mode: self.mode,
            allowLan: self.allowLan,
            ipv6: self.ipv6,
            tcpConcurrent: self.tcpConcurrent,
            tunEnabled: self.tunEnabled,
            logLevel: self.logLevel,
            port: String(ports.port),
            socksPort: String(ports.socksPort),
            mixedPort: String(ports.mixedPort),
            redirPort: String(ports.redirPort),
            tproxyPort: String(ports.tproxyPort))
    }
}
