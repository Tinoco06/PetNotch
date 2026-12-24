using PetNotch.Core.Platform;
using PetNotch.Core.Threading;

namespace PetNotch.Core.Settings;

/// <summary>Brings any value back to a usable range. Settings files can be edited by hand.</summary>
public static class SettingsNormalizer
{
    public const int MaximumQuickActions = 8, MaximumWorldClocks = 4;

    public static PetNotchSettings Normalize(PetNotchSettings settings) => settings with
    {
        SchemaVersion = PetNotchSettings.CurrentSchema,
        General = settings.General with { FullscreenBehavior = Known(settings.General.FullscreenBehavior) },
        Appearance = Normalize(settings.Appearance),
        Pet = settings.Pet with
        {
            Size = Known(settings.Pet.Size),
            ActivityLevel = Known(settings.Pet.ActivityLevel),
            AnimationSpeed = Clamp(settings.Pet.AnimationSpeed, 0.5, 2, 1),
            SleepMinutes = Math.Clamp(settings.Pet.SleepMinutes, 1, 30),
        },
        Clock = settings.Clock with
        {
            HourFormat = Known(settings.Clock.HourFormat),
            WorldClocks = settings.Clock.WorldClocks.Distinct().Take(MaximumWorldClocks).ToEquatableList(),
        },
        Battery = Normalize(settings.Battery),
        Productivity = settings.Productivity with
        {
            FocusMinutes = Math.Clamp(settings.Productivity.FocusMinutes, 1, 180),
            ShortBreakMinutes = Math.Clamp(settings.Productivity.ShortBreakMinutes, 1, 60),
            LongBreakMinutes = Math.Clamp(settings.Productivity.LongBreakMinutes, 1, 120),
            RoundsBeforeLongBreak = Math.Clamp(settings.Productivity.RoundsBeforeLongBreak, 2, 8),
        },
        Performance = settings.Performance with
        {
            BatterySaver = Known(settings.Performance.BatterySaver),
            FrameRateLimit = Math.Clamp(settings.Performance.FrameRateLimit, 24, 240),
        },
        Shortcuts = Normalize(settings.Shortcuts),
        QuickActions = settings.QuickActions.Take(MaximumQuickActions).ToEquatableList(),
        Modules = settings.Modules.DistinctBy(module => module.Id).Select(module => module with
        {
            Priority = module.Priority is { } priority ? Known(priority) : null,
            DisplaySeconds = module.DisplaySeconds is { } seconds ? Clamp(seconds, 1, 15, 3) : null,
        }).ToEquatableList(),
    };

    private static AppearanceSettings Normalize(AppearanceSettings appearance) => appearance with
    {
        Theme = Known(appearance.Theme),
        RestMode = Known(appearance.RestMode),
        ReducedMotion = Known(appearance.ReducedMotion),
        Accent = RgbColor.TryParse(appearance.Accent, out _) ? appearance.Accent : null,
        Opacity = Clamp(appearance.Opacity, 0.6, 1, 0.94),
        Width = Clamp(appearance.Width, 96, 320, 168),
        Height = Clamp(appearance.Height, 32, 64, 40),
        OffsetX = Clamp(appearance.OffsetX, -4000, 4000, 0),
        OffsetY = Clamp(appearance.OffsetY, 0, 2000, 8),
        AnimationSpeed = Clamp(appearance.AnimationSpeed, 0.5, 2, 1),
    };

    private static BatterySettings Normalize(BatterySettings battery)
    {
        var low = Math.Clamp(battery.LowPercent, 5, 50);
        return new() { LowPercent = low, CriticalPercent = Math.Clamp(battery.CriticalPercent, 2, low - 1) };
    }

    private static ShortcutSettings Normalize(ShortcutSettings shortcuts)
    {
        static string? Valid(string? text) => Hotkey.TryParse(text, out var hotkey) ? hotkey.ToString() : null;
        return new()
        {
            ToggleIsland = Valid(shortcuts.ToggleIsland),
            ExpandIsland = Valid(shortcuts.ExpandIsland),
            OpenSettings = Valid(shortcuts.OpenSettings),
            ToggleFocusMode = Valid(shortcuts.ToggleFocusMode),
            Dismiss = Valid(shortcuts.Dismiss),
        };
    }

    private static T Known<T>(T value) where T : struct, Enum => Enum.IsDefined(value) ? value : default;

    private static double Clamp(double value, double minimum, double maximum, double fallback) =>
        double.IsFinite(value) ? Math.Clamp(value, minimum, maximum) : fallback;
}
