namespace PetNotch.Infrastructure.Storage;

/// <summary>Where files live. A portable copy keeps everything beside the program.</summary>
public sealed record AppPaths(string Program, string Data)
{
    public const string PortableMarker = "portable.txt";

    /// <param name="data">Uses another data folder, for tests and measurements that must not touch the user's.</param>
    public static AppPaths Detect(string program, string? data = null) => new(program,
        data is not null ? Path.GetFullPath(data)
        : File.Exists(Path.Combine(program, PortableMarker)) ? Path.Combine(program, "Data")
        : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "PetNotch"));

    public string SettingsFile => Path.Combine(Data, "settings.json");
    public string State => Path.Combine(Data, "State");
    public string Logs => Path.Combine(Data, "Logs");
    public string UserPets => Path.Combine(Data, "Pets");
    public string BuiltInPets => Path.Combine(Program, "Pets");
}
