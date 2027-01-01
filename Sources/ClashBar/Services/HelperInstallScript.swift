import Foundation
import ProxyHelperShared

/// 件N：Helper 安装事务的提交确认握手材料。应用层在调用授权脚本前生成，
/// root 脚本提交后写标记、应用层核对回执；路径位于应用私有临时目录（仅本人可写）。
struct HelperInstallConfirmation: Equatable, Sendable {
    /// root 脚本在提交点之后写出的「待确认」标记路径，应用层等待它出现。
    let markerPath: String
    /// 应用层核对新 Helper 应答通过后写入的回执路径，内容须等于 `nonce`。
    let receiptPath: String
    /// root 脚本每个终态都会写入的状态路径，应用层据此区分结局。
    let statusPath: String
    /// 本次安装的随机数，写入脚本文本并作为回执核对内容，防止回执被提前伪造。
    let nonce: String
}

/// 件N：root 安装脚本的状态汇报词汇（脚本写状态文件首行，应用层解析）。
enum HelperInstallScriptOutcome: String, Sendable {
    case confirmed
    case aborted
    case rolledBack = "rolled-back"
    case rollbackFailed = "rollback-failed"
}

/// 件N：安装脚本的可替换参数，默认值即真实绝对路径；单测重定向到沙箱与假工具。
struct HelperInstallScriptOptions: Equatable, Sendable {
    var sourceBinaryPath: String
    var sourcePlistPath: String

    /// 待写版本串：与编译期 helperVersion 做脚本内一致性比对（防打包／脚本文本错配的
    /// 内部守卫）。打包产物没有独立版本文件，这不是跨来源校验（评审 I2 口径）。
    var expectedHelperVersion: String = .init(ProxyHelperConstants.helperVersion)
    var helperToolsDirectory: String = "/Library/PrivilegedHelperTools"
    var launchDaemonsDirectory: String = "/Library/LaunchDaemons"
    var serviceName: String = ProxyHelperConstants.machServiceName
    var legacyServiceName: String = ProxyHelperConstants.legacyServiceName
    var backupDirectoryName: String = ".clashbarx-helper-previous"
    /// 内层作业工作目录的父目录：脚本用 mktemp -d 在其下创建 root 属主、0700 的
    /// 私有工作目录（评审 C1——内层脚本与哨兵文件不得落在 /tmp 这类全局可写路径）。
    var installJobTempDirectory: String = "/var/tmp"
    var launchctlPath: String = "/bin/launchctl"
    var plutilPath: String = "/usr/bin/plutil"
    var xattrPath: String = "/usr/bin/xattr"
    var filePath: String = "/usr/bin/file"
    var grepPath: String = "/usr/bin/grep"
    var chownPath: String = "/usr/sbin/chown"
    /// 内层作业 done 文件的轮询上限（每档 0.5 秒），默认 60＝30 秒。
    var jobWaitHalfSeconds: Int = 60
    /// 回执等待上限（每档 0.5 秒），默认 20＝10 秒（D25）。
    var receiptWaitHalfSeconds: Int = 20
    var confirmation: HelperInstallConfirmation?
    var prefixCommands: [String] = []
}

/// 件N：安装脚本的步骤单元，供单测断言步骤先后顺序与回滚分支位置。
struct HelperInstallScriptStep: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case preflight
        case backup
        case rollbackDefinition
        case stopCurrentService
        case legacyCleanup
        case submitInstallJob
        case stageNewFiles
        case replaceBinary
        case replacePlist
        case commitVersionFile
        case verifyAttributes
        case bootstrapKickstart
        case awaitReceipt
        case finishConfirmed
    }

    let kind: Kind
    let text: String
}

/// 件N：一次安装事务的完整脚本蓝图（外层步骤＋内层作业步骤＋拼装结果）。
struct HelperInstallScriptPlan: Equatable, Sendable {
    let steps: [HelperInstallScriptStep]
    let innerSteps: [HelperInstallScriptStep]
    let script: String
}

