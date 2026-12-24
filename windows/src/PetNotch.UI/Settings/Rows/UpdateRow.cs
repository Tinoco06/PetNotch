using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Localization;
using PetNotch.Core.Platform;
using PetNotch.Core.Updates;

namespace PetNotch.UI.Settings.Rows;

/// <summary>Looks for a new version, and says where to get it. Installing it is up to the user.</summary>
public sealed partial class UpdateRow(UpdateMonitor updates, ILauncher launcher, ILocalizationService text) : SettingsRow(text["Updates.Version"])
{
    public override string Description => updates switch
    {
        { IsChecking: true } => text["Updates.Checking"],
        { Result: UpdateResult.Available found } => text.Format("Updates.Found", found.Version),
        { Result: UpdateResult.UpToDate } => text["Updates.UpToDate"],
        { Result: UpdateResult.Failed } => text["Updates.Failed"],
        _ => text["Updates.Never"],
    };

    public bool HasNewVersion => Found is not null;
    public string? Notes => Found is { } version ? PlainText.FromMarkdown(version.Notes) : null;

    private UpdateResult.Available? Found => updates.Result as UpdateResult.Available;

    [RelayCommand]
    private Task CheckAsync() => updates.CheckAsync();

    [RelayCommand]
    private void OpenPage()
    {
        if (Found is { } version) launcher.OpenLink(version.Page);
    }
}
