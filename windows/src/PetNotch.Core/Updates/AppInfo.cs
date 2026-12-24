using System.Reflection;

namespace PetNotch.Core.Updates;

/// <summary>What this build knows about itself.</summary>
/// <param name="Repository">Where its releases are published, as <c>Directory.Build.props</c> says.</param>
public sealed record AppInfo(SemanticVersion Version, Uri Repository)
{
    public static AppInfo From(Assembly assembly)
    {
        _ = SemanticVersion.TryParse(assembly.GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion, out var version);
        return new(version, new(assembly.GetCustomAttributes<AssemblyMetadataAttribute>().Single(item => item.Key == "RepositoryUrl").Value!));
    }
}
