import Darwin
import Foundation
import ProxyHelperShared

enum CoreLifecycleStatus: Equatable {
    case stopped
    case starting
    case running(pid: Int32)
    case failed(reason: String)
}

/// 件G（CORE_UPGRADE_SPEC r11）：受管内核异常退出的上报——退出进程身份（pid＋
/// 启动时间）与本次启动的代次。MainActor 侧据此核对「退出的就是当前登记的那个
/// 进程、且属于当前代次」，旧进程的延迟回调不得清洗或改写新会话的状态。
struct ManagedCoreTerminationReport: Sendable, Equatable {
    let exitCode: Int32
    let pid: Int32
    /// 进程启动时间（微秒，自启动时快照取得；取不到为 nil）。
    let startTime: UInt64?
    /// 本次启动的代次（每次成功启动递增）。
    let launchGeneration: UInt64
}

protocol MihomoControlling: AnyObject, Sendable {
    var status: CoreLifecycleStatus { get }
    var isRunning: Bool { get }
    var detectedBinaryPath: String? { get }
    /// 件G：最近一次成功启动的代次（供 AppViewModel 登记会话身份与核对旧回调）。
    var currentLaunchGeneration: UInt64 { get }
    /// workingDirectory 为 nil 时从 configPath 推导；规则覆写生成的运行时配置不在原目录，需要显式传原配置的工作目录。
    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws
    @discardableResult
    func startAsync(configPath: String, workingDirectory: URL?, controller: String) async throws
        -> CoreLifecycleStatus
    func stop()
    func stopAsync() async
    @discardableResult
    func restartAsync(configPath: String, workingDirectory: URL?, controller: String) async throws
        -> CoreLifecycleStatus

    func validateConfig(configPath: String, workingDirectory: URL?) async throws
    /// 件B 试跑：指定候选内核二进制做 mihomo -t；binaryPath 为 nil 时与上一个方法等价。
    func validateConfigAsync(configPath: String, workingDirectory: URL?, binaryPath: String?) async throws
    @discardableResult
    func start(configPath: String, workingDirectory: URL?, controller: String) async throws -> CoreLifecycleStatus
    func stopImmediately()
    @discardableResult
    func restart(configPath: String, workingDirectory: URL?, controller: String) async throws
        -> CoreLifecycleStatus
    /// 有界等待控制器端口无活 LISTEN（吸收内核停止后 LISTEN 回收的毫秒级滞后）。
    /// 返回是否在超时内变为无监听。
    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool
}

extension MihomoControlling {
    /// 件G：缺省代次为 0（不参与身份核对的替身与旧实现）。
    var currentLaunchGeneration: UInt64 { 0 }

    func validateConfig(configPath: String, workingDirectory: URL? = nil) async throws {
        try await self.validateConfigAsync(configPath: configPath, workingDirectory: workingDirectory)
    }

    /// 缺省实现按托管内核校验（替身与不参与试跑的实现保持旧行为）。
    func validateConfigAsync(configPath: String, workingDirectory: URL?, binaryPath: String?) async throws {
        guard binaryPath == nil else {
            throw NSError(
                domain: "ClashBar.Core",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "Candidate core validation is not supported by this controller"])
        }
        try await self.validateConfigAsync(configPath: configPath, workingDirectory: workingDirectory)
    }

    @discardableResult
    func start(
        configPath: String,
        workingDirectory: URL? = nil,
        controller: String) async throws -> CoreLifecycleStatus
    {
        try await self.startAsync(configPath: configPath, workingDirectory: workingDirectory, controller: controller)
    }

    func stopImmediately() {
        self.stop()
    }

    func stop() async {
        await self.stopAsync()
    }

    @discardableResult
    func restart(
        configPath: String,
        workingDirectory: URL? = nil,
        controller: String) async throws -> CoreLifecycleStatus
    {
        try await self.restartAsync(configPath: configPath, workingDirectory: workingDirectory, controller: controller)
    }
}

enum MihomoBinaryResolutionError: LocalizedError {
    case binaryNotFound(expectedDirectory: String)

    var errorDescription: String? {
        switch self {
        case let .binaryNotFound(expectedDirectory):
            "mihomo binary not found. Expected an executable named 'mihomo' in \(expectedDirectory)."
        }
    }
}

/// 进程在 run() 前后瞬间退出：启动按失败计并抛出（退出上报走既有
/// handleProcessTermination 路径，状态不发布 running）。
enum MihomoProcessLaunchError: LocalizedError, Equatable {
    case exitedDuringLaunch(exitCode: Int32)

