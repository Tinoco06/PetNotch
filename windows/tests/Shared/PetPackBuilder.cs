using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;

namespace PetNotch.Tests;

/// <summary>Builds pet packs, good and bad, without any file from the repository.</summary>
internal sealed class PetPackBuilder
{
    public const string Manifest = """
        {
          "schemaVersion": 1, "id": "testy", "name": "Testy", "author": "Tests", "license": "MIT",
          "version": "1.0.0", "minimumAppVersion": "0.1.0", "canvas": [16, 12],
          "clips": {
            "idle": { "file": "idle.png", "frames": 2, "fps": 5, "loop": true, "laps": 3 },
            "walk": { "file": "walk.png", "frames": 4, "fps": 10, "loop": true, "speed": 10 },
            "play": { "file": "walk.png", "frames": 4, "fps": 5, "loop": true },
            "react": { "file": "idle.png", "frames": 2, "fps": 8, "loop": false },
            "sleep": { "file": "idle.png", "frames": 2, "fps": 2, "loop": true, "laps": 4, "mirrors": false }
          }
        }
        """;

    private readonly Dictionary<string, byte[]> _files = new()
    {
        ["manifest.json"] = Encoding.UTF8.GetBytes(Manifest),
        ["idle.png"] = Png(32, 12),
        ["walk.png"] = Png(64, 12),
    };

    public PetPackBuilder With(string name, byte[] content)
    {
        _files[name] = content;
        return this;
    }

    public PetPackBuilder WithManifest(string old, string replacement) =>
        With("manifest.json", Encoding.UTF8.GetBytes(Encoding.UTF8.GetString(_files["manifest.json"]).Replace(old, replacement)));

    public PetPackBuilder Without(string name)
    {
        _files.Remove(name);
        return this;
    }

    public byte[]? Read(string name) => _files.GetValueOrDefault(name);

    public MemoryStream ToArchive()
    {
        var stream = new MemoryStream();
        using (var zip = new ZipArchive(stream, ZipArchiveMode.Create, leaveOpen: true))
        {
            foreach (var (name, content) in _files)
            {
                using var entry = zip.CreateEntry(name, CompressionLevel.SmallestSize).Open();
                entry.Write(content);
            }
        }
        stream.Position = 0;
        return stream;
    }

    /// <summary>A transparent image that any decoder accepts, unless it lacks its pixels.</summary>
    public static byte[] Png(int width, int height, bool hasPixels = true)
    {
        using var output = new MemoryStream();
        output.Write([0x89, (byte)'P', (byte)'N', (byte)'G', 0x0D, 0x0A, 0x1A, 0x0A]);
        var header = new byte[13];
        BinaryPrimitives.WriteInt32BigEndian(header, width);
        BinaryPrimitives.WriteInt32BigEndian(header.AsSpan(4), height);
        (header[8], header[9]) = (8, 6);
        WriteChunk(output, "IHDR", header);
        using var pixels = new MemoryStream();
        using (var zlib = new ZLibStream(pixels, CompressionLevel.Fastest, leaveOpen: true)) zlib.Write(new byte[(width * 4 + 1) * height]);
        if (hasPixels) WriteChunk(output, "IDAT", pixels.ToArray());
        WriteChunk(output, "IEND", []);
        return output.ToArray();
    }

    private static void WriteChunk(Stream output, string type, byte[] data)
    {
        Span<byte> number = stackalloc byte[4];
        BinaryPrimitives.WriteInt32BigEndian(number, data.Length);
        output.Write(number);
        byte[] body = [.. Encoding.ASCII.GetBytes(type), .. data];
        output.Write(body);
        BinaryPrimitives.WriteUInt32BigEndian(number, Crc32(body));
        output.Write(number);
    }

    private static uint Crc32(byte[] data)
    {
        var crc = uint.MaxValue;
        foreach (var value in data)
        {
            crc ^= value;
            for (var bit = 0; bit < 8; bit++) crc = (crc >> 1) ^ (0xEDB88320 & (uint)-(int)(crc & 1));
        }
        return ~crc;
    }
}
