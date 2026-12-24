using PetNotch.Core.Island;
using PetNotch.Core.Threading;

namespace PetNotch.Core.Settings;

/// <summary>Everything the user can choose. Immutable: a change is a new copy.</summary>
public sealed record PetNotchSettings
{
    public const int CurrentSchema = 1;

    public int SchemaVersion { get; init; } = CurrentSchema;
    public GeneralSettings General { get; init; } = new();
    public AppearanceSettings Appearance { get; init; } = new();
    public PetSettings Pet { get; init; } = new();
    public ClockSettings Clock { get; init; } = new();
    public BatterySettings Battery { get; init; } = new();
    public ProductivitySettings Productivity { get; init; } = new();
    public PerformanceSettings Performance { get; init; } = new();
    public ShortcutSettings Shortcuts { get; init; } = new();
    public UpdateSettings Updates { get; init; } = new();
    public EquatableList<QuickAction> QuickActions { get; init; } = [];

    /// <summary>What differs from the defaults of each module, by module id.</summary>
    public EquatableList<ModuleSettings> Modules { get; init; } = [];

    public ModuleSettings Module(string id) => Modules.FirstOrDefault(module => module.Id == id) ?? new(id);

    public PetNotchSettings WithModule(ModuleSettings module) => this with
    {
        Modules = Modules.Where(other => other.Id != module.Id).Append(module).ToEquatableList(),
    };
}

public sealed record GeneralSettings
{
    public bool IsIslandEnabled { get; init; } = true;
    public bool IsTrayIconVisible { get; init; } = true;
    public FullscreenBehavior FullscreenBehavior { get; init; }

    /// <summary>Null follows Windows.</summary>
    public string? Language { get; init; }
}

public enum AppTheme { System, Light, Dark }

public enum ReducedMotion { System, On, Off }

public sealed record AppearanceSettings
{
    public AppTheme Theme { get; init; }

    /// <summary>As <c>#RRGGBB</c>. Null uses the accent color of Windows.</summary>
    public string? Accent { get; init; } = "#F4B04F";
    public double Opacity { get; init; } = 0.94;
    public double Width { get; init; } = 168;
    public double Height { get; init; } = 40;
    public double OffsetX { get; init; }
    public double OffsetY { get; init; } = 8;

    /// <summary>Null uses the primary monitor.</summary>
    public string? MonitorId { get; init; }
    public RestMode RestMode { get; init; }
    public double AnimationSpeed { get; init; } = 1;
    public ReducedMotion ReducedMotion { get; init; }
}

public enum PetSize { Small, Medium, Large }

public enum PetActivityLevel { Calm, Normal, Playful }

public sealed record PetSettings
{
    public const string UsualPet = "nori";

    public bool IsEnabled { get; init; } = true;
    public string PetId { get; init; } = UsualPet;
    public PetSize Size { get; init; } = PetSize.Medium;
    public PetActivityLevel ActivityLevel { get; init; } = PetActivityLevel.Normal;
    public double AnimationSpeed { get; init; } = 1;
    public bool ReactsToPointer { get; init; } = true;

    /// <summary>How long it naps.</summary>
    public int SleepMinutes { get; init; } = 3;
}

public enum HourFormat { System, Hour12, Hour24 }

public sealed record ClockSettings
{
    public HourFormat HourFormat { get; init; }
    public bool ShowsDate { get; init; }

    /// <summary>Time zone ids of the additional clocks.</summary>
    public EquatableList<string> WorldClocks { get; init; } = [];
}

public sealed record BatterySettings
{
    public int LowPercent { get; init; } = 20;
    public int CriticalPercent { get; init; } = 10;
}

public sealed record ProductivitySettings
{
    public int FocusMinutes { get; init; } = 25;
    public int ShortBreakMinutes { get; init; } = 5;
    public int LongBreakMinutes { get; init; } = 15;
    public int RoundsBeforeLongBreak { get; init; } = 4;
    public bool StartsNextPhaseAutomatically { get; init; }

    /// <summary>Turns focus mode on during the work phases of a pomodoro.</summary>
    public bool FocusModeWhileWorking { get; init; } = true;
    public bool PlaysSound { get; init; } = true;

    /// <summary>Uses a Windows notification when the island cannot be seen.</summary>
    public bool NotifiesWhenHidden { get; init; } = true;
}

public enum BatterySaverBehavior { FollowWindows, AlwaysSave, NeverSave }

public sealed record PerformanceSettings
{
    public BatterySaverBehavior BatterySaver { get; init; }
    public int FrameRateLimit { get; init; } = 60;
}

public enum ShortcutAction { ToggleIsland, ExpandIsland, OpenSettings, ToggleFocusMode, Dismiss }

/// <summary>Key combinations such as <c>Ctrl+Alt+N</c>. Null leaves the action without one.</summary>
public sealed record ShortcutSettings
{
    public string? ToggleIsland { get; init; }
    public string? ExpandIsland { get; init; }
    public string? OpenSettings { get; init; }
    public string? ToggleFocusMode { get; init; }
    public string? Dismiss { get; init; }

    public string? this[ShortcutAction action] => action switch
    {
        ShortcutAction.ToggleIsland => ToggleIsland,
        ShortcutAction.ExpandIsland => ExpandIsland,
        ShortcutAction.OpenSettings => OpenSettings,
        ShortcutAction.ToggleFocusMode => ToggleFocusMode,
        _ => Dismiss,
    };

    public ShortcutSettings With(ShortcutAction action, string? keys) => action switch
    {
        ShortcutAction.ToggleIsland => this with { ToggleIsland = keys },
        ShortcutAction.ExpandIsland => this with { ExpandIsland = keys },
        ShortcutAction.OpenSettings => this with { OpenSettings = keys },
        ShortcutAction.ToggleFocusMode => this with { ToggleFocusMode = keys },
        _ => this with { Dismiss = keys },
    };
}

public sealed record UpdateSettings
{
    public bool ChecksAutomatically { get; init; }
    public bool IncludesPrereleases { get; init; }
}

public sealed record QuickAction(string Name, string Path);

/// <summary>Null means the default of the module.</summary>
public sealed record ModuleSettings(string Id)
{
    public bool? IsEnabled { get; init; }
    public IslandPriority? Priority { get; init; }
    public double? DisplaySeconds { get; init; }
}
