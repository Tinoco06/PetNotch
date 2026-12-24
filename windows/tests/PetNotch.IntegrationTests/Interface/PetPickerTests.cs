using System.Globalization;
using Microsoft.Extensions.Logging.Abstractions;
using PetNotch.Core.Localization;
using PetNotch.Core.Settings;
using PetNotch.Pets.Packs;
using PetNotch.UI.Controls;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.Tests;

/// <summary>With the packs that come with the application, as they are published.</summary>
public sealed class PetPickerTests : IDisposable
{
    private readonly TemporaryFolder _folder = new();
    private readonly FakeSettings _settings = new();
    private readonly FakeFiles _files = new();
    private readonly PetLibrary _library;
    private readonly PetPickerRow _row;

    public PetPickerTests()
    {
        _library = new(
            Path.Combine(AppContext.BaseDirectory, "Pets"), _folder.File("Pets"), new(0, 1, 0), SpriteSheet.CanDecode, NullLogger<PetLibrary>.Instance);
        _row = new(_library, _settings, _files, new KeyText());
        _library.Changed += _row.Reload;
    }

    public void Dispose() => _folder.Dispose();

    private void Import(PetPackBuilder pack)
    {
        _files.Choice = _folder.File("pack.zip");
        using (var file = File.Create(_files.Choice)) pack.ToArchive().CopyTo(file);
        _row.ImportCommand.Execute(null);
    }

    [Fact]
    public void PetNotch_comes_with_five_pets()
    {
        Assert.Equal(["Nori", "Coco", "Milo", "Pipo", "Tango"], _row.Pets.Select(pet => pet.Name));
        Assert.All(_row.Pets, pet => Assert.False(pet.IsRemovable));
        Assert.Equal(("nori", false), (_row.Selected!.Id, _row.CanRemove));
        _row.Selected = _row.Pets[^1];
        Assert.Equal("tango", _settings.Current.Pet.PetId);
    }

    [Theory]
    [InlineData("en", "A crab that dances with its claws up.")]
    [InlineData("es", "Un cangrejo que baila con las pinzas en alto.")]
    public void Each_one_says_what_it_is_like_and_who_drew_it(string language, string tango)
    {
        var culture = CultureInfo.GetCultureInfo(language);
        var row = new PetPickerRow(_library, _settings, _files, new LocalizationService(culture, culture));
        Assert.Equal($"{tango}\nPetNotch contributors", row.Pets[^1].About);
        Assert.All(row.Pets, pet => Assert.Equal(2, pet.About.Split('\n').Length));
    }

    /// <summary>What the Mac version asks for, which shares the format.</summary>
    [Fact]
    public void They_would_also_live_on_a_Mac() => Assert.All(_library.Packs, pack =>
    {
        Assert.Superset(new HashSet<string> { "idle", "walk", "play", "react", "sleep" }, pack.Manifest.Clips.Keys.ToHashSet());
        Assert.True(pack.Manifest.Clips["walk"].Speed > 0);
    });

    [Fact]
    public void Another_is_imported_and_removed()
    {
        Import(new());
        Assert.Equal(("testy", "Tests", true, null), (_row.Selected!.Id, _row.Selected.About, _row.CanRemove, _row.Problem));
        Import(new PetPackBuilder().WithManifest("\"author\"", "\"description\": \"Never fails.\", \"author\""));
        Assert.Equal("Never fails.\nTests", _row.Selected.About);
        _row.RemoveCommand.Execute(null);
        Assert.Equal(("nori", 5), (_row.Selected!.Id, _row.Pets.Count));
    }

    [Fact]
    public void A_pack_that_is_rejected_says_why_and_changes_nothing()
    {
        Import(new PetPackBuilder().With("run.exe", [1]));
        Assert.StartsWith("PetPack.UnsafeFile", _row.Problem);
        Import(new PetPackBuilder().WithManifest("\"testy\"", "\"nori\""));
        Assert.StartsWith("PetPack.IdentifierReserved", _row.Problem);
        Import(new PetPackBuilder().With("walk.png", PetPackBuilder.Png(64, 12, hasPixels: false)));
        Assert.StartsWith("PetPack.ImageInvalid", _row.Problem);
        _files.Choice = _folder.File("missing.zip");
        _row.ImportCommand.Execute(null);
        Assert.Equal("Pets.NotSaved", _row.Problem);
        Assert.Equal(("nori", 5), (_row.Selected!.Id, _row.Pets.Count));

        _files.Choice = null;
        _row.ImportCommand.Execute(null);
        Assert.Equal(new PetSettings(), _settings.Current.Pet);
    }
}
