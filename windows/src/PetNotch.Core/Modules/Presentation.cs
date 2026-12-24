namespace PetNotch.Core.Modules;

/// <summary>Icons by meaning. The interface decides how each one is drawn.</summary>
public enum IconKind
{
    None, VolumeMute, VolumeLow, VolumeMedium, VolumeHigh, Speaker,
    Battery, BatteryCharging, BatteryLow, BatterySaver, Plug,
    Music, Play, Pause, Previous, Next,
    Bluetooth, Headphones, WiFi, Ethernet, Cellular, Offline,
    Clock, Calendar, Globe, Performance, Processor, Memory, Graphics, Disk, Download, Upload,
    Timer, Stopwatch, Focus, Break, Bell, Reset,
    Settings, Folder, TaskManager, Application, Modules, Pet, Palette, Power, Home,
    Add, Remove, Delete, Import, Link, Swap, Hide, Minimize,
    ChevronDown, ChevronLeft, ChevronRight, Check, Info, Warning,
}

public enum Tone { Neutral, Accent, Positive, Warning, Critical }

/// <summary>What an event shows in the compact island.</summary>
/// <param name="Progress">From 0 to 1, drawn along the tide line.</param>
public sealed record CompactPresentation(
    IconKind Icon, string Title, string? Detail = null, double? Progress = null, Tone Tone = Tone.Neutral);

/// <summary>A small fact for the hover preview.</summary>
public sealed record Glance(IconKind Icon, string Text, Tone Tone = Tone.Neutral);

/// <summary>A module whose card is a single fact. Several of them share a row.</summary>
public sealed record StatusPanel(IconKind Icon, string Title, string Detail, Tone Tone = Tone.Neutral);

/// <summary>Presentation models that fill the tide line while they are on screen.</summary>
public interface IHasProgress
{
    double? Progress { get; }
}