    var errorDescription: String? {
        switch self {
        case let .exitedDuringLaunch(exitCode):
            "mihomo exited during launch (exit code \(exitCode))."
        }
    }
}

enum MihomoConfigValidationError: LocalizedError {
    case launchFailed(String)
    case timedOut(seconds: Int, details: String)
    case failed(exitCode: Int32, details: String)

    var errorDescription: String? {
        switch self {
        case let .launchFailed(message):
            return message
        case let .timedOut(seconds, details):
            let normalizedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)
            if normalizedDetails.isEmpty {
                return "mihomo -t timed out after \(seconds) seconds."
            }
            return "mihomo -t timed out after \(seconds) seconds.\n\(normalizedDetails)"
        case let .failed(exitCode, details):
            let normalizedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)
            if normalizedDetails.isEmpty {
                return "mihomo -t exited with code \(exitCode)."
            }
            return normalizedDetails
        }
    }
}

private final class LogFloodGate: @unchecked Sendable {
    private let maxLinesPerWindow = 200
    private let windowNanoseconds: UInt64 = 1_000_000_000
    private var windowStart: UInt64 = 0
    private var emitted = 0
    private var dropped = 0
    private var lastLine: String?

    func accept(_ lines: [String], now: UInt64 = DispatchTime.now().uptimeNanoseconds) -> [String] {
        var accepted: [String] = []
        for line in lines {
            if now &- self.windowStart >= self.windowNanoseconds {
                if self.dropped > 0 {
                    accepted.append("[mihomo log] dropped \(self.dropped) flooding lines")
                }
                self.windowStart = now
                self.emitted = 0
                self.dropped = 0
                self.lastLine = nil
            }
            guard line != self.lastLine, self.emitted < self.maxLinesPerWindow else {
                self.dropped += 1
                continue
            }
            self.lastLine = line
            self.emitted += 1
            accepted.append(line)
        }
        return accepted
    }
}

/// 内核输出按 \n 切行；未到上限的残行跨块累积，超过单行上限的部分丢弃并加截断标记
/// （内核无换行狂刷时残行缓冲不再无限增长）。
final class LineAccumulator: @unchecked Sendable {
    static let maxLineBytes = 4096
    static let truncationMarker = " ...[truncated]"

    private var carry = Data()
    private var isTruncated = false

    func append(_ data: Data) -> [String] {
        var lines: [String] = []
        var start = data.startIndex
        while let newlineIndex = data[start...].firstIndex(of: 0x0A) {
            self.absorb(data[start..<newlineIndex])
            if let line = self.takeLine() {
                lines.append(line)
            }
            start = data.index(after: newlineIndex)
        }
        self.absorb(data[start...])
        return lines
    }

    func flushRemaining() -> String? {
        guard !self.carry.isEmpty else { return nil }
        return self.takeLine()
    }

    private func absorb(_ fragment: Data) {
        let room = Self.maxLineBytes - self.carry.count
        if fragment.count <= room {
            self.carry.append(contentsOf: fragment)
            return
        }

        // 收到字符边界为止：第一个被丢弃的字节若是 UTF-8 续字节（10xxxxxx），说明它所在的字符
        // 跨过了截断点，整字符一起舍去，免得残行以残缺序列结尾而解码失败。
        var kept = room
        while kept > 0, (fragment[fragment.index(fragment.startIndex, offsetBy: kept)] & 0xC0) == 0x80 {
            kept -= 1
        }
        self.carry.append(contentsOf: fragment.prefix(kept))
        self.isTruncated = true
    }

    private func takeLine() -> String? {
        defer {
            self.carry.removeAll(keepingCapacity: true)
            self.isTruncated = false
        }
        if self.isTruncated {
            return Self.normalize(self.carry).map { $0 + Self.truncationMarker }
        }
        return Self.normalize(self.carry)
    }

