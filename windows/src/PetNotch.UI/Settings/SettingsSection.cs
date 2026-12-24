using PetNotch.Core.Localization;
using PetNotch.Core.Settings;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings;

/// <summary>
/// Makes rows that read and write one section of the settings. The texts of each row are <c>{key}</c>
/// and, when it exists, <c>{key}.Description</c>.
/// </summary>
public sealed class SettingsSection<T>(
    ISettingsService settings, ILocalizationService text, Func<PetNotchSettings, T> get, Func<PetNotchSettings, T, PetNotchSettings> set)
{
    public SwitchRow Switch(string key, Func<T, bool> read, Func<T, bool, T> write) =>
        new(text[key], Describe(key), () => read(Current), value => Update(section => write(section, value)));

    /// <summary>One option for each value of an enumeration, named <c>{Type}.{Value}</c>.</summary>
    public ChoiceRow Choice<TValue>(string key, Func<T, TValue> read, Func<T, TValue, T> write) where TValue : struct, Enum
    {
        var options = Option.For<TValue>(text);
        return Choice(key, () => options, read, write);
    }

    public ChoiceRow Choice<TValue>(string key, Func<IReadOnlyList<Option>> options, Func<T, TValue> read, Func<T, TValue, T> write) =>
        new(text[key], Describe(key), options, () => read(Current), value => Update(section => write(section, (TValue)value!)));

    public SliderRow Slider(string key, Func<Limits> limits, Func<T, double> read, Func<T, double, T> write, Func<double, string> format) =>
        new(text[key], Describe(key), limits, () => read(Current), value => Update(section => write(section, value)), format);

    private T Current => get(settings.Current);
    private string? Describe(string key) => text.Find($"{key}.Description");
    private void Update(Func<T, T> change) => settings.Update(current => set(current, change(get(current))));
}
