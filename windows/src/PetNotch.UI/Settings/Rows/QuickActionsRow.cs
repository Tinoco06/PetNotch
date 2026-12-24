using System.IO;
using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Localization;
using PetNotch.Core.Platform;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;

namespace PetNotch.UI.Settings.Rows;

/// <summary>The programs of the user that open from the island.</summary>
public sealed partial class QuickActionsRow(ISettingsService settings, ILauncher launcher, IFilePicker files, ILocalizationService text)
    : ListRow(text["QuickActions.Yours"], text["QuickActions.Yours.Description"])
{
    public bool CanAdd => Entries.Count < SettingsNormalizer.MaximumQuickActions;

    protected override EquatableList<ListEntry> Read() =>
        [.. settings.Current.QuickActions.Select((action, index) => new ListEntry(index, action.Name, action.Path))];

    protected override void Remove(ListEntry entry) => Change(actions => actions.Where((_, index) => !index.Equals(entry.Id)));

    [RelayCommand]
    private void Add()
    {
        if (files.Pick(text["QuickActions.Programs"], "*.exe;*.lnk") is not { } path) return;
        Problem = launcher.CanOpen(path) ? null : text["QuickActions.NotAllowed"];
        if (Problem is null) Change(actions => actions.Append(new(Path.GetFileNameWithoutExtension(path), path)));
    }

    private void Change(Func<IEnumerable<QuickAction>, IEnumerable<QuickAction>> change) =>
        settings.Update(current => current with { QuickActions = change(current.QuickActions).ToEquatableList() });
}