/// 件N：把 Helper 安装脚本从整段字符串重构为按步骤拼装的生成器。
/// 步骤顺序＝事务顺序：预检 → 备份 → 停旧任务 → legacy 清理 → 暂存并提交 →
/// 属性校验 → bootstrap／kickstart → 写待确认标记 → 等回执 → 报告已确认。
enum HelperInstallScript {
    static func plan(_ options: HelperInstallScriptOptions) -> HelperInstallScriptPlan {
        let innerJobSteps = self.innerSteps()
        var steps: [HelperInstallScriptStep] = [
            HelperInstallScriptStep(kind: .preflight, text: self.preflightText(options)),
            HelperInstallScriptStep(kind: .backup, text: self.backupText()),
            HelperInstallScriptStep(kind: .rollbackDefinition, text: self.rollbackText()),
            HelperInstallScriptStep(kind: .stopCurrentService, text: self.stopCurrentServiceText()),
            HelperInstallScriptStep(kind: .legacyCleanup, text: self.legacyCleanupText()),
            HelperInstallScriptStep(kind: .submitInstallJob, text: self.submitJobText(options, inner: innerJobSteps)),
            HelperInstallScriptStep(kind: .verifyAttributes, text: self.verifyAttributesText()),
            HelperInstallScriptStep(kind: .bootstrapKickstart, text: self.bootstrapKickstartText()),
        ]
        if options.confirmation != nil {
            steps.append(
                HelperInstallScriptStep(kind: .awaitReceipt, text: self.awaitReceiptText(options)))
        }
        steps.append(HelperInstallScriptStep(kind: .finishConfirmed, text: self.finishConfirmedText()))

        let script = self.preambleText(options)
            + steps.map(\.text).joined()
            + "\n"
        return HelperInstallScriptPlan(steps: steps, innerSteps: innerJobSteps, script: script)
    }

