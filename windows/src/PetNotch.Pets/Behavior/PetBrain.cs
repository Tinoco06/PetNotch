using PetNotch.Core.Settings;
using PetNotch.Pets.Packs;

namespace PetNotch.Pets.Behavior;

public enum PetMood { Normal, Focused, Musical }

/// <summary>What the pet takes into account besides its own nature.</summary>
/// <param name="SavesEnergy">The pet sleeps until this ends or someone plays with it.</param>
public sealed record PetCircumstances(PetActivityLevel ActivityLevel, TimeSpan NapLength, PetMood Mood, bool SavesEnergy)
{
    public static readonly PetCircumstances Default = new(PetActivityLevel.Normal, TimeSpan.FromMinutes(3), PetMood.Normal, false);
}

/// <summary>
/// Decides what the pet does and for how long. It is a finite state machine without a clock: the owner
/// provides the time and calls <see cref="Advance"/> when <see cref="PetAction.EndsAt"/> arrives.
/// </summary>
public sealed class PetBrain(PetManifest manifest, Random random)
{
    private static readonly TimeSpan DiveTime = TimeSpan.FromMilliseconds(480);
    private static readonly TimeSpan HoverCooldown = TimeSpan.FromSeconds(6);
    private static readonly TimeSpan StrokeTime = TimeSpan.FromMilliseconds(500);
    private static readonly TimeSpan StrokeGap = TimeSpan.FromMilliseconds(400);

    /// <summary>How long it enjoys at least what it can repeat.</summary>
    private static readonly TimeSpan PlayTime = TimeSpan.FromSeconds(3);

    /// <summary>How long it takes at most to get out of the way of what appears on the island.</summary>
    private static readonly TimeSpan EscapeTime = TimeSpan.FromMilliseconds(240);

    /// <summary>A shorter walk does not look like one.</summary>
    private const int ShortestWalk = 10;
    private const double DefaultSpeed = 14, RunFactor = 2.4;

    private readonly Queue<PetBehavior> _recent = [];
    private int _room;
    private TimeSpan _lastAttention, _nextHover, _strokeStart, _strokeLast;
    private int _strokeX, _strokeDistance;
    private TimeSpan? _asleepUntil;

    public PetAction Action { get; private set; } = new(PetBehavior.Hidden, false, 0, 0, TimeSpan.Zero, null);
    public PetCircumstances Circumstances { get; private set; } = PetCircumstances.Default;

    /// <param name="room">How far the pet can go to the right, in sprite pixels.</param>
    public void SetStage(int room, bool isVisible, TimeSpan now)
    {
        _room = Math.Max(0, room);
        var isGone = Action is { Behavior: PetBehavior.Hidden, EndsAt: null };
        if (!isVisible)
        {
            if (isGone) return;
            _asleepUntil = Action.Behavior == PetBehavior.Sleeping ? Action.EndsAt : null;
            Begin(PetBehavior.Hidden, now, null);
        }
        else if (isGone)
        {
            _lastAttention = now;
            // It keeps the nap it was taking when the island disappeared.
            if (_asleepUntil > now) Begin(PetBehavior.Sleeping, now, _asleepUntil);
            else Begin(PetBehavior.Entering, now, now + DiveTime);
            Action = Action.Within(_room);
        }
        else if (!IsOut)
        {
            Action = Action.Within(_room);
        }
        else if (Math.Max(Action.PositionAt(now), Action.To) > _room)
        {
            Move(PetBehavior.Running, _room, now);
            if (Action.EndsAt > now + EscapeTime) Action = Action with { EndsAt = now + EscapeTime };
        }
    }

    public void SetCircumstances(PetCircumstances circumstances, TimeSpan now)
    {
        var previous = Circumstances;
        Circumstances = circumstances;
        if (Action.Behavior == PetBehavior.Sleeping && previous.SavesEnergy && !circumstances.SavesEnergy) WakeUp(now);
        else if (IsRelaxed && (circumstances.SavesEnergy || circumstances.Mood != previous.Mood)) ChooseNext(now);
    }

