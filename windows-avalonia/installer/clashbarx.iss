; ClashBarX Windows 安装器（Inno Setup）—— Avalonia + NativeAOT 轨（v1.3.0 起）
; 构建：windows-avalonia/installer/build-installer.ps1（dotnet publish -p:PublishAot=true + ISCC 编译）
; 以 WPF 轨 windows/installer/clashbarx.iss 为底改造：产物来源切 windows-avalonia AOT 单文件，
; 安装目录/快捷方式/卸载项/开始菜单组全换新目标；lite 档取消（AOT 单文件零运行时依赖）。
; 安装位置：{localappdata}\Programs\ClashBarX（用户级——无需管理员权限，
; 与 HKCU 自启、%APPDATA%\ClashBarX 数据目录的用户级链路一致）

; 命令行 /D 注入优先（build-installer.ps1 传 /DVersion /DPublishDir）：
; Inno 的 /D 等效于在文件头插入 define，iss 内再 #define 会覆盖它——
; 故用 #ifndef 条件定义兜底，本地直接 ISCC 编译时走默认值。
; 兜底版本 0.0.0-dev（T1 P2）：本地裸编译产物不得冒充正式版本号，
; 正式版本一律由 build-installer.ps1 从 csproj <Version> 读出经 /DVersion 注入。
#ifndef Version
  #define Version "0.0.0-dev"
#endif
#ifndef PublishDir
  #define PublishDir "publish"
#endif
#define Publisher "ClashBarX"
#define ExeName "ClashBarX.Avalonia.exe"

[Setup]
; 新 AppId（区别于 WPF 轨 {8B3C9F2A-…}）：Avalonia 安装版独立升级/卸载，不与 WPF 残留互串
AppId={{D4E7A1B2-3C5F-4A8E-9B2D-6F1A8C3E5B7D}
AppName=ClashBarX
AppVersion={#Version}
AppVerName=ClashBarX {#Version}
AppPublisher={#Publisher}
DefaultDirName={localappdata}\Programs\ClashBarX
DefaultGroupName=ClashBarX
UninstallDisplayName=ClashBarX
UninstallDisplayIcon={app}\{#ExeName}
OutputDir=dist
OutputBaseFilename=ClashBarX-{#Version}-setup
SetupIconFile=..\src\ClashBarX.Avalonia\Assets\tray.ico
Compression=lzma2/max
SolidCompression=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
; 关闭 Inno 默认的 Restart Manager 应用关闭：托盘常驻主窗隐藏，RM 行为不确定，
; 且会先于 [UninstallRun] CloseApp 执行、抢走卸载杀进程的确定性——杀进程统一走 CloseApp。
CloseApplications=no
ArchitecturesInstallIn64BitMode=x64compatible
ArchitecturesAllowed=x64compatible
DisableProgramGroupPage=yes

[Files]
; NativeAOT 单文件发布目录：零运行时依赖（用户无需另装 .NET）；pdb 调试符号不随包
Source: "{#PublishDir}\{#ExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PublishDir}\*"; DestDir: "{app}"; Excludes: "*.pdb"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\ClashBarX"; Filename: "{app}\{#ExeName}"
Name: "{group}\卸载 ClashBarX"; Filename: "{uninstallexe}"
Name: "{autodesktop}\ClashBarX"; Filename: "{app}\{#ExeName}"; Tasks: desktopicon

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式(&D)"; GroupDescription: "附加任务:"

[Run]
Filename: "{app}\{#ExeName}"; Description: "启动 ClashBarX(&L)"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; 卸载时关闭运行中的托盘常驻实例（IL3QKX 治本）：先 --exit 温和关闭——通知运行实例走既有正常退出链
; （RequestExit→Shutdown→Dispose，系统代理随 Dispose 关闭）；等待上限 10s（D2 协调席自定经验值，无 WPF 对照，
; 实测 Dispose 收尾耗时不足须回报调整）。Inno 无「等待上限」旗标（waituntilterminated 是无上限等待会挂死卸载器），
; 超时逻辑在 PowerShell 段内实现（N4）：Wait-Process -Timeout 10 等的是路径过滤后的运行实例（先捕获 targets），
; 不是 --exit CLI 进程自身（它通知后即退，等它等于没等）。
; 超时仍存活才按「进程路径=本安装目录」过滤强杀，避免 taskkill /IM 按进程名误杀其它目录（绿色版/另安装）的同名实例。
; 强杀绕过 Dispose → ProxyEnable 残留 1 指向死端口断网，故强杀后调 --cleanup-proxy 做六要素匹配清理
; （注册表值与持久化 SystemProxyLastServer 逐字相等＋本地 host＋开关 1 才翻 ProxyEnable=0；不匹配一律不动，自清不自伤）。
; 匹配用 StartsWith 字面前缀（T1 P0）：-like 通配符会把路径中合法的 [ ] 当字符类解析，
; 路径含方括号时过滤失配、卸载杀不掉进程；OrdinalIgnoreCase 对齐 Windows 路径大小写不敏感。
; 花括号转义注意：Inno 仅 {{ 转义成 {，单个 } 即字面量（}} 会原样透传致 PS 语法错）——脚本块须写 {{ … } 非对称形态。
; Flags: runhidden 保留（卸载静默是既有形态）；正因静默，残留不能靠「输出提示」兜底（I1 定性）。
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -Command ""$targets = Get-Process ClashBarX.Avalonia -ErrorAction SilentlyContinue | Where-Object {{ $_.Path -and $_.Path.StartsWith('{app}\', [StringComparison]::OrdinalIgnoreCase) }; Start-Process -FilePath '{app}\{#ExeName}' -ArgumentList '--exit' -PassThru | Out-Null; $graceful = $true; if ($targets) {{ try {{ Wait-Process -Id $targets.Id -Timeout 10 -ErrorAction Stop } catch {{ $graceful = $false } }; if (-not $graceful) {{ Get-Process ClashBarX.Avalonia -ErrorAction SilentlyContinue | Where-Object {{ $_.Path -and $_.Path.StartsWith('{app}\', [StringComparison]::OrdinalIgnoreCase) } | Stop-Process -Force; Start-Process -FilePath '{app}\{#ExeName}' -ArgumentList '--cleanup-proxy' -Wait }"""; Flags: runhidden; RunOnceId: "CloseApp"

[UninstallDelete]
; 只清应用自身；%APPDATA%\ClashBarX（配置/订阅/内核）与安装目录之外的用户数据一律保留（重装可恢复全部状态）
Type: filesandordirs; Name: "{app}"