    private static func preambleText(_ options: HelperInstallScriptOptions) -> String {
        let quoted = AdministratorShell.shellQuoted
        var lines = options.prefixCommands
        lines.append("set -u")
        lines.append("HTD=\(quoted(options.helperToolsDirectory))")
        lines.append("LDD=\(quoted(options.launchDaemonsDirectory))")
        lines.append("SERVICE=\(quoted(options.serviceName))")
        lines.append("LEGACY_SERVICE=\(quoted(options.legacyServiceName))")
        lines.append("BIN=\"$HTD/$SERVICE\"")
        lines.append("PLIST=\"$LDD/$SERVICE.plist\"")
        lines.append("VERSION_FILE=\"$BIN.version\"")
        lines.append("NEW_BIN=\"$BIN.new\"")
        lines.append("NEW_PLIST=\"$PLIST.new\"")
        lines.append("BACKUP_DIR=\"$HTD/\(options.backupDirectoryName)\"")
        lines.append("BACKUP_STAGE=\"$BACKUP_DIR.staging\"")
        lines.append("JOB_LABEL=\"$SERVICE.install\"")
        lines.append("LEGACY_BIN=\"$HTD/$LEGACY_SERVICE\"")
        lines.append("LEGACY_PLIST=\"$LDD/$LEGACY_SERVICE.plist\"")
        lines.append("LEGACY_VERSION=\"$LEGACY_BIN.version\"")
        lines.append("SRC_BIN=\(quoted(options.sourceBinaryPath))")
        lines.append("SRC_PLIST=\(quoted(options.sourcePlistPath))")
        lines.append("WRITE_VERSION=\(quoted(options.expectedHelperVersion))")
        lines.append("EXPECT_VERSION=\(quoted(String(ProxyHelperConstants.helperVersion)))")
        lines.append("LAUNCHCTL=\(quoted(options.launchctlPath))")
        lines.append("PLUTIL=\(quoted(options.plutilPath))")
        lines.append("XATTR=\(quoted(options.xattrPath))")
        lines.append("FILE_TOOL=\(quoted(options.filePath))")
        lines.append("GREP=\(quoted(options.grepPath))")
        lines.append("CHOWN=\(quoted(options.chownPath))")
        lines.append("JOB_WAIT=\(options.jobWaitHalfSeconds)")
        lines.append("HAS_BACKUP=0")
        lines.append("HAVE_STATUS=0")
        lines.append("HAVE_CONFIRM=0")
        if let confirmation = options.confirmation {
            lines.append("MARKER=\(quoted(confirmation.markerPath))")
            lines.append("RECEIPT=\(quoted(confirmation.receiptPath))")
            lines.append("STATUS_FILE=\(quoted(confirmation.statusPath))")
            lines.append("NONCE=\(quoted(confirmation.nonce))")
            lines.append("RECEIPT_WAIT=\(options.receiptWaitHalfSeconds)")
            lines.append("HAVE_STATUS=1")
            lines.append("HAVE_CONFIRM=1")
        }
        lines.append("report() {")
        lines.append("    if [ \"$HAVE_STATUS\" = 1 ]; then")
        lines.append("        /bin/echo \"$1\" > \"$STATUS_FILE\"")
        lines.append("        if [ -n \"${2:-}\" ]; then")
        lines.append("            /bin/echo \"$2\" >> \"$STATUS_FILE\"")
        lines.append("        fi")
        lines.append("        /bin/chmod 644 \"$STATUS_FILE\" 2>/dev/null || true")
        lines.append("    else")
        lines.append("        # 无状态文件通道（未配确认握手）时，状态词至少留在错误输出里（评审 M3）。")
        lines.append("        /bin/echo \"helper-install-status: $1\" >&2")
        lines.append("    fi")
        lines.append("    exit \"$3\"")
        lines.append("}")
        // C1：内层脚本与 done／out／err 哨兵全部放进 mktemp 创建的 root 私有 0700 工作目录，
        // 不落 /tmp 这类全局可写路径（防抢注／符号链接引导写入）；trap EXIT 统一清理，
        // 覆盖成功、预检中止、回滚、回滚失败等全部退出路径（rm 自身不退出，无递归风险）。
        let workDirectoryTemplate = quoted("\(options.installJobTempDirectory)/clashbarx-helper.XXXXXXXXXXXX")
        lines.append("WORK_DIR=$(/usr/bin/mktemp -d \(workDirectoryTemplate))")
        lines.append("if [ -z \"$WORK_DIR\" ] || [ ! -d \"$WORK_DIR\" ]; then")
        lines.append("    echo \"Helper install failed to create a private work directory.\" >&2")
        lines.append("    report 'aborted' '' 1")
        lines.append("fi")
        lines.append("INNER=\"$WORK_DIR/inner.sh\"")
        lines.append("OUT=\"$WORK_DIR/out\"")
        lines.append("ERR=\"$WORK_DIR/err\"")
        lines.append("DONE=\"$WORK_DIR/done\"")
        lines.append("cleanup() {")
        lines.append("    /bin/rm -rf \"$WORK_DIR\" 2>/dev/null || true")
        lines.append("}")
        lines.append("trap cleanup EXIT")
        // 评审补条 1：SIGKILL 等不可捕获退出会留下陈旧工作目录且 trap 无效。mktemp
        // 成功后即清理同父目录下的陈旧残留——只删命名形态匹配、本进程属主
        // （root 上下文即 root 属主）、且不是本次 WORK_DIR 的目录。
        let parentDirectory = quoted(options.installJobTempDirectory)
        lines.append("CALLER_UID=$(/usr/bin/id -u)")
        lines.append(
            "/usr/bin/find \(parentDirectory) -maxdepth 1 -type d -name 'clashbarx-helper.*' \\")
        lines.append("    -user \"$CALLER_UID\" ! -path \"$WORK_DIR\" -exec /bin/rm -rf {} + 2>/dev/null || true")
        return lines.joined(separator: "\n") + "\n"
    }

