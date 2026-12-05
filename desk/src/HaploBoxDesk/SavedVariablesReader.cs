using System.Globalization;
using System.Text;

namespace HaploBoxDesk;

/// <summary>
/// Reads the data WoW writes into a SavedVariables file: top-level <c>Name = value</c> lines whose
/// values are strings, numbers, true, false, nil and tables of those. Nothing is evaluated; any other
/// Lua (a call, an expression, a long string) is an error. Size, depth and value count are capped.
/// </summary>
internal static class SavedVariablesReader
{
    internal const int MaxBytes = 2 * 1024 * 1024, MaxDepth = 32, MaxValues = 200_000;

    /// <summary>Reads at most MaxBytes + 1 bytes, so an oversized file is refused without loading it.</summary>
    internal static byte[] ReadFile(string path)
    {
        using var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
        var buffer = new byte[MaxBytes + 1];
        int total = 0, read;
        while (total < buffer.Length && (read = stream.Read(buffer, total, buffer.Length - total)) > 0) total += read;
        if (total > MaxBytes) throw new InvalidDataException("the file is larger than 2 MB");
        return buffer[..total];
    }

    internal static Dictionary<string, object?> Parse(string text) => Parse(Encoding.UTF8.GetBytes(text));
    internal static Dictionary<string, object?> Parse(byte[] data)
    {
        if (data.Length > MaxBytes) throw new InvalidDataException("the file is larger than 2 MB");
        return new Parser(data).Top();
    }

    /// <summary>
    /// Parses like <see cref="Parse(byte[])"/> and also gives each top-level value's byte span (start, end
    /// exclusive). A name assigned twice is an error here, so a span always belongs to the value read.
    /// </summary>
    /// <remarks>Lossy lists where a string starts whose bytes, after its escapes, are not valid UTF-8 (it reads with U+FFFD).</remarks>
    internal static (Dictionary<string, object?> Values, Dictionary<string, (int Start, int End)> Spans, List<int> Lossy) ParseWithSpans(byte[] data)
    {
        if (data.Length > MaxBytes) throw new InvalidDataException("the file is larger than 2 MB");
        var parser = new Parser(data) { Spans = new(StringComparer.Ordinal), Lossy = [] };
        return (parser.Top(), parser.Spans, parser.Lossy);
    }
    private static readonly UTF8Encoding StrictUtf8 = new(false, true);

    private sealed class Parser(byte[] s)
    {
        private int i, values;
        internal Dictionary<string, (int Start, int End)>? Spans;
        internal List<int>? Lossy;

        internal Dictionary<string, object?> Top()
        {
            var result = new Dictionary<string, object?>(StringComparer.Ordinal);
            if (s.Length >= 3 && s[0] == 0xEF && s[1] == 0xBB && s[2] == 0xBF) i = 3;
            while (true)
            {
                Skip();
                if (i >= s.Length) return result;
                var name = Name() ?? throw Fail("a variable name");
                Skip(); Expect((byte)'=');
                Skip();
                var start = i;
                if (Spans != null && Spans.ContainsKey(name)) throw Fail("each name assigned once");
                result[name] = Value(0);
                Spans?.Add(name, (start, i));
            }
        }

        private object? Value(int depth)
        {
            Skip();
            if (i >= s.Length) throw Fail("a value");
            if (++values > MaxValues) throw new InvalidDataException("too many values");
            var c = s[i];
            if (c == '"') return Text();
            if (c == '{') return Table(depth + 1);
            if (c == '-' || c == '.' || c is >= (byte)'0' and <= (byte)'9') return Number();
            return Name() switch
            {
                "true" => true,
                "false" => false,
                "nil" => null,
                _ => throw Fail("a value"),
            };
        }

