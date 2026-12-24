using System.IO;
using System.Windows.Media;
using CommunityToolkit.Mvvm.Input;
using PetNotch.Core.Localization;
using PetNotch.Core.Settings;
using PetNotch.Pets.Behavior;
using PetNotch.Pets.Packs;
using PetNotch.UI.Controls;

namespace PetNotch.UI.Settings.Rows;

/// <param name="About">What it is like, if that is known, and who drew it.</param>
public sealed record PetCard(string Id, string Name, string About, ImageSource Portrait, bool IsRemovable);

/// <summary>The pets there are to choose from, and the way to bring more.</summary>
public sealed partial class PetPickerRow : SettingsRow
{
    private readonly PetLibrary _library;
    private readonly ISettingsService _settings;
    private readonly IFilePicker _files;
    private readonly ILocalizationService _text;

    public PetPickerRow(PetLibrary library, ISettingsService settings, IFilePicker files, ILocalizationService text)
        : base(text["Pets.Choose"], text["Pets.Choose.Description"])
    {
        (_library, _settings, _files, _text) = (library, settings, files, text);
        Reload();
    }

    public IReadOnlyList<PetCard> Pets { get; private set; } = [];

    public PetCard? Selected
    {
        get => _library.Find(_settings.Current.Pet.PetId) is { } pack ? Pets.FirstOrDefault(pet => pet.Id == pack.Manifest.Id) : null;
        set
        {
            if (value is not null) Choose(value.Id);
        }
    }

    public bool CanRemove => Selected is { IsRemovable: true };

    /// <summary>There are other pets now.</summary>
    public void Reload()
    {
        Pets = [.. _library.Packs.Select(ToCard)];
        OnPropertyChanged(nameof(Pets));
        Refresh();
    }

    [RelayCommand]
    private void Import()
    {
        if (_files.Pick(_text["Pets.Packs"], "*.zip") is not { } path) return;
        try
        {
            using var archive = File.OpenRead(path);
            Choose(_library.Install(archive).Manifest.Id);
            Problem = null;
        }
        catch (PetPackException error)
        {
            Problem = $"{_text[$"PetPack.{error.Problem}"]} {error.Detail}".TrimEnd();
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            Problem = _text["Pets.NotSaved"];
        }
    }

    [RelayCommand]
    private void Remove()
    {
        if (Selected is not { IsRemovable: true } pet) return;
        try
        {
            _library.Uninstall(pet.Id);
            Problem = null;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            Problem = _text["Pets.NotRemoved"];
        }
    }

    private void Choose(string id) => _settings.Update(current => current with { Pet = current.Pet with { PetId = id } });

    private PetCard ToCard(PetPack pack)
    {
        var pet = pack.Manifest;
        // Those of PetNotch are described in every language, and the others in that of whoever made them.
        var description = _text.Find($"Pet.{pet.Id}") ?? pet.Description;
        return new(pet.Id, pet.Name, $"{description}\n{pet.Author}".Trim(), SpriteSheet.Cut(pack, pack.ClipFor(PetBehavior.Idle).File, 0), !pack.IsBuiltIn);
    }
}