    /// N1 预检：在改动任何既有文件之前校验待装件，任一不符即退出且旧件原封不动。
    private static func preflightText(_ options: HelperInstallScriptOptions) -> String {
        """
        # N1 预检：改动任何既有文件之前校验待装件；任一不符即退出，旧 Helper 原封不动。
        if ! "$PLUTIL" -lint "$SRC_PLIST" >/dev/null 2>&1; then
            echo "Helper preflight failed: source plist did not pass plutil -lint." >&2
            report 'aborted' '' 1
        fi
        if ! [ -s "$SRC_BIN" ]; then
            echo "Helper preflight failed: source binary is empty." >&2
            report 'aborted' '' 1
        fi
        if ! "$FILE_TOOL" -b "$SRC_BIN" 2>/dev/null | "$GREP" -q 'Mach-O'; then
            echo "Helper preflight failed: source binary is not a Mach-O file." >&2
            report 'aborted' '' 1
        fi
        # 版本串＝脚本内一致性守卫（待写版本 vs 编译期 helperVersion，防脚本文本错配）；
        # 打包产物没有独立版本文件，不构成跨来源校验。
        if [ "$WRITE_VERSION" != "$EXPECT_VERSION" ]; then
            echo "Helper preflight failed: helper version string mismatch." >&2
            report 'aborted' '' 1
        fi

        """
    }

    /// N2 备份：旧三件套完整才可回滚；先入暂存目录，全部成功后原子换成正式备份目录。
    private static func backupText() -> String {
        """
        # N2 备份：旧三件套完整才可回滚；无旧件（首装）记为无备份。
        /bin/mkdir -p "$HTD" "$LDD"
        if [ -f "$VERSION_FILE" ] && [ -f "$BIN" ] && [ -f "$PLIST" ]; then
            if /bin/rm -rf "$BACKUP_STAGE" &&
                /bin/mkdir -p "$BACKUP_STAGE" &&
                /bin/cp -f "$BIN" "$BACKUP_STAGE/$SERVICE" &&
                /bin/cp -f "$PLIST" "$BACKUP_STAGE/$SERVICE.plist" &&
                /bin/cp -f "$VERSION_FILE" "$BACKUP_STAGE/$SERVICE.version"; then
                /bin/rm -rf "$BACKUP_DIR"
                if ! /bin/mv -f "$BACKUP_STAGE" "$BACKUP_DIR" ||
                    ! "$CHOWN" root:wheel "$BACKUP_DIR" ||
                    ! /bin/chmod 700 "$BACKUP_DIR" ||
                    ! "$CHOWN" root:wheel "$BACKUP_DIR/$SERVICE" "$BACKUP_DIR/$SERVICE.plist" ||
                    ! "$CHOWN" root:wheel "$BACKUP_DIR/$SERVICE.version" ||
                    ! /bin/chmod 755 "$BACKUP_DIR/$SERVICE" ||
                    ! /bin/chmod 644 "$BACKUP_DIR/$SERVICE.plist" ||
                    ! /bin/chmod 644 "$BACKUP_DIR/$SERVICE.version"; then
                    echo "Helper backup finalization failed at $BACKUP_DIR; existing files untouched." >&2
                    report 'aborted' "$BACKUP_DIR" 1
                fi
                HAS_BACKUP=1
            else
                /bin/rm -rf "$BACKUP_STAGE"
                echo "Helper backup failed; existing files untouched." >&2
                report 'aborted' '' 1
            fi
        fi

        """
    }