        private LuaTable Table(int depth)
        {
            if (depth > MaxDepth) throw new InvalidDataException("tables are nested too deep");
            i++; // {
            var table = new LuaTable();
            var next = 1;
            while (true)
            {
                Skip();
                if (i >= s.Length) throw Fail("}");
                if (s[i] == '}') { i++; return table; }
                if (s[i] == '[')
                {
                    i++;
                    var key = Value(depth);
                    if (key is not (string or double)) throw Fail("a string or number key");
                    Skip(); Expect((byte)']'); Skip(); Expect((byte)'=');
                    table.Entries[key] = Value(depth);
                }
                else table.Entries[(double)next++] = Value(depth);
                Skip();
                if (i < s.Length && (s[i] == ',' || s[i] == ';')) i++;
                else if (i >= s.Length || s[i] != '}') throw Fail(", or }");
            }
        }

        private string Text()
        {
            var start = i++; // "
            var bytes = new List<byte>();
            while (true)
            {
                if (i >= s.Length || s[i] == '\n' || s[i] == '\r') throw Fail("the end of the string");
                var c = s[i++];
                if (c == '"') return Decode(bytes.ToArray(), start);
                if (c != '\\') { bytes.Add(c); continue; }
                if (i >= s.Length) throw Fail("an escape");
                var e = s[i++];
                switch (e)
                {
                    case (byte)'n': bytes.Add((byte)'\n'); break;
                    case (byte)'t': bytes.Add((byte)'\t'); break;
                    case (byte)'r': bytes.Add((byte)'\r'); break;
                    case (byte)'a': bytes.Add(7); break;
                    case (byte)'b': bytes.Add(8); break;
                    case (byte)'f': bytes.Add(12); break;
                    case (byte)'v': bytes.Add(11); break;
                    case (byte)'\\' or (byte)'"' or (byte)'\'': bytes.Add(e); break;
                    case (byte)'\n': bytes.Add(e); if (i < s.Length && s[i] == '\r') i++; break;
                    case (byte)'\r': bytes.Add((byte)'\n'); if (i < s.Length && s[i] == '\n') i++; break;
                    case >= (byte)'0' and <= (byte)'9':
                        var code = e - '0';
                        for (var n = 0; n < 2 && i < s.Length && s[i] is >= (byte)'0' and <= (byte)'9'; n++) code = code * 10 + (s[i++] - '0');
                        if (code > 255) throw Fail("an escape below 256");
                        bytes.Add((byte)code); break;
                    default: throw Fail("a known escape");
                }
            }
        }

        private string Decode(byte[] bytes, int start)
        {
            if (Lossy != null)
            {
                try { return StrictUtf8.GetString(bytes); }
                catch (DecoderFallbackException) { Lossy.Add(start); }
            }
            return Encoding.UTF8.GetString(bytes);
        }

        private double Number()
        {
            var start = i;
            while (i < s.Length && (s[i] is >= (byte)'0' and <= (byte)'9' || s[i] is (byte)'-' or (byte)'+' or (byte)'.' or (byte)'e' or (byte)'E')) i++;
            var text = Encoding.ASCII.GetString(s, start, i - start);
            if (!double.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out var value) || !double.IsFinite(value))
                throw Fail("a number");
            return value;
        }

        private string? Name()
        {
            var start = i;
            while (i < s.Length && (s[i] is (byte)'_' or >= (byte)'a' and <= (byte)'z' or >= (byte)'A' and <= (byte)'Z' || i > start && s[i] is >= (byte)'0' and <= (byte)'9')) i++;
            return i == start ? null : Encoding.ASCII.GetString(s, start, i - start);
        }

        private void Skip()
        {
            while (i < s.Length)
            {
                if (s[i] is (byte)' ' or (byte)'\t' or (byte)'\r' or (byte)'\n') i++;
                else if (s[i] == '-' && i + 1 < s.Length && s[i + 1] == '-')
                {
                    if (i + 3 < s.Length && s[i + 2] == '[' && s[i + 3] == '[') throw Fail("no block comment");
                    while (i < s.Length && s[i] != '\n') i++;
                }
                else return;
            }
        }

        private void Expect(byte c)
        {
            if (i >= s.Length || s[i] != c) throw Fail(((char)c).ToString());
            i++;
        }

        private InvalidDataException Fail(string wanted)
        {
            var line = 1;
            for (var k = 0; k < Math.Min(i, s.Length); k++) if (s[k] == '\n') line++;
            return new InvalidDataException($"line {line}: expected {wanted}");
        }
    }
}