    private static func normalize(_ data: Data) -> String? {
        guard let raw = String(data: data, encoding: .utf8) else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private final class ProcessOutputBox: @unchecked Sendable {
    private let lock = NSLock()
    private var data = Data()

    func store(_ data: Data) {
        self.lock.withLock {
            self.data = data
        }
    }

    func load() -> Data {
        self.lock.withLock {
            self.data
        }
    }
}

final class MihomoProcessManager: MihomoControlling, @unchecked Sendable {
    private(set) var status: CoreLifecycleStatus = .stopped
    private var process: Process?
    private var stdoutHandle: FileHandle?
    private var stderrHandle: FileHandle?
    private var intentionalStop = false
    private var activeController: String?
    /// 件G：当前代次与最近启动进程的启动时间（身份信息），均由 lock 保护。
    /// 代次在 run() 之前预递增（退出回调可能先于 run() 返回触发，须按新代次上报）；
    /// run() 抛错时回滚。
    private var launchGeneration: UInt64 = 0
    private var activeStartTime: UInt64?
    private let lock = NSLock()
    private let fileManager: FileManager
    private let workingDirectoryManager: WorkingDirectoryManager
    private let lifecycleQueue: DispatchQueue
    private let validationQueue: DispatchQueue
    /// stopImmediately 排空时的死锁防御：标记当前正在 lifecycleQueue 上执行。
    private static let lifecycleQueueKey = DispatchSpecificKey<UInt8>()
    private let configValidationTimeout: TimeInterval
    private let controllerPortProbe: @Sendable (String) -> ControllerPortProbeResult

    var onLog: ((String) -> Void)?
    var onTermination: ((ManagedCoreTerminationReport) -> Void)?

    /// 件G：最近一次成功启动的代次（启动时在 lock 内递增）。
    var currentLaunchGeneration: UInt64 {
        self.lock.withLock { self.launchGeneration }
    }

    var detectedBinaryPath: String? {
        try? self.resolveMihomoBinary()
    }

    /// Off-main-thread variant of `detectedBinaryPath`.
    ///
    /// Resolution can copy bundled assets and run `gunzip`, which on first launch
    /// takes long enough to be visible if performed on the main actor.
    func detectedBinaryPathAsync() async -> String? {
        await withCheckedContinuation { continuation in
            self.validationQueue.async {
                continuation.resume(returning: try? self.resolveMihomoBinary())
            }
        }
    }

    var isRunning: Bool {
        self.lock.withLock {
            self.process?.isRunning == true
        }
    }

    init(
        workingDirectoryManager: WorkingDirectoryManager = WorkingDirectoryManager(),
        fileManager: FileManager = .default,
        configValidationTimeout: TimeInterval = 10,
        lifecycleQueue: DispatchQueue? = nil,
        validationQueue: DispatchQueue? = nil,
        controllerPortProbe: @escaping @Sendable (String) -> ControllerPortProbeResult = ControllerPortProbe.probe)
    {
        self.workingDirectoryManager = workingDirectoryManager
        self.fileManager = fileManager
        self.configValidationTimeout = configValidationTimeout
        self.controllerPortProbe = controllerPortProbe
        self.lifecycleQueue = lifecycleQueue
            ?? DispatchQueue(label: "com.clashbar.mihomo-process.operations", qos: .userInitiated)
        self.validationQueue = validationQueue
            ?? DispatchQueue(label: "com.clashbar.mihomo-process.validation", qos: .userInitiated)
        self.lifecycleQueue.setSpecific(key: Self.lifecycleQueueKey, value: 1)
    }

    deinit {
        stop()
    }

    /// 件B 试跑：binaryPath 指定候选内核二进制（校验文件安全属性后使用）；nil 时解析托管内核。
    func validateConfig(configPath: String, workingDirectory: URL? = nil, binaryPath: String? = nil) throws {
        let binary = try binaryPath.map { candidate -> String in
            try self.validateBinarySecurity(at: candidate)
            return candidate
        } ?? self.resolveMihomoBinary()

        let workingDirectoryURL = workingDirectory ?? Self.resolveWorkingDirectoryURL(configPath: configPath)

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: binary)
        proc.currentDirectoryURL = workingDirectoryURL
        proc.arguments = ["-d", workingDirectoryURL.path, "-f", configPath, "-t"]

        let outputPipe = Pipe()
        proc.standardOutput = outputPipe
        proc.standardError = outputPipe
        let outputBox = ProcessOutputBox()
        let outputDrainGroup = DispatchGroup()
        outputDrainGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
            outputBox.store(outputData)
            outputDrainGroup.leave()
        }

        do {
            try proc.run()
        } catch {
            throw MihomoConfigValidationError.launchFailed("Failed to run mihomo -t: \(error.localizedDescription)")
        }

        let didExit = self.waitForProcessExit(proc, timeout: self.configValidationTimeout)
        if !didExit {
            self.onLog?("[mihomo config test] timeout after \(self.normalizedValidationTimeoutSeconds())s")
            proc.terminate()
            if !self.waitForProcessExit(proc, timeout: 1.0) {
                _ = Darwin.kill(proc.processIdentifier, SIGKILL)
                _ = self.waitForProcessExit(proc, timeout: 0.5)
            }
        }

        _ = outputDrainGroup.wait(timeout: .now() + 1.0)
        let outputData = outputBox.load()
        let outputText = String(data: outputData, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard didExit else {
            throw MihomoConfigValidationError.timedOut(
                seconds: self.normalizedValidationTimeoutSeconds(),
                details: outputText)
        }

        guard proc.terminationStatus == 0 else {
            throw MihomoConfigValidationError.failed(exitCode: proc.terminationStatus, details: outputText)
        }

        if !outputText.isEmpty {
            self.onLog?("[mihomo config test] \(outputText)")
        }
    }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {
        try await self.runBlockingOperation(on: self.validationQueue) {
            try self.validateConfig(configPath: configPath, workingDirectory: workingDirectory)
        }
    }

    func validateConfigAsync(configPath: String, workingDirectory: URL?, binaryPath: String?) async throws {
        try await self.runBlockingOperation(on: self.validationQueue) {
            try self.validateConfig(configPath: configPath, workingDirectory: workingDirectory, binaryPath: binaryPath)
        }
    }

    /// 只在明确无监听时放行，不把连接超时或系统调用失败当成端口空闲。
    private func checkControllerPort(_ controller: String) throws {
        guard let parts = URLComponents(string: "http://\(controller)"),
              parts.host != nil, let port = parts.port, (1...65535).contains(port)
        else { throw LocalControllerError.invalidAddress }
        for attempt in 0..<3 {
            switch self.controllerPortProbe(controller) {
            case .available:
                return
            case let .failed(code):
                self.onLog?("[controller port] probe \(controller) failed: \(String(cString: strerror(code)))")
                throw LocalControllerError.probeFailed(code)
            case .occupied:
                if attempt < 2 {
                    usleep(150_000)
                }
            }
        }
        self.onLog?("[controller port] \(controller) has an active listener")
        throw LocalControllerError.unavailablePort
    }

    @discardableResult
    private func waitForControllerPortRelease(_ controller: String, timeout: TimeInterval) throws -> Bool {
        let deadline = ContinuousClock.now + .seconds(timeout)
        repeat {
            switch self.controllerPortProbe(controller) {
            case .available: return true
            case let .failed(code): throw LocalControllerError.probeFailed(code)
            case .occupied: break
            }
            if ContinuousClock.now >= deadline { return false }
            usleep(100_000)
        } while true
    }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        let deadline = ContinuousClock.now + .seconds(timeout)
        repeat {
            try Task.checkCancellation()
            let result = try await self.runBlockingOperation(on: self.lifecycleQueue) {
                self.controllerPortProbe(controller)
            }
            switch result {
            case .available: return true
            case let .failed(code): throw LocalControllerError.probeFailed(code)
            case .occupied: break
            }
            if ContinuousClock.now >= deadline { return false }
            try await Task.sleep(for: .milliseconds(100))
        } while true
    }