    /// N4 回滚：恢复备份三件套并重新拉起旧任务；无备份则移除全部新件；
    /// 回滚自身失败时保留备份目录并以 rollback-failed 状态退出，不删除任何一端。
    private static func rollbackText() -> String {
        """
        rollback() {
            echo "Helper install failed: $1" >&2
            "$LAUNCHCTL" bootout "system/$SERVICE" >/dev/null 2>&1 || true
            /bin/rm -f "$NEW_BIN" "$NEW_PLIST"
            if [ "$HAS_BACKUP" = 1 ]; then
                if /bin/cp -f "$BACKUP_DIR/$SERVICE" "$BIN" &&
                    /bin/cp -f "$BACKUP_DIR/$SERVICE.plist" "$PLIST" &&
                    /bin/cp -f "$BACKUP_DIR/$SERVICE.version" "$VERSION_FILE" &&
                    "$CHOWN" root:wheel "$BIN" "$PLIST" "$VERSION_FILE" &&
                    /bin/chmod 755 "$BIN" &&
                    /bin/chmod 644 "$PLIST" &&
                    /bin/chmod 644 "$VERSION_FILE" &&
                    "$LAUNCHCTL" bootstrap system "$PLIST" &&
                    "$LAUNCHCTL" kickstart "system/$SERVICE"; then
                    /bin/rm -rf "$BACKUP_DIR"
                    report 'rolled-back' '' 2
                fi
                echo "Rollback did not complete; backup retained at $BACKUP_DIR." >&2
                report 'rollback-failed' "$BACKUP_DIR" 3
            else
                # 无备份分支的清场失败同样按回滚失败上报，不得误报「已回滚」（评审 M4）；
                # 无备份可留，不报不存在的备份路径（评审补条 2）。
                if /bin/rm -f "$BIN" "$PLIST" "$VERSION_FILE"; then
                    report 'rolled-back' '' 2
                fi
                echo "Rollback did not complete; no backup was taken, new files may remain." >&2
                report 'rollback-failed' '' 3
            fi
        }

        """
    }

    private static func stopCurrentServiceText() -> String {
        """
        # 停当前任务（提交点之前）；回滚时会重新 bootstrap 并 kickstart。
        "$LAUNCHCTL" bootout "system/$SERVICE" >/dev/null 2>&1 || true

        """
    }

    /// N6 保留项：legacy 服务名迁移清理（件G 改名，幂等）。
    private static func legacyCleanupText() -> String {
        """
        "$LAUNCHCTL" bootout "system/$LEGACY_SERVICE" >/dev/null 2>&1 || true
        /bin/rm -f "$LEGACY_BIN" "$LEGACY_PLIST" "$LEGACY_VERSION"

        """
    }

    /// N3 原子替换：落盘仍在 launchctl submit 派生的一次性 root 任务里（osascript
    /// 上下文的 provenance 实证修复，不得回退）；新件先写 .new 暂存名，属主、权限、
    /// quarantine／provenance 清除就绪后依次替换，版本文件最后落盘＝提交点。
    private static func submitJobText(
        _ options: HelperInstallScriptOptions,
        inner: [HelperInstallScriptStep]) -> String
    {
        let innerScript = self.innerScriptText(options, steps: inner)
        return """
        # N3 原子替换：新件先写 .new 暂存名（目标目录内，不落用户可写路径），
        # 属主/权限/xattr 就绪后依次替换二进制与 plist，版本文件最后落盘＝提交点。
        # 工作目录与哨兵文件的清理由 trap cleanup EXIT 统一收口（含全部失败路径）。
        /bin/cat > "$INNER" <<'CLASHBAR_INSTALL_EOF'
        \(innerScript)CLASHBAR_INSTALL_EOF
        if ! "$LAUNCHCTL" submit -l "$JOB_LABEL" -- /bin/sh "$INNER" >"$OUT" 2>"$ERR"; then
            /bin/cat "$ERR" >&2 2>/dev/null || true
            rollback "helper install job could not be submitted"
        fi
        i=0
        while [ ! -f "$DONE" ] && [ "$i" -lt "$JOB_WAIT" ]; do /bin/sleep 0.5; i=$((i+1)); done
        "$LAUNCHCTL" remove "$JOB_LABEL" >/dev/null 2>&1 || true
        if [ ! -f "$DONE" ]; then
            echo "Helper install job did not complete." >&2
            /bin/cat "$ERR" >&2 2>/dev/null || true
            rollback "helper install job timed out"
        fi
        rc=$(/bin/cat "$DONE")
        if [ "$rc" != "0" ]; then
            /bin/cat "$ERR" >&2 2>/dev/null || true
            rollback "helper install job failed"
        fi

        """
    }

