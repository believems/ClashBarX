using System;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Threading;
using ClashBarX.App;
using Xunit;

namespace ClashBarX.App.Tests.Core;

/// <summary>IL3HFP 返工回归：fire-and-forget helper 的 catch 内日志自身可抛时异常绝不逃逸
/// （async void/async lambda 逃逸会崩进程）；关停期 dispatcher 不投递。throwing work＋throwing logger 构造。</summary>
public class FireAndForgetHelperTests
{
    private static Action<string> ThrowingLogger => _ => throw new InvalidOperationException("logger-boom");

    private static void Pump(Dispatcher d) => d.Invoke(() => { }, DispatcherPriority.ApplicationIdle);

    [Fact]
    public void PostUi_ThrowingWork加ThrowingLogger_异常不逃逸()
    {
        Dispatcher d = Dispatcher.CurrentDispatcher;
        App.PostUiCore(d, ThrowingLogger, () => throw new InvalidOperationException("work-boom"));
        Pump(d);   // 泵内层委托：work 抛→catch→SafeLogCore 捕获 logger 抛→不逃逸
        Assert.True(true);   // 跑到此处即未崩进程/未逃逸
    }

    [Fact]
    public void PostUiAsync_ThrowingWork加ThrowingLogger_异常不逃逸()
    {
        Dispatcher d = Dispatcher.CurrentDispatcher;
        App.PostUiAsyncCore(d, ThrowingLogger, () => Task.FromException(new InvalidOperationException("work-boom")));
        Pump(d);
        Assert.True(true);
    }

    [Fact]
    public void RunFireAndForget_ThrowingWork加ThrowingLogger_异常不逃逸()
    {
        Dispatcher d = Dispatcher.CurrentDispatcher;
        App.RunFireAndForgetCore(() => Task.FromException(new InvalidOperationException("work-boom")), "test", d, ThrowingLogger);
        Pump(d);
        Assert.True(true);
    }

    [Fact]
    public void PostUi_关停期Dispatcher_不投递不抛()
    {
        Dispatcher? bg = null;
        using var ready = new ManualResetEventSlim(false);
        var t = new Thread(() =>
        {
            bg = Dispatcher.CurrentDispatcher;
            ready.Set();
            Dispatcher.Run();
        });
        t.SetApartmentState(ApartmentState.STA);
        t.IsBackground = true;
        t.Start();
        ready.Wait();
        bg!.BeginInvoke(new Action(() => bg.InvokeShutdown()));
        var deadline = DateTime.UtcNow.AddSeconds(3);
        while (!bg.HasShutdownStarted && DateTime.UtcNow < deadline)
        {
            Thread.Sleep(20);
        }

        Assert.True(bg.HasShutdownStarted || bg.HasShutdownFinished);
        App.PostUiCore(bg, ThrowingLogger, () => throw new InvalidOperationException("work-boom"));
        App.PostUiAsyncCore(bg, ThrowingLogger, () => Task.FromException(new InvalidOperationException("work-boom")));
        t.Join(2000);
    }
}