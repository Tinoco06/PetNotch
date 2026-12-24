namespace PetNotch.Core.Updates;

public abstract record UpdateResult
{
    public sealed record Available(SemanticVersion Version, Uri Page, string Notes) : UpdateResult;
    public sealed record UpToDate : UpdateResult;
    public sealed record Failed : UpdateResult;
}

/// <summary>Asks GitHub for newer releases. It never downloads or installs anything.</summary>
public interface IUpdateService
{
    Task<UpdateResult> CheckAsync(bool includePrereleases, CancellationToken cancellation = default);
}