    func start(configPath: String, workingDirectory: URL? = nil, controller: String) throws -> CoreLifecycleStatus {
        if let runningPid = lock.withLock({ process?.isRunning == true ? process?.processIdentifier : nil }) {
            return .running(pid: runningPid)
        }
        try self.checkControllerPort(controller)

        self.lock.withLock {
            self.intentionalStop = false
            self.status = .starting
        }

        let binary = try resolveMihomoBinary()
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: binary)

        let workingDirectoryURL = workingDirectory ?? Self.resolveWorkingDirectoryURL(configPath: configPath)
        proc.currentDirectoryURL = workingDirectoryURL

        let args = ["-d", workingDirectoryURL.path, "-f", configPath, "-ext-ctl", controller]
        proc.arguments = args

        let stdout = Pipe()
        let stderr = Pipe()
        proc.standardOutput = stdout
        proc.standardError = stderr

        self.wireLogPipe(stdout.fileHandleForReading)
        self.wireLogPipe(stderr.fileHandleForReading)

        proc.terminationHandler = { [weak self] terminatedProcess in
            guard let self else { return }
            let code = terminatedProcess.terminationStatus
            self.handleProcessTermination(terminatedProcess, code: code)
        }

        // 预登记先于 run()：进程身份、管道句柄与代次在同一锁临界区登记完毕——
        // 退出回调可能在 run() 返回前触发，晚于回调的登记会被身份核对丢弃，
        // 这次退出就整个丢了（状态卡 running、件G 退出上报不触发）。
        // run() 之后原子核对「登记未被退出回调消费 && 进程仍在运行」才发布
        // running；已退出的进程绝不发布成 running。
        self.lock.withLock {
            self.releasePipeHandlesLocked()
            self.stdoutHandle = stdout.fileHandleForReading
            self.stderrHandle = stderr.fileHandleForReading
            self.process = proc
            self.launchGeneration += 1
            self.activeController = controller
            self.activeStartTime = nil
        }

