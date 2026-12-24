using PetNotch.Core.Island;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Pets.Behavior;
using PetNotch.Pets.Packs;

namespace PetNotch.Pets;

/// <summary>What must be on screen now.</summary>
/// <param name="X">Left edge, in sprite pixels from the left of the stage.</param>
/// <param name="Sink">How many rows are under the tide line.</param>
public readonly record struct PetFrame(PetBehavior Behavior, string File, int Index, int X, int Sink, bool FacesLeft);

public interface IPetEngine
{
    /// <summary>Null while the pet is turned off.</summary>
    PetPack? Pack { get; }
    PetFrame Frame { get; }

    event Action? PackChanged;
    event Action? FrameChanged;

    /// <param name="width">Room the island offers, in sprite pixels.</param>
    void SetStage(int width, bool isVisible);

    /// <param name="x">Position on the stage, in sprite pixels.</param>
    void PointerMoved(int x);
    void Click();
}

/// <summary>
/// Gives life to the pet: tells the brain what happens around it, and works out each frame. It wakes up
/// only when the drawing changes, so a hidden or sleeping pet costs nothing.
/// </summary>
public sealed class PetEngine : IPetEngine, IDisposable
{
    private static readonly TimeSpan DiveStep = TimeSpan.FromMilliseconds(40);

    private readonly TimeProvider _time;
    private readonly PetLibrary _library;
    private readonly ISettingsService _settings;
    private readonly IIslandCoordinator _island;
    private readonly FocusMode _focus;
    private readonly EnergySaver _energySaver;
    private readonly Random _random;
    private readonly DisposableBag _subscriptions = new();
    private readonly Alarm _alarm;
    private PetBrain? _brain;
    private (int Width, bool IsVisible) _stage;
    private int _resumeCount;
    private string? _noticed;

    /// <summary>The pet lives in its own time, which the user can speed up or slow down.</summary>
    private (TimeSpan Real, TimeSpan Pet, double Speed) _clock = (TimeSpan.Zero, TimeSpan.Zero, 1);

    public PetEngine(
        TimeProvider time, IUiDispatcher ui, PetLibrary library, ISettingsService settings, IIslandCoordinator island,
        FocusMode focus, EnergySaver energySaver, ISessionService session, Random random)
    {
        (_time, _library, _settings, _island, _focus, _energySaver, _random) = (time, library, settings, island, focus, energySaver, random);
        _alarm = new Alarm(time, ui, Refresh);
        _subscriptions.Add(_alarm);
        _subscriptions.Add(focus.Subscribe(_ => UpdateCircumstances()));
        _subscriptions.Add(energySaver.Subscribe(_ => UpdateCircumstances()));
        _subscriptions.Add(session.Watch(OnSession));
        _subscriptions.Add(settings.Watch(_ => OnSettings()));
        library.Changed += OnSettings;
        island.Changed += OnIsland;
        _subscriptions.Add(new Disposable(() =>
        {
            library.Changed -= OnSettings;
            island.Changed -= OnIsland;
        }));
    }

    public PetPack? Pack { get; private set; }
    public PetFrame Frame { get; private set; }

    public event Action? PackChanged;
    public event Action? FrameChanged;

    public void SetStage(int width, bool isVisible)
    {
        if (_stage == (width, isVisible)) return;
        _stage = (width, isVisible);
        ApplyStage();
    }

    public void PointerMoved(int x)
    {
        if (_settings.Current.Pet.ReactsToPointer) Do(brain => brain.PointerMoved(x, Now));
    }

    public void Click() => Do(brain => brain.Click(Now));

    public void Dispose() => _subscriptions.Dispose();

    private TimeSpan Now => _clock.Pet + (_time.GetMonotonicNow() - _clock.Real) * _clock.Speed;

    private void OnSettings()
    {
        var chosen = _settings.Current.Pet;
        _clock = (_time.GetMonotonicNow(), Now, chosen.AnimationSpeed);

        var pack = chosen.IsEnabled ? _library.Find(chosen.PetId) : null;
        if (pack == Pack)
        {
            UpdateCircumstances();
            return;
        }
        Pack = pack;
        _brain = pack is null ? null : new PetBrain(pack.Manifest, _random);
        PackChanged?.Invoke();
        UpdateCircumstances();
        ApplyStage();
    }

    private void OnSession(SessionState session)
    {
        if (session.ResumeCount > _resumeCount) Do(brain => brain.WakeUp(Now));
        _resumeCount = session.ResumeCount;
    }

    private void OnIsland(IslandSnapshot snapshot)
    {
        UpdateCircumstances();
        var shown = snapshot.Target == IslandState.TemporaryEvent ? snapshot.Activity?.Id : null;
        if (shown is not null && shown != _noticed) Do(brain => brain.Notice(Now));
        _noticed = shown;
    }

    private void UpdateCircumstances()
    {
        var pet = _settings.Current.Pet;
        var isMusicPlaying = _island.Snapshot.Activity is { ModuleId: ModuleIds.Media, IsTemporary: false };
        var mood = _focus.Current ? PetMood.Focused : isMusicPlaying ? PetMood.Musical : PetMood.Normal;
        var circumstances = new PetCircumstances(
            pet.ActivityLevel, TimeSpan.FromMinutes(pet.SleepMinutes) * pet.AnimationSpeed, mood, _energySaver.Current);
        if (circumstances != _brain?.Circumstances) Do(brain => brain.SetCircumstances(circumstances, Now));
    }

    private void ApplyStage() =>
        Do(brain => brain.SetStage(_stage.Width - Pack!.Manifest.Width, _stage.IsVisible, Now));

    private void Do(Action<PetBrain> action)
    {
        if (_brain is null) return;
        action(_brain);
        Refresh();
    }

    private void Refresh()
    {
        if (_brain is null || Pack is null)
        {
            _alarm.Set(null);
            return;
        }

        var now = Now;
        _brain.Advance(now);
        var action = _brain.Action;
        var clip = Pack.ClipFor(action.Behavior);
        var (index, untilNextFrame) = clip.At((now - action.StartedAt) * action.Pace);
        untilNextFrame /= action.Pace;
        var isDiving = action.Behavior is PetBehavior.Entering or PetBehavior.Exiting;
        if (isDiving) untilNextFrame = DiveStep;
        if (action.Behavior == PetBehavior.Hidden) untilNextFrame = null;

        var due = new[] { untilNextFrame, action.EndsAt - now }.Min();
        _alarm.Set(due / _clock.Speed);

        var frame = new PetFrame(
            action.Behavior, clip.File, index, action.PositionAt(now), isDiving ? SinkAt(action, now) : 0, action.FacesLeft && clip.Mirrors);
        if (frame == Frame) return;
        Frame = frame;
        FrameChanged?.Invoke();
    }

    private int SinkAt(PetAction action, TimeSpan now)
    {
        var progress = Math.Clamp((now - action.StartedAt) / (action.EndsAt!.Value - action.StartedAt), 0, 1);
        var hidden = action.Behavior == PetBehavior.Entering ? 1 - progress : progress;
        return (int)Math.Round(hidden * Pack!.Manifest.Height);
    }
}
