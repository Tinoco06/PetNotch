using System.Buffers.Binary;

namespace PetNotch.Pets.Packs;

/// <summary>Checks the structure and size of a PNG without decoding it, so nothing large is ever allocated.</summary>
public static class PngHeader
{
    private static ReadOnlySpan<byte> Signature => [0x89, (byte)'P', (byte)'N', (byte)'G', 0x0D, 0x0A, 0x1A, 0x0A];
    private const int ChunkOverhead = 12;

    public static bool TryRead(ReadOnlySpan<byte> file, out int width, out int height)
    {
        (width, height) = (0, 0);
        if (!file.StartsWith(Signature)) return false;

        var rest = file[Signature.Length..];
        for (var isFirst = true; rest.Length >= ChunkOverhead; isFirst = false)
        {
            var length = BinaryPrimitives.ReadUInt32BigEndian(rest);
            var type = rest.Slice(4, 4);
            if (length > rest.Length - ChunkOverhead) return false;
            if (isFirst)
            {
                if (!type.SequenceEqual("IHDR"u8) || length != 13) return false;
                var (w, h) = (BinaryPrimitives.ReadUInt32BigEndian(rest[8..]), BinaryPrimitives.ReadUInt32BigEndian(rest[12..]));
                if (w is 0 or > int.MaxValue || h is 0 or > int.MaxValue) return false;
                (width, height) = ((int)w, (int)h);
            }
            if (type.SequenceEqual("IEND"u8)) return true;
            rest = rest[(int)(length + ChunkOverhead)..];
        }
        return false;
    }
}