        do {
            try proc.run()
        } catch {
            // run() 抛错：进程从未运行，退出回调不会到来；回滚预登记。
            let reason = "Failed to launch mihomo: \(error.localizedDescription)"
            self.lock.withLock {
                if self.process === proc {
                    self.process = nil
                    self.launchGeneration &-= 1
                }
                self.status = .failed(reason: reason)
                self.intentionalStop = false
                self.releasePipeHandlesLocked()
            }
            self.onLog?("[mihomo error] \(reason)")
            throw error
        }

        // 件G：启动成功即取得进程身份快照（供退出上报核对）。
        let identity = CoreProcessIdentity.snapshot(pid: proc.processIdentifier)
        let published = self.lock.withLock { () -> Bool in
            guard self.process === proc, proc.isRunning else { return false }
            self.status = .running(pid: proc.processIdentifier)
            self.activeStartTime = identity?.startTime
            return true
        }

        guard published else {
            // 启动即退出（回调已消费登记或即将触发）：走既有退出上报路径，
            // 幂等地补一次（未消费时生成上报，已消费则空转）。
            self.handleProcessTermination(proc, code: proc.terminationStatus)
            self.onLog?("[mihomo error] mihomo exited during launch (exit code \(proc.terminationStatus))")
            throw MihomoProcessLaunchError.exitedDuringLaunch(exitCode: proc.terminationStatus)
        }