    /// <summary>Finishes what the pet was doing, if its time has come.</summary>
    public void Advance(TimeSpan now)
    {
        if (Action.EndsAt is not { } end || end > now) return;
        switch (Action.Behavior)
        {
            case PetBehavior.Exiting: Begin(PetBehavior.Hidden, now, now + Between(15, 40)); break;
            case PetBehavior.Hidden: Begin(PetBehavior.Entering, now, now + DiveTime); break;
            case PetBehavior.Sleeping: WakeUp(now); break;
            case PetBehavior.Idle or PetBehavior.Sitting: ChooseNext(now); break;
            default: Rest(now); break;
        }
    }

    /// <summary>Something appeared on the island.</summary>
    public void Notice(TimeSpan now)
    {
        if (IsRelaxed && Circumstances.Mood != PetMood.Focused) Play(PetBehavior.Curious, now);
    }

    public void WakeUp(TimeSpan now)
    {
        _lastAttention = now;
        if (Action.Behavior == PetBehavior.Sleeping) Play(PetBehavior.WakingUp, now);
    }

    public void Click(TimeSpan now)
    {
        if (!IsOut) return;
        _lastAttention = now;
        if (Action.Behavior == PetBehavior.Sleeping) WakeUp(now);
        else Play(Action.Behavior == PetBehavior.Reacting ? PetBehavior.Jumping : PetBehavior.Reacting, now);
    }

    /// <summary>The pointer moves over the pet. Going back and forth for a while is petting it.</summary>
    /// <param name="x">Position on the stage, in sprite pixels.</param>
    public void PointerMoved(int x, TimeSpan now)
    {
        if (!IsOut || Action.Behavior is PetBehavior.Reacting or PetBehavior.Petted) return;

        if (now - _strokeLast > StrokeGap) (_strokeStart, _strokeDistance) = (now, 0);
        else _strokeDistance += Math.Abs(x - _strokeX);
        (_strokeLast, _strokeX) = (now, x);

        if (_strokeDistance >= manifest.Width && now - _strokeStart >= StrokeTime)
        {
            _lastAttention = now;
            _strokeDistance = 0;
            Play(PetBehavior.Petted, now);
        }
        else if (IsRelaxed && now >= _nextHover)
        {
            _nextHover = now + HoverCooldown;
            Play(PetBehavior.Curious, now);
            Action = Action with { FacesLeft = x < Action.To + manifest.Width / 2 };
        }
    }

    private bool IsRelaxed => Action.Behavior is PetBehavior.Idle or PetBehavior.Sitting;

    /// <summary>Completely above the tide line, where it can be played with.</summary>
    private bool IsOut => Action.Behavior is not (PetBehavior.Hidden or PetBehavior.Entering or PetBehavior.Exiting);

    private void ChooseNext(TimeSpan now)
    {
        if (Circumstances.SavesEnergy)
        {
            Begin(PetBehavior.Sleeping, now, null);
            return;
        }

        var next = Draw(Weights(now));
        _recent.Enqueue(next);
        if (_recent.Count > 2) _recent.Dequeue();
        switch (next)
        {
            case PetBehavior.Walking or PetBehavior.Running when Destination(now) is { } destination: Move(next, destination, now); break;
            case PetBehavior.Sitting: Begin(next, now, now + Between(6, 15)); break;
            case PetBehavior.Sleeping: Begin(next, now, now + Circumstances.NapLength * (0.7 + random.NextDouble() * 0.6)); break;
            case PetBehavior.Exiting: Begin(next, now, now + DiveTime); break;
            case PetBehavior.Jumping or PetBehavior.Curious or PetBehavior.Playing: Play(next, now); break;
            default: Rest(now); break;
        }
    }

