using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace ClashBarX.Avalonia.Interop;

/// <summary>
/// 文件身份读取（W2 签名三元组的 fileNumber 项，st_dev/st_ino 的 Windows 等价）：
/// GetFileInformationByHandle 取卷序列号＋文件索引组合为 64 位身份。
/// 落 App 层 Interop——Core 分层红线零 P/Invoke（LayeringGuardTests），经
/// ConfigFileSignature.FileNumberResolver 注入 Core 判定链。
/// </summary>
public static class FileIdentity
{
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GetFileInformationByHandle(SafeFileHandle handle, out ByHandleFileInformation info);

    [StructLayout(LayoutKind.Sequential)]
    private struct ByHandleFileInformation
    {
        public uint FileAttributes;
        public System.Runtime.InteropServices.ComTypes.FILETIME CreationTime;
        public System.Runtime.InteropServices.ComTypes.FILETIME LastAccessTime;
        public System.Runtime.InteropServices.ComTypes.FILETIME LastWriteTime;
        public uint VolumeSerialNumber;
        public uint FileSizeHigh;
        public uint FileSizeLow;
        public uint NumberOfLinks;
        public uint FileIndexHigh;
        public uint FileIndexLow;
    }

    /// <summary>
    /// 读取 (卷序列号, 文件索引) 组合身份。共享读/写/删除打开（不干扰既有监视器与写入方）；
    /// 同一内容写到新文件（原子写 Move 覆盖）会得到不同索引——正是签名判定需要的语义。
    /// 句柄打开失败 / 查询失败返回 null，调用方按 0 兜底（身份退化时判定弱化为旧二元组语义）。
    /// </summary>
    public static ulong? ReadFileNumber(string path)
    {
        try
        {
            using SafeFileHandle handle = File.OpenHandle(
                path,
                FileMode.Open,
                FileAccess.Read,
                FileShare.Read | FileShare.Write | FileShare.Delete);
            if (!GetFileInformationByHandle(handle, out ByHandleFileInformation info))
            {
                return null;
            }

            return ((ulong)info.VolumeSerialNumber << 32)
                | ((ulong)info.FileIndexHigh << 16)
                | info.FileIndexLow;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }
}