        let startMessage =
            "[mihomo started] pid=\(proc.processIdentifier) " +
            "controller=\(controller) " +
            "binary=\(binary) " +
            "workdir=\(workingDirectoryURL.path)"
        self.onLog?(startMessage)
        return self.status
    }

    @discardableResult
    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        try await self.runBlockingOperation(on: self.lifecycleQueue) {
            try self.start(configPath: configPath, workingDirectory: workingDirectory, controller: controller)
        }
    }

    func stop() {
        let (running, controller): (Process?, String?) = self.lock.withLock {
            self.intentionalStop = true
            return (self.process, self.activeController)
        }

        func finish(_ process: Process) {
            self.handleProcessTermination(process, code: process.terminationStatus)
            if let controller {
                do {
                    try self.waitForControllerPortRelease(controller, timeout: 1.5)
                } catch {
                    self.onLog?("[controller port] release probe failed: \(error)")
                }
            }
        }

        guard let running else {
            self.lock.withLock {
                self.status = .stopped
                self.intentionalStop = false
                self.releasePipeHandlesLocked()
            }
            return
        }

        guard running.isRunning else {
            finish(running)
            return
        }

        self.onLog?("[mihomo stop] terminate signal sent pid=\(running.processIdentifier)")
        running.terminate()

        if self.waitForProcessExit(running, timeout: 2.0) {
            finish(running)
            return
        }

        self.onLog?("[mihomo stop] force kill pid=\(running.processIdentifier)")
        _ = Darwin.kill(running.processIdentifier, SIGKILL)
        _ = self.waitForProcessExit(running, timeout: 1.0)
        finish(running)
    }

    func stopImmediately() {
        // 先同步排空生命周期队列：已排队/在途的启动先执行完，再在本队列上停止——
        // 否则应用退出时排在队列里的启动会在退出后把内核拉起来成孤儿。
        // sync 会阻塞至队列排空（含一个在途 start 的自身耗时），本方法不得在
        // lifecycleQueue 自身上调用（sync 自等待会死锁）；检测到已在队列上时
        // 退化为直接停止，防御未来的调用路径。
        if DispatchQueue.getSpecific(key: Self.lifecycleQueueKey) != nil {
            self.stop()
        } else {
            self.lifecycleQueue.sync { self.stop() }
        }

        let running: Process? = self.lock.withLock {
            self.intentionalStop = true
            return self.process
        }

        guard let running, running.isRunning else {
            self.lock.withLock {
                self.status = .stopped
                self.intentionalStop = false
                self.releasePipeHandlesLocked()
            }
            return
        }

        self.onLog?("[mihomo stop] terminate signal sent pid=\(running.processIdentifier)")
        running.terminate()

        // Bounded shutdown: give mihomo a short grace period to exit, then force
        // kill so the child is never orphaned when the app goes away. This runs
        // on the main thread during quit, hence the much tighter budget than
        // the regular stop() path (2s + 1s).
        if self.waitForProcessExit(running, timeout: 0.4) {
            self.handleProcessTermination(running, code: running.terminationStatus)
            return
        }

        self.onLog?("[mihomo stop] force kill pid=\(running.processIdentifier)")
        _ = Darwin.kill(running.processIdentifier, SIGKILL)
        _ = self.waitForProcessExit(running, timeout: 0.2)
        self.handleProcessTermination(running, code: running.terminationStatus)
    }

    func stopAsync() async {
        await self.runBlockingOperation(on: self.lifecycleQueue) {
            self.stop()
        }
    }

    @discardableResult
    func restart(configPath: String, workingDirectory: URL? = nil, controller: String) throws -> CoreLifecycleStatus {
        self.stop()
        return try self.start(configPath: configPath, workingDirectory: workingDirectory, controller: controller)
    }

    @discardableResult
    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        try await self.runBlockingOperation(on: self.lifecycleQueue) {
            try self.restart(configPath: configPath, workingDirectory: workingDirectory, controller: controller)
        }
    }

    private func handleProcessTermination(_ terminatedProcess: Process, code: Int32) {
        let outcome = self.lock.withLock { () -> (
            handled: Bool,
            intentional: Bool,
            neverPublishedRunning: Bool,
            report: ManagedCoreTerminationReport?) in
            guard let current = process, current === terminatedProcess else {
                return (false, false, false, nil)
            }

            let intentional = self.intentionalStop
            // 启动即退出（run() 前后瞬间死亡、从未发布过 running）：只清理状态，
            // 不走退出上报——start() 抛 MihomoProcessLaunchError 是调用方的唯一
            // 通知（件G D8：启动抛错由恢复任务消费结果，不依赖再收到退出回调），
            // 双通道通知会让用户同时看到启动失败与「内核已退出」两个提示。
            // 须在改写 status 之前读：发布过 running 的进程退出走正常上报路径。
            let neverPublishedRunning: Bool = {
                if case .running = self.status { return false }
                return true
            }()
            self.intentionalStop = false
            self.process = nil
            self.status = .stopped
            // 件G：只有当前进程的退出才生成上报；身份与代次取自启动时登记的值。
            let report = ManagedCoreTerminationReport(
                exitCode: code,
                pid: terminatedProcess.processIdentifier,
                startTime: self.activeStartTime,
                launchGeneration: self.launchGeneration)
            self.activeStartTime = nil
            self.releasePipeHandlesLocked()
            return (true, intentional, neverPublishedRunning, report)
        }

        guard outcome.handled, let report = outcome.report else { return }

        if outcome.intentional {
            self.onLog?("[mihomo stopped] exit=\(code)")
        } else if outcome.neverPublishedRunning {
            self.onLog?("[mihomo terminated before running] pid=\(report.pid) exit=\(code)")
        } else {
            self.onLog?("[mihomo terminated] pid=\(report.pid) exit=\(code)")
            self.onTermination?(report)
        }
    }

    private func waitForProcessExit(_ process: Process, timeout: TimeInterval) -> Bool {
        // 单调时钟计超时（件G 同款口径）：Date() 会随系统时间跳变改变等待语义。
        let deadline = ContinuousClock.now + .seconds(timeout)
        while process.isRunning, ContinuousClock.now < deadline {
            usleep(50000)
        }
        return !process.isRunning
    }

    private func runBlockingOperation<Value: Sendable>(
        on queue: DispatchQueue,
        _ operation: @escaping @Sendable () throws -> Value) async throws -> Value
    {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    try continuation.resume(returning: operation())
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func runBlockingOperation(
        on queue: DispatchQueue,
        _ operation: @escaping @Sendable () -> Void) async
    {
        await withCheckedContinuation { continuation in
            queue.async {
                operation()
                continuation.resume()
            }
        }
    }

    private func normalizedValidationTimeoutSeconds() -> Int {
        max(1, Int(self.configValidationTimeout.rounded(.awayFromZero)))
    }

    private func resolveMihomoBinary() throws -> String {
        try self.workingDirectoryManager.bootstrapDirectories(fileManager: self.fileManager)

        let managedBinaryPath = self.workingDirectoryManager.managedMihomoBinaryURL.path

        if self.fileManager.fileExists(atPath: managedBinaryPath) {
            try self.ensureExecutableIfNeeded(at: managedBinaryPath)
            if self.fileManager.isExecutableFile(atPath: managedBinaryPath) {
                try self.validateBinarySecurity(at: managedBinaryPath)
                return managedBinaryPath
            }
        }

        if let bundledBinaryPath = self.firstBundledExecutableBinaryPath() {
            try self.validateBinarySecurity(at: bundledBinaryPath)
            let migratedBinaryPath = try self.copyBundledBinaryToManagedCore(
                bundledPath: bundledBinaryPath,
                managedPath: managedBinaryPath)
            try self.validateBinarySecurity(at: migratedBinaryPath)
            return migratedBinaryPath
        }

        guard let bundledCompressedBinaryPath = self.firstBundledCompressedBinaryPath() else {
            throw MihomoBinaryResolutionError.binaryNotFound(
                expectedDirectory: self.workingDirectoryManager.coreDirectoryURL.path)
        }

        try self.validateBinarySecurity(at: bundledCompressedBinaryPath)
        let migratedBinaryPath = try self.decompressBundledBinaryToManagedCore(
            compressedPath: bundledCompressedBinaryPath,
            managedPath: managedBinaryPath)
        try self.validateBinarySecurity(at: migratedBinaryPath)
        return migratedBinaryPath
    }

    private func firstBundledExecutableBinaryPath() -> String? {
        for candidate in self.bundledBinaryCandidates() where self.fileManager.isExecutableFile(atPath: candidate) {
            return candidate
        }
        return nil
    }

    private func firstBundledCompressedBinaryPath() -> String? {
        for candidate in self.bundledCompressedBinaryCandidates() where self.fileManager.fileExists(atPath: candidate) {
            return candidate
        }
        return nil
    }

    private func bundledBinaryCandidates() -> [String] {
        Self.bundledBinaryCandidates(binaryName: "mihomo")
    }

    private func bundledCompressedBinaryCandidates() -> [String] {
        Self.bundledBinaryCandidates(binaryName: "mihomo.gz")
    }

    private static func bundledBinaryCandidates(binaryName: String) -> [String] {
        let resourceRoots = AppResourceBundleLocator.candidateResourceRoots()
        let relativeLayouts = ["bin/\(binaryName)", "Resources/bin/\(binaryName)", binaryName]

        var deduplicated: [String] = []
        var seen = Set<String>()
        for root in resourceRoots {
            for relative in relativeLayouts {
                let normalized = root.appendingPathComponent(relative).standardizedFileURL.path
                if seen.insert(normalized).inserted {
                    deduplicated.append(normalized)
                }
            }
        }
        return deduplicated
    }

    private func copyBundledBinaryToManagedCore(bundledPath: String, managedPath: String) throws -> String {
        if self.fileManager.fileExists(atPath: managedPath) {
            try self.fileManager.removeItem(atPath: managedPath)
        }

        do {
            try self.fileManager.copyItem(atPath: bundledPath, toPath: managedPath)
            self.onLog?("[mihomo binary] copied bundled core to \(managedPath)")
            try self.ensureExecutableIfNeeded(at: managedPath)
            return managedPath
        } catch {
            throw NSError(
                domain: "ClashBar.Core",
                code: 500,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "failed to migrate mihomo binary to \(managedPath): \(error.localizedDescription)",
                ])
        }
    }

    private func decompressBundledBinaryToManagedCore(compressedPath: String, managedPath: String) throws -> String {
        let temporaryPath = managedPath + ".tmp"
        if self.fileManager.fileExists(atPath: temporaryPath) {
            try self.fileManager.removeItem(atPath: temporaryPath)
        }
        if self.fileManager.fileExists(atPath: managedPath) {
            try self.fileManager.removeItem(atPath: managedPath)
        }

        self.fileManager.createFile(atPath: temporaryPath, contents: nil)
        let outputURL = URL(fileURLWithPath: temporaryPath)
        let outputHandle = try FileHandle(forWritingTo: outputURL)
        let errorPipe = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/gunzip")
        process.arguments = ["-c", compressedPath]
        process.standardOutput = outputHandle
        process.standardError = errorPipe

        do {
            try process.run()
            process.waitUntilExit()
            try outputHandle.close()

            guard process.terminationStatus == 0 else {
                let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                let errorText = String(data: errorData, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? "unknown error"
                try? self.fileManager.removeItem(atPath: temporaryPath)
                throw NSError(
                    domain: "ClashBar.Core",
                    code: 500,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "failed to decompress bundled mihomo binary from \(compressedPath): \(errorText)",
                    ])
            }

            try self.fileManager.moveItem(atPath: temporaryPath, toPath: managedPath)
            self.onLog?("[mihomo binary] decompressed bundled core to \(managedPath)")
            try self.ensureExecutableIfNeeded(at: managedPath)
            return managedPath
        } catch {
            try? outputHandle.close()
            try? self.fileManager.removeItem(atPath: temporaryPath)
            if let error = error as NSError?, error.domain == "ClashBar.Core" {
                throw error
            }
            throw NSError(
                domain: "ClashBar.Core",
                code: 500,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "failed to migrate compressed mihomo binary to \(managedPath): \(error.localizedDescription)",
                ])
        }
    }

    private func ensureExecutableIfNeeded(at path: String) throws {
        guard self.fileManager.fileExists(atPath: path) else {
            throw NSError(
                domain: "ClashBar.Core",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "mihomo binary not found at \(path)"])
        }

        guard !self.fileManager.isExecutableFile(atPath: path) else { return }
        try self.fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path)
    }

    private func validateBinarySecurity(at path: String) throws {
        let url = URL(fileURLWithPath: path)
        let values = try url.resourceValues(forKeys: [.isSymbolicLinkKey, .isRegularFileKey])

        if values.isSymbolicLink == true {
            throw NSError(
                domain: "ClashBar.Core",
                code: 403,
                userInfo: [NSLocalizedDescriptionKey: "mihomo binary path must not be a symbolic link: \(path)"])
        }
        if values.isRegularFile != true {
            throw NSError(
                domain: "ClashBar.Core",
                code: 403,
                userInfo: [NSLocalizedDescriptionKey: "mihomo binary must be a regular file: \(path)"])
        }

        let attrs = try FileManager.default.attributesOfItem(atPath: path)
        let uid = Int(getuid())
        if let owner = attrs[.ownerAccountID] as? NSNumber {
            let ownerID = owner.intValue
            if ownerID != 0, ownerID != uid {
                throw NSError(
                    domain: "ClashBar.Core",
                    code: 403,
                    userInfo: [NSLocalizedDescriptionKey: "mihomo binary owner must be current user or root: \(path)"])
            }
        }

        if let perm = attrs[.posixPermissions] as? NSNumber {
            let mode = perm.intValue
            if (mode & 0o022) != 0 {
                throw NSError(
                    domain: "ClashBar.Core",
                    code: 403,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "mihomo binary permissions are too permissive " +
                            "(writable by group/others): \(path)",
                    ])
            }
        }
    }

    static func resolveWorkingDirectoryURL(configPath: String) -> URL {
        let configDirectoryURL = URL(fileURLWithPath: configPath)
            .standardizedFileURL
            .deletingLastPathComponent()
            .resolvingSymlinksInPath()
        if configDirectoryURL.lastPathComponent == "config" {
            return configDirectoryURL.deletingLastPathComponent()
        }
        return configDirectoryURL
    }

    private func wireLogPipe(_ handle: FileHandle) {
        let accumulator = LineAccumulator()
        let gate = LogFloodGate()
        handle.readabilityHandler = { [weak self] readable in
            let data = readable.availableData
            if data.isEmpty {
                if let tail = accumulator.flushRemaining() {
                    self?.onLog?(tail)
                }
                return
            }
            for line in gate.accept(accumulator.append(data)) {
                self?.onLog?(line)
            }
        }
    }

    private func releasePipeHandlesLocked() {
        self.stdoutHandle?.readabilityHandler = nil
        self.stderrHandle?.readabilityHandler = nil
        self.stdoutHandle?.closeFile()
        self.stderrHandle?.closeFile()
        self.stdoutHandle = nil
        self.stderrHandle = nil
    }
}

/// 内核就绪握手决策（纯逻辑）：时间与探测结果注入，驱动方在 AppViewModel。
enum CoreReadinessHandshake {
    static let defaultInterval: TimeInterval = 0.5
    static let defaultTimeout: TimeInterval = 10

    enum Step: Equatable {
        case ready
        case retry(after: TimeInterval)
        case timedOut
        case interrupted
    }

    static func nextStep(
        probeSucceeded: Bool,
        elapsed: TimeInterval,
        cancelled: Bool,
        timeout: TimeInterval = CoreReadinessHandshake.defaultTimeout) -> Step
    {
        if cancelled { return .interrupted }
        if probeSucceeded { return .ready }
        if elapsed >= timeout { return .timedOut }
        return .retry(after: self.defaultInterval)
    }
}

enum LocalControllerError: Error, Equatable {
    case invalidAddress
    case unavailablePort
    case stopFailed
    case probeFailed(Int32)
}