    private Dictionary<PetBehavior, double> Weights(TimeSpan now)
    {
        var energy = Circumstances.ActivityLevel switch
        {
            PetActivityLevel.Calm => 0.4,
            PetActivityLevel.Playful => 1.8,
            _ => 1.0,
        };
        // The longer nobody pays attention to it, the sleepier it gets.
        var drowsiness = Math.Min(1 + (now - _lastAttention).TotalMinutes, 6) / energy;
        var weights = new Dictionary<PetBehavior, double>
        {
            [PetBehavior.Idle] = 24,
            [PetBehavior.Sitting] = 16 / energy,
            [PetBehavior.Sleeping] = 6 * drowsiness,
        };
        if (Circumstances.Mood == PetMood.Focused) return weights;

        weights[PetBehavior.Jumping] = 6 * energy;
        weights[PetBehavior.Curious] = 9 * energy;
        weights[PetBehavior.Playing] = 4 * energy;
        if (_room >= ShortestWalk)
        {
            weights[PetBehavior.Walking] = 28 * energy;
            weights[PetBehavior.Running] = 5 * energy;
            // Beside a text it would leave a hole.
            weights[PetBehavior.Exiting] = 4;
        }
        if (Circumstances.Mood == PetMood.Musical)
        {
            weights[PetBehavior.Playing] = 45;
            weights[PetBehavior.Sleeping] = 0;
        }
        return weights;
    }

    private PetBehavior Draw(Dictionary<PetBehavior, double> weights)
    {
        foreach (var behavior in weights.Keys.ToArray())
        {
            // Nothing three times in a row, and rarely twice.
            weights[behavior] *= _recent.Count(recent => recent == behavior) switch { 0 => 1, 1 => 0.4, _ => 0 };
            if (manifest.Behavior.TryGetValue(PetBehaviors.ClipName(behavior, manifest), out var preference) && double.IsFinite(preference))
                weights[behavior] *= Math.Clamp(preference, 0, 10);
        }

        var draw = random.NextDouble() * weights.Values.Sum();
        foreach (var (behavior, weight) in weights)
        {
            if (draw < weight) return behavior;
            draw -= weight;
        }
        return PetBehavior.Idle;
    }

    private int? Destination(TimeSpan now)
    {
        var x = Action.PositionAt(now);
        var (left, right) = (x - ShortestWalk, x + ShortestWalk);
        var choices = Math.Max(0, left + 1) + Math.Max(0, _room - right + 1);
        if (choices == 0) return null;
        var pick = random.Next(choices);
        return pick <= left ? pick : right + pick - Math.Max(0, left + 1);
    }

    private void Rest(TimeSpan now) => Begin(PetBehavior.Idle, now, now + Between(3, 8));

    /// <summary>Shows a clip once, or as many whole loops as it takes to enjoy it. Without one it only stands there for a while.</summary>
    private void Play(PetBehavior behavior, TimeSpan now)
    {
        var name = PetBehaviors.ClipName(behavior, manifest);
        var clip = manifest.Clips[name];
        var loops = clip.Loop ? Math.Ceiling(PlayTime / clip.Length) : 1;
        Begin(behavior, now, now + (name == PetBehaviors.Fallback ? PlayTime : clip.Length * loops));
    }

    private void Move(PetBehavior behavior, int destination, TimeSpan now)
    {
        var from = Action.PositionAt(now);
        // Without a clip for running, it walks faster.
        var pace = behavior == PetBehavior.Running && !manifest.Clips.ContainsKey("run") ? RunFactor : 1;
        var time = TimeSpan.FromSeconds(Math.Abs(destination - from) / ((ClipOf(behavior).Speed ?? DefaultSpeed) * pace));
        Action = new(behavior, destination < from, from, destination, now, now + time, pace);
    }

    private void Begin(PetBehavior behavior, TimeSpan now, TimeSpan? end)
    {
        var x = Action.PositionAt(now);
        Action = new(behavior, Action.FacesLeft, x, x, now, end);
    }

    private PetClip ClipOf(PetBehavior behavior) => manifest.Clips[PetBehaviors.ClipName(behavior, manifest)];

    private TimeSpan Between(double minimum, double maximum) => TimeSpan.FromSeconds(double.Lerp(minimum, maximum, random.NextDouble()));
}