    /// N6 保留项：bootstrap 前校验 quarantine／provenance 已清除（launchd 拒载实证）。
    private static func verifyAttributesText() -> String {
        """
        if "$XATTR" -p com.apple.quarantine "$BIN" >/dev/null 2>&1; then
            rollback "quarantine attribute still present on helper binary"
        fi
        if "$XATTR" -p com.apple.quarantine "$PLIST" >/dev/null 2>&1; then
            rollback "quarantine attribute still present on helper plist"
        fi
        if "$XATTR" -p com.apple.provenance "$BIN" >/dev/null 2>&1; then
            rollback "provenance attribute still present on helper binary"
        fi
        if "$XATTR" -p com.apple.provenance "$PLIST" >/dev/null 2>&1; then
            rollback "provenance attribute still present on helper plist"
        fi

        """
    }

    private static func bootstrapKickstartText() -> String {
        """
        "$LAUNCHCTL" enable "system/$SERVICE" >/dev/null 2>&1 || true
        if ! "$LAUNCHCTL" bootstrap system "$PLIST" 2>/dev/null; then
            /bin/sleep 0.1
            "$LAUNCHCTL" bootout "system/$SERVICE" >/dev/null 2>&1 || true
            if ! "$LAUNCHCTL" bootstrap system "$PLIST"; then
                rollback "launchctl bootstrap failed"
            fi
        fi
        if ! "$LAUNCHCTL" kickstart -k "system/$SERVICE"; then
            rollback "launchctl kickstart failed"
        fi

        """
    }

    /// N5 提交确认：写出「待确认」标记，等应用层核对新 Helper 应答后写回的回执。
    private static func awaitReceiptText(_ options: HelperInstallScriptOptions) -> String {
        """
        # N5 提交确认（D25）：脚本等回执最多 \(options.receiptWaitHalfSeconds / 2) 秒，
        # 超时或回执内容与随机数不符即按 N4 回滚。
        /bin/echo pending > "$MARKER"
        /bin/chmod 644 "$MARKER" 2>/dev/null || true
        i=0
        receipt_ok=0
        while [ "$i" -lt "$RECEIPT_WAIT" ]; do
            if [ -f "$RECEIPT" ]; then
                receipt_content=$(/bin/cat "$RECEIPT" 2>/dev/null)
                if [ "$receipt_content" = "$NONCE" ]; then
                    receipt_ok=1
                fi
                break
            fi
            /bin/sleep 0.5
            i=$((i+1))
        done
        if [ "$receipt_ok" != 1 ]; then
            rollback "new helper did not acknowledge (receipt missing or mismatched)"
        fi

        """
    }

    private static func finishConfirmedText() -> String {
        """
        # 全部通过：清理本次备份（新 Helper 已确认），报告已确认。
        /bin/rm -rf "$BACKUP_DIR" 2>/dev/null || true
        report 'confirmed' '' 0

        """
    }

