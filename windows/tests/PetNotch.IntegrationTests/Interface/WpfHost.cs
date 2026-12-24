using System.Diagnostics;
using System.Text.RegularExpressions;
using System.Windows;

namespace PetNotch.Tests;

/// <summary>
/// The WPF application that the interface tests share, because a process can only have one. Whatever WPF
/// complains about while a test runs, such as a binding to something that does not exist, makes it fail.
/// </summary>
public sealed partial class WpfHost : IDisposable
{
    private const string Styles = "pack://application:,,,/PetNotch.UI;component/Styles/Theme.xaml";

    private readonly Complaints _complaints = new();
    private Application _application = null!;

    public WpfHost()
    {
        using var ready = new ManualResetEventSlim();
        var thread = new Thread(() => RunApplication(ready.Set)) { IsBackground = true };
        thread.SetApartmentState(ApartmentState.STA);
        thread.Start();
        ready.Wait();
    }

    /// <summary>Puts everything together, and runs a test with it on the thread of the interface.</summary>
    internal void Run(Action<Scene> test) => Run(application =>
    {
        using var scene = new Scene(application);
        test(scene);
        scene.Settle();
    });

    public void Run(Action<Application> test)
    {
        _complaints.Messages.Clear();
        _application.Dispatcher.Invoke(() => test(_application));
        Assert.Empty(_complaints.Messages);
    }

    public void Dispose()
    {
        _application.Dispatcher.InvokeShutdown();
        _complaints.Dispose();
    }

    private void RunApplication(Action ready)
    {
        PresentationTraceSources.Refresh();
        foreach (var source in new[] { PresentationTraceSources.DataBindingSource, PresentationTraceSources.ResourceDictionarySource })
        {
            source.Switch.Level = SourceLevels.Warning;
            source.Listeners.Add(_complaints);
        }
        _application = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
        _application.Resources.MergedDictionaries.Add(new() { Source = new(Styles) });
        _application.DispatcherUnhandledException += (_, e) =>
        {
            _complaints.Messages.Add(e.Exception.ToString());
            e.Handled = true;
        };
        _application.Startup += (_, _) => ready();
        _application.Run();
    }

    private sealed partial class Complaints : TraceListener
    {
        public List<string> Messages { get; } = [];
        public override void Write(string? message) { }

        public override void WriteLine(string? message)
        {
            if (message is not null && !MissingView().IsMatch(message)) Messages.Add(message);
        }

        /// <summary>The view of a model is looked up from its own type to the most general, so most are missing.</summary>
        [GeneratedRegex(@"^Resource not found; ResourceKey='\w+\.(Compact|Preview|Panel|Header|Controls|Row|Editor)'")]
        private static partial Regex MissingView();
    }
}

/// <summary>
/// They run one after another, because they share a thread and a theme, and with nothing else at the same time,
/// because one of them measures the memory of the whole process.
/// </summary>
[CollectionDefinition(nameof(WpfHost), DisableParallelization = true)]
public sealed class InterfaceTests : ICollectionFixture<WpfHost>;
