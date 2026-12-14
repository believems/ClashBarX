; ClashBarX Windows 安装器（Inno Setup）—— Avalonia + NativeAOT 轨（v1.3.0 起）
; 构建：windows-avalonia/installer/build-installer.ps1（dotnet publish -p:PublishAot=true + ISCC 编译）
; 以 WPF 轨 windows/installer/clashbarx.iss 为底改造：产物来源切 windows-avalonia AOT 单文件，
; 安装目录/快捷方式/卸载项/开始菜单组全换新目标；lite 档取消（AOT 单文件零运行时依赖）。
; 安装位置：{localappdata}\Programs\ClashBarX（用户级——无需管理员权限，
; 与 HKCU 自启、%APPDATA%\ClashBarX 数据目录的用户级链路一致）

; 命令行 /D 注入优先（build-installer.ps1 传 /DVersion /DPublishDir）：
; Inno 的 /D 等效于在文件头插入 define，iss 内再 #define 会覆盖它——
; 故用 #ifndef 条件定义兜底，本地直接 ISCC 编译时走默认值。
#ifndef Version
  #define Version "1.3.0"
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
; 卸载时关闭运行中的托盘常驻实例。Avalonia 轨无 WPF 的 --exit 参数；按「进程路径=本安装目录」过滤结束，
; 避免 taskkill /IM 按进程名误杀其它目录（绿色版/另安装）的同名实例（并存互不干扰）。
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -Command ""Get-Process ClashBarX.Avalonia -ErrorAction SilentlyContinue | Where-Object {{ $_.Path -like '{app}\*' } | Stop-Process -Force"""; Flags: runhidden; RunOnceId: "CloseApp"

[UninstallDelete]
; 只清应用自身；%APPDATA%\ClashBarX（配置/订阅/内核）与安装目录之外的用户数据一律保留（重装可恢复全部状态）
Type: filesandordirs; Name: "{app}"