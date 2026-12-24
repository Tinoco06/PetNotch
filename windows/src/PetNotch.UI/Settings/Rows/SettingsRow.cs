using CommunityToolkit.Mvvm.ComponentModel;
using PetNotch.Core.Localization;

namespace PetNotch.UI.Settings.Rows;

/// <summary>A line of the settings window: what it is about, and what is needed to change it.</summary>
public abstract partial class SettingsRow(string title, string? description = null) : ObservableObject
{
    public string Title { get; } = title;
    public virtual string? Description { get; } = description;

    /// <summary>What went wrong, until something else is tried.</summary>
    [ObservableProperty]
    public partial string? Problem { get; protected set; }

    /// <summary>Reads its value again, because what it depends on may have changed somewhere else.</summary>
    public virtual void Refresh() => OnPropertyChanged(string.Empty);
}

public sealed class SwitchRow(string title, string? description, Func<bool> read, Action<bool> write) : SettingsRow(title, description)
{
    public bool IsOn
    {
        get => read();
        set
        {
            write(value);
            OnPropertyChanged();
        }
    }
}

public sealed record Option(object? Value, string Name)
{
    /// <summary>One for each value of an enumeration, named <c>{Type}.{Value}</c>.</summary>
    public static IReadOnlyList<Option> For<T>(ILocalizationService text) where T : struct, Enum =>
        [.. Enum.GetValues<T>().Select(value => new Option(value, text[$"{typeof(T).Name}.{value}"]))];

    /// <summary>What lists show, and screen readers say.</summary>
    public override string ToString() => Name;
}

/// <param name="options">Evaluated again on each refresh, because some depend on what is connected.</param>
public sealed class ChoiceRow(string title, string? description, Func<IReadOnlyList<Option>> options, Func<object?> read, Action<object?> write)
    : SettingsRow(title, description)
{
    /// <summary>The same list while nothing changes, or the control would start again.</summary>
    public IReadOnlyList<Option> Options { get; private set; } = options();

    public Option? Selected
    {
        get => Options.FirstOrDefault(option => Equals(option.Value, read()));
        set
        {
            // The control clears the selection while its options change.
            if (value is not null) write(value.Value);
        }
    }

    public override void Refresh()
    {
        if (options() is var latest && !latest.SequenceEqual(Options))
        {
            Options = latest;
            OnPropertyChanged(nameof(Options));
        }
        base.Refresh();
    }
}

/// <param name="Step">Values in between are not offered.</param>
public sealed record Limits(double Minimum, double Maximum, double Step = 1);

public sealed class SliderRow(string title, string? description, Func<Limits> limits, Func<double> read, Action<double> write, Func<double, string> format)
    : SettingsRow(title, description)
{
    private const int Decimals = 3;

    public Limits Limits => limits();
    public string Text => format(Value);

    public double Value
    {
        get => read();
        set => write(Math.Round(Math.Round(value / Limits.Step) * Limits.Step, Decimals));
    }
}
