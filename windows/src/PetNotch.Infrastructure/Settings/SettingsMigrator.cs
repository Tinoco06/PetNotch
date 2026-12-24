using System.Text.Json.Nodes;
using PetNotch.Core.Settings;

namespace PetNotch.Infrastructure.Settings;

/// <summary>Brings the document of an older version to the current shape, one version at a time.</summary>
/// <param name="steps">The step at index 0 goes from schema 1 to schema 2, and so on.</param>
public sealed class SettingsMigrator(params Action<JsonObject>[] steps)
{
    private const string VersionKey = "schemaVersion";

    public int LatestSchema => steps.Length + 1;

    /// <summary>Steps of this application. Add one whenever <see cref="PetNotchSettings.CurrentSchema"/> grows.</summary>
    public static SettingsMigrator Default { get; } = new();

    /// <returns>Whether the document comes from a newer application, so it cannot be fully understood.</returns>
    public bool Upgrade(JsonObject document)
    {
        var version = document[VersionKey] is JsonValue value && value.TryGetValue<int>(out var number) ? Math.Max(number, 1) : 1;
        for (; version < LatestSchema; version++) steps[version - 1](document);
        document[VersionKey] = LatestSchema;
        return version > LatestSchema;
    }
}
