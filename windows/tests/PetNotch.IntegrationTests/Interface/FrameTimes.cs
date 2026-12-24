using System.Diagnostics;
using System.Text.Json;
using System.Windows.Threading;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using PetNotch.App;
using PetNotch.Core.Animation;
using PetNotch.Core.Island;
using PetNotch.Core.Settings;
using PetNotch.Infrastructure.Storage;
using PetNotch.UI.Animation;

namespace PetNotch.Tests;

/// <summary>
/// Not a test but a measurement, on the real screen and with everything real. It only runs when it is
/// asked for by its name, as scripts\benchmark.ps1 does.
/// </summary>
[Collection(nameof(WpfHost))]
public sealed class FrameTimes(WpfHost host)
{
    private const string ReportVariable = "PETNOTCH_FRAME_TIMES";
    private const int Rounds = 10;
    private static readonly TimeSpan LongerThanAnyMovement = TimeSpan.FromSeconds(1);

    [Fact(Explicit = true)]
    public void While_the_island_opens_and_closes() => host.Run(application =>
    {
        using var folder = new TemporaryFolder();
        var description = Composition.Describe(new(), AppPaths.Detect(AppContext.BaseDirectory, folder.Path), application)
            .AddSingleton<FrameAnimationService>().AddSingleton<FrameWatch>()
            .Replace(ServiceDescriptor.Singleton<IAnimationService>(provider => provider.GetRequiredService<FrameWatch>()));
        using var services = description.BuildServiceProvider();
        var (settings, island) = (services.GetRequiredService<ISettingsService>(), services.GetRequiredService<IIslandCoordinator>());
        var watch = services.GetRequiredService<FrameWatch>();
        settings.Update(current => current with { General = current.General with { IsTrayIconVisible = false } });
        services.GetRequiredService<Session>().Start();
        Wait(LongerThanAnyMovement);

        watch.Gaps.Clear();
        for (var round = 0; round < Rounds; round++)
        {
            foreach (var move in new[] { island.Open, island.Close })
            {
                watch.Ask(move);
                Wait(LongerThanAnyMovement);
            }
        }

        var report = Summarize(watch, 1000.0 / settings.Current.Performance.FrameRateLimit);
        TestContext.Current.TestOutputHelper!.WriteLine(report);
        if (Environment.GetEnvironmentVariable(ReportVariable) is { Length: > 0 } path) File.WriteAllText(path, report);
    });

    /// <summary>All in milliseconds, except the part of the frames that came late.</summary>
    private static string Summarize(FrameWatch watch, double target)
    {
        var gaps = watch.Gaps.Order().ToArray();
        return JsonSerializer.Serialize(new
        {
            Target = Math.Round(target, 1),
            Frames = gaps.Length,
            Median = Math.Round(gaps[gaps.Length / 2], 1),
            Percentile95 = Math.Round(gaps[(int)(gaps.Length * 0.95)], 1),
            Slowest = Math.Round(gaps[^1], 1),
            Late = Math.Round(gaps.Count(gap => gap > 1.5 * target) / (double)gaps.Length, 3),
            FirstResponse = Math.Round(watch.Responses[0]),
            Response = Math.Round(watch.Responses.Order().ElementAt(watch.Responses.Count / 2)),
        });
    }

    /// <summary>Lets the application work for a while.</summary>
    private static void Wait(TimeSpan time)
    {
        var frame = new DispatcherFrame();
        var timer = new DispatcherTimer(time, DispatcherPriority.Send, (_, _) => frame.Continue = false, Dispatcher.CurrentDispatcher);
        Dispatcher.PushFrame(frame);
        timer.Stop();
    }

    /// <summary>Notes the time between frames while something moves, and how soon it starts to.</summary>
    private sealed class FrameWatch(FrameAnimationService animations) : IAnimationService
    {
        /// <summary>Everything that moves in a frame does it one after another.</summary>
        private const double SameFrame = 2;

        private readonly HashSet<string> _moving = [];
        private long? _asked, _last;

        public List<double> Gaps { get; } = [];
        public List<double> Responses { get; } = [];

        public void Ask(Action move)
        {
            _asked = Stopwatch.GetTimestamp();
            move();
        }

        public void Animate(string key, double[] from, double[] to, Motion motion, Action<double[]> apply, Action? completed = null)
        {
            _moving.Add(key);
            animations.Animate(key, from, to, motion, values =>
            {
                Note();
                apply(values);
            }, () =>
            {
                Forget(key);
                completed?.Invoke();
            });
        }

        public void Cancel(string key)
        {
            animations.Cancel(key);
            Forget(key);
        }

        private void Note()
        {
            var now = Stopwatch.GetTimestamp();
            if (_asked is { } asked) Responses.Add(Stopwatch.GetElapsedTime(asked, now).TotalMilliseconds);
            _asked = null;
            if (_last is { } last)
            {
                var gap = Stopwatch.GetElapsedTime(last, now).TotalMilliseconds;
                if (gap < SameFrame) return;
                Gaps.Add(gap);
            }
            _last = now;
        }

        private void Forget(string key)
        {
            _moving.Remove(key);
            if (_moving.Count == 0) _last = null;
        }
    }
}
