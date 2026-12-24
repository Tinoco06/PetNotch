using System.IO;
using CommunityToolkit.Mvvm.ComponentModel;
using PetNotch.Core.Localization;
using PetNotch.Core.Updates;

namespace PetNotch.UI.Settings.Rows;

/// <summary>The name and the version of the application.</summary>
public sealed class AboutRow(AppInfo app, ILocalizationService text) : SettingsRow(nameof(PetNotch), text["About.Description"])
{
    public string Version { get; } = text.Format("About.Version", app.Version);
}

/// <summary>Credit for the work of others, exactly as it comes with the source code.</summary>
public sealed partial class NoticesRow(ILocalizationService text) : SettingsRow(text["About.Notices"], text["About.Notices.Description"])
{
    private const string Resource = "THIRD_PARTY_NOTICES.md";

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(Text))]
    public partial bool IsExpanded { get; set; }

    public string Text => IsExpanded ? Read() : "";

    private static string Read()
    {
        using var stream = typeof(NoticesRow).Assembly.GetManifestResourceStream(Resource)!;
        using var reader = new StreamReader(stream);
        return PlainText.FromMarkdown(reader.ReadToEnd());
    }
}