    private static func innerScriptText(
        _ options: HelperInstallScriptOptions,
        steps: [HelperInstallScriptStep]) -> String
    {
        let quoted = AdministratorShell.shellQuoted
        // 内层变量统一 CB_ 前缀：与外层同名变量刻意区分（独立 sh 进程，本无遮蔽，
        // 前缀让嵌入外层的文本一眼可辨内外层，评审 M2）。
        var lines = [
            "CB_SRC_BIN=\(quoted(options.sourceBinaryPath))",
            "CB_SRC_PLIST=\(quoted(options.sourcePlistPath))",
            "CB_NEW_BIN=\"\(options.helperToolsDirectory)/\(options.serviceName).new\"",
            "CB_NEW_PLIST=\"\(options.launchDaemonsDirectory)/\(options.serviceName).plist.new\"",
            "CB_BIN=\"\(options.helperToolsDirectory)/\(options.serviceName)\"",
            "CB_PLIST=\"\(options.launchDaemonsDirectory)/\(options.serviceName).plist\"",
            "CB_VERSION_FILE=\"\(options.helperToolsDirectory)/\(options.serviceName).version\"",
            "CB_WRITE_VERSION=\(quoted(options.expectedHelperVersion))",
            "CB_CHOWN=\(quoted(options.chownPath))",
            "CB_XATTR=\(quoted(options.xattrPath))",
            // 内层是独立 sh 进程（launchd 干净上下文），工作目录不可从外层继承；
            // 哨兵路径从自身脚本路径推导，与外层的 $WORK_DIR/done 殊途同归。
            "CB_DONE=\"${0%/*}/done\"",
            "(",
            "set -e",
        ]
        lines.append(contentsOf: steps.map(\.text).flatMap { $0.split(separator: "\n").map(String.init) })
        lines.append(")")
        lines.append("/bin/echo $? > \"$CB_DONE\"")
        return lines.joined(separator: "\n") + "\n"
    }

    private static func innerSteps() -> [HelperInstallScriptStep] {
        [
            HelperInstallScriptStep(kind: .stageNewFiles, text: self.stageNewFilesText()),
            HelperInstallScriptStep(kind: .replaceBinary, text: self.replaceBinaryText()),
            HelperInstallScriptStep(kind: .replacePlist, text: self.replacePlistText()),
            HelperInstallScriptStep(kind: .commitVersionFile, text: self.commitVersionFileText()),
        ]
    }

    /// N3 暂存：新件写目标目录内临时名并完成属主、权限、xattr 清理。
    private static func stageNewFilesText() -> String {
        """
        /bin/cat "$CB_SRC_BIN" > "$CB_NEW_BIN"
        /bin/cat "$CB_SRC_PLIST" > "$CB_NEW_PLIST"
        "$CB_CHOWN" root:wheel "$CB_NEW_BIN" "$CB_NEW_PLIST"
        /bin/chmod 755 "$CB_NEW_BIN"
        /bin/chmod 644 "$CB_NEW_PLIST"
        "$CB_XATTR" -c "$CB_NEW_BIN" "$CB_NEW_PLIST" 2>/dev/null || true
        "$CB_XATTR" -d com.apple.quarantine "$CB_NEW_BIN" 2>/dev/null || true
        "$CB_XATTR" -d com.apple.quarantine "$CB_NEW_PLIST" 2>/dev/null || true
        "$CB_XATTR" -d com.apple.provenance "$CB_NEW_BIN" 2>/dev/null || true
        "$CB_XATTR" -d com.apple.provenance "$CB_NEW_PLIST" 2>/dev/null || true
        """
    }

    private static func replaceBinaryText() -> String {
        """
        /bin/mv -f "$CB_NEW_BIN" "$CB_BIN"
        """
    }

    private static func replacePlistText() -> String {
        """
        /bin/mv -f "$CB_NEW_PLIST" "$CB_PLIST"
        """
    }

    /// N3 提交点：版本文件最后落盘；其后任何失败都按已提交事务回滚。
    private static func commitVersionFileText() -> String {
        """
        /bin/echo "$CB_WRITE_VERSION" > "$CB_VERSION_FILE"
        """
    }
}
