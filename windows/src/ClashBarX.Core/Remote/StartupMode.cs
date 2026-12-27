namespace ClashBarX.Core.Remote;

/// <summary>v1.4.0 W4（源：Stores/RemoteMachineStore.swift StartupMode）：启动形态双态。
/// local=正常启本机核；dashboard=纯远程模式，启动不启本地核。持久化落 App 层 settings.json（随数据根重定向）。</summary>
public enum StartupMode
{
    Local,
    Dashboard,
}
