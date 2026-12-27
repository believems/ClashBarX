import Foundation

/// 件H（mh567 3ec72ab9 移植）：配置应用编排的结果三态，供 ProcessReloadCoordinator 判定重试节奏。
enum ConfigApplicationOutcome {
    case skipped
    case applied
    case partial
    case failed
}
