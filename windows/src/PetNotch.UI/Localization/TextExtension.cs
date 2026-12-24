using System.ComponentModel;
using System.Globalization;
using System.Windows.Data;
using System.Windows.Markup;
using PetNotch.Core.Localization;

namespace PetNotch.UI.Localization;

/// <summary>Text in the current language, as <c>{l:Text Settings.Window}</c>. It changes when the language does.</summary>
[MarkupExtensionReturnType(typeof(object))]
public sealed class TextExtension(string key) : MarkupExtension
{
    public override object ProvideValue(IServiceProvider serviceProvider) =>
        new Binding($"[{key}]") { Source = LocalizedText.Shared, Mode = BindingMode.OneWay }.ProvideValue(serviceProvider);
}

/// <summary>
/// What the bindings of <see cref="TextExtension"/> look at. XAML creates them, so it has to be reachable
/// without injection. As a converter, it finds the text of a key that comes from a model.
/// </summary>
public sealed class LocalizedText : INotifyPropertyChanged, IValueConverter
{
    private ILocalizationService? _service;

    public static LocalizedText Shared { get; } = new();

    public string this[string key] => _service?[key] ?? key;

    public event PropertyChangedEventHandler? PropertyChanged;

    public void Use(ILocalizationService service)
    {
        if (_service is not null) _service.Changed -= Refresh;
        _service = service;
        service.Changed += Refresh;
        Refresh();
    }

    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture) => value is string key ? this[key] : "";
    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) => throw new NotSupportedException();

    private void Refresh() => PropertyChanged?.Invoke(this, new(Binding.IndexerName));
}
