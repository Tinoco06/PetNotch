using System.IO.Compression;
using Microsoft.Extensions.Logging.Abstractions;
using PetNotch.Core.Settings;
using PetNotch.Core.Updates;
using PetNotch.Pets.Behavior;
using PetNotch.Pets.Packs;

namespace PetNotch.Tests;

public sealed class PetPackTests : IDisposable
{
    private readonly string _root = Directory.CreateTempSubdirectory("petnotch-tests-").FullName;
    private readonly PetLibrary _library;

    public PetPackTests() => _library = Open(new(0, 1, 0));

    private string UserFolder => Path.Combine(_root, "user");

    public void Dispose() => Directory.Delete(_root, recursive: true);

    private PetLibrary Open(SemanticVersion version, Func<byte[], bool>? canDecode = null) =>
        new(Path.Combine(_root, "built-in"), UserFolder, version, canDecode ?? (_ => true), NullLogger<PetLibrary>.Instance);

    [Fact]
    public void Valid_pack_is_installed_found_and_removed()
    {
        var changes = 0;
        _library.Changed += () => changes++;

        var pack = _library.Install(new PetPackBuilder().ToArchive());

        Assert.Equal("Testy", pack.Manifest.Name);
        Assert.Equal("testy", _library.Find("testy")!.Manifest.Id);
        Assert.Equal(["idle.png", "manifest.json", "walk.png"], Directory.GetFiles(Path.Combine(UserFolder, "testy")).Select(Path.GetFileName).Order());

        _library.Uninstall("testy");
        Assert.Empty(_library.Packs);
        Assert.Equal(2, changes);
    }

    [Fact]
    public void Installing_again_replaces_the_previous_version()
    {
        _library.Install(new PetPackBuilder().ToArchive());
        _library.Install(new PetPackBuilder().WithManifest("\"1.0.0\"", "\"1.2.0\"").ToArchive());

        Assert.Equal("1.2.0", Assert.Single(_library.Packs).Manifest.Version);
        Assert.Single(Directory.GetDirectories(UserFolder));
    }

    [Fact]
    public void An_update_that_fails_leaves_the_pet_as_it_was()
    {
        _library.Install(new PetPackBuilder().ToArchive());
        using (File.OpenRead(Path.Combine(UserFolder, "testy", "walk.png")))
            Assert.ThrowsAny<IOException>(() => _library.Install(new PetPackBuilder().WithManifest("\"1.0.0\"", "\"1.2.0\"").ToArchive()));

        Assert.Equal("1.0.0", Assert.Single(Open(new(0, 1, 0)).Packs).Manifest.Version);
        Assert.Single(Directory.GetDirectories(UserFolder));
    }

    [Theory]
    [InlineData("../evil.png")]
    [InlineData("..\\evil.png")]
    [InlineData("C:\\evil.png")]
    [InlineData("/evil.png")]
    [InlineData("folder/idle2.png")]
    [InlineData("evil.dll")]
    [InlineData("evil.png.exe")]
    [InlineData("con.png")]
    [InlineData("IDLE.PNG:stream")]
    public void Archive_with_an_unexpected_file_is_rejected_and_leaves_nothing_behind(string name)
    {
        AssertRejected(PetPackProblem.UnsafeFile, new PetPackBuilder().With(name, [1]));

        Assert.False(File.Exists(Path.Combine(_root, "evil.png")));
        Assert.False(Directory.Exists(UserFolder));
    }

    [Fact]
    public void Decompression_bomb_is_stopped_by_its_real_size()
    {
        var bomb = new PetPackBuilder().With("bomb.png", new byte[20 * 1024 * 1024]);

        Assert.True(bomb.ToArchive().Length < PetLibrary.MaximumArchiveSize);
        AssertRejected(PetPackProblem.TooLarge, bomb);
    }

    [Fact]
    public void Archive_with_too_many_files_is_rejected()
    {
        var pack = new PetPackBuilder();
        for (var i = 0; i < PetLibrary.MaximumEntries; i++) pack.With($"extra{i}.png", [1]);

        AssertRejected(PetPackProblem.TooLarge, pack);
    }

    [Fact]
    public void Duplicate_entries_are_rejected()
    {
        var stream = new PetPackBuilder().ToArchive();
        using (var zip = new ZipArchive(stream, ZipArchiveMode.Update, leaveOpen: true)) zip.CreateEntry("idle.png");
        stream.Position = 0;

        Assert.Equal(PetPackProblem.UnsafeFile, Assert.Throws<PetPackException>(() => _library.Install(stream)).Problem);
    }

    [Fact]
    public void File_that_is_not_an_archive_is_rejected() => Assert.Equal(
        PetPackProblem.NotAnArchive,
        Assert.Throws<PetPackException>(() => _library.Install(new MemoryStream(new byte[2000]))).Problem);

    [Theory]
    [InlineData("\"schemaVersion\": 1", "\"schemaVersion\": 2", PetPackProblem.UnsupportedSchema)]
    [InlineData("\"schemaVersion\": 1, ", "", PetPackProblem.UnsupportedSchema)]
    [InlineData("\"minimumAppVersion\": \"0.1.0\"", "\"minimumAppVersion\": \"9.0.0\"", PetPackProblem.RequiresNewerApp)]
    [InlineData("\"id\": \"testy\"", "\"id\": \"../testy\"", PetPackProblem.IdentifierInvalid)]
    [InlineData("\"id\": \"testy\"", "\"id\": \"nul\"", PetPackProblem.IdentifierInvalid)]
    [InlineData("\"id\": \"testy\"", "\"id\": \"testy\\n\"", PetPackProblem.IdentifierInvalid)]
    [InlineData("\"license\": \"MIT\"", "\"license\": \"\"", PetPackProblem.MetadataInvalid)]
    [InlineData("\"author\": \"Tests\"", "\"author\": \"Many\\nlines\"", PetPackProblem.MetadataInvalid)]
    [InlineData("\"author\"", "\"description\": \"Many\\nlines\", \"author\"", PetPackProblem.MetadataInvalid)]
    [InlineData("[16, 12]", "[4096, 12]", PetPackProblem.CanvasInvalid)]
    [InlineData("[16, 12]", "[16]", PetPackProblem.CanvasInvalid)]
    [InlineData("[16, 12]", "null", PetPackProblem.ManifestInvalid)]
    [InlineData("\"idle\": {", "\"stand\": {", PetPackProblem.ClipInvalid)]
    [InlineData("\"frames\": 4", "\"frames\": 0", PetPackProblem.ClipInvalid)]
    [InlineData("\"frames\": 4", "\"frames\": 4, \"sequence\": [0, 7]", PetPackProblem.ClipInvalid)]
    [InlineData("\"frames\": 4", "\"frames\": 5", PetPackProblem.ImageInvalid)]
    [InlineData("\"fps\": 10", "\"fps\": 31", PetPackProblem.ClipInvalid)]
    [InlineData("\"fps\": 10", "\"fps\": 0", PetPackProblem.ClipInvalid)]
    [InlineData("\"fps\": 10, ", "", PetPackProblem.ManifestInvalid)]
    [InlineData("\"laps\": 3", "\"laps\": 1001", PetPackProblem.ClipInvalid)]
    [InlineData("\"speed\": 10", "\"speed\": 1e-300", PetPackProblem.ClipInvalid)]
    [InlineData("walk.png", "walk.png\\n", PetPackProblem.ClipInvalid)]
    [InlineData("walk.png", "../../secret.png", PetPackProblem.ClipInvalid)]
    [InlineData("walk.png", "missing.png", PetPackProblem.ImageInvalid)]
    [InlineData("\"clips\"", "\"clips\" oops", PetPackProblem.ManifestInvalid)]
    public void Manifest_mistakes_are_explained(string old, string replacement, PetPackProblem expected) =>
        AssertRejected(expected, new PetPackBuilder().WithManifest(old, replacement));

    [Fact]
    public void What_is_wrong_is_told_without_repeating_a_text_without_end()
    {
        var endless = new PetPackBuilder().WithManifest("\"testy\"", $"\"{new string('x', 100_000)}\"");
        var error = Assert.Throws<PetPackException>(() => _library.Install(endless.ToArchive()));
        Assert.Equal(PetPackProblem.IdentifierInvalid, error.Problem);
        Assert.InRange(error.Detail.Length, 1, 201);
        Assert.InRange(error.Message.Length, 1, 250);
        AssertRejected(PetPackProblem.MetadataInvalid, new PetPackBuilder().WithManifest("\"author\"", $"\"description\": \"{new string('x', 201)}\", \"author\""));
    }

    [Fact]
    public void Too_many_clips_are_rejected_before_reading_their_images()
    {
        var many = Enumerable.Range(0, PetPackReader.MaximumClips).Select(i => $"\"c{i}\": {{ \"file\": \"c{i}.png\", \"frames\": 1, \"fps\": 1, \"loop\": true }},");
        AssertRejected(PetPackProblem.TooLarge, new PetPackBuilder().WithManifest("\"clips\": {", "\"clips\": {" + string.Concat(many)));
    }

    [Fact]
    public void Image_that_cannot_be_decoded_is_rejected()
    {
        var hollow = PetPackBuilder.Png(64, 12, hasPixels: false);
        var library = Open(new(0, 1, 0), canDecode: image => !image.SequenceEqual(hollow));
        library.Install(new PetPackBuilder().ToArchive());
        var error = Assert.Throws<PetPackException>(() => library.Install(new PetPackBuilder().With("walk.png", hollow).ToArchive()));
        Assert.Equal((PetPackProblem.ImageInvalid, "walk.png"), (error.Problem, error.Detail));
    }

    [Theory]
    [InlineData("0.1.0-beta.1", true)]
    [InlineData("0.0.9", false)]
    public void Prerelease_shows_the_pets_of_its_release(string version, bool works)
    {
        Assert.True(SemanticVersion.TryParse(version, out var parsed));
        WriteFolder(Path.Combine(_root, "built-in", "testy"), new PetPackBuilder());
        Assert.Equal(works, Open(parsed).Find("testy") is not null);
    }

    [Fact]
    public void Folders_placed_by_hand_must_be_called_as_their_pet_and_never_hide_a_built_in_one()
    {
        WriteFolder(Path.Combine(_root, "built-in", "testy"), new PetPackBuilder());
        WriteFolder(Path.Combine(UserFolder, "testy"), new PetPackBuilder());
        WriteFolder(Path.Combine(UserFolder, "other"), new PetPackBuilder().WithManifest("\"testy\"", "\"another\""));
        Assert.True(Assert.Single(_library.Packs).IsBuiltIn);
    }

    [Fact]
    public void Missing_manifest_and_broken_image_are_rejected()
    {
        AssertRejected(PetPackProblem.ManifestMissing, new PetPackBuilder().Without("manifest.json"));
        AssertRejected(PetPackProblem.ImageInvalid, new PetPackBuilder().With("walk.png", PetPackBuilder.Png(64, 12)[..40]));
    }

    [Fact]
    public void Built_in_pet_cannot_be_replaced_and_broken_folders_are_skipped()
    {
        WriteFolder(Path.Combine(_root, "built-in", "testy"), new PetPackBuilder());
        WriteFolder(Path.Combine(UserFolder, "broken"), new PetPackBuilder().WithManifest("{", "["));

        Assert.True(Assert.Single(_library.Packs).IsBuiltIn);
        AssertRejected(PetPackProblem.IdentifierReserved, new PetPackBuilder());
        _library.Uninstall("testy");
        Assert.Equal("testy", _library.Find("unknown")!.Manifest.Id);
    }

    [Fact]
    public void Missing_clips_fall_back_to_the_closest_one()
    {
        var manifest = PetManifest.Parse(new PetPackBuilder().Read("manifest.json"));

        Assert.Equal(("walk", "play"), (PetBehaviors.ClipName(PetBehavior.Running, manifest), PetBehaviors.ClipName(PetBehavior.Jumping, manifest)));
        Assert.All(Enum.GetValues<PetBehavior>(), behavior => Assert.Contains(PetBehaviors.ClipName(behavior, manifest), manifest.Clips.Keys));
    }

    [Fact]
    public void The_usual_pet_goes_first_and_takes_the_place_of_the_missing_ones()
    {
        foreach (var id in new[] { "abby", PetSettings.UsualPet, "zoe" })
            WriteFolder(Path.Combine(_root, "built-in", id), new PetPackBuilder().WithManifest("\"testy\"", $"\"{id}\""));

        Assert.Equal([PetSettings.UsualPet, "abby", "zoe"], _library.Packs.Select(pack => pack.Manifest.Id));
        Assert.Equal(PetSettings.UsualPet, _library.Find("unknown")!.Manifest.Id);
    }

    [Theory]
    [InlineData(0, 0, 100)]
    [InlineData(150, 2, 150)]
    [InlineData(300, 0, 100)]
    [InlineData(450, 2, 150)]
    [InlineData(599, 2, 1)]
    [InlineData(600, 0, null)]
    [InlineData(9999, 0, null)]
    public void Repeating_clip_waits_only_for_different_frames_and_then_rests(int elapsed, int frame, int? remaining)
    {
        var clip = Clip(fps: 10, loop: true) with { Sequence = [0, 2, 2], Laps = 2 };

        Assert.Equal((frame, remaining is { } ms ? TimeSpan.FromMilliseconds(ms) : null), clip.At(TimeSpan.FromMilliseconds(elapsed)));
    }

    [Fact]
    public void Clip_that_does_not_loop_stays_on_its_last_frame() =>
        Assert.Equal((2, null), Clip(fps: 10, loop: false).At(TimeSpan.FromMilliseconds(200)));

    [Theory]
    [InlineData(0.1)]
    [InlineData(3)]
    [InlineData(7.7)]
    [InlineData(24)]
    [InlineData(30)]
    public void Every_wait_ends_in_the_next_frame(double fps)
    {
        var (clip, now) = (Clip(fps, loop: true), TimeSpan.Zero);
        for (var step = 0; step < 1000; step++)
        {
            var (frame, remaining) = clip.At(now);
            Assert.Equal(step % 3, frame);
            now += remaining!.Value;
        }
    }

    private static PetClip Clip(double fps, bool loop) => new() { File = "clip.png", Frames = 3, Fps = fps, Loop = loop };

    private void AssertRejected(PetPackProblem expected, PetPackBuilder pack) =>
        Assert.Equal(expected, Assert.Throws<PetPackException>(() => _library.Install(pack.ToArchive())).Problem);

    private static void WriteFolder(string folder, PetPackBuilder pack)
    {
        Directory.CreateDirectory(folder);
        foreach (var name in new[] { "manifest.json", "idle.png", "walk.png" }) File.WriteAllBytes(Path.Combine(folder, name), pack.Read(name)!);
    }
}